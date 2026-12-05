// Copyright 2026 International Digital Economy Academy
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

///|
/// Returns the exact LEB128 encoded byte length (1..=10) of `value`.
///
/// For `k = 63 - (value | 1UL).clz()` in `0..=63`, `((k * 9 + 73) >> 6)` equals
/// `k / 7 + 1` for every `k` without division.
fn uvarint_len(value : UInt64) -> Int32 {
  ((63 - (value | 1UL).clz()) * 9 + 73) >> 6
}

///|
/// Encodes a `UInt64` using unsigned little-endian base-128 (LEB128) varint
/// encoding, matching Go's `encoding/binary.AppendUvarint`.
///
/// Each byte holds 7 bits of payload (least-significant group first); bit 7 is
/// set on every byte except the last. The returned `Bytes` has length between
/// 1 and 10.
pub fn encode_uvarint(value : UInt64) -> Bytes {
  if value < 0x80UL {
    return FixedArray::make(1, value.to_byte()).unsafe_reinterpret_as_bytes()
  }
  let len = uvarint_len(value)
  let out = FixedArray::make(len, b'\x00')
  let mut x = value
  let mut i = 0
  while x >= 0x80UL {
    out.unsafe_set(i, (x | 0x80UL).to_byte())
    x = x >> 7
    i += 1
  }
  out.unsafe_set(i, x.to_byte())
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Decodes an unsigned LEB128 varint from the prefix of `bytes`, returning the
/// decoded `UInt64` and the remaining unconsumed `BytesView`.
///
/// Matches Go's `encoding/binary` varint format:
/// - Accepts up to 10 bytes (at most 64 payload bits; the 10th byte must be
///   `0x00` or `0x01`).
/// - Accepts non-canonical overlong encodings (such as `b"\x80\x00"` for `0UL`)
///   within the 10-byte limit.
/// - Raises `VarintError` (truncated) if `bytes` is empty or has fewer than 10
///   bytes with bit 7 set on every byte.
/// - Raises `VarintError` (overflow) if the 10th byte is `>= 0x02` — including
///   when bit 7 is set on the 10th byte even without an 11th byte (matching
///   Go's `encoding/binary.ReadUvarint`; Go's slice-based `binary.Uvarint`
///   classifies exactly 10 continuation bytes as buffer-too-small and reports
///   overflow once an 11th byte is present).
pub fn decode_uvarint(
  bytes : BytesView,
) -> (UInt64, BytesView) raise VarintError {
  let len = bytes.length()
  if len == 0 {
    raise Truncated
  }
  let data = bytes.data()
  let start = bytes.start_offset()
  let end = start + len
  let b0 = data.unsafe_get(start).to_int()
  if b0 < 0x80 {
    return (b0.to_uint64(), data.unsafe_view(start=start + 1, end~))
  }
  let mut x = (b0 & 0x7F).to_uint64()
  let mut s = 7
  let limit = if len < 9 { len } else { 9 }
  for i in 1..<limit {
    let b = data.unsafe_get(start + i).to_int()
    if b < 0x80 {
      return (
        x | (b.to_uint64() << s),
        data.unsafe_view(start=start + i + 1, end~),
      )
    }
    x = x | ((b & 0x7F).to_uint64() << s)
    s += 7
  }
  if len < 10 {
    raise Truncated
  }
  // The 10th byte supplies bit 63 only, so any value > 1 overflows 64 bits
  // (including continuation bytes >= 0x80, which require at least 11 bytes).
  let b9 = data.unsafe_get(start + 9).to_int()
  if b9 > 1 {
    raise Overflow
  }
  (x | (b9.to_uint64() << 63), data.unsafe_view(start=start + 10, end~))
}

///|
/// Encodes a signed `Int64` using ZigZag encoding followed by unsigned LEB128
/// varint encoding, matching Go's `encoding/binary.AppendVarint`.
///
/// ZigZag maps signed integers to unsigned integers so small-magnitude negative
/// numbers also encode compactly: `0 -> 0`, `-1 -> 1`, `1 -> 2`, `-2 -> 3`,
/// `Int64::max_value -> 0xFFFF_FFFF_FFFF_FFFEUL`, and
/// `Int64::min_value -> 0xFFFF_FFFF_FFFF_FFFFUL`. The returned `Bytes` has
/// length between 1 and 10.
pub fn encode_varint(value : Int64) -> Bytes {
  let zigzag = ((value << 1) ^ (value >> 63)).reinterpret_as_uint64()
  encode_uvarint(zigzag)
}

///|
/// Decodes a ZigZag-encoded signed varint from the prefix of `bytes`, returning
/// the decoded `Int64` and the remaining unconsumed `BytesView`.
///
/// Matches Go's `encoding/binary.Varint` format. Accepts non-canonical overlong
/// encodings up to 10 bytes, raises `VarintError` (truncated) on empty input or
/// fewer than 10 continuation bytes, and raises `VarintError` (overflow) when
/// the 10th byte is `>= 0x02` — including when bit 7 is set on the 10th byte
/// even without an 11th byte (matching Go's `encoding/binary.ReadVarint`; Go's
/// slice-based `binary.Varint` returns `(0, 0)` for exactly 10 continuation
/// bytes and reports overflow once an 11th byte is present).
pub fn decode_varint(bytes : BytesView) -> (Int64, BytesView) raise VarintError {
  let len = bytes.length()
  if len == 0 {
    raise Truncated
  }
  let data = bytes.data()
  let start = bytes.start_offset()
  let end = start + len
  let b0 = data.unsafe_get(start).to_int()
  if b0 < 0x80 {
    let x = ((b0 >> 1) ^ -(b0 & 1)).to_int64()
    return (x, data.unsafe_view(start=start + 1, end~))
  }
  let mut ux = (b0 & 0x7F).to_uint64()
  let mut s = 7
  let limit = if len < 9 { len } else { 9 }
  for i in 1..<limit {
    let b = data.unsafe_get(start + i).to_int()
    if b < 0x80 {
      let full = ux | (b.to_uint64() << s)
      let x = ((full >> 1) ^ (0UL - (full & 1UL))).reinterpret_as_int64()
      return (x, data.unsafe_view(start=start + i + 1, end~))
    }
    ux = ux | ((b & 0x7F).to_uint64() << s)
    s += 7
  }
  if len < 10 {
    raise Truncated
  }
  let b9 = data.unsafe_get(start + 9).to_int()
  if b9 > 1 {
    raise Overflow
  }
  let full = ux | (b9.to_uint64() << 63)
  let x = ((full >> 1) ^ (0UL - (full & 1UL))).reinterpret_as_int64()
  (x, data.unsafe_view(start=start + 10, end~))
}
