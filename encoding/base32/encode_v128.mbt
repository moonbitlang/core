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

// Vectorized Base32 encoding for the linear-memory backends (`native`, `wasm`).
//
// Each iteration loads sixteen source bytes, consumes ten of them (two 5-byte
// groups), and emits sixteen Base32 characters widened to thirty-two UTF-16LE
// bytes.

///|
/// Turns ten source bytes (the low ten lanes of `data`) into sixteen Base32
/// ASCII characters, one per lane.
#cfg(any(target="native", target="wasm"))
fn encode_block_v128(
  data : V128,
  threshold : V128,
  hi_offset : V128,
  lo_offset : V128,
) -> V128 {
  // Pack adjacent source byte pairs into eight big-endian 16-bit values stored
  // as little-endian `i16x8` lanes:
  //   lane 0..3: (b0,b1), (b1,b2), (b2,b3), (b3,b4)
  //   lane 4..7: (b5,b6), (b6,b7), (b7,b8), (b8,b9)
  let pairs = @simd.i8x16_shuffle(
    data, data, 1, 0, 2, 1, 3, 2, 4, 3, 6, 5, 7, 6, 8, 7, 9, 8,
  )
  // Even quintets q0, q2, q4, q6 (and q8, q10, q12, q14) lie at bit offsets
  // 11, 9, 7, 5 inside their 16-bit lane. Multiply by 2^(0,2,4,6) to align
  // each to bits 15..11, then shift right by 11 into the low byte of each lane.
  let even = @simd.i16x8_shr_u(
    @simd.i16x8_mul(pairs, @simd.i16x8_const(1, 4, 16, 64, 1, 4, 16, 64)),
    11,
  )
  // Odd quintets q1, q3, q5, q7 (and q9, q11, q13, q15) lie at bit offsets
  // 6, 4, 2, 0. Multiply by 2^(5,7,9,11) to align each to bits 15..11, then
  // shift right by 3 and mask with 0x1F00 into the high byte of each lane.
  let odd = @simd.v128_and_(
    @simd.i16x8_shr_u(
      @simd.i16x8_mul(
        pairs,
        @simd.i16x8_const(32, 128, 512, 2048, 32, 128, 512, 2048),
      ),
      3,
    ),
    @simd.i16x8_splat(0x1F00),
  )
  let quintets = @simd.v128_or_(even, odd)
  let is_hi = @simd.i8x16_ge_u(quintets, threshold)
  let offsets = @simd.v128_bitselect(hi_offset, lo_offset, is_hi)
  @simd.i8x16_add(quintets, offsets)
}

///|
/// Writes one ASCII character as a little-endian UTF-16 code unit.
#cfg(any(target="native", target="wasm"))
#inline
fn write_code_unit(out : FixedArray[Byte], offset : Int32, code : Byte) -> Unit {
  out[offset] = code
  out[offset + 1] = 0
}

