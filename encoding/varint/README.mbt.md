# Varint

Unsigned LEB128 (`uvarint`) and signed ZigZag (`varint`) 64-bit integer
encoding and decoding, matching Go's `encoding/binary` varint format.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/encoding/varint",
}
```

Encode and decode unsigned (`UInt64`) and signed (`Int64`) varints:

```mbt check
///|
test "encode and decode uvarint and varint" {
  let encoded_u = @varint.encode_uvarint(300UL)
  debug_inspect(
    encoded_u,
    content=(
      #|<Bytes: [0xac, 0x02]>
    ),
  )
  let (u, rest) = @varint.decode_uvarint(encoded_u)
  debug_inspect((u, rest.length()), content="(300, 0)")

  let encoded_s = @varint.encode_varint(-1L)
  debug_inspect(
    encoded_s,
    content=(
      #|<Bytes: [0x01]>
    ),
  )
  let (s, rest) = @varint.decode_varint(encoded_s)
  debug_inspect((s, rest.length()), content="(-1, 0)")
}
```

Because `decode_uvarint` and `decode_varint` return `(value, remaining_view)`,
sequential values in a byte stream can be decoded cleanly without manual offset
bookkeeping:

```mbt check
///|
test "decode sequential varints" {
  let stream = @varint.encode_uvarint(0UL) +
    @varint.encode_varint(-42L) +
    @varint.encode_uvarint(16384UL) +
    @varint.encode_varint(9223372036854775807L)
  let (a, rest) = @varint.decode_uvarint(stream)
  let (b, rest) = @varint.decode_varint(rest)
  let (c, rest) = @varint.decode_uvarint(rest)
  let (d, rest) = @varint.decode_varint(rest)
  debug_inspect(
    (a, b, c, d, rest.length()),
    content="(0, -42, 16384, 9223372036854775807, 0)",
  )
}
```

## Format and Edge Cases

- **Unsigned LEB128 (`encode_uvarint` / `decode_uvarint`):** Groups bits in
  7-bit chunks starting from the least significant bits. Bit 7 (`0x80`) is set
  on every byte except the final byte. Encoded length is 1 to 10 bytes.
- **Signed ZigZag (`encode_varint` / `decode_varint`):** Maps signed `Int64`
  values to unsigned `UInt64` via `(x << 1) ^ (x >> 63)` (`0 -> 0`, `-1 -> 1`,
  `1 -> 2`, `-2 -> 3`, ..., `Int64::max_value -> 0xFFFF_FFFF_FFFF_FFFEUL`,
  `Int64::min_value -> 0xFFFF_FFFF_FFFF_FFFFUL`), then applies unsigned LEB128.
- **Non-canonical overlong encodings:** Matching Go's `encoding/binary`,
  decoding accepts overlong encodings up to 10 bytes (for example, `b"\x80\x00"`
  decodes to `0UL` and consumes 2 bytes) as long as the 10th byte is `0x00` or
  `0x01`.
- **Errors (`VarintError`):**
  - Truncated input (empty `BytesView`, or 1 to 9 bytes with bit 7 set on
    every byte) raises `VarintError` (`"varint: input truncated"`).
  - 64-bit overflow (10th byte `>= 0x02`, including when bit 7 is set on the
    10th byte even without an 11th byte, or encodings longer than 10 bytes)
    raises `VarintError` (`"varint: value overflows 64-bit integer"`). Note: for
    exactly 10 continuation bytes, this reports overflow immediately (matching
    Go's `encoding/binary.ReadUvarint` / `ReadVarint`, whereas Go's slice-based
    `binary.Uvarint` / `binary.Varint` return `(0, 0)` until an 11th byte is
    supplied).
