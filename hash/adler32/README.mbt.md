# Adler-32

Adler-32 checksums for byte streams and complete byte views.
zlib uses this package, so a caller can verify those checksums
with the same implementation.
It depends only on MoonBit core, with no dependency on compression, I/O, or
cancellation callbacks.

Adler-32 uses modulus 65521 as specified in RFC 1950 §9.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/adler32",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot adler32" {
  let adler = @adler32.checksum(b"hello")
  inspect(adler, content="103547413")
}
```

For incremental input:

```mbt check
///|
test "incremental adler32" {
  let adler = @adler32.Adler32()
  adler.update(b"hel")
  adler.update(b"lo")
  inspect(adler.finish(), content="103547413")
}
```

`finish` is non-destructive: subsequent updates continue the same checksum.
Callers can implement cancellation or scheduling between `update` calls.
