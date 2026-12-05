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
test "uvarint_len exact for every bit width 0..=64" {
  guard uvarint_len(0UL) == 1 else { fail("expected uvarint_len(0) == 1") }
  for bit in 0..<64 {
    let v = 1UL << bit
    let expected = bit / 7 + 1
    guard uvarint_len(v) == expected else {
      fail("uvarint_len(1 << \{bit}) != \{expected}")
    }
    guard encode_uvarint(v).length() == expected else {
      fail("encode_uvarint(1 << \{bit}).length() != \{expected}")
    }
    // Also check all-ones mask of width `bit + 1`
    let mask = if bit == 63 {
      0xFFFF_FFFF_FFFF_FFFFUL
    } else {
      (1UL << (bit + 1)) - 1UL
    }
    guard uvarint_len(mask) == expected else {
      fail("uvarint_len(mask \{bit}) != \{expected}")
    }
    guard encode_uvarint(mask).length() == expected else {
      fail("encode_uvarint(mask \{bit}).length() != \{expected}")
    }
  }
}

///|
test "internal VarintError variants distinguish Truncated vs Overflow" {
  let check_kind = fn(input : BytesView) -> VarintError? {
    try {
      let _ = decode_uvarint(input)
      None
    } catch {
      e => Some(e)
    }
  }
  match check_kind(b"") {
    Some(Truncated) => ()
    _ => fail("expected Truncated for empty input")
  }
  match check_kind(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80") {
    Some(Truncated) => ()
    _ => fail("expected Truncated for 9 continuation bytes")
  }
  match check_kind(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x02") {
    Some(Overflow) => ()
    _ => fail("expected Overflow for 10th byte == 0x02")
  }
  match check_kind(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80") {
    Some(Overflow) => ()
    _ => fail("expected Overflow for 10th byte == 0x80")
  }
  match check_kind(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x00") {
    Some(Overflow) => ()
    _ => fail("expected Overflow for 11 bytes")
  }
}
