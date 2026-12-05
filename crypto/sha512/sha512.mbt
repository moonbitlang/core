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
const BLOCK_SIZE : Int32 = 128

///|
const SHA512_SIZE : Int32 = 64

///|
const SHA384_SIZE : Int32 = 48

///|
const SHA512_256_SIZE : Int32 = 32

///|
const SHA512_224_SIZE : Int32 = 28

///|
/// SHA-512 initial hash values (FIPS 180-4 section 5.3.5).
const IV512_0 : UInt64 = 0x6a09e667f3bcc908UL

///|
const IV512_1 : UInt64 = 0xbb67ae8584caa73bUL

///|
const IV512_2 : UInt64 = 0x3c6ef372fe94f82bUL

///|
const IV512_3 : UInt64 = 0xa54ff53a5f1d36f1UL

///|
const IV512_4 : UInt64 = 0x510e527fade682d1UL

///|
const IV512_5 : UInt64 = 0x9b05688c2b3e6c1fUL

///|
const IV512_6 : UInt64 = 0x1f83d9abfb41bd6bUL

///|
const IV512_7 : UInt64 = 0x5be0cd19137e2179UL

///|
/// SHA-384 initial hash values (FIPS 180-4 section 5.3.4).
const IV384_0 : UInt64 = 0xcbbb9d5dc1059ed8UL

///|
const IV384_1 : UInt64 = 0x629a292a367cd507UL

///|
const IV384_2 : UInt64 = 0x9159015a3070dd17UL

///|
const IV384_3 : UInt64 = 0x152fecd8f70e5939UL

///|
const IV384_4 : UInt64 = 0x67332667ffc00b31UL

///|
const IV384_5 : UInt64 = 0x8eb44a8768581511UL

///|
const IV384_6 : UInt64 = 0xdb0c2e0d64f98fa7UL

///|
const IV384_7 : UInt64 = 0x47b5481dbefa4fa4UL

///|
/// SHA-512/256 initial hash values (FIPS 180-4 section 5.3.6.2).
const IV512_256_0 : UInt64 = 0x22312194fc2bf72cUL

///|
const IV512_256_1 : UInt64 = 0x9f555fa3c84c64c2UL

///|
const IV512_256_2 : UInt64 = 0x2393b86b6f53b151UL

///|
const IV512_256_3 : UInt64 = 0x963877195940eabdUL

///|
const IV512_256_4 : UInt64 = 0x96283ee2a88effe3UL

///|
const IV512_256_5 : UInt64 = 0xbe5e1e2553863992UL

///|
const IV512_256_6 : UInt64 = 0x2b0199fc2c85b8aaUL

///|
const IV512_256_7 : UInt64 = 0x0eb72ddc81c52ca2UL

///|
/// SHA-512/224 initial hash values (FIPS 180-4 section 5.3.6.1).
const IV512_224_0 : UInt64 = 0x8c3d37c819544da2UL

///|
const IV512_224_1 : UInt64 = 0x73e1996689dcd4d6UL

///|
const IV512_224_2 : UInt64 = 0x1dfab7ae32ff9c82UL

///|
const IV512_224_3 : UInt64 = 0x679dd514582f9fcfUL

///|
const IV512_224_4 : UInt64 = 0x0f6d2b697bd44da8UL

///|
const IV512_224_5 : UInt64 = 0x77e36f7304c48942UL

///|
const IV512_224_6 : UInt64 = 0x3f9d85a86a1d36c8UL

///|
const IV512_224_7 : UInt64 = 0x1112e6ad91d692a1UL

