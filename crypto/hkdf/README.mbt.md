# HKDF

HMAC-based Extract-and-Expand Key Derivation Function (HKDF) as defined in
[RFC 5869](https://datatracker.ietf.org/doc/html/rfc5869), supporting SHA-1,
SHA-256, SHA-384, and SHA-512. It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/hkdf",
  "moonbitlang/core/encoding/hex",
}
```

For one-shot key derivation from input keying material, optional salt, and
optional context info:

```mbt check
///|
test "one-shot hkdf key derivation" {
  let ikm = Bytes::make(22, b'\x0b')
  let salt = b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c"
  let info = b"\xf0\xf1\xf2\xf3\xf4\xf5\xf6\xf7\xf8\xf9"
  let okm = @hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=42)
  inspect(okm.length(), content="42")
  inspect(
    @hex.encode(okm),
    content="3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865",
  )
}
```

When deriving multiple independent keys from the same input keying material,
extract once and expand with distinct `info` labels:

```mbt check
///|
test "extract once and expand multiple keys" {
  let prk = @hkdf.extract(Sha256, secret=b"shared-secret", salt=b"random-salt")
  let enc_key = @hkdf.expand(
    Sha256,
    pseudorandom_key=prk,
    info=b"encryption",
    key_len=32,
  )
  let mac_key = @hkdf.expand(
    Sha256,
    pseudorandom_key=prk,
    info=b"authentication",
    key_len=32,
  )
  inspect(enc_key.length(), content="32")
  inspect(mac_key.length(), content="32")
  inspect(enc_key == mac_key, content="false")
}
```

`expand` and `key` raise `HkdfError` if `key_len` is negative or exceeds
`255 * HashLen` (5100 for `Sha1`, 8160 for `Sha256`, 12240 for `Sha384`, 16320
for `Sha512`). A `key_len` of `0` is valid and returns `b""`.
