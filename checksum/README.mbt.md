# Checksums

`moonbitlang/core/checksum` computes CRC-32 and Adler-32 over a byte view or
incrementally over chunks. gzip, zlib, and ZIP use the same implementation.

CRC-32 uses the reflected IEEE polynomial `0xEDB88320`, an initial state of
`0xFFFFFFFF`, and a final XOR of `0xFFFFFFFF`. Adler-32 uses modulus 65521.

Import the package in `moon.pkg`.

```moon.pkg
import {
  "moonbitlang/core/checksum",
}
```

For a complete byte sequence, use `crc32` or `adler32`.

```mbt check
///|
test {
  @test.assert_eq(@checksum.crc32(b"123456789"), 0xCBF43926U)
  @test.assert_eq(@checksum.adler32(b"123456789"), 0x091E01DEU)
}
```

For incremental input, keep an accumulator across updates.

```mbt check
///|
test {
  let crc = @checksum.Crc32()
  crc.update(b"hel")
  @test.assert_eq(crc.finish(), @checksum.crc32(b"hel"))
  crc.update(b"lo")
  @test.assert_eq(crc.finish(), @checksum.crc32(b"hello"))
}
```

Both accumulators also accept individual bytes with `update_byte` and byte
array views with `update_array`. After `finish`, subsequent updates continue
the same checksum.
