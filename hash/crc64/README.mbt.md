# CRC-64

CRC-64 checksums for byte streams and complete byte views using reflected
64-bit polynomials with initial state `0xFFFFFFFFFFFFFFFF` and final XOR
`0xFFFFFFFFFFFFFFFF` (matching Go's `hash/crc64`): `Table(ECMA)` computes
CRC-64/XZ, `Table(ISO)` computes CRC-64/GO-ISO, and `Table(poly)` supports
any custom reflected polynomial. It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/crc64",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot crc64" {
  let table = @crc64.Table(@crc64.ECMA)
  let crc = @crc64.checksum(b"abcdef", table)
  inspect(crc, content="15028124401329963252")
}
```

For incremental input:

```mbt check
///|
test "incremental crc64" {
  let table = @crc64.Table(@crc64.ISO)
  let crc = @crc64.Crc64(table)
  crc.update(b"abc")
  crc.update(b"def")
  inspect(crc.finish(), content="3459559905101619200")
}
```

Or update a running `UInt64` directly without allocating an accumulator:

```mbt check
///|
test "stateless update crc64" {
  let table = @crc64.Table(@crc64.ECMA)
  let mut crc = 0UL
  crc = @crc64.update(crc, table, b"abc")
  crc = @crc64.update(crc, table, b"def")
  inspect(crc, content="15028124401329963252")
}
```

`finish` is non-destructive: subsequent updates continue the same checksum.
Call `reset` to reuse an accumulator with the same table.
