# Ed25519 Digital Signatures (`crypto/ed25519`)

RFC 8032 deterministic Ed25519 digital signatures over Edwards25519.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/ed25519",
}
```

## Usage

```mbt check
///|
test "ed25519 sign and verify" {
  let seed = b"\x9d\x61\xb1\x9d\xef\xfd\x5a\x60\xba\x84\x4a\xf4\x92\xec\x2c\xc4\x44\x49\xc5\x69\x7b\x32\x69\x19\x70\x3b\xac\x03\x1c\xae\x7f\x60"
  let priv_key = @ed25519.PrivateKey::from_seed(seed)
  let pub_key = priv_key.public_key()
  let message = b"hello ed25519"
  let sig = priv_key.sign(message)
  inspect(sig.length(), content="64")
  inspect(pub_key.verify(message~, signature=sig), content="true")
  // Round-trip public key encoding
  let parsed = @ed25519.PublicKey::from_bytes(pub_key.to_bytes())
  inspect(parsed.to_bytes() == pub_key.to_bytes(), content="true")
  inspect(parsed.verify(message=b"tampered", signature=sig), content="false")
}
```

## Verification & Security Notes

- **Key generation & signing**: `PrivateKey::generate()` reads 32 bytes from
  `@env.rand` and raises `Ed25519Error` if OS entropy is unavailable (note that
  `@env.rand` is currently unsupported on `wasm-gc` and on JS runtimes lacking
  `globalThis.crypto`; `PrivateKey::from_seed` works on all targets). Field,
  scalar, and basepoint-selection operations in `from_seed` and `sign` use
  fixed-schedule branchless arithmetic via `crypto/subtle` selection primitives
  (which include a value barrier on `native`, pass through on `wasm`/`wasm-gc`,
  and use arithmetic masks on `js`), with 10-limb `Int32`/`Int64` field
  arithmetic on `native`/`wasm`/`wasm-gc` and 16-limb `Int32`/`Double` without
  `BigInt` on `js`. End-to-end timing resistance also depends on `crypto/sha512`
  and the target runtime; on the JS backend, `crypto/sha512` uses `UInt64`
  (compiled to JS `BigInt`), which does not provide a strict end-to-end
  constant-time guarantee, and compiled signing arithmetic invokes JS runtime
  intrinsics (such as `Math.imul` and `Math.floor`), so JS signing assumes
  trusted runtime intrinsics in the same realm. Because Ed25519 hashes `message`
  in two independent passes (nonce derivation and challenge computation),
  foreign callers passing mutable or shared memory (for example via JS FFI)
  must keep `message` stable for the duration of `sign`: concurrent mutation
  across passes can reuse a nonce with different challenges and disclose the
  signing scalar, so bindings accepting shared memory from untrusted writers
  should copy `message` into a single private snapshot beforehand.
- **Canonical point decoding**: `PublicKey::from_bytes` enforces strict
  RFC 8032 §5.1.3 canonical decoding — rejecting lengths other than 32,
  non-canonical `y >= 2^255 - 19`, off-curve encodings, and `x == 0` with sign
  bit `1`. Canonical low-order (torsion) points on the curve, including the
  identity point, are accepted as valid curve encodings.
- **Verification**: Given already-constructed `BytesView` inputs,
  `PublicKey::verify` never panics and validates/snapshots `signature` (length,
  `S < L`, and canonical `R`) before reading `message` (in JS FFI, implicit
  `Bytes -> BytesView` coercion reads `buf.length` at the call site before
  `verify` runs, so bindings accepting untrusted raw JS values should validate
  them before constructing a `BytesView`). It rejects signatures whose length
  is not 64 or whose scalar `S >= L`, computes `k = SHA-512(R || A || message) mod L`,
  and checks the cofactor-less equation `[S]B - [k]A == R` by canonical
  byte-for-byte comparison against `signature[0:32]`. This matches Go 1.26.5
  `crypto/ed25519.Verify` on all canonical public keys and the cofactor-less
  equation in RFC 8032 §6 (whereas RFC 8032 Appendix A clears the cofactor),
  rejecting non-canonical `R` encodings and low-order residue. Note that reducing
  `k mod L` can differ from RFC 8032 §5.1.7's literal unreduced-hash equation
  on public keys with a nonzero torsion component (both low-order and
  mixed-order points). `verify` snapshots `signature` internally; foreign
  callers passing mutable or shared buffers must still keep `message` stable
  for the duration of the call. Verification operates on public inputs and is
  variable-time.
