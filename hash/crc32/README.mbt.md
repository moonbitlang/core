# CRC-32

CRC-32 checksums for byte streams and complete byte views.
gzip and ZIP use this package, so a caller can verify those checksums
with the same implementation.
It depends only on MoonBit core, with no dependency on compression, I/O, or
cancellation callbacks.

CRC-32 uses the reflected IEEE polynomial `0xEDB88320`, an initial state of
`0xFFFFFFFF`, and a final XOR of `0xFFFFFFFF`.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/crc32",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot crc32" {
  let crc = @crc32.checksum(b"hello")
  inspect(crc, content="907060870")
}
```

For incremental input:

```mbt check
///|
test "incremental crc32" {
  let crc = @crc32.Crc32()
  crc.update(b"hel")
  crc.update(b"lo")
  inspect(crc.finish(), content="907060870")
}
```

`finish` is non-destructive: subsequent updates continue the same checksum.
Callers can implement cancellation or scheduling between `update` calls.