///|
#cfg(any(target="native", target="wasm"))
fn encode_v128(bytes : BytesView, padding : Bool, hex : Bool) -> String {
  let length = bytes.length()
  // Below 16 bytes the vector loop cannot run; defer to `encode_scalar`.
  guard length >= 16 else { return encode_scalar(bytes, padding~, hex~) }
  let char_count = require_encoded_char_count(length, padding)
  let alphabet = if hex { BASE32_HEX } else { BASE32_STD }
  // Standard: 0..=25 -> +'A' (65), 26..=31 -> +'2'-26 (24).
  // Extended Hex: 0..=9 -> +'0' (48), 10..=31 -> +'A'-10 (55).
  let threshold = @simd.i8x16_splat(if hex { 10 } else { 26 })
  let hi_offset = @simd.i8x16_splat(if hex { 55 } else { 24 })
  let lo_offset = @simd.i8x16_splat(if hex { 48 } else { 65 })
  let out = FixedArray::make(char_count * 2, b'\x00')
  let mut rest = bytes
  let mut written = 0
  // Each SIMD load reads 16 bytes and consumes 10, leaving at least 6 bytes
  // for the scalar tail.
  while rest is [v128le(block), ..] {
    let chars = encode_block_v128(block, threshold, hi_offset, lo_offset)
    @simd.v128_store(out, written, @simd.i16x8_extend_low_i8x16_u(chars))
    @simd.v128_store(out, written + 16, @simd.i16x8_extend_high_i8x16_u(chars))
    rest = rest[10:]
    written += 32
  }
  let tail_len = rest.length()
  let mut i = 0
  while i + 5 <= tail_len {
    let b0 = rest[i].to_int()
    let b1 = rest[i + 1].to_int()
    let b2 = rest[i + 2].to_int()
    let b3 = rest[i + 3].to_int()
    let b4 = rest[i + 4].to_int()
    write_code_unit(out, written, alphabet[b0 >> 3])
    write_code_unit(out, written + 2, alphabet[((b0 & 0x07) << 2) | (b1 >> 6)])
    write_code_unit(out, written + 4, alphabet[(b1 >> 1) & 0x1F])
    write_code_unit(out, written + 6, alphabet[((b1 & 0x01) << 4) | (b2 >> 4)])
    write_code_unit(out, written + 8, alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)])
    write_code_unit(out, written + 10, alphabet[(b3 >> 2) & 0x1F])
    write_code_unit(out, written + 12, alphabet[((b3 & 0x03) << 3) | (b4 >> 5)])
    write_code_unit(out, written + 14, alphabet[b4 & 0x1F])
    i += 5
    written += 16
  }
  match tail_len - i {
    1 => {
      let b0 = rest[i].to_int()
      write_code_unit(out, written, alphabet[b0 >> 3])
      write_code_unit(out, written + 2, alphabet[(b0 & 0x07) << 2])
      if padding {
        write_code_unit(out, written + 4, b'=')
        write_code_unit(out, written + 6, b'=')
        write_code_unit(out, written + 8, b'=')
        write_code_unit(out, written + 10, b'=')
        write_code_unit(out, written + 12, b'=')
        write_code_unit(out, written + 14, b'=')
      }
    }
    2 => {
      let b0 = rest[i].to_int()
      let b1 = rest[i + 1].to_int()
      write_code_unit(out, written, alphabet[b0 >> 3])
      write_code_unit(
        out,
        written + 2,
        alphabet[((b0 & 0x07) << 2) | (b1 >> 6)],
      )
      write_code_unit(out, written + 4, alphabet[(b1 >> 1) & 0x1F])
      write_code_unit(out, written + 6, alphabet[(b1 & 0x01) << 4])
      if padding {
        write_code_unit(out, written + 8, b'=')
        write_code_unit(out, written + 10, b'=')
        write_code_unit(out, written + 12, b'=')
        write_code_unit(out, written + 14, b'=')
      }
    }
    3 => {
      let b0 = rest[i].to_int()
      let b1 = rest[i + 1].to_int()
      let b2 = rest[i + 2].to_int()
      write_code_unit(out, written, alphabet[b0 >> 3])
      write_code_unit(
        out,
        written + 2,
        alphabet[((b0 & 0x07) << 2) | (b1 >> 6)],
      )
      write_code_unit(out, written + 4, alphabet[(b1 >> 1) & 0x1F])
      write_code_unit(
        out,
        written + 6,
        alphabet[((b1 & 0x01) << 4) | (b2 >> 4)],
      )
      write_code_unit(out, written + 8, alphabet[(b2 & 0x0F) << 1])
      if padding {
        write_code_unit(out, written + 10, b'=')
        write_code_unit(out, written + 12, b'=')
        write_code_unit(out, written + 14, b'=')
      }
    }
    4 => {
      let b0 = rest[i].to_int()
      let b1 = rest[i + 1].to_int()
      let b2 = rest[i + 2].to_int()
      let b3 = rest[i + 3].to_int()
      write_code_unit(out, written, alphabet[b0 >> 3])
      write_code_unit(
        out,
        written + 2,
        alphabet[((b0 & 0x07) << 2) | (b1 >> 6)],
      )
      write_code_unit(out, written + 4, alphabet[(b1 >> 1) & 0x1F])
      write_code_unit(
        out,
        written + 6,
        alphabet[((b1 & 0x01) << 4) | (b2 >> 4)],
      )
      write_code_unit(
        out,
        written + 8,
        alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)],
      )
      write_code_unit(out, written + 10, alphabet[(b3 >> 2) & 0x1F])
      write_code_unit(out, written + 12, alphabet[(b3 & 0x03) << 3])
      if padding {
        write_code_unit(out, written + 14, b'=')
      }
    }
    _ => ()
  }
  out.unsafe_reinterpret_as_bytes().to_unchecked_string()
}
