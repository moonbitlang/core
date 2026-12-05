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
  inspect(pub_key.verify(message, signature=sig), content="true")
  // Round-trip public key encoding and value equality
  let parsed = @ed25519.PublicKey::from_bytes(pub_key.to_bytes())
  inspect(parsed == pub_key, content="true")
  inspect(parsed.verify(b"tampered", signature=sig), content="false")
}
```

## Verification & Security Notes

- **Deterministic RFC 8032 signing**: `PrivateKey::from_seed` and
  `PrivateKey::sign` follow RFC 8032 §5.1.5–§5.1.6 using 32-byte seeds.
  `PrivateKey::generate()` uses `@env.rand` and raises `Ed25519Error` when OS
  entropy is unavailable (such as on `wasm-gc` or JS hosts without Web Crypto);
  `PrivateKey::from_seed` works on all targets.
- **Strict canonical public key decoding**: `PublicKey::from_bytes` enforces
  RFC 8032 §5.1.3 canonical decoding (rejecting length != 32, `y >= 2^255 - 19`,
  off-curve encodings, and `x == 0` with sign bit `1`). This is stricter than
  Go's `crypto/ed25519.Verify`, which accepts non-canonical public key
  encodings.
- **Cofactor-less, non-malleable verification**: `PublicKey::verify` requires
  64-byte signatures, rejects `S >= L`, computes `k = SHA-512(R || A || M) mod L`,
  and checks `[S]B - [k]A == R` by canonical byte comparison against
  `signature[0:32]` (rejecting non-canonical `R` encodings and low-order
  residue).
- **Not ZIP-215 compatible**: Do not use this verifier where ZIP-215 consensus
  rules are required.
- **Small-order public keys**: Canonical low-order (torsion) points, including
  the identity point, are accepted by `PublicKey::from_bytes`. Protocols that
  require strong unforgeability or non-repudiation against adversarial public
  keys must enforce additional key validation.
- **Timing & memory hygiene**: Secret-key arithmetic (`from_seed` and `sign`)
  uses fixed-schedule branchless operations on `native` and `wasm`. The `js`
  target is best-effort and not strictly constant-time. `PrivateKey` omits
  `Show`, `Debug`, `Eq`, and `Hash` to prevent accidental secret leakage, but
  key material is GC-managed and not automatically zeroized on drop.
- **Non-goals**: Ed25519ph / Ed25519ctx, Go's 64-byte `seed || pub` private-key
  format, batch verification, ZIP-215 mode, and X25519 conversion.
