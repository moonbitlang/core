# MD5

The MD5 hash algorithm as defined in RFC 1321. It depends only on MoonBit core.

> **Security warning:** MD5 is cryptographically broken and must not be used for
> security applications (such as password hashing, digital signatures, or
> tamper-evident integrity checks). Use it only for legacy interoperability
> such as non-adversarial checksums, HTTP ETags, `Content-MD5`, or UUIDv3.

Import the package in `moon.pkg` (with `encoding/hex` if formatting digests as
hex):

```moon.pkg
import {
  "moonbitlang/core/crypto/md5",
  "moonbitlang/core/encoding/hex",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot md5" {
  let digest = @md5.sum(b"abc")
  inspect(digest.length(), content="16")
  inspect(@hex.encode(digest), content="900150983cd24fb0d6963f7d28e17f72")
}
```

For incremental input:

```mbt check
///|
test "incremental md5" {
  let h = @md5.Md5()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(@hex.encode(h.finish()), content="900150983cd24fb0d6963f7d28e17f72")
}
```

`finish` is non-destructive: subsequent `update` calls continue the same hash.
Inputs shorter than `2^61` bytes encode their exact 64-bit bit length; longer
messages wrap the encoded bit count modulo `2^64` per RFC 1321 section 3.2.
