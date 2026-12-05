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
/// `Bytes` and `FixedArray[Byte]` share one backing layout on native and
/// linear-wasm backends; the borrowed array only feeds read-only SIMD loads.
#cfg(any(target="native", target="wasm"))
fn sha512_bytes_as_fixedarray(data : Bytes) -> FixedArray[Byte] = "%identity"

///|
#cfg(any(target="native", target="wasm"))
#inline
fn bswap64x2(v : V128) -> V128 {
  @simd.i8x16_shuffle(
    v, v, 7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn align64x2(a : V128, b : V128) -> V128 {
  @simd.i8x16_shuffle(
    a, b, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn rotr64x2(v : V128, n : Int32) -> V128 {
  @simd.v128_or_(@simd.i64x2_shr_u(v, n), @simd.i64x2_shl(v, 64 - n))
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn small_sigma0_x2(v : V128) -> V128 {
  @simd.v128_xor(
    @simd.v128_xor(rotr64x2(v, 1), rotr64x2(v, 8)),
    @simd.i64x2_shr_u(v, 7),
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn small_sigma1_x2(v : V128) -> V128 {
  @simd.v128_xor(
    @simd.v128_xor(rotr64x2(v, 19), rotr64x2(v, 61)),
    @simd.i64x2_shr_u(v, 6),
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn schedule_pair(
  v_m16 : V128,
  v_m14 : V128,
  v_m8 : V128,
  v_m6 : V128,
  v_m2 : V128,
) -> V128 {
  let v_m15 = align64x2(v_m16, v_m14)
  let v_m7 = align64x2(v_m8, v_m6)
  @simd.i64x2_add(
    @simd.i64x2_add(v_m16, small_sigma0_x2(v_m15)),
    @simd.i64x2_add(v_m7, small_sigma1_x2(v_m2)),
  )
}

///|
#cfg(any(target="native", target="wasm"))
let k_pairs : ReadOnlyArray[V128] = [
  @simd.i64x2_const(0x428a2f98d728ae22UL, 0x7137449123ef65cdUL),
  @simd.i64x2_const(0xb5c0fbcfec4d3b2fUL, 0xe9b5dba58189dbbcUL),
  @simd.i64x2_const(0x3956c25bf348b538UL, 0x59f111f1b605d019UL),
  @simd.i64x2_const(0x923f82a4af194f9bUL, 0xab1c5ed5da6d8118UL),
  @simd.i64x2_const(0xd807aa98a3030242UL, 0x12835b0145706fbeUL),
  @simd.i64x2_const(0x243185be4ee4b28cUL, 0x550c7dc3d5ffb4e2UL),
  @simd.i64x2_const(0x72be5d74f27b896fUL, 0x80deb1fe3b1696b1UL),
  @simd.i64x2_const(0x9bdc06a725c71235UL, 0xc19bf174cf692694UL),
  @simd.i64x2_const(0xe49b69c19ef14ad2UL, 0xefbe4786384f25e3UL),
  @simd.i64x2_const(0x0fc19dc68b8cd5b5UL, 0x240ca1cc77ac9c65UL),
  @simd.i64x2_const(0x2de92c6f592b0275UL, 0x4a7484aa6ea6e483UL),
  @simd.i64x2_const(0x5cb0a9dcbd41fbd4UL, 0x76f988da831153b5UL),
  @simd.i64x2_const(0x983e5152ee66dfabUL, 0xa831c66d2db43210UL),
  @simd.i64x2_const(0xb00327c898fb213fUL, 0xbf597fc7beef0ee4UL),
  @simd.i64x2_const(0xc6e00bf33da88fc2UL, 0xd5a79147930aa725UL),
  @simd.i64x2_const(0x06ca6351e003826fUL, 0x142929670a0e6e70UL),
  @simd.i64x2_const(0x27b70a8546d22ffcUL, 0x2e1b21385c26c926UL),
  @simd.i64x2_const(0x4d2c6dfc5ac42aedUL, 0x53380d139d95b3dfUL),
  @simd.i64x2_const(0x650a73548baf63deUL, 0x766a0abb3c77b2a8UL),
  @simd.i64x2_const(0x81c2c92e47edaee6UL, 0x92722c851482353bUL),
  @simd.i64x2_const(0xa2bfe8a14cf10364UL, 0xa81a664bbc423001UL),
  @simd.i64x2_const(0xc24b8b70d0f89791UL, 0xc76c51a30654be30UL),
  @simd.i64x2_const(0xd192e819d6ef5218UL, 0xd69906245565a910UL),
  @simd.i64x2_const(0xf40e35855771202aUL, 0x106aa07032bbd1b8UL),
  @simd.i64x2_const(0x19a4c116b8d2d0c8UL, 0x1e376c085141ab53UL),
  @simd.i64x2_const(0x2748774cdf8eeb99UL, 0x34b0bcb5e19b48a8UL),
  @simd.i64x2_const(0x391c0cb3c5c95a63UL, 0x4ed8aa4ae3418acbUL),
  @simd.i64x2_const(0x5b9cca4f7763e373UL, 0x682e6ff3d6b2b8a3UL),
  @simd.i64x2_const(0x748f82ee5defb2fcUL, 0x78a5636f43172f60UL),
  @simd.i64x2_const(0x84c87814a1f0ab72UL, 0x8cc702081a6439ecUL),
  @simd.i64x2_const(0x90befffa23631e28UL, 0xa4506cebde82bde9UL),
  @simd.i64x2_const(0xbef9a3f7b2c67915UL, 0xc67178f2e372532bUL),
  @simd.i64x2_const(0xca273eceea26619cUL, 0xd186b8c721c0c207UL),
  @simd.i64x2_const(0xeada7dd6cde0eb1eUL, 0xf57d4f7fee6ed178UL),
  @simd.i64x2_const(0x06f067aa72176fbaUL, 0x0a637dc5a2c898a6UL),
  @simd.i64x2_const(0x113f9804bef90daeUL, 0x1b710b35131c471bUL),
  @simd.i64x2_const(0x28db77f523047d84UL, 0x32caab7b40c72493UL),
  @simd.i64x2_const(0x3c9ebe0a15c9bebcUL, 0x431d67c49c100d4cUL),
  @simd.i64x2_const(0x4cc5d4becb3e42b6UL, 0x597f299cfc657e2aUL),
  @simd.i64x2_const(0x5fcb6fab3ad6faecUL, 0x6c44198c4a475817UL),
]

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_fixed_simd(
  self : State,
  buf : FixedArray[Byte],
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0` and `buf.length() - offset >= 128`.
  let mut v0 = bswap64x2(@simd.v128_load(buf, offset))
  let mut v1 = bswap64x2(@simd.v128_load(buf, offset + 16))
  let mut v2 = bswap64x2(@simd.v128_load(buf, offset + 32))
  let mut v3 = bswap64x2(@simd.v128_load(buf, offset + 48))
  let mut v4 = bswap64x2(@simd.v128_load(buf, offset + 64))
  let mut v5 = bswap64x2(@simd.v128_load(buf, offset + 80))
  let mut v6 = bswap64x2(@simd.v128_load(buf, offset + 96))
  let mut v7 = bswap64x2(@simd.v128_load(buf, offset + 112))
  let mut a = self.h0
  let mut b = self.h1
  let mut c = self.h2
  let mut d = self.h3
  let mut e = self.h4
  let mut f = self.h5
  let mut g = self.h6
  let mut h = self.h7

  // Rounds 0..15 (no message schedule expansion needed).
  // SAFETY: indices `0..<8` lie in `0..<40`.
  let wk = @simd.i64x2_add(v0, k_pairs.unsafe_get(0))
  let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i64x2_extract_lane(wk, 0)
  d += t1
  h = t1 + big_sigma0(a) + maj(a, b, c)
  let t1 = g + big_sigma1(d) + ch(d, e, f) + @simd.i64x2_extract_lane(wk, 1)
  c += t1
  g = t1 + big_sigma0(h) + maj(h, a, b)

  let wk = @simd.i64x2_add(v1, k_pairs.unsafe_get(1))
  let t1 = f + big_sigma1(c) + ch(c, d, e) + @simd.i64x2_extract_lane(wk, 0)
  b += t1
  f = t1 + big_sigma0(g) + maj(g, h, a)
  let t1 = e + big_sigma1(b) + ch(b, c, d) + @simd.i64x2_extract_lane(wk, 1)
  a += t1
  e = t1 + big_sigma0(f) + maj(f, g, h)

  let wk = @simd.i64x2_add(v2, k_pairs.unsafe_get(2))
  let t1 = d + big_sigma1(a) + ch(a, b, c) + @simd.i64x2_extract_lane(wk, 0)
  h += t1
  d = t1 + big_sigma0(e) + maj(e, f, g)
  let t1 = c + big_sigma1(h) + ch(h, a, b) + @simd.i64x2_extract_lane(wk, 1)
  g += t1
  c = t1 + big_sigma0(d) + maj(d, e, f)

  let wk = @simd.i64x2_add(v3, k_pairs.unsafe_get(3))
  let t1 = b + big_sigma1(g) + ch(g, h, a) + @simd.i64x2_extract_lane(wk, 0)
  f += t1
  b = t1 + big_sigma0(c) + maj(c, d, e)
  let t1 = a + big_sigma1(f) + ch(f, g, h) + @simd.i64x2_extract_lane(wk, 1)
  e += t1
  a = t1 + big_sigma0(b) + maj(b, c, d)

  let wk = @simd.i64x2_add(v4, k_pairs.unsafe_get(4))
  let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i64x2_extract_lane(wk, 0)
  d += t1
  h = t1 + big_sigma0(a) + maj(a, b, c)
  let t1 = g + big_sigma1(d) + ch(d, e, f) + @simd.i64x2_extract_lane(wk, 1)
  c += t1
  g = t1 + big_sigma0(h) + maj(h, a, b)

  let wk = @simd.i64x2_add(v5, k_pairs.unsafe_get(5))
  let t1 = f + big_sigma1(c) + ch(c, d, e) + @simd.i64x2_extract_lane(wk, 0)
  b += t1
  f = t1 + big_sigma0(g) + maj(g, h, a)
  let t1 = e + big_sigma1(b) + ch(b, c, d) + @simd.i64x2_extract_lane(wk, 1)
  a += t1
  e = t1 + big_sigma0(f) + maj(f, g, h)

  let wk = @simd.i64x2_add(v6, k_pairs.unsafe_get(6))
  let t1 = d + big_sigma1(a) + ch(a, b, c) + @simd.i64x2_extract_lane(wk, 0)
  h += t1
  d = t1 + big_sigma0(e) + maj(e, f, g)
  let t1 = c + big_sigma1(h) + ch(h, a, b) + @simd.i64x2_extract_lane(wk, 1)
  g += t1
  c = t1 + big_sigma0(d) + maj(d, e, f)

  let wk = @simd.i64x2_add(v7, k_pairs.unsafe_get(7))
  let t1 = b + big_sigma1(g) + ch(g, h, a) + @simd.i64x2_extract_lane(wk, 0)
  f += t1
  b = t1 + big_sigma0(c) + maj(c, d, e)
  let t1 = a + big_sigma1(f) + ch(f, g, h) + @simd.i64x2_extract_lane(wk, 1)
  e += t1
  a = t1 + big_sigma0(b) + maj(b, c, d)

  // Rounds 16..79: 4 groups of 16 rounds with zero-copy register rotation.
  for group in 1..<5 {
    let base = group * 8
    // SAFETY: `base` is 8, 16, 24, or 32, so `base + 0..7` lies in `0..<40`.
    v0 = schedule_pair(v0, v1, v4, v5, v7)
    let wk = @simd.i64x2_add(v0, k_pairs.unsafe_get(base))
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i64x2_extract_lane(wk, 0)
    d += t1
    h = t1 + big_sigma0(a) + maj(a, b, c)
    let t1 = g + big_sigma1(d) + ch(d, e, f) + @simd.i64x2_extract_lane(wk, 1)
    c += t1
    g = t1 + big_sigma0(h) + maj(h, a, b)

    v1 = schedule_pair(v1, v2, v5, v6, v0)
    let wk = @simd.i64x2_add(v1, k_pairs.unsafe_get(base + 1))
    let t1 = f + big_sigma1(c) + ch(c, d, e) + @simd.i64x2_extract_lane(wk, 0)
    b += t1
    f = t1 + big_sigma0(g) + maj(g, h, a)
    let t1 = e + big_sigma1(b) + ch(b, c, d) + @simd.i64x2_extract_lane(wk, 1)
    a += t1
    e = t1 + big_sigma0(f) + maj(f, g, h)

    v2 = schedule_pair(v2, v3, v6, v7, v1)
    let wk = @simd.i64x2_add(v2, k_pairs.unsafe_get(base + 2))
    let t1 = d + big_sigma1(a) + ch(a, b, c) + @simd.i64x2_extract_lane(wk, 0)
    h += t1
    d = t1 + big_sigma0(e) + maj(e, f, g)
    let t1 = c + big_sigma1(h) + ch(h, a, b) + @simd.i64x2_extract_lane(wk, 1)
    g += t1
    c = t1 + big_sigma0(d) + maj(d, e, f)

    v3 = schedule_pair(v3, v4, v7, v0, v2)
    let wk = @simd.i64x2_add(v3, k_pairs.unsafe_get(base + 3))
    let t1 = b + big_sigma1(g) + ch(g, h, a) + @simd.i64x2_extract_lane(wk, 0)
    f += t1
    b = t1 + big_sigma0(c) + maj(c, d, e)
    let t1 = a + big_sigma1(f) + ch(f, g, h) + @simd.i64x2_extract_lane(wk, 1)
    e += t1
    a = t1 + big_sigma0(b) + maj(b, c, d)

    v4 = schedule_pair(v4, v5, v0, v1, v3)
    let wk = @simd.i64x2_add(v4, k_pairs.unsafe_get(base + 4))
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i64x2_extract_lane(wk, 0)
    d += t1
    h = t1 + big_sigma0(a) + maj(a, b, c)
    let t1 = g + big_sigma1(d) + ch(d, e, f) + @simd.i64x2_extract_lane(wk, 1)
    c += t1
    g = t1 + big_sigma0(h) + maj(h, a, b)

    v5 = schedule_pair(v5, v6, v1, v2, v4)
    let wk = @simd.i64x2_add(v5, k_pairs.unsafe_get(base + 5))
    let t1 = f + big_sigma1(c) + ch(c, d, e) + @simd.i64x2_extract_lane(wk, 0)
    b += t1
    f = t1 + big_sigma0(g) + maj(g, h, a)
    let t1 = e + big_sigma1(b) + ch(b, c, d) + @simd.i64x2_extract_lane(wk, 1)
    a += t1
    e = t1 + big_sigma0(f) + maj(f, g, h)

    v6 = schedule_pair(v6, v7, v2, v3, v5)
    let wk = @simd.i64x2_add(v6, k_pairs.unsafe_get(base + 6))
    let t1 = d + big_sigma1(a) + ch(a, b, c) + @simd.i64x2_extract_lane(wk, 0)
    h += t1
    d = t1 + big_sigma0(e) + maj(e, f, g)
    let t1 = c + big_sigma1(h) + ch(h, a, b) + @simd.i64x2_extract_lane(wk, 1)
    g += t1
    c = t1 + big_sigma0(d) + maj(d, e, f)

    v7 = schedule_pair(v7, v0, v3, v4, v6)
    let wk = @simd.i64x2_add(v7, k_pairs.unsafe_get(base + 7))
    let t1 = b + big_sigma1(g) + ch(g, h, a) + @simd.i64x2_extract_lane(wk, 0)
    f += t1
    b = t1 + big_sigma0(c) + maj(c, d, e)
    let t1 = a + big_sigma1(f) + ch(f, g, h) + @simd.i64x2_extract_lane(wk, 1)
    e += t1
    a = t1 + big_sigma0(b) + maj(b, c, d)
  }
  self.h0 += a
  self.h1 += b
  self.h2 += c
  self.h3 += d
  self.h4 += e
  self.h5 += f
  self.h6 += g
  self.h7 += h
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_bytes_block(
  self : State,
  data : Bytes,
  offset : Int32,
) -> Unit {
  self.compress_fixed_simd(sha512_bytes_as_fixedarray(data), offset)
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_fixed_simd(buf, 0)
}
