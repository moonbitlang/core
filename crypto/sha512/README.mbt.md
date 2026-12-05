# SHA-512

Cryptographic SHA-512 and SHA-384 hash functions as defined in FIPS 180-4. It
depends only on MoonBit core.

Import the package in `moon.pkg` (along with `encoding/hex` if formatting
digests as hexadecimal strings):

```moon.pkg
import {
  "moonbitlang/core/crypto/sha512",
  "moonbitlang/core/encoding/hex",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot sha512 and sha384" {
  let d512 = @sha512.sum512(b"abc")
  inspect(d512.length(), content="64")
  inspect(
    @hex.encode(d512),
    content="ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
  )
  let d384 = @sha512.sum384(b"abc")
  inspect(d384.length(), content="48")
  inspect(
    @hex.encode(d384),
    content="cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7",
  )
}
```

For incremental input:

```mbt check
///|
test "incremental sha512" {
  let h = @sha512.Sha512()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(
    @hex.encode(h.finish()),
    content="ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
  )
}
```

`finish` is non-destructive: subsequent `update` calls continue the same hash.
