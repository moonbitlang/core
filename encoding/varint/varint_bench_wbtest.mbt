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
/// Builds `count` unsigned values with a deterministic byte-width mix (exact
/// percentages when `count` is a multiple of 8, such as `count = 1000`):
/// - 50% 1-byte (`0..=127`)
/// - 25% 2-byte (`128..=16383`)
/// - 12.5% 4-byte (`2^21..=2^28 - 1`)
/// - 12.5% 8/9/10-byte (evenly cycling across 8-, 9-, and 10-byte widths)
fn make_uvarint_values(count : Int32) -> FixedArray[UInt64] {
  FixedArray::makei(count, fn(i) {
    match i & 7 {
      0 | 1 | 2 | 3 => (i & 0x7F).to_uint64()
      4 | 5 => 128UL + ((i * 37) & 0x3F7F).to_uint64()
      6 => (1UL << 21) + ((i * 65537) & 0x0FDF_FFFF).to_uint64()
      _ => {
        let mix = i.to_uint64() * 0x9E37_79B9_7F4A_7C15UL
        match (i >> 3) % 3 {
          0 => (1UL << 50) | (mix & ((1UL << 50) - 1UL)) // 8 bytes
          1 => (1UL << 57) | (mix & ((1UL << 57) - 1UL)) // 9 bytes
          _ => (1UL << 63) | mix // 10 bytes
        }
      }
    }
  })
}

///|
/// Builds `count` signed values whose ZigZag encodings are identical to
/// `make_uvarint_values(count)`, guaranteeing an identical byte-width
/// distribution and total stream length for apples-to-apples signed vs
/// unsigned comparisons.
fn make_varint_values(count : Int32) -> FixedArray[Int64] {
  let unsigned = make_uvarint_values(count)
  FixedArray::makei(count, fn(i) {
    let ux = unsigned[i]
    ((ux >> 1) ^ (0UL - (ux & 1UL))).reinterpret_as_int64()
  })
}

///|
fn make_uvarint_stream(values : FixedArray[UInt64]) -> Bytes {
  let buf = @buffer.Buffer(capacity=values.length() * 4)
  for v in values {
    buf.write_bytesview(encode_uvarint(v))
  }
  buf.to_bytes()
}

///|
fn make_varint_stream(values : FixedArray[Int64]) -> Bytes {
  let buf = @buffer.Buffer(capacity=values.length() * 4)
  for v in values {
    buf.write_bytesview(encode_varint(v))
  }
  buf.to_bytes()
}

///|
test "bench decode_uvarint stream (1000 values)" (it : @bench.T) {
  let stream = make_uvarint_stream(make_uvarint_values(1000))
  it.bench(fn() {
    let mut view = stream[:]
    let mut acc = 0UL
    while view.length() > 0 {
      let (v, rest) = try! decode_uvarint(view)
      acc = acc ^ v
      view = rest
    }
    it.keep(acc)
  })
}

///|
test "bench decode_varint stream (1000 values)" (it : @bench.T) {
  let stream = make_varint_stream(make_varint_values(1000))
  it.bench(fn() {
    let mut view = stream[:]
    let mut acc = 0L
    while view.length() > 0 {
      let (v, rest) = try! decode_varint(view)
      acc = acc ^ v
      view = rest
    }
    it.keep(acc)
  })
}

///|
test "bench encode_uvarint (1000 values)" (it : @bench.T) {
  let values = make_uvarint_values(1000)
  it.bench(fn() {
    let mut total = 0
    for v in values {
      let encoded = encode_uvarint(v)
      it.keep(encoded)
      total += encoded.length()
    }
    it.keep(total)
  })
}

///|
test "bench encode_varint (1000 values)" (it : @bench.T) {
  let values = make_varint_values(1000)
  it.bench(fn() {
    let mut total = 0
    for v in values {
      let encoded = encode_varint(v)
      it.keep(encoded)
      total += encoded.length()
    }
    it.keep(total)
  })
}
