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

// Vectorized Base32 decoding for the linear-memory backends (`native`, `wasm`).
//
// Each iteration loads sixteen UTF-16 code units and narrows them with
// `i8x16_narrow_i16x8_u`: code units in `U+0080..=U+00FF` keep their byte
// values, `U+0100..=U+7FFF` saturate to `255`, and `U+8000..=U+FFFF` saturate
// to `0` — all outside both Base32 alphabets. Validated lanes are mapped to
// sixteen 5-bit quintets and packed into ten decoded bytes.
//
// The fast path handles canonical whitespace-free input (both padded and
// unpadded). Anything invalid or carrying whitespace falls back to
// `decode_scalar`, which remains the single source of truth for `Malformed`.

///|
/// Packs sixteen validated 5-bit quintets (one per byte lane) into ten decoded
/// bytes in the low ten lanes of the result.
#cfg(any(target="native", target="wasm"))
fn pack_quintets_v128(quintets : V128) -> V128 {
  // Combine adjacent quintets (q0, q1) into 10-bit values in `i16x8` lanes:
  // `(q_{2k} << 5) | q_{2k+1}`.
  let p10 = @simd.v128_or_(
    @simd.i16x8_shr_u(@simd.i16x8_shl(quintets, 8), 3),
    @simd.i16x8_shr_u(quintets, 8),
  )
  // Combine adjacent 10-bit values into 20-bit values in `i32x4` lanes.
  let p20 = @simd.v128_or_(
    @simd.i32x4_shr_u(@simd.i32x4_shl(p10, 16), 6),
    @simd.i32x4_shr_u(p10, 16),
  )
  // Combine adjacent 20-bit values into two 40-bit values in `i64x2` lanes.
  let p40 = @simd.v128_or_(
    @simd.i64x2_shr_u(@simd.i64x2_shl(p20, 32), 12),
    @simd.i64x2_shr_u(p20, 32),
  )
  // Each 64-bit lane holds 5 decoded bytes in big-endian order within bytes
  // 4..0 (lane 0) and 12..8 (lane 1). Shuffle them into lanes 0..9.
  @simd.i8x16_shuffle(
    p40, p40, 4, 3, 2, 1, 0, 12, 11, 10, 9, 8, 0, 0, 0, 0, 0, 0,
  )
}

///|
/// Decodes canonical whitespace-free Base32 text (padded or unpadded).
/// Returns `None` when the input is short or non-canonical so the caller falls
/// back to `decode_scalar`.
#cfg(any(target="native", target="wasm"))
fn decode_v128(text : StringView, hex : Bool) -> Bytes? {
  let length = text.length()
  // Conservative cutoff below which the scalar decoder is already fast enough;
  // the loop itself enforces the exact 16-unit input and 16-byte store bounds.
  guard length >= 32 else { return None }
  let rem = length % 8
  let (body, out_len) = if rem == 0 {
    let pad = count_trailing_padding(text)
    let pad_bytes = match pad {
      0 => 0
      1 => 1
      3 => 2
      4 => 3
      6 => 4
      _ => return None
    }
    (length - 8, length / 8 * 5 - pad_bytes)
  } else {
    let rem_bytes = match rem {
      2 => 1
      4 => 2
      5 => 3
      7 => 4
      _ => return None
    }
    (length - rem, length / 8 * 5 + rem_bytes)
  }
  guard out_len >= 16 else { return None }
  let out = FixedArray::make(out_len, b'\x00')
  let src = text.data()
  let base = text.start_offset()
  // Alphabet parameters:
  //   Std: 'A'..'Z' (base1='A', len1=26 -> ascii-65), '2'..'7' (base2='2', len2=6 -> ascii-24)
  //   Hex: '0'..'9' (base1='0', len1=10 -> ascii-48), 'A'..'V' (base2='A', len2=22 -> ascii-55)
  let base1 = @simd.i8x16_splat(if hex { b'0' } else { b'A' })
  let len1 = @simd.i8x16_splat(if hex { 10 } else { 26 })
  let base2 = @simd.i8x16_splat(if hex { b'A' } else { b'2' })
  let len2 = @simd.i8x16_splat(if hex { 22 } else { 6 })
  let off2 = @simd.i8x16_splat(if hex { 55 } else { 24 })
  let mut index = 0
  let mut written = 0
  while body - index >= 16 && out_len - written >= 16 {
    let offset = base + index
    let ascii = @simd.i8x16_narrow_i16x8_u(
      @simd.v128_load_i16x8(src, offset),
      @simd.v128_load_i16x8(src, offset + 8),
    )
    let sub1 = @simd.i8x16_sub(ascii, base1)
    let is_r1 = @simd.i8x16_lt_u(sub1, len1)
    let is_r2 = @simd.i8x16_lt_u(@simd.i8x16_sub(ascii, base2), len2)
    guard @simd.i8x16_all_true(@simd.v128_or_(is_r1, is_r2)) else {
      return None
    }
    let quintets = @simd.v128_bitselect(
      sub1,
      @simd.i8x16_sub(ascii, off2),
      is_r1,
    )
    @simd.v128_store(out, written, pack_quintets_v128(quintets))
    index += 16
    written += 10
  }
  // Remaining whole 8-char groups of `body`; any interior padding or invalid
  // character rejects and falls back to `decode_scalar`.
  while index < body {
    let mut acc = 0UL
    for lane in 0..<8 {
      let value = base32_value(text.unsafe_get(index + lane).to_int(), hex)
      guard value >= 0 else { return None }
      acc = (acc << 5) | value.to_uint64()
    }
    out[written] = ((acc >> 32) & 0xFFUL).to_byte()
    out[written + 1] = ((acc >> 24) & 0xFFUL).to_byte()
    out[written + 2] = ((acc >> 16) & 0xFFUL).to_byte()
    out[written + 3] = ((acc >> 8) & 0xFFUL).to_byte()
    out[written + 4] = (acc & 0xFFUL).to_byte()
    index += 8
    written += 5
  }
  // Reuse `decode_scalar` for the final tail group so padding and trailing-bit
  // validation live in one place.
  let tail_bytes = decode_scalar(text[body:], false, hex) catch {
    _ => return None
  }
  guard tail_bytes.length() == out_len - written else { return None }
  for i, byte in tail_bytes {
    out[written + i] = byte
  }
  Some(out.unsafe_reinterpret_as_bytes())
}
