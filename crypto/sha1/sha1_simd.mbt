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
/// `Bytes` and `FixedArray[Byte]` share one backing layout on native and linear
/// wasm backends; the borrowed array only feeds read-only vector loads.
#cfg(any(target="native", target="wasm"))
fn sha1_bytes_as_fixedarray(data : Bytes) -> FixedArray[Byte] = "%identity"

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_bswap32(v : V128) -> V128 {
  @simd.i8x16_shuffle(
    v, v, 3, 2, 1, 0, 7, 6, 5, 4, 11, 10, 9, 8, 15, 14, 13, 12,
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_rotl32_1(v : V128) -> V128 {
  @simd.v128_or_(@simd.i32x4_shl(v, 1), @simd.i32x4_shr_u(v, 31))
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_rotl32_2(v : V128) -> V128 {
  @simd.v128_or_(@simd.i32x4_shl(v, 2), @simd.i32x4_shr_u(v, 30))
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_alignr8(a : V128, b : V128) -> V128 {
  @simd.i8x16_shuffle(
    a, b, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
  )
}

///|
/// Vector SHA-1 message schedule for rounds 16..31:
/// `W[t] = ROTL1(W[t-3] ^ W[t-8] ^ W[t-14] ^ W[t-16])`.
#cfg(any(target="native", target="wasm"))
#inline
fn sha1_schedule_16_31(
  w_m4 : V128,
  w_m3 : V128,
  w_m2 : V128,
  w_m1 : V128,
  zero : V128,
) -> V128 {
  let w_m1_shift = @simd.i8x16_shuffle(
    w_m1, zero, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19,
  )
  let tmp = @simd.v128_xor(
    @simd.v128_xor(w_m4, v128_alignr8(w_m4, w_m3)),
    @simd.v128_xor(w_m2, w_m1_shift),
  )
  let t1 = v128_rotl32_1(tmp)
  let fix = @simd.i8x16_shuffle(
    zero, t1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 16, 17, 18, 19,
  )
  @simd.v128_xor(t1, v128_rotl32_1(fix))
}

///|
/// Doubled-XOR vector SHA-1 message schedule for rounds 32..79:
/// `W[t] = ROTL2(W[t-6] ^ W[t-16] ^ W[t-28] ^ W[t-32])`.
#cfg(any(target="native", target="wasm"))
#inline
fn sha1_schedule_32_79(
  w_m8 : V128,
  w_m7 : V128,
  w_m4 : V128,
  w_m2 : V128,
  w_m1 : V128,
) -> V128 {
  let x = @simd.v128_xor(
    @simd.v128_xor(w_m8, w_m7),
    @simd.v128_xor(w_m4, v128_alignr8(w_m2, w_m1)),
  )
  v128_rotl32_2(x)
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_block_simd(
  self : State,
  buf : FixedArray[Byte],
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0` and `buf.length() - offset >= 64`.
  let mut w0 = v128_bswap32(@simd.v128_load(buf, offset))
  let mut w1 = v128_bswap32(@simd.v128_load(buf, offset + 16))
  let mut w2 = v128_bswap32(@simd.v128_load(buf, offset + 32))
  let mut w3 = v128_bswap32(@simd.v128_load(buf, offset + 48))
  let zero = @simd.i32x4_splat(0U)
  let k0v = @simd.i32x4_splat(K0)
  let k1v = @simd.i32x4_splat(K1)
  let k2v = @simd.i32x4_splat(K2)
  let k3v = @simd.i32x4_splat(K3)

  let mut a = self.h0
  let mut b = self.h1
  let mut c = self.h2
  let mut d = self.h3
  let mut e = self.h4

  // Rounds 0..3
  let mut wk = @simd.i32x4_add(w0, k0v)
  let mut w4 = sha1_schedule_16_31(w0, w1, w2, w3, zero)
  e = rotl32(a, 5) + ch(b, c, d) + e + @simd.i32x4_extract_lane(wk, 0)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + ch(a, b, c) + d + @simd.i32x4_extract_lane(wk, 1)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + ch(e, a, b) + c + @simd.i32x4_extract_lane(wk, 2)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + ch(d, e, a) + b + @simd.i32x4_extract_lane(wk, 3)
  d = rotl32(d, 30)

  // Rounds 4..7
  wk = @simd.i32x4_add(w1, k0v)
  let mut w5 = sha1_schedule_16_31(w1, w2, w3, w4, zero)
  a = rotl32(b, 5) + ch(c, d, e) + a + @simd.i32x4_extract_lane(wk, 0)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + ch(b, c, d) + e + @simd.i32x4_extract_lane(wk, 1)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + ch(a, b, c) + d + @simd.i32x4_extract_lane(wk, 2)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + ch(e, a, b) + c + @simd.i32x4_extract_lane(wk, 3)
  e = rotl32(e, 30)

  // Rounds 8..11
  wk = @simd.i32x4_add(w2, k0v)
  let mut w6 = sha1_schedule_16_31(w2, w3, w4, w5, zero)
  b = rotl32(c, 5) + ch(d, e, a) + b + @simd.i32x4_extract_lane(wk, 0)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + ch(c, d, e) + a + @simd.i32x4_extract_lane(wk, 1)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + ch(b, c, d) + e + @simd.i32x4_extract_lane(wk, 2)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + ch(a, b, c) + d + @simd.i32x4_extract_lane(wk, 3)
  a = rotl32(a, 30)

  // Rounds 12..15
  wk = @simd.i32x4_add(w3, k0v)
  let mut w7 = sha1_schedule_16_31(w3, w4, w5, w6, zero)
  c = rotl32(d, 5) + ch(e, a, b) + c + @simd.i32x4_extract_lane(wk, 0)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + ch(d, e, a) + b + @simd.i32x4_extract_lane(wk, 1)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + ch(c, d, e) + a + @simd.i32x4_extract_lane(wk, 2)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + ch(b, c, d) + e + @simd.i32x4_extract_lane(wk, 3)
  b = rotl32(b, 30)

  // Rounds 16..19
  wk = @simd.i32x4_add(w4, k0v)
  w0 = sha1_schedule_32_79(w0, w1, w4, w6, w7)
  d = rotl32(e, 5) + ch(a, b, c) + d + @simd.i32x4_extract_lane(wk, 0)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + ch(e, a, b) + c + @simd.i32x4_extract_lane(wk, 1)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + ch(d, e, a) + b + @simd.i32x4_extract_lane(wk, 2)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + ch(c, d, e) + a + @simd.i32x4_extract_lane(wk, 3)
  c = rotl32(c, 30)

  // Rounds 20..23
  wk = @simd.i32x4_add(w5, k1v)
  w1 = sha1_schedule_32_79(w1, w2, w5, w7, w0)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 0)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 1)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 2)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 3)
  d = rotl32(d, 30)

  // Rounds 24..27
  wk = @simd.i32x4_add(w6, k1v)
  w2 = sha1_schedule_32_79(w2, w3, w6, w0, w1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 0)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 1)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 2)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 3)
  e = rotl32(e, 30)

  // Rounds 28..31
  wk = @simd.i32x4_add(w7, k1v)
  w3 = sha1_schedule_32_79(w3, w4, w7, w1, w2)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 0)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 1)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 2)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 3)
  a = rotl32(a, 30)

  // Rounds 32..35
  wk = @simd.i32x4_add(w0, k1v)
  w4 = sha1_schedule_32_79(w4, w5, w0, w2, w3)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 0)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 1)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 2)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 3)
  b = rotl32(b, 30)

  // Rounds 36..39
  wk = @simd.i32x4_add(w1, k1v)
  w5 = sha1_schedule_32_79(w5, w6, w1, w3, w4)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 0)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 1)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 2)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 3)
  c = rotl32(c, 30)

  // Rounds 40..43
  wk = @simd.i32x4_add(w2, k2v)
  w6 = sha1_schedule_32_79(w6, w7, w2, w4, w5)
  e = rotl32(a, 5) + maj(b, c, d) + e + @simd.i32x4_extract_lane(wk, 0)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + maj(a, b, c) + d + @simd.i32x4_extract_lane(wk, 1)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + maj(e, a, b) + c + @simd.i32x4_extract_lane(wk, 2)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + maj(d, e, a) + b + @simd.i32x4_extract_lane(wk, 3)
  d = rotl32(d, 30)

  // Rounds 44..47
  wk = @simd.i32x4_add(w3, k2v)
  w7 = sha1_schedule_32_79(w7, w0, w3, w5, w6)
  a = rotl32(b, 5) + maj(c, d, e) + a + @simd.i32x4_extract_lane(wk, 0)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + maj(b, c, d) + e + @simd.i32x4_extract_lane(wk, 1)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + maj(a, b, c) + d + @simd.i32x4_extract_lane(wk, 2)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + maj(e, a, b) + c + @simd.i32x4_extract_lane(wk, 3)
  e = rotl32(e, 30)

  // Rounds 48..51
  wk = @simd.i32x4_add(w4, k2v)
  w0 = sha1_schedule_32_79(w0, w1, w4, w6, w7)
  b = rotl32(c, 5) + maj(d, e, a) + b + @simd.i32x4_extract_lane(wk, 0)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + maj(c, d, e) + a + @simd.i32x4_extract_lane(wk, 1)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + maj(b, c, d) + e + @simd.i32x4_extract_lane(wk, 2)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + maj(a, b, c) + d + @simd.i32x4_extract_lane(wk, 3)
  a = rotl32(a, 30)

  // Rounds 52..55
  wk = @simd.i32x4_add(w5, k2v)
  w1 = sha1_schedule_32_79(w1, w2, w5, w7, w0)
  c = rotl32(d, 5) + maj(e, a, b) + c + @simd.i32x4_extract_lane(wk, 0)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + maj(d, e, a) + b + @simd.i32x4_extract_lane(wk, 1)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + maj(c, d, e) + a + @simd.i32x4_extract_lane(wk, 2)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + maj(b, c, d) + e + @simd.i32x4_extract_lane(wk, 3)
  b = rotl32(b, 30)

  // Rounds 56..59
  wk = @simd.i32x4_add(w6, k2v)
  w2 = sha1_schedule_32_79(w2, w3, w6, w0, w1)
  d = rotl32(e, 5) + maj(a, b, c) + d + @simd.i32x4_extract_lane(wk, 0)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + maj(e, a, b) + c + @simd.i32x4_extract_lane(wk, 1)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + maj(d, e, a) + b + @simd.i32x4_extract_lane(wk, 2)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + maj(c, d, e) + a + @simd.i32x4_extract_lane(wk, 3)
  c = rotl32(c, 30)

  // Rounds 60..63
  wk = @simd.i32x4_add(w7, k3v)
  w3 = sha1_schedule_32_79(w3, w4, w7, w1, w2)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 0)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 1)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 2)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 3)
  d = rotl32(d, 30)

  // Rounds 64..67
  wk = @simd.i32x4_add(w0, k3v)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 0)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 1)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 2)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 3)
  e = rotl32(e, 30)

  // Rounds 68..71
  wk = @simd.i32x4_add(w1, k3v)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 0)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 1)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 2)
  b = rotl32(b, 30)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 3)
  a = rotl32(a, 30)

  // Rounds 72..75
  wk = @simd.i32x4_add(w2, k3v)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 0)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 1)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 2)
  c = rotl32(c, 30)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + @simd.i32x4_extract_lane(wk, 3)
  b = rotl32(b, 30)

  // Rounds 76..79
  wk = @simd.i32x4_add(w3, k3v)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + @simd.i32x4_extract_lane(wk, 0)
  a = rotl32(a, 30)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + @simd.i32x4_extract_lane(wk, 1)
  e = rotl32(e, 30)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + @simd.i32x4_extract_lane(wk, 2)
  d = rotl32(d, 30)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + @simd.i32x4_extract_lane(wk, 3)
  c = rotl32(c, 30)

  self.h0 += a
  self.h1 += b
  self.h2 += c
  self.h3 += d
  self.h4 += e
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_bytes_blocks(
  self : State,
  data : Bytes,
  start : Int32,
  end : Int32,
) -> Int32 {
  let buf = sha1_bytes_as_fixedarray(data)
  let mut offset = start
  while end - offset >= BLOCK_SIZE {
    self.compress_block_simd(buf, offset)
    offset += BLOCK_SIZE
  }
  offset
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_block_simd(buf, 0)
}
