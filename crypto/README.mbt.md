# Crypto

Shared cryptographic types for the `moonbitlang/core/crypto/*` package family.

This root package defines `Hash`, a `#non_exhaustive` algorithm identifier
(`Sha1`, `Sha256`, `Sha384`, `Sha512`) re-exported and shared across
`crypto/hmac`, `crypto/hkdf`, and `crypto/pbkdf2`.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto",
  "moonbitlang/core/crypto/hkdf",
  "moonbitlang/core/crypto/hmac",
  "moonbitlang/core/crypto/pbkdf2",
}
```

Pass one `@crypto.Hash` value across HMAC, HKDF, and PBKDF2 without conversion:

```mbt check
///|
test "shared Hash across hmac, hkdf, and pbkdf2" {
  let hash : @crypto.Hash = Sha256
  let tag = @hmac.sum(hash, key=b"salt", b"secret")
  let prk = @hkdf.extract(hash, secret=b"secret", salt=b"salt")
  inspect(prk == tag, content="true")
  // Test-only parameters for a fast example; in production use a unique random
  // salt and high iteration count per `crypto/pbkdf2` guidance.
  let dk = @pbkdf2.key(
    hash,
    password=b"password",
    salt=b"salt",
    iter=1,
    key_len=32,
  )
  inspect(dk.length(), content="32")
}
```
