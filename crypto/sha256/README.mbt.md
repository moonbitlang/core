# SHA-256

Cryptographic SHA-256 and SHA-224 hash functions as defined in FIPS 180-4.
It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/sha256",
  "moonbitlang/core/encoding/hex",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot sha256 and sha224" {
  let d256 = @sha256.sum256(b"abc")
  inspect(d256.length(), content="32")
  inspect(
    @hex.encode(d256),
    content="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  let d224 = @sha256.sum224(b"abc")
  inspect(d224.length(), content="28")
  inspect(
    @hex.encode(d224),
    content="23097d223405d8228642a477bda255b32aadbce4bda0b3f7e36c9da7",
  )
}
```

For incremental input:

```mbt check
///|
test "incremental sha256" {
  let h = @sha256.Sha256()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(
    @hex.encode(h.finish()),
    content="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
}
```

`finish` is non-destructive: subsequent `update` calls continue the same hash.
Per FIPS 180-4, total input length for a single message must be fewer than
`2^61` bytes (`2^64` bits).
