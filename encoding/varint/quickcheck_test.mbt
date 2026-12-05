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
fn reference_encode_uvarint(value : UInt64) -> Bytes {
  let buf = @buffer.Buffer(capacity=10)
  let mut x = value
  while x >= 0x80UL {
    buf.write_byte(((x & 0x7FUL) | 0x80UL).to_byte())
    x = x >> 7
  }
  buf.write_byte(x.to_byte())
  buf.to_bytes()
}

///|
/// Reference decoder matching Go's `ReadUvarint` classification:
/// - `Ok((value, consumed))` on valid 1..=10 byte encodings (10th byte <= 1)
/// - `Err("varint: input truncated")` on empty or 1..=9 continuation bytes
/// - `Err("varint: value overflows 64-bit integer")` when the 10th byte > 1
///   (including continuation bytes >= 0x80)
fn reference_decode_uvarint(
  bytes : BytesView,
) -> Result[(UInt64, Int32), String] {
  let mut x = 0UL
  let mut s = 0
  let limit = if bytes.length() < 10 { bytes.length() } else { 10 }
  for i in 0..<limit {
    let b = bytes[i].to_int()
    if b < 0x80 {
      if i == 9 && b > 1 {
        return Err("varint: value overflows 64-bit integer")
      }
      return Ok((x | (b.to_uint64() << s), i + 1))
    }
    if i == 9 {
      return Err("varint: value overflows 64-bit integer")
    }
    x = x | ((b & 0x7F).to_uint64() << s)
    s += 7
  }
  Err("varint: input truncated")
}

///|
test "quickcheck: encode_uvarint matches reference and round-trips with trailing bytes" {
  @quickcheck.check(
    (input : (UInt64, Bytes, Bytes)) => {
      let (value, prefix, suffix) = input
      let encoded = @varint.encode_uvarint(value)
      guard encoded == reference_encode_uvarint(value) else { return false }
      guard encoded.length() >= 1 && encoded.length() <= 10 else {
        return false
      }
      let combined = prefix + encoded + suffix
      let view = combined[prefix.length():]
      let (decoded, rest) = @varint.decode_uvarint(view)
      decoded == value && rest.equal_to_bytes(suffix)
    },
    count=500,
  )
}

///|
test "quickcheck: encode_varint matches Go zigzag and round-trips with trailing bytes" {
  @quickcheck.check(
    (input : (Int64, Bytes, Bytes)) => {
      let (value, prefix, suffix) = input
      let expected_ux = if value < 0L {
        (value.reinterpret_as_uint64() << 1).lnot()
      } else {
        value.reinterpret_as_uint64() << 1
      }
      let encoded = @varint.encode_varint(value)
      guard encoded == reference_encode_uvarint(expected_ux) else {
        return false
      }
      let combined = prefix + encoded + suffix
      let view = combined[prefix.length():]
      let (decoded, rest) = @varint.decode_varint(view)
      decoded == value && rest.equal_to_bytes(suffix)
    },
    count=500,
  )
}

///|
test "quickcheck: decode_uvarint and decode_varint match reference on arbitrary bytes" {
  @quickcheck.check(
    (bytes : Bytes) => {
      let expected = reference_decode_uvarint(bytes)
      let actual_u : Result[(UInt64, BytesView), @varint.VarintError] = Ok(
        @varint.decode_uvarint(bytes),
      ) catch {
        e => Err(e)
      }
      let actual_s : Result[(Int64, BytesView), @varint.VarintError] = Ok(
        @varint.decode_varint(bytes),
      ) catch {
        e => Err(e)
      }
      match (expected, actual_u, actual_s) {
        (Ok((ev, consumed)), Ok((au, rest_u)), Ok((as_, rest_s))) => {
          let expected_s = if (ev & 1UL) != 0UL {
            (ev >> 1).reinterpret_as_int64().lnot()
          } else {
            (ev >> 1).reinterpret_as_int64()
          }
          ev == au &&
          expected_s == as_ &&
          rest_u.length() == bytes.length() - consumed &&
          rest_u == bytes[consumed:] &&
          rest_s == bytes[consumed:]
        }
        (Err(emsg), Err(eu), Err(es)) =>
          eu.to_string() == emsg && es.to_string() == emsg
        _ => false
      }
    },
    count=500,
  )
}

///|
test "quickcheck: 9/10/11-byte boundary streams match reference error kinds" {
  @quickcheck.check(
    (input : (Array[Byte], Byte, Bool, Bytes)) => {
      let (prefix_raw, last_byte, has_tenth, tail) = input
      // Build 9 continuation bytes, optionally followed by `last_byte` + `tail`
      let buf = @buffer.Buffer(capacity=16)
      for i in 0..<9 {
        let b = if i < prefix_raw.length() { prefix_raw[i] } else { b'\x00' }
        buf.write_byte((b.to_int() | 0x80).to_byte())
      }
      if has_tenth {
        buf.write_byte(last_byte)
        buf.write_bytesview(tail)
      }
      let bytes = buf.to_bytes()
      let expected = reference_decode_uvarint(bytes)
      let actual_u : Result[(UInt64, BytesView), @varint.VarintError] = Ok(
        @varint.decode_uvarint(bytes),
      ) catch {
        e => Err(e)
      }
      let actual_s : Result[(Int64, BytesView), @varint.VarintError] = Ok(
        @varint.decode_varint(bytes),
      ) catch {
        e => Err(e)
      }
      match (expected, actual_u, actual_s) {
        (Ok((ev, consumed)), Ok((au, rest_u)), Ok((as_, rest_s))) => {
          let expected_s = if (ev & 1UL) != 0UL {
            (ev >> 1).reinterpret_as_int64().lnot()
          } else {
            (ev >> 1).reinterpret_as_int64()
          }
          ev == au &&
          expected_s == as_ &&
          rest_u == bytes[consumed:] &&
          rest_s == bytes[consumed:]
        }
        (Err(emsg), Err(eu), Err(es)) =>
          eu.to_string() == emsg && es.to_string() == emsg
        _ => false
      }
    },
    count=500,
  )
}
