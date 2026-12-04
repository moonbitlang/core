# Checksum

Public CRC-32 and Adler-32 checksums for byte streams and complete byte views.
The implementations are shared with gzip, zlib, and ZIP, so callers can verify
container checksums without reimplementing the algorithms.

CRC-32 uses the reflected IEEE polynomial `0xEDB88320`, an initial state of
`0xFFFFFFFF`, and a final XOR of `0xFFFFFFFF`. Adler-32 uses modulus 65521.

```moonbit nocheck
///|
let crc = @checksum.crc32(b"hello")

///|
let adler = @checksum.adler32(b"hello")
```

For incremental input:

```moonbit nocheck
let crc = @checksum.Crc32()
crc.update(b"hel")
crc.update(b"lo")
let result = crc.finish()
```

`Adler32` has the same `update`, `update_byte`, and `finish` operations.
`finish` is non-destructive: subsequent updates continue the same checksum.
Callers can implement cancellation or scheduling between `update` calls.
