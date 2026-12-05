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
#cfg(any(target="native", target="wasm"))
fn sha256_bytes_as_fixedarray(data : Bytes) -> FixedArray[Byte] = "%identity"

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
fn v128_rotr32(v : V128, n : Int32) -> V128 {
  @simd.v128_or_(@simd.i32x4_shr_u(v, n), @simd.i32x4_shl(v, 32 - n))
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_small_sigma0(v : V128) -> V128 {
  @simd.v128_xor(
    @simd.v128_xor(v128_rotr32(v, 7), v128_rotr32(v, 18)),
    @simd.i32x4_shr_u(v, 3),
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn v128_small_sigma1(v : V128) -> V128 {
  @simd.v128_xor(
    @simd.v128_xor(v128_rotr32(v, 17), v128_rotr32(v, 19)),
    @simd.i32x4_shr_u(v, 10),
  )
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn sha256_schedule_next4(
  s0 : V128,
  s1 : V128,
  s2 : V128,
  s3 : V128,
  zero : V128,
) -> V128 {
  let w_m15 = @simd.i8x16_shuffle(
    s0, s1, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19,
  )
  let w_m7 = @simd.i8x16_shuffle(
    s2, s3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19,
  )
  let part = @simd.i32x4_add(
    @simd.i32x4_add(s0, w_m7),
    v128_small_sigma0(w_m15),
  )
  let m2_lo = @simd.i8x16_shuffle(
    s3, zero, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
  )
  let t_lo = @simd.i32x4_add(part, v128_small_sigma1(m2_lo))
  let m2_hi = @simd.i8x16_shuffle(
    zero, t_lo, 0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23,
  )
  @simd.i32x4_add(t_lo, v128_small_sigma1(m2_hi))
}

///|
#cfg(any(target="native", target="wasm"))
let k_v128 : ReadOnlyArray[V128] = [
  @simd.i32x4_const(0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U),
  @simd.i32x4_const(0x3956c25bU, 0x59f111f1U, 0x923f82a4U, 0xab1c5ed5U),
  @simd.i32x4_const(0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U),
  @simd.i32x4_const(0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U, 0xc19bf174U),
  @simd.i32x4_const(0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU),
  @simd.i32x4_const(0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU),
  @simd.i32x4_const(0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U),
  @simd.i32x4_const(0xc6e00bf3U, 0xd5a79147U, 0x06ca6351U, 0x14292967U),
  @simd.i32x4_const(0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU, 0x53380d13U),
  @simd.i32x4_const(0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U),
  @simd.i32x4_const(0xa2bfe8a1U, 0xa81a664bU, 0xc24b8b70U, 0xc76c51a3U),
  @simd.i32x4_const(0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U),
  @simd.i32x4_const(0x19a4c116U, 0x1e376c08U, 0x2748774cU, 0x34b0bcb5U),
  @simd.i32x4_const(0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU, 0x682e6ff3U),
  @simd.i32x4_const(0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U),
  @simd.i32x4_const(0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U),
]

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_block_simd(
  self : State,
  buf : FixedArray[Byte],
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0` and `buf.length() - offset >= 64`.
  let mut s0 = v128_bswap32(@simd.v128_load(buf, offset))
  let mut s1 = v128_bswap32(@simd.v128_load(buf, offset + 16))
  let mut s2 = v128_bswap32(@simd.v128_load(buf, offset + 32))
  let mut s3 = v128_bswap32(@simd.v128_load(buf, offset + 48))
  let zero = @simd.i32x4_splat(0U)
  let mut a = self.h0
  let mut b = self.h1
  let mut c = self.h2
  let mut d = self.h3
  let mut e = self.h4
  let mut f = self.h5
  let mut g = self.h6
  let mut h = self.h7
  for i in 0..<16 {
    let w = if i == 0 {
      s0
    } else if i == 1 {
      s1
    } else if i == 2 {
      s2
    } else if i == 3 {
      s3
    } else {
      let next = sha256_schedule_next4(s0, s1, s2, s3, zero)
      s0 = s1
      s1 = s2
      s2 = s3
      s3 = next
      next
    }
    // SAFETY: `i` lies in `0..<16 == k_v128.length()`.
    let wk = @simd.i32x4_add(w, k_v128.unsafe_get(i))
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i32x4_extract_lane(wk, 0)
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i32x4_extract_lane(wk, 1)
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i32x4_extract_lane(wk, 2)
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    let t1 = h + big_sigma1(e) + ch(e, f, g) + @simd.i32x4_extract_lane(wk, 3)
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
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
  self.compress_block_simd(sha256_bytes_as_fixedarray(data), offset)
}

///|
#cfg(any(target="native", target="wasm"))
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_block_simd(buf, 0)
}
