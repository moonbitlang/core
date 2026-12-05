# LZW

Variable-width Lempel-Ziv-Welch (LZW) compression and decompression (up to
12-bit codes), matching Go's `compress/lzw` (GIF LSB and PDF `/LZWDecode`
`/EarlyChange 0` MSB formats).

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/compress/lzw",
}
```

Compress and decompress bytes using either `Lsb` (GIF) or `Msb` (Go
`compress/lzw` MSB / PDF `/LZWDecode` `/EarlyChange 0`) bit packing order:

```mbt check
///|
test "compress and decompress lzw" {
  let input = b"TOBEORNOTTOBEORTOBEORNOT"
  let compressed = @lzw.compress(input, order=Lsb, lit_width=8)
  let restored = @lzw.decompress(compressed, order=Lsb, lit_width=8)
  inspect(restored == input, content="true")
  let pdf_compressed = @lzw.compress(input, order=Msb, lit_width=8)
  let pdf_restored = @lzw.decompress(pdf_compressed, order=Msb, lit_width=8)
  inspect(pdf_restored == input, content="true")
}
```

Use `max_output_bytes` when decompressing untrusted inputs to guard against LZW
decompression bombs:

```mbt check
///|
test "decompress with output limit" {
  let zeros = Bytes::make(4096, b'\x00')
  let compressed = @lzw.compress(zeros, order=Lsb, lit_width=8)
  let limited = Some(
    @lzw.decompress(compressed, order=Lsb, lit_width=8, max_output_bytes=64),
  ) catch {
    _ => None
  }
  inspect(limited is None, content="true")
}
```

## Notes and Edge Cases

- **Bit order (`Order`):** `Lsb` packs codes Least Significant Bits first (GIF
  format). `Msb` packs codes Most Significant Bits first using the same
  code-width increment timing as `Lsb`, matching Go's `compress/lzw` `MSB` mode
  and PDF `/LZWDecode` with `/EarlyChange 0` (`lit_width=8`). Default PDF
  (`/EarlyChange 1`) and TIFF use an incompatible early-change LZW variant.
- **Literal width (`lit_width`):** Must be in `[2, 8]`. When `lit_width < 8`,
  every input byte passed to `compress` must be strictly less than
  `1 << lit_width`, otherwise `LzwError` is raised.
- **Clear and EOF codes:** `clear = 1 << lit_width`, `eof = clear + 1`, and the
  first dynamic dictionary entry is `clear + 2`, growing up to 12 bits
  (maximum code `4095`). `compress` always emits a leading clear code and
  resets the dictionary upon reaching `4095`; `decompress` accepts streams both
  with and without a leading clear code and stops cleanly at `eof`.
- **Decompression bombs:** Passing `max_output_bytes` caps both the decoded
  length and internal output buffer allocation, raising `LzwError` before
  allocating past the limit.
