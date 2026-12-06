# CRC-64

CRC-64 checksums for byte streams and complete byte views using reflected
64-bit polynomials with initial state `0xFFFFFFFFFFFFFFFF` and final XOR
`0xFFFFFFFFFFFFFFFF` (matching Go's `hash/crc64`): `Table::xz()` computes
CRC-64/XZ (the default), `Table::go_iso()` computes CRC-64/GO-ISO, and
`Table(reflected_poly=...)` supports any custom reflected polynomial. It
depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/crc64",
}
```

For a complete byte sequence or a view into one (defaults to CRC-64/XZ):

```mbt check
///|
test "one-shot crc64" {
  let crc = @crc64.checksum(b"abcdef")
  inspect(crc, content="15028124401329963252")
}
```

For incremental input (or with `Table::go_iso()` / a custom
`Table(reflected_poly=...)`):

```mbt check
///|
test "incremental crc64" {
  let crc = @crc64.Crc64(table=@crc64.Table::go_iso())
  crc.update(b"abc")
  crc.update(b"def")
  inspect(crc.finish(), content="3459559905101619200")
}
```

`finish` is non-destructive: subsequent updates continue the same checksum.
