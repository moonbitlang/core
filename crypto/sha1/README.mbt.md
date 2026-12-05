# SHA-1

SHA-1 hash function as defined in RFC 3174 and FIPS 180-4. It depends only on
MoonBit core.

> **Security warning**: SHA-1 is cryptographically broken for collision
> resistance and should not be used for new security-sensitive applications.
> Use it only for legacy protocol compatibility (such as Git object IDs,
> WebSocket handshakes, UUIDv5, or HMAC-SHA1/TOTP).
>
> Per RFC 3174 and FIPS 180-4, the total message length must be strictly less
> than `2^61` bytes (`2^64` bits).

Import the package in `moon.pkg` (alongside `encoding/hex` if formatting
digests as hex strings):

```moon.pkg
import {
  "moonbitlang/core/crypto/sha1",
  "moonbitlang/core/encoding/hex",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot sha1" {
  let digest = @sha1.sum(b"abc")
  inspect(digest.length(), content="20")
  inspect(
    @hex.encode(digest),
    content="a9993e364706816aba3e25717850c26c9cd0d89d",
  )
}
```

For incremental input:

```mbt check
///|
test "incremental sha1" {
  let h = @sha1.Sha1()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(
    @hex.encode(h.finish()),
    content="a9993e364706816aba3e25717850c26c9cd0d89d",
  )
}
```

`finish` is non-destructive: subsequent `update` calls continue the same hash.