///|
/// SHA-512 family round constants (FIPS 180-4 section 4.2.3).
#cfg(not(any(target="native", target="wasm")))
let k : ReadOnlyArray[UInt64] = [
  0x428a2f98d728ae22UL, 0x7137449123ef65cdUL, 0xb5c0fbcfec4d3b2fUL, 0xe9b5dba58189dbbcUL,
  0x3956c25bf348b538UL, 0x59f111f1b605d019UL, 0x923f82a4af194f9bUL, 0xab1c5ed5da6d8118UL,
  0xd807aa98a3030242UL, 0x12835b0145706fbeUL, 0x243185be4ee4b28cUL, 0x550c7dc3d5ffb4e2UL,
  0x72be5d74f27b896fUL, 0x80deb1fe3b1696b1UL, 0x9bdc06a725c71235UL, 0xc19bf174cf692694UL,
  0xe49b69c19ef14ad2UL, 0xefbe4786384f25e3UL, 0x0fc19dc68b8cd5b5UL, 0x240ca1cc77ac9c65UL,
  0x2de92c6f592b0275UL, 0x4a7484aa6ea6e483UL, 0x5cb0a9dcbd41fbd4UL, 0x76f988da831153b5UL,
  0x983e5152ee66dfabUL, 0xa831c66d2db43210UL, 0xb00327c898fb213fUL, 0xbf597fc7beef0ee4UL,
  0xc6e00bf33da88fc2UL, 0xd5a79147930aa725UL, 0x06ca6351e003826fUL, 0x142929670a0e6e70UL,
  0x27b70a8546d22ffcUL, 0x2e1b21385c26c926UL, 0x4d2c6dfc5ac42aedUL, 0x53380d139d95b3dfUL,
  0x650a73548baf63deUL, 0x766a0abb3c77b2a8UL, 0x81c2c92e47edaee6UL, 0x92722c851482353bUL,
  0xa2bfe8a14cf10364UL, 0xa81a664bbc423001UL, 0xc24b8b70d0f89791UL, 0xc76c51a30654be30UL,
  0xd192e819d6ef5218UL, 0xd69906245565a910UL, 0xf40e35855771202aUL, 0x106aa07032bbd1b8UL,
  0x19a4c116b8d2d0c8UL, 0x1e376c085141ab53UL, 0x2748774cdf8eeb99UL, 0x34b0bcb5e19b48a8UL,
  0x391c0cb3c5c95a63UL, 0x4ed8aa4ae3418acbUL, 0x5b9cca4f7763e373UL, 0x682e6ff3d6b2b8a3UL,
  0x748f82ee5defb2fcUL, 0x78a5636f43172f60UL, 0x84c87814a1f0ab72UL, 0x8cc702081a6439ecUL,
  0x90befffa23631e28UL, 0xa4506cebde82bde9UL, 0xbef9a3f7b2c67915UL, 0xc67178f2e372532bUL,
  0xca273eceea26619cUL, 0xd186b8c721c0c207UL, 0xeada7dd6cde0eb1eUL, 0xf57d4f7fee6ed178UL,
  0x06f067aa72176fbaUL, 0x0a637dc5a2c898a6UL, 0x113f9804bef90daeUL, 0x1b710b35131c471bUL,
  0x28db77f523047d84UL, 0x32caab7b40c72493UL, 0x3c9ebe0a15c9bebcUL, 0x431d67c49c100d4cUL,
  0x4cc5d4becb3e42b6UL, 0x597f299cfc657e2aUL, 0x5fcb6fab3ad6faecUL, 0x6c44198c4a475817UL,
]

///|
priv enum Variant {
  Sha512
  Sha384
  Sha512_256
  Sha512_224
}

///|
priv struct State {
  mut h0 : UInt64
  mut h1 : UInt64
  mut h2 : UInt64
  mut h3 : UInt64
  mut h4 : UInt64
  mut h5 : UInt64
  mut h6 : UInt64
  mut h7 : UInt64
}

///|
fn State::new(variant : Variant) -> State {
  match variant {
    Sha512 =>
      {
        h0: IV512_0,
        h1: IV512_1,
        h2: IV512_2,
        h3: IV512_3,
        h4: IV512_4,
        h5: IV512_5,
        h6: IV512_6,
        h7: IV512_7,
      }
    Sha384 =>
      {
        h0: IV384_0,
        h1: IV384_1,
        h2: IV384_2,
        h3: IV384_3,
        h4: IV384_4,
        h5: IV384_5,
        h6: IV384_6,
        h7: IV384_7,
      }
    Sha512_256 =>
      {
        h0: IV512_256_0,
        h1: IV512_256_1,
        h2: IV512_256_2,
        h3: IV512_256_3,
        h4: IV512_256_4,
        h5: IV512_256_5,
        h6: IV512_256_6,
        h7: IV512_256_7,
      }
    Sha512_224 =>
      {
        h0: IV512_224_0,
        h1: IV512_224_1,
        h2: IV512_224_2,
        h3: IV512_224_3,
        h4: IV512_224_4,
        h5: IV512_224_5,
        h6: IV512_224_6,
        h7: IV512_224_7,
      }
  }
}

