# SHA-512

Cryptographic SHA-512, SHA-384, SHA-512/256, and SHA-512/224 hash functions as
defined in FIPS 180-4. It depends only on MoonBit core.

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
test "one-shot sha512 family" {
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
  let d256 = @sha512.sum512_256(b"abc")
  inspect(d256.length(), content="32")
  inspect(
    @hex.encode(d256),
    content="53048e2681941ef99b2e29b76b4c7dabe4c2d0c634fc6d46e0e2f13107e7af23",
  )
  let d224 = @sha512.sum512_224(b"abc")
  inspect(d224.length(), content="28")
  inspect(
    @hex.encode(d224),
    content="4634270f707b6a54daae7530460842e20e37ed265ceee9a43e8924aa",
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
