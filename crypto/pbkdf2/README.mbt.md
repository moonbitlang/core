# PBKDF2

Password-Based Key Derivation Function 2 (PBKDF2) as defined in RFC 8018
(PKCS #5 v2.1), using HMAC with SHA-1, SHA-256, SHA-384, or SHA-512 as the
pseudorandom function. It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/pbkdf2",
  "moonbitlang/core/encoding/hex",
}
```

In production, generate a unique cryptographically random salt (at least 16
bytes is recommended) per password and choose a high iteration count
appropriate for your threat model. Prefer `Sha256`, `Sha384`, or `Sha512` for
new applications; `Sha1` is provided for legacy compatibility.

The example below uses a fixed deterministic test vector for reproducibility:

```mbt check
///|
test "derive 32-byte key with PBKDF2-HMAC-SHA256" {
  let dk = @pbkdf2.key(
    Sha256,
    password=b"password",
    salt=b"salt",
    iter=4096,
    key_len=32,
  )
  inspect(dk.length(), content="32")
  inspect(
    @hex.encode(dk),
    content="c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a",
  )
}
```

`key` raises `Pbkdf2Error` if `iter <= 0` or `key_len <= 0`.