///|
fn State::copy(self : State) -> State {
  {
    h0: self.h0,
    h1: self.h1,
    h2: self.h2,
    h3: self.h3,
    h4: self.h4,
    h5: self.h5,
    h6: self.h6,
    h7: self.h7,
  }
}

///|
fn rotr64(x : UInt64, n : Int32) -> UInt64 {
  (x >> n) | (x << (64 - n))
}

///|
fn big_sigma0(x : UInt64) -> UInt64 {
  rotr64(x, 28) ^ rotr64(x, 34) ^ rotr64(x, 39)
}

///|
fn big_sigma1(x : UInt64) -> UInt64 {
  rotr64(x, 14) ^ rotr64(x, 18) ^ rotr64(x, 41)
}

///|
#cfg(not(any(target="native", target="wasm")))
fn small_sigma0(x : UInt64) -> UInt64 {
  rotr64(x, 1) ^ rotr64(x, 8) ^ (x >> 7)
}

///|
#cfg(not(any(target="native", target="wasm")))
fn small_sigma1(x : UInt64) -> UInt64 {
  rotr64(x, 19) ^ rotr64(x, 61) ^ (x >> 6)
}

///|
fn ch(e : UInt64, f : UInt64, g : UInt64) -> UInt64 {
  g ^ (e & (f ^ g))
}

///|
fn maj(a : UInt64, b : UInt64, c : UInt64) -> UInt64 {
  (a & b) | (c & (a | b))
}

