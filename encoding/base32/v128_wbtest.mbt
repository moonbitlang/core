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

// Differential tests pinning the vectorized paths against the scalar reference
// across every tail residue, representative block counts and view offsets, both
// alphabets, and a fixed set of invalid/non-ASCII replacement characters.

///|
fn sample_bytes(length : Int32) -> Bytes {
  let out = FixedArray::make(length, b'\x00')
  let mut state = 0x2545F491U
  for i in 0..<length {
    state = state * 1664525 + 1013904223
    out[i] = ((state >> 16) & 0xFF).reinterpret_as_int().to_byte()
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
test "encode agrees with encode_scalar across all tail residues" {
  for length in 0..<200 {
    let bytes = sample_bytes(length)
    for padding in [true, false] {
      for hex in [false, true] {
        @test.assert_eq(
          encode(bytes, padding~, hex~),
          encode_scalar(bytes, padding~, hex~),
        )
      }
    }
  }
}

///|
test "decode agrees with decode_scalar across lengths 0..<200" {
  for length in 0..<200 {
    let bytes = sample_bytes(length)
    for padding in [true, false] {
      for hex in [false, true] {
        let text = encode(bytes, padding~, hex~)
        let decoded = decode(text, hex~)
        @test.assert_eq(decoded, bytes)
        @test.assert_eq(decoded, decode_scalar(text, false, hex))
      }
    }
  }
}

///|
test "encode and decode agree with scalar paths on large inputs" {
  for length in [1023, 1024, 1025, 4096, 65536] {
    let bytes = sample_bytes(length)
    for padding in [true, false] {
      for hex in [false, true] {
        let text = encode(bytes, padding~, hex~)
        @test.assert_eq(text, encode_scalar(bytes, padding~, hex~))
        @test.assert_eq(decode(text, hex~), bytes)
        @test.assert_eq(decode(text, hex~), decode_scalar(text, false, hex))
      }
    }
  }
}

///|
test "encode and decode handle non-zero view offsets" {
  for length in 40..<80 {
    let raw = b"ZZZZZ" + sample_bytes(length) + b"YYYYY"
    let view = raw[5:5 + length]
    for hex in [false, true] {
      let text = encode(view, hex~)
      @test.assert_eq(text, encode_scalar(view, hex~))
      let padded_text = "!!!" + text + "???"
      let text_view = padded_text[3:3 + text.length()]
      @test.assert_eq(decode(text_view, hex~), view.to_owned())
      @test.assert_eq(
        decode(text_view, hex~),
        decode_scalar(text_view, false, hex),
      )
    }
  }
}

///|
test "corrupted input matches decode_scalar at every position" {
  let intruders = [
    '$', ' ', '=', '0', '1', '8', '9', 'W', 'Z', 'a', '\u{0}', '\u{ff}', '\u{141}',
    '\u{4e2d}', '\u{8041}', '\u{ffff}',
  ]
  for length in 25..<35 {
    for hex in [false, true] {
      let text = encode(sample_bytes(length), hex~)
      let chars = text.to_array()
      for position in 0..<chars.length() {
        let original = chars[position]
        for intruder in intruders {
          chars[position] = intruder
          let mutated = String::from_array(chars)
          let fast = decode(mutated, hex~) catch { _ => b"\xff\xfe malformed" }
          let slow = decode_scalar(mutated, false, hex) catch {
            _ => b"\xff\xfe malformed"
          }
          @test.assert_eq(fast, slow)
        }
        chars[position] = original
      }
    }
  }
}

///|
fn fnv64a_update(hash : UInt64, text : String) -> UInt64 {
  let mut h = hash
  for i in 0..<text.length() {
    h = (h ^ text.unsafe_get(i).to_uint64()) * 0x100000001b3UL
  }
  h
}

///|
/// Cross-checks every length in `0..=64` plus `1024` across all 4
/// `(padding, hex)` modes against Go 1.26.5 `encoding/base32` via FNV-1a 64.
test "matches Go 1.26.5 encoding/base32 across lengths 0..=64 and 1024" {
  let mut h = 0xcbf29ce484222325UL
  let lengths : Array[Int32] = []
  for n in 0..<=64 {
    lengths.push(n)
  }
  lengths.push(1024)
  for n in lengths {
    let raw = sample_bytes(n)
    for mode in [(true, false), (false, false), (true, true), (false, true)] {
      let (padding, hex) = mode
      let s = encode(raw, padding~, hex~)
      @test.assert_eq(decode(s, hex~), raw)
      h = fnv64a_update(h, s)
      h = (h ^ 0UL) * 0x100000001b3UL
    }
  }
  @test.assert_eq(h, 0x9b8198f092dcbf1fUL)
  @test.assert_eq(
    encode(sample_bytes(64)),
    "S4NGVUEWBNRXN4IOME6XRDZMZ3Y3TUN6QVODEETWCDP74E4YE3X65CTGZJGS5KTU4CSXHEVSJTLJGYTAZDWJJY5WUSR36WQRTIVMVYQ=",
  )
  @test.assert_eq(
    encode(sample_bytes(64), hex=true),
    "ISD6LK4M1DHNDS8EC4UNH3PCPRORJKDUGLE344JM23FVS4SO4RNUT2J6P96ITAJKS2IN74LI9JB96OJ0P3M99OTMKIHRUMGHJ8LCLOG=",
  )
}

///|
test "encoded_char_count_checked enforces UTF-16 byte-count and Int32 ceilings" {
  // Small sizes
  @test.assert_eq(encoded_char_count_checked(0, true), Some(0))
  @test.assert_eq(encoded_char_count_checked(0, false), Some(0))
  @test.assert_eq(encoded_char_count_checked(1, true), Some(8))
  @test.assert_eq(encoded_char_count_checked(1, false), Some(2))
  @test.assert_eq(encoded_char_count_checked(4, false), Some(7))
  @test.assert_eq(encoded_char_count_checked(5, false), Some(8))
  // Negative length
  @test.assert_eq(encoded_char_count_checked(-1, true), None)
  // UTF-16 byte-count boundary: 2^30 code units = 2 GiB (overflows signed Int32).
  // 671,088,635 bytes (640 MiB - 5) -> 1,073,741,816 chars (fits).
  @test.assert_eq(
    encoded_char_count_checked(671_088_635, true),
    Some(1_073_741_816),
  )
  // 671,088,636..=671,088,639: unpadded fits (up to 0x3FFF_FFFF = 1,073,741,823),
  // padded rounds up to 0x4000_0000 (1,073,741,824) and is rejected.
  @test.assert_eq(encoded_char_count_checked(671_088_636, true), None)
  @test.assert_eq(
    encoded_char_count_checked(671_088_636, false),
    Some(1_073_741_818),
  )
  @test.assert_eq(encoded_char_count_checked(671_088_639, true), None)
  @test.assert_eq(
    encoded_char_count_checked(671_088_639, false),
    Some(0x3FFF_FFFF),
  )
  // 671,088,640 bytes (640 MiB) -> 2^30 code units -> rejected for both.
  @test.assert_eq(encoded_char_count_checked(671_088_640, true), None)
  @test.assert_eq(encoded_char_count_checked(671_088_640, false), None)
  // Int32 character-count wrap boundary (1,342,177,280 bytes -> 2^31 chars).
  @test.assert_eq(encoded_char_count_checked(1_342_177_276, true), None)
  @test.assert_eq(encoded_char_count_checked(1_342_177_280, false), None)
  @test.assert_eq(encoded_char_count_checked(2_147_483_647, false), None)
}

///|
#cfg(any(target="native", target="wasm"))
test "canonical std and hex text take the vector path" {
  for length in [40, 100, 1024] {
    let bytes = sample_bytes(length)
    for padding in [true, false] {
      let std_text = encode(bytes, padding~, hex=false)
      @test.assert_eq(decode_v128(std_text, false), Some(bytes))
      let hex_text = encode(bytes, padding~, hex=true)
      @test.assert_eq(decode_v128(hex_text, true), Some(bytes))
    }
  }
  // Unpaired UTF-16 surrogates in both the low half (0..8) and high half (8..16)
  // of a SIMD block must be rejected by `decode_v128`.
  let surrogate = b"\x00\xd8".to_unchecked_string()
  let low_std = "AAA" + surrogate + "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567AAAA"
  let high_std = "AAAAAAAAAAA" +
    surrogate +
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567AAAA"
  @test.assert_eq(decode_v128(low_std, false), None)
  @test.assert_eq(decode_v128(high_std, false), None)
  let low_hex = "000" + surrogate + "0123456789ABCDEFGHIJKLMNOPQRSTUV0000"
  let high_hex = "00000000000" +
    surrogate +
    "0123456789ABCDEFGHIJKLMNOPQRSTUV0000"
  @test.assert_eq(decode_v128(low_hex, true), None)
  @test.assert_eq(decode_v128(high_hex, true), None)
}
