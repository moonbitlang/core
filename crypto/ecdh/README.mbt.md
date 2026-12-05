# ECDH

Elliptic Curve Diffie-Hellman (ECDH) key exchange, currently supporting X25519
over Curve25519 as defined in
[RFC 7748](https://datatracker.ietf.org/doc/html/rfc7748). It depends only on
MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/ecdh",
  "moonbitlang/core/encoding/hex",
}
```

Perform an X25519 Diffie-Hellman key exchange from encoded keys (or call
`@ecdh.PrivateKey::generate(X25519)` to generate fresh random keys on platforms
with entropy via `@env.rand`):

```mbt check
///|
test "x25519 key exchange" {
  let alice_priv = @ecdh.PrivateKey::from_bytes(
    X25519,
    @hex.decode(
      "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
    ),
  )
  let bob_priv = @ecdh.PrivateKey::from_bytes(
    X25519,
    @hex.decode(
      "5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27ff88e0eb",
    ),
  )
  let alice_pub = alice_priv.public_key()
  let bob_pub = bob_priv.public_key()

  let alice_shared = alice_priv.ecdh(bob_pub)
  let bob_shared = bob_priv.ecdh(alice_pub)
  inspect(alice_shared == bob_shared, content="true")
  inspect(
    @hex.encode(alice_shared),
    content="4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742",
  )
}
```

Pass the resulting 32-byte shared secret through a key derivation function such
as `moonbitlang/core/crypto/hkdf`—binding both exchanged public keys in a
protocol-defined order (see RFC 7748 Sections 6.1 and 7)—before using it as a
symmetric key.

`PrivateKey::ecdh` checks the computed X25519 shared secret in constant time and
raises `EcdhError` if the result is all zeros (for example, when given a
low-order peer public key):

```mbt check
///|
test "reject low-order peer public key" {
  let priv_key = @ecdh.PrivateKey::from_bytes(
    X25519,
    @hex.decode(
      "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
    ),
  )
  let low_order = @ecdh.PublicKey::from_bytes(X25519, Bytes::make(32, b'\x00'))
  let res = Some(priv_key.ecdh(low_order)) catch { _ => None }
  inspect(res is None, content="true")
}
```

## Security & Platform Notes

- **Key generation & entropy:** `PrivateKey::generate(X25519)` draws 32 bytes
  from `@env.rand` and raises `EcdhError` when platform entropy is unavailable
  (such as on `wasm-gc` or JS hosts without `globalThis.crypto.getRandomValues`).
  `PrivateKey::from_bytes`, `PublicKey::from_bytes`, `public_key()`, and `ecdh()`
  work on all targets.
- **RFC 7748 key encodings:** `PrivateKey::from_bytes` accepts any 32 bytes and
  preserves the original unclamped bytes in `to_bytes()`; RFC 7748 clamping is
  applied internally during scalar multiplication. `PublicKey::from_bytes`
  accepts any 32 bytes (including non-canonical `u >= p`, bit-255 set, and
  low-order keys) and defers low-order rejection to `PrivateKey::ecdh`.
- **Timing & memory hygiene:** `native` uses branchless wide arithmetic with a
  runtime zero barrier; `wasm` and `wasm-gc` avoid secret-dependent branches and
  secret-indexed lookups; `js` is best-effort and not strictly constant-time.
  `PrivateKey` omits `Show`, `Debug`, `Eq`, and `Hash` to prevent accidental
  secret leakage, though key material is GC-managed and not automatically
  zeroized on drop.