///|
#cfg(not(any(target="native", target="wasm")))
fn read_u64_be_fixed(buf : FixedArray[Byte], offset : Int32) -> UInt64 {
  // SAFETY: callers only pass `buf` of length 128 with `offset` in `0..=120`.
  (buf.unsafe_get(offset).to_uint64() << 56) |
  (buf.unsafe_get(offset + 1).to_uint64() << 48) |
  (buf.unsafe_get(offset + 2).to_uint64() << 40) |
  (buf.unsafe_get(offset + 3).to_uint64() << 32) |
  (buf.unsafe_get(offset + 4).to_uint64() << 24) |
  (buf.unsafe_get(offset + 5).to_uint64() << 16) |
  (buf.unsafe_get(offset + 6).to_uint64() << 8) |
  buf.unsafe_get(offset + 7).to_uint64()
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_words(
  self : State,
  in0 : UInt64,
  in1 : UInt64,
  in2 : UInt64,
  in3 : UInt64,
  in4 : UInt64,
  in5 : UInt64,
  in6 : UInt64,
  in7 : UInt64,
  in8 : UInt64,
  in9 : UInt64,
  in10 : UInt64,
  in11 : UInt64,
  in12 : UInt64,
  in13 : UInt64,
  in14 : UInt64,
  in15 : UInt64,
) -> Unit {
  let mut w0 = in0
  let mut w1 = in1
  let mut w2 = in2
  let mut w3 = in3
  let mut w4 = in4
  let mut w5 = in5
  let mut w6 = in6
  let mut w7 = in7
  let mut w8 = in8
  let mut w9 = in9
  let mut w10 = in10
  let mut w11 = in11
  let mut w12 = in12
  let mut w13 = in13
  let mut w14 = in14
  let mut w15 = in15
  let mut a = self.h0
  let mut b = self.h1
  let mut c = self.h2
  let mut d = self.h3
  let mut e = self.h4
  let mut f = self.h5
  let mut g = self.h6
  let mut h = self.h7
  for group in 0..<5 {
    let base = group * 16
    if group > 0 {
      w0 = w0 + small_sigma0(w1) + w9 + small_sigma1(w14)
    }
    // SAFETY: `base` is 0, 16, 32, 48, or 64, so `base + 0..15` lies in `0..<80`.
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base) + w0
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w1 = w1 + small_sigma0(w2) + w10 + small_sigma1(w15)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 1) + w1
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w2 = w2 + small_sigma0(w3) + w11 + small_sigma1(w0)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 2) + w2
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w3 = w3 + small_sigma0(w4) + w12 + small_sigma1(w1)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 3) + w3
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w4 = w4 + small_sigma0(w5) + w13 + small_sigma1(w2)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 4) + w4
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w5 = w5 + small_sigma0(w6) + w14 + small_sigma1(w3)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 5) + w5
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w6 = w6 + small_sigma0(w7) + w15 + small_sigma1(w4)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 6) + w6
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w7 = w7 + small_sigma0(w8) + w0 + small_sigma1(w5)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 7) + w7
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w8 = w8 + small_sigma0(w9) + w1 + small_sigma1(w6)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 8) + w8
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w9 = w9 + small_sigma0(w10) + w2 + small_sigma1(w7)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 9) + w9
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w10 = w10 + small_sigma0(w11) + w3 + small_sigma1(w8)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 10) + w10
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w11 = w11 + small_sigma0(w12) + w4 + small_sigma1(w9)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 11) + w11
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w12 = w12 + small_sigma0(w13) + w5 + small_sigma1(w10)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 12) + w12
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w13 = w13 + small_sigma0(w14) + w6 + small_sigma1(w11)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 13) + w13
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w14 = w14 + small_sigma0(w15) + w7 + small_sigma1(w12)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 14) + w14
    let t2 = big_sigma0(a) + maj(a, b, c)
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2
    if group > 0 {
      w15 = w15 + small_sigma0(w0) + w8 + small_sigma1(w13)
    }
    let t1 = h + big_sigma1(e) + ch(e, f, g) + k.unsafe_get(base + 15) + w15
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
#cfg(not(any(target="native", target="wasm")))
fn State::compress_bytes_block(
  self : State,
  data : Bytes,
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 128`.
  // `Bytes::unsafe_read_uint64_be` supports arbitrary offsets on these backends.
  self.compress_words(
    data.unsafe_read_uint64_be(offset),
    data.unsafe_read_uint64_be(offset + 8),
    data.unsafe_read_uint64_be(offset + 16),
    data.unsafe_read_uint64_be(offset + 24),
    data.unsafe_read_uint64_be(offset + 32),
    data.unsafe_read_uint64_be(offset + 40),
    data.unsafe_read_uint64_be(offset + 48),
    data.unsafe_read_uint64_be(offset + 56),
    data.unsafe_read_uint64_be(offset + 64),
    data.unsafe_read_uint64_be(offset + 72),
    data.unsafe_read_uint64_be(offset + 80),
    data.unsafe_read_uint64_be(offset + 88),
    data.unsafe_read_uint64_be(offset + 96),
    data.unsafe_read_uint64_be(offset + 104),
    data.unsafe_read_uint64_be(offset + 112),
    data.unsafe_read_uint64_be(offset + 120),
  )
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_words(
    read_u64_be_fixed(buf, 0),
    read_u64_be_fixed(buf, 8),
    read_u64_be_fixed(buf, 16),
    read_u64_be_fixed(buf, 24),
    read_u64_be_fixed(buf, 32),
    read_u64_be_fixed(buf, 40),
    read_u64_be_fixed(buf, 48),
    read_u64_be_fixed(buf, 56),
    read_u64_be_fixed(buf, 64),
    read_u64_be_fixed(buf, 72),
    read_u64_be_fixed(buf, 80),
    read_u64_be_fixed(buf, 88),
    read_u64_be_fixed(buf, 96),
    read_u64_be_fixed(buf, 104),
    read_u64_be_fixed(buf, 112),
    read_u64_be_fixed(buf, 120),
  )
}

///|
fn State::finalize_block(
  self : State,
  block : FixedArray[Byte],
  buf_len : Int32,
  total_len_hi : UInt64,
  total_len_lo : UInt64,
  variant : Variant,
) -> Bytes {
  // SAFETY: `buf_len` is in `0..<128` and `block.length() == 128`.
  block.unsafe_set(buf_len, b'\x80')
  if buf_len >= 112 {
    self.compress_array_block(block)
    block.fill(b'\x00')
  }
  let bit_len_hi = (total_len_hi << 3) | (total_len_lo >> 61)
  let bit_len_lo = total_len_lo << 3
  // SAFETY: `block.length() == 128`, so bytes `112..<128` are in bounds.
  block.unsafe_write_uint64_be(112, bit_len_hi)
  block.unsafe_write_uint64_be(120, bit_len_lo)
  self.compress_array_block(block)
  match variant {
    Sha512 => {
      let out = FixedArray::make(SHA512_SIZE, b'\x00')
      // SAFETY: `out.length() == 64`; 8 uint64 words fill bytes `0..<64`.
      out.unsafe_write_uint64_be(0, self.h0)
      out.unsafe_write_uint64_be(8, self.h1)
      out.unsafe_write_uint64_be(16, self.h2)
      out.unsafe_write_uint64_be(24, self.h3)
      out.unsafe_write_uint64_be(32, self.h4)
      out.unsafe_write_uint64_be(40, self.h5)
      out.unsafe_write_uint64_be(48, self.h6)
      out.unsafe_write_uint64_be(56, self.h7)
      out.unsafe_reinterpret_as_bytes()
    }
    Sha384 => {
      let out = FixedArray::make(SHA384_SIZE, b'\x00')
      // SAFETY: `out.length() == 48`; 6 uint64 words fill bytes `0..<48`.
      out.unsafe_write_uint64_be(0, self.h0)
      out.unsafe_write_uint64_be(8, self.h1)
      out.unsafe_write_uint64_be(16, self.h2)
      out.unsafe_write_uint64_be(24, self.h3)
      out.unsafe_write_uint64_be(32, self.h4)
      out.unsafe_write_uint64_be(40, self.h5)
      out.unsafe_reinterpret_as_bytes()
    }
    Sha512_256 => {
      let out = FixedArray::make(SHA512_256_SIZE, b'\x00')
      // SAFETY: `out.length() == 32`; 4 uint64 words fill bytes `0..<32`.
      out.unsafe_write_uint64_be(0, self.h0)
      out.unsafe_write_uint64_be(8, self.h1)
      out.unsafe_write_uint64_be(16, self.h2)
      out.unsafe_write_uint64_be(24, self.h3)
      out.unsafe_reinterpret_as_bytes()
    }
    Sha512_224 => {
      let out = FixedArray::make(SHA512_224_SIZE, b'\x00')
      // SAFETY: `out.length() == 28`; 3 uint64 words and 1 uint32 word fill bytes `0..<28`.
      out.unsafe_write_uint64_be(0, self.h0)
      out.unsafe_write_uint64_be(8, self.h1)
      out.unsafe_write_uint64_be(16, self.h2)
      out.unsafe_write_uint32_be(24, (self.h3 >> 32).to_uint())
      out.unsafe_reinterpret_as_bytes()
    }
  }
}

///|
priv struct Engine {
  state : State
  buf : FixedArray[Byte]
  mut buf_len : Int32
  mut total_len_hi : UInt64
  mut total_len_lo : UInt64
}

///|
fn Engine::new(variant : Variant) -> Engine {
  {
    state: State::new(variant),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len_hi: 0UL,
    total_len_lo: 0UL,
  }
}

///|
fn Engine::add_len(self : Engine, n : UInt64) -> Unit {
  let new_lo = self.total_len_lo + n
  if new_lo < self.total_len_lo {
    self.total_len_hi += 1UL
  }
  self.total_len_lo = new_lo
}

///|
fn Engine::update(self : Engine, data : BytesView) -> Unit {
  let len = data.length()
  if len == 0 {
    return
  }
  self.add_len(len.to_uint64())
  let src = data.data()
  let mut offset = data.start_offset()
  let end = offset + len
  if self.buf_len > 0 {
    let need = BLOCK_SIZE - self.buf_len
    if len < need {
      self.buf.blit_from_bytes(self.buf_len, src, offset, len)
      self.buf_len += len
      return
    }
    self.buf.blit_from_bytes(self.buf_len, src, offset, need)
    self.state.compress_array_block(self.buf)
    self.buf_len = 0
    offset += need
  }
  while end - offset >= BLOCK_SIZE {
    self.state.compress_bytes_block(src, offset)
    offset += BLOCK_SIZE
  }
  let rem = end - offset
  if rem > 0 {
    self.buf.blit_from_bytes(0, src, offset, rem)
    self.buf_len = rem
  }
}

///|
fn Engine::update_byte(self : Engine, byte : Byte) -> Unit {
  // SAFETY: `self.buf_len` is maintained in `0..<128` and `self.buf.length() == 128`.
  self.buf.unsafe_set(self.buf_len, byte)
  self.buf_len += 1
  self.add_len(1UL)
  if self.buf_len == BLOCK_SIZE {
    self.state.compress_array_block(self.buf)
    self.buf_len = 0
  }
}

///|
fn Engine::finish(self : Engine, variant : Variant) -> Bytes {
  let state = self.state.copy()
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  for i in 0..<self.buf_len {
    // SAFETY: `self.buf_len` is maintained in `0..<128`.
    block.unsafe_set(i, self.buf.unsafe_get(i))
  }
  state.finalize_block(
    block,
    self.buf_len,
    self.total_len_hi,
    self.total_len_lo,
    variant,
  )
}

///|
fn sum_bytes(data : BytesView, variant : Variant) -> Bytes {
  let state = State::new(variant)
  let src = data.data()
  let len = data.length()
  let mut offset = data.start_offset()
  let end = offset + len
  while end - offset >= BLOCK_SIZE {
    state.compress_bytes_block(src, offset)
    offset += BLOCK_SIZE
  }
  let rem = end - offset
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  if rem > 0 {
    block.blit_from_bytes(0, src, offset, rem)
  }
  state.finalize_block(block, rem, 0UL, len.to_uint64(), variant)
}

///|
/// Incremental SHA-512 hash accumulator.
struct Sha512 {
  engine : Engine
}

///|
/// Create a fresh SHA-512 accumulator.
pub fn Sha512::Sha512() -> Sha512 {
  { engine: Engine::new(Sha512), }
}

///|
/// Fold `data` into the running SHA-512 digest.
pub fn Sha512::update(self : Sha512, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-512 digest.
pub fn Sha512::update_byte(self : Sha512, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 64-byte SHA-512 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Sha512::finish(self : Sha512) -> Bytes {
  self.engine.finish(Sha512)
}

///|
/// Compute the 64-byte SHA-512 digest of `data` in one shot.
pub fn sum512(data : BytesView) -> Bytes {
  sum_bytes(data, Sha512)
}

///|
/// Incremental SHA-384 hash accumulator.
struct Sha384 {
  engine : Engine
}

///|
/// Create a fresh SHA-384 accumulator.
pub fn Sha384::Sha384() -> Sha384 {
  { engine: Engine::new(Sha384), }
}

///|
/// Fold `data` into the running SHA-384 digest.
pub fn Sha384::update(self : Sha384, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-384 digest.
pub fn Sha384::update_byte(self : Sha384, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 48-byte SHA-384 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Sha384::finish(self : Sha384) -> Bytes {
  self.engine.finish(Sha384)
}

///|
/// Compute the 48-byte SHA-384 digest of `data` in one shot.
pub fn sum384(data : BytesView) -> Bytes {
  sum_bytes(data, Sha384)
}

///|
/// Incremental SHA-512/256 hash accumulator.
struct Sha512_256 {
  engine : Engine
}

///|
/// Create a fresh SHA-512/256 accumulator.
pub fn Sha512_256::Sha512_256() -> Sha512_256 {
  { engine: Engine::new(Sha512_256), }
}

///|
/// Fold `data` into the running SHA-512/256 digest.
pub fn Sha512_256::update(self : Sha512_256, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-512/256 digest.
pub fn Sha512_256::update_byte(self : Sha512_256, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 32-byte SHA-512/256 digest of everything fed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha512_256::finish(self : Sha512_256) -> Bytes {
  self.engine.finish(Sha512_256)
}

///|
/// Compute the 32-byte SHA-512/256 digest of `data` in one shot.
pub fn sum512_256(data : BytesView) -> Bytes {
  sum_bytes(data, Sha512_256)
}

///|
/// Incremental SHA-512/224 hash accumulator.
struct Sha512_224 {
  engine : Engine
}

///|
/// Create a fresh SHA-512/224 accumulator.
pub fn Sha512_224::Sha512_224() -> Sha512_224 {
  { engine: Engine::new(Sha512_224), }
}

///|
/// Fold `data` into the running SHA-512/224 digest.
pub fn Sha512_224::update(self : Sha512_224, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-512/224 digest.
pub fn Sha512_224::update_byte(self : Sha512_224, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 28-byte SHA-512/224 digest of everything fed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha512_224::finish(self : Sha512_224) -> Bytes {
  self.engine.finish(Sha512_224)
}

///|
/// Compute the 28-byte SHA-512/224 digest of `data` in one shot.
pub fn sum512_224(data : BytesView) -> Bytes {
  sum_bytes(data, Sha512_224)
}
