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
const BLOCK_SIZE : Int32 = 64

///|
const DIGEST_SIZE : Int32 = 20

///|
/// SHA-1 initial hash values (RFC 3174 section 6.1 / FIPS 180-4 section 5.3.1).
const IV0 : UInt32 = 0x67452301U

///|
const IV1 : UInt32 = 0xefcdab89U

///|
const IV2 : UInt32 = 0x98badcfeU

///|
const IV3 : UInt32 = 0x10325476U

///|
const IV4 : UInt32 = 0xc3d2e1f0U

///|
/// SHA-1 round constants (RFC 3174 section 5 / FIPS 180-4 section 4.2.1).
const K0 : UInt32 = 0x5a827999U

///|
const K1 : UInt32 = 0x6ed9eba1U

///|
const K2 : UInt32 = 0x8f1bbcdcU

///|
const K3 : UInt32 = 0xca62c1d6U

///|
priv struct State {
  mut h0 : UInt32
  mut h1 : UInt32
  mut h2 : UInt32
  mut h3 : UInt32
  mut h4 : UInt32
}

///|
fn State::new() -> State {
  { h0: IV0, h1: IV1, h2: IV2, h3: IV3, h4: IV4, }
}

///|
fn State::copy(self : State) -> State {
  { h0: self.h0, h1: self.h1, h2: self.h2, h3: self.h3, h4: self.h4, }
}

///|
#inline
fn rotl32(x : UInt32, n : Int32) -> UInt32 {
  (x << n) | (x >> (32 - n))
}

///|
#inline
fn ch(b : UInt32, c : UInt32, d : UInt32) -> UInt32 {
  d ^ (b & (c ^ d))
}

///|
#inline
fn maj(b : UInt32, c : UInt32, d : UInt32) -> UInt32 {
  (b & c) | (d & (b | c))
}

///|
#cfg(not(any(target="native", target="wasm")))
#inline
fn read_u32_be_fixed(buf : FixedArray[Byte], offset : Int32) -> UInt32 {
  // SAFETY: callers only pass `buf` of length 64 with `offset` in `0..=60`.
  (buf.unsafe_get(offset).to_uint() << 24) |
  (buf.unsafe_get(offset + 1).to_uint() << 16) |
  (buf.unsafe_get(offset + 2).to_uint() << 8) |
  buf.unsafe_get(offset + 3).to_uint()
}

///|
#cfg(not(any(target="native", target="wasm")))
#inline
fn read_u32_be_bytes_unaligned(data : Bytes, offset : Int32) -> UInt32 {
  // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 4`.
  (data.unsafe_get(offset).to_uint() << 24) |
  (data.unsafe_get(offset + 1).to_uint() << 16) |
  (data.unsafe_get(offset + 2).to_uint() << 8) |
  data.unsafe_get(offset + 3).to_uint()
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_words(
  self : State,
  in0 : UInt32,
  in1 : UInt32,
  in2 : UInt32,
  in3 : UInt32,
  in4 : UInt32,
  in5 : UInt32,
  in6 : UInt32,
  in7 : UInt32,
  in8 : UInt32,
  in9 : UInt32,
  in10 : UInt32,
  in11 : UInt32,
  in12 : UInt32,
  in13 : UInt32,
  in14 : UInt32,
  in15 : UInt32,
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
  // Rounds 0..19: f = ch(b, c, d), K = K0
  // Round 0
  e = rotl32(a, 5) + ch(b, c, d) + e + w0 + K0
  b = rotl32(b, 30)
  // Round 1
  d = rotl32(e, 5) + ch(a, b, c) + d + w1 + K0
  a = rotl32(a, 30)
  // Round 2
  c = rotl32(d, 5) + ch(e, a, b) + c + w2 + K0
  e = rotl32(e, 30)
  // Round 3
  b = rotl32(c, 5) + ch(d, e, a) + b + w3 + K0
  d = rotl32(d, 30)
  // Round 4
  a = rotl32(b, 5) + ch(c, d, e) + a + w4 + K0
  c = rotl32(c, 30)
  // Round 5
  e = rotl32(a, 5) + ch(b, c, d) + e + w5 + K0
  b = rotl32(b, 30)
  // Round 6
  d = rotl32(e, 5) + ch(a, b, c) + d + w6 + K0
  a = rotl32(a, 30)
  // Round 7
  c = rotl32(d, 5) + ch(e, a, b) + c + w7 + K0
  e = rotl32(e, 30)
  // Round 8
  b = rotl32(c, 5) + ch(d, e, a) + b + w8 + K0
  d = rotl32(d, 30)
  // Round 9
  a = rotl32(b, 5) + ch(c, d, e) + a + w9 + K0
  c = rotl32(c, 30)
  // Round 10
  e = rotl32(a, 5) + ch(b, c, d) + e + w10 + K0
  b = rotl32(b, 30)
  // Round 11
  d = rotl32(e, 5) + ch(a, b, c) + d + w11 + K0
  a = rotl32(a, 30)
  // Round 12
  c = rotl32(d, 5) + ch(e, a, b) + c + w12 + K0
  e = rotl32(e, 30)
  // Round 13
  b = rotl32(c, 5) + ch(d, e, a) + b + w13 + K0
  d = rotl32(d, 30)
  // Round 14
  a = rotl32(b, 5) + ch(c, d, e) + a + w14 + K0
  c = rotl32(c, 30)
  // Round 15
  e = rotl32(a, 5) + ch(b, c, d) + e + w15 + K0
  b = rotl32(b, 30)
  // Round 16
  w0 = rotl32(w13 ^ w8 ^ w2 ^ w0, 1)
  d = rotl32(e, 5) + ch(a, b, c) + d + w0 + K0
  a = rotl32(a, 30)
  // Round 17
  w1 = rotl32(w14 ^ w9 ^ w3 ^ w1, 1)
  c = rotl32(d, 5) + ch(e, a, b) + c + w1 + K0
  e = rotl32(e, 30)
  // Round 18
  w2 = rotl32(w15 ^ w10 ^ w4 ^ w2, 1)
  b = rotl32(c, 5) + ch(d, e, a) + b + w2 + K0
  d = rotl32(d, 30)
  // Round 19
  w3 = rotl32(w0 ^ w11 ^ w5 ^ w3, 1)
  a = rotl32(b, 5) + ch(c, d, e) + a + w3 + K0
  c = rotl32(c, 30)

  // Rounds 20..39: f = b ^ c ^ d, K = K1
  // Round 20
  w4 = rotl32(w1 ^ w12 ^ w6 ^ w4, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w4 + K1
  b = rotl32(b, 30)
  // Round 21
  w5 = rotl32(w2 ^ w13 ^ w7 ^ w5, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w5 + K1
  a = rotl32(a, 30)
  // Round 22
  w6 = rotl32(w3 ^ w14 ^ w8 ^ w6, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w6 + K1
  e = rotl32(e, 30)
  // Round 23
  w7 = rotl32(w4 ^ w15 ^ w9 ^ w7, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w7 + K1
  d = rotl32(d, 30)
  // Round 24
  w8 = rotl32(w5 ^ w0 ^ w10 ^ w8, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w8 + K1
  c = rotl32(c, 30)
  // Round 25
  w9 = rotl32(w6 ^ w1 ^ w11 ^ w9, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w9 + K1
  b = rotl32(b, 30)
  // Round 26
  w10 = rotl32(w7 ^ w2 ^ w12 ^ w10, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w10 + K1
  a = rotl32(a, 30)
  // Round 27
  w11 = rotl32(w8 ^ w3 ^ w13 ^ w11, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w11 + K1
  e = rotl32(e, 30)
  // Round 28
  w12 = rotl32(w9 ^ w4 ^ w14 ^ w12, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w12 + K1
  d = rotl32(d, 30)
  // Round 29
  w13 = rotl32(w10 ^ w5 ^ w15 ^ w13, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w13 + K1
  c = rotl32(c, 30)
  // Round 30
  w14 = rotl32(w11 ^ w6 ^ w0 ^ w14, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w14 + K1
  b = rotl32(b, 30)
  // Round 31
  w15 = rotl32(w12 ^ w7 ^ w1 ^ w15, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w15 + K1
  a = rotl32(a, 30)
  // Round 32
  w0 = rotl32(w13 ^ w8 ^ w2 ^ w0, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w0 + K1
  e = rotl32(e, 30)
  // Round 33
  w1 = rotl32(w14 ^ w9 ^ w3 ^ w1, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w1 + K1
  d = rotl32(d, 30)
  // Round 34
  w2 = rotl32(w15 ^ w10 ^ w4 ^ w2, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w2 + K1
  c = rotl32(c, 30)
  // Round 35
  w3 = rotl32(w0 ^ w11 ^ w5 ^ w3, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w3 + K1
  b = rotl32(b, 30)
  // Round 36
  w4 = rotl32(w1 ^ w12 ^ w6 ^ w4, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w4 + K1
  a = rotl32(a, 30)
  // Round 37
  w5 = rotl32(w2 ^ w13 ^ w7 ^ w5, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w5 + K1
  e = rotl32(e, 30)
  // Round 38
  w6 = rotl32(w3 ^ w14 ^ w8 ^ w6, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w6 + K1
  d = rotl32(d, 30)
  // Round 39
  w7 = rotl32(w4 ^ w15 ^ w9 ^ w7, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w7 + K1
  c = rotl32(c, 30)

  // Rounds 40..59: f = maj(b, c, d), K = K2
  // Round 40
  w8 = rotl32(w5 ^ w0 ^ w10 ^ w8, 1)
  e = rotl32(a, 5) + maj(b, c, d) + e + w8 + K2
  b = rotl32(b, 30)
  // Round 41
  w9 = rotl32(w6 ^ w1 ^ w11 ^ w9, 1)
  d = rotl32(e, 5) + maj(a, b, c) + d + w9 + K2
  a = rotl32(a, 30)
  // Round 42
  w10 = rotl32(w7 ^ w2 ^ w12 ^ w10, 1)
  c = rotl32(d, 5) + maj(e, a, b) + c + w10 + K2
  e = rotl32(e, 30)
  // Round 43
  w11 = rotl32(w8 ^ w3 ^ w13 ^ w11, 1)
  b = rotl32(c, 5) + maj(d, e, a) + b + w11 + K2
  d = rotl32(d, 30)
  // Round 44
  w12 = rotl32(w9 ^ w4 ^ w14 ^ w12, 1)
  a = rotl32(b, 5) + maj(c, d, e) + a + w12 + K2
  c = rotl32(c, 30)
  // Round 45
  w13 = rotl32(w10 ^ w5 ^ w15 ^ w13, 1)
  e = rotl32(a, 5) + maj(b, c, d) + e + w13 + K2
  b = rotl32(b, 30)
  // Round 46
  w14 = rotl32(w11 ^ w6 ^ w0 ^ w14, 1)
  d = rotl32(e, 5) + maj(a, b, c) + d + w14 + K2
  a = rotl32(a, 30)
  // Round 47
  w15 = rotl32(w12 ^ w7 ^ w1 ^ w15, 1)
  c = rotl32(d, 5) + maj(e, a, b) + c + w15 + K2
  e = rotl32(e, 30)
  // Round 48
  w0 = rotl32(w13 ^ w8 ^ w2 ^ w0, 1)
  b = rotl32(c, 5) + maj(d, e, a) + b + w0 + K2
  d = rotl32(d, 30)
  // Round 49
  w1 = rotl32(w14 ^ w9 ^ w3 ^ w1, 1)
  a = rotl32(b, 5) + maj(c, d, e) + a + w1 + K2
  c = rotl32(c, 30)
  // Round 50
  w2 = rotl32(w15 ^ w10 ^ w4 ^ w2, 1)
  e = rotl32(a, 5) + maj(b, c, d) + e + w2 + K2
  b = rotl32(b, 30)
  // Round 51
  w3 = rotl32(w0 ^ w11 ^ w5 ^ w3, 1)
  d = rotl32(e, 5) + maj(a, b, c) + d + w3 + K2
  a = rotl32(a, 30)
  // Round 52
  w4 = rotl32(w1 ^ w12 ^ w6 ^ w4, 1)
  c = rotl32(d, 5) + maj(e, a, b) + c + w4 + K2
  e = rotl32(e, 30)
  // Round 53
  w5 = rotl32(w2 ^ w13 ^ w7 ^ w5, 1)
  b = rotl32(c, 5) + maj(d, e, a) + b + w5 + K2
  d = rotl32(d, 30)
  // Round 54
  w6 = rotl32(w3 ^ w14 ^ w8 ^ w6, 1)
  a = rotl32(b, 5) + maj(c, d, e) + a + w6 + K2
  c = rotl32(c, 30)
  // Round 55
  w7 = rotl32(w4 ^ w15 ^ w9 ^ w7, 1)
  e = rotl32(a, 5) + maj(b, c, d) + e + w7 + K2
  b = rotl32(b, 30)
  // Round 56
  w8 = rotl32(w5 ^ w0 ^ w10 ^ w8, 1)
  d = rotl32(e, 5) + maj(a, b, c) + d + w8 + K2
  a = rotl32(a, 30)
  // Round 57
  w9 = rotl32(w6 ^ w1 ^ w11 ^ w9, 1)
  c = rotl32(d, 5) + maj(e, a, b) + c + w9 + K2
  e = rotl32(e, 30)
  // Round 58
  w10 = rotl32(w7 ^ w2 ^ w12 ^ w10, 1)
  b = rotl32(c, 5) + maj(d, e, a) + b + w10 + K2
  d = rotl32(d, 30)
  // Round 59
  w11 = rotl32(w8 ^ w3 ^ w13 ^ w11, 1)
  a = rotl32(b, 5) + maj(c, d, e) + a + w11 + K2
  c = rotl32(c, 30)

  // Rounds 60..79: f = b ^ c ^ d, K = K3
  // Round 60
  w12 = rotl32(w9 ^ w4 ^ w14 ^ w12, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w12 + K3
  b = rotl32(b, 30)
  // Round 61
  w13 = rotl32(w10 ^ w5 ^ w15 ^ w13, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w13 + K3
  a = rotl32(a, 30)
  // Round 62
  w14 = rotl32(w11 ^ w6 ^ w0 ^ w14, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w14 + K3
  e = rotl32(e, 30)
  // Round 63
  w15 = rotl32(w12 ^ w7 ^ w1 ^ w15, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w15 + K3
  d = rotl32(d, 30)
  // Round 64
  w0 = rotl32(w13 ^ w8 ^ w2 ^ w0, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w0 + K3
  c = rotl32(c, 30)
  // Round 65
  w1 = rotl32(w14 ^ w9 ^ w3 ^ w1, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w1 + K3
  b = rotl32(b, 30)
  // Round 66
  w2 = rotl32(w15 ^ w10 ^ w4 ^ w2, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w2 + K3
  a = rotl32(a, 30)
  // Round 67
  w3 = rotl32(w0 ^ w11 ^ w5 ^ w3, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w3 + K3
  e = rotl32(e, 30)
  // Round 68
  w4 = rotl32(w1 ^ w12 ^ w6 ^ w4, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w4 + K3
  d = rotl32(d, 30)
  // Round 69
  w5 = rotl32(w2 ^ w13 ^ w7 ^ w5, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w5 + K3
  c = rotl32(c, 30)
  // Round 70
  w6 = rotl32(w3 ^ w14 ^ w8 ^ w6, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w6 + K3
  b = rotl32(b, 30)
  // Round 71
  w7 = rotl32(w4 ^ w15 ^ w9 ^ w7, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w7 + K3
  a = rotl32(a, 30)
  // Round 72
  w8 = rotl32(w5 ^ w0 ^ w10 ^ w8, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w8 + K3
  e = rotl32(e, 30)
  // Round 73
  w9 = rotl32(w6 ^ w1 ^ w11 ^ w9, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w9 + K3
  d = rotl32(d, 30)
  // Round 74
  w10 = rotl32(w7 ^ w2 ^ w12 ^ w10, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w10 + K3
  c = rotl32(c, 30)
  // Round 75
  w11 = rotl32(w8 ^ w3 ^ w13 ^ w11, 1)
  e = rotl32(a, 5) + (b ^ c ^ d) + e + w11 + K3
  b = rotl32(b, 30)
  // Round 76
  w12 = rotl32(w9 ^ w4 ^ w14 ^ w12, 1)
  d = rotl32(e, 5) + (a ^ b ^ c) + d + w12 + K3
  a = rotl32(a, 30)
  // Round 77
  w13 = rotl32(w10 ^ w5 ^ w15 ^ w13, 1)
  c = rotl32(d, 5) + (e ^ a ^ b) + c + w13 + K3
  e = rotl32(e, 30)
  // Round 78
  w14 = rotl32(w11 ^ w6 ^ w0 ^ w14, 1)
  b = rotl32(c, 5) + (d ^ e ^ a) + b + w14 + K3
  d = rotl32(d, 30)
  // Round 79
  w15 = rotl32(w12 ^ w7 ^ w1 ^ w15, 1)
  a = rotl32(b, 5) + (c ^ d ^ e) + a + w15 + K3
  c = rotl32(c, 30)

  self.h0 += a
  self.h1 += b
  self.h2 += c
  self.h3 += d
  self.h4 += e
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_bytes_block_aligned(
  self : State,
  data : Bytes,
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0`, `data.length() - offset >= 64`,
  // and `(offset & 3) == 0` so 32-bit big-endian loads are 4-byte aligned.
  self.compress_words(
    data.unsafe_read_uint32_be(offset),
    data.unsafe_read_uint32_be(offset + 4),
    data.unsafe_read_uint32_be(offset + 8),
    data.unsafe_read_uint32_be(offset + 12),
    data.unsafe_read_uint32_be(offset + 16),
    data.unsafe_read_uint32_be(offset + 20),
    data.unsafe_read_uint32_be(offset + 24),
    data.unsafe_read_uint32_be(offset + 28),
    data.unsafe_read_uint32_be(offset + 32),
    data.unsafe_read_uint32_be(offset + 36),
    data.unsafe_read_uint32_be(offset + 40),
    data.unsafe_read_uint32_be(offset + 44),
    data.unsafe_read_uint32_be(offset + 48),
    data.unsafe_read_uint32_be(offset + 52),
    data.unsafe_read_uint32_be(offset + 56),
    data.unsafe_read_uint32_be(offset + 60),
  )
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_bytes_block_unaligned(
  self : State,
  data : Bytes,
  offset : Int32,
) -> Unit {
  // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 64`.
  self.compress_words(
    read_u32_be_bytes_unaligned(data, offset),
    read_u32_be_bytes_unaligned(data, offset + 4),
    read_u32_be_bytes_unaligned(data, offset + 8),
    read_u32_be_bytes_unaligned(data, offset + 12),
    read_u32_be_bytes_unaligned(data, offset + 16),
    read_u32_be_bytes_unaligned(data, offset + 20),
    read_u32_be_bytes_unaligned(data, offset + 24),
    read_u32_be_bytes_unaligned(data, offset + 28),
    read_u32_be_bytes_unaligned(data, offset + 32),
    read_u32_be_bytes_unaligned(data, offset + 36),
    read_u32_be_bytes_unaligned(data, offset + 40),
    read_u32_be_bytes_unaligned(data, offset + 44),
    read_u32_be_bytes_unaligned(data, offset + 48),
    read_u32_be_bytes_unaligned(data, offset + 52),
    read_u32_be_bytes_unaligned(data, offset + 56),
    read_u32_be_bytes_unaligned(data, offset + 60),
  )
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_bytes_blocks(
  self : State,
  data : Bytes,
  start : Int32,
  end : Int32,
) -> Int32 {
  let mut offset = start
  if (offset & 3) == 0 {
    while end - offset >= BLOCK_SIZE {
      self.compress_bytes_block_aligned(data, offset)
      offset += BLOCK_SIZE
    }
  } else {
    while end - offset >= BLOCK_SIZE {
      self.compress_bytes_block_unaligned(data, offset)
      offset += BLOCK_SIZE
    }
  }
  offset
}

///|
#cfg(not(any(target="native", target="wasm")))
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_words(
    read_u32_be_fixed(buf, 0),
    read_u32_be_fixed(buf, 4),
    read_u32_be_fixed(buf, 8),
    read_u32_be_fixed(buf, 12),
    read_u32_be_fixed(buf, 16),
    read_u32_be_fixed(buf, 20),
    read_u32_be_fixed(buf, 24),
    read_u32_be_fixed(buf, 28),
    read_u32_be_fixed(buf, 32),
    read_u32_be_fixed(buf, 36),
    read_u32_be_fixed(buf, 40),
    read_u32_be_fixed(buf, 44),
    read_u32_be_fixed(buf, 48),
    read_u32_be_fixed(buf, 52),
    read_u32_be_fixed(buf, 56),
    read_u32_be_fixed(buf, 60),
  )
}

///|
fn State::finalize_block(
  self : State,
  block : FixedArray[Byte],
  buf_len : Int32,
  total_len : UInt64,
) -> Bytes {
  // `buf_len` is maintained in `0..<64` and `block.length() == 64`.
  block[buf_len] = b'\x80'
  if buf_len >= 56 {
    self.compress_array_block(block)
    block.fill(b'\x00')
  }
  // SAFETY: `block.length() == 64`, so bytes `56..<64` are in bounds and 8-byte aligned.
  block.unsafe_write_uint64_be(56, total_len << 3)
  self.compress_array_block(block)
  let out = FixedArray::make(DIGEST_SIZE, b'\x00')
  // SAFETY: `out.length() == 20`, so 4-byte aligned offsets `0..=16` are in bounds.
  out.unsafe_write_uint32_be(0, self.h0)
  out.unsafe_write_uint32_be(4, self.h1)
  out.unsafe_write_uint32_be(8, self.h2)
  out.unsafe_write_uint32_be(12, self.h3)
  out.unsafe_write_uint32_be(16, self.h4)
  // SAFETY: `out` is freshly allocated and never mutated after reinterpretation.
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Incremental SHA-1 hash accumulator as defined in RFC 3174 and FIPS 180-4.
///
/// SHA-1 is cryptographically broken for collision resistance and should not
/// be used for new security-sensitive applications. Use it only for legacy
/// protocol compatibility (such as Git objects, WebSocket handshakes, UUIDv5,
/// or HMAC-SHA1/TOTP).
///
/// Per RFC 3174 / FIPS 180-4, the total message length must be strictly less
/// than `2^61` bytes (`2^64` bits).
struct Sha1 {
  state : State
  buf : FixedArray[Byte]
  mut buf_len : Int32
  mut total_len : UInt64
}

///|
/// Create a fresh SHA-1 accumulator.
///
/// SHA-1 is cryptographically broken for collision resistance and should only
/// be used for legacy protocol compatibility.
pub fn Sha1::Sha1() -> Sha1 {
  {
    state: State::new(),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len: 0UL,
  }
}

///|
/// Fold `data` into the running SHA-1 digest.
///
/// The cumulative length across all updates must stay below `2^61` bytes
/// (`2^64` bits), the FIPS 180-4 / RFC 3174 message length limit.
pub fn Sha1::update(self : Sha1, data : BytesView) -> Unit {
  let len = data.length()
  if len == 0 {
    return
  }
  self.total_len += len.to_uint64()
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
  offset = self.state.compress_bytes_blocks(src, offset, end)
  let rem = end - offset
  if rem > 0 {
    self.buf.blit_from_bytes(0, src, offset, rem)
    self.buf_len = rem
  }
}

///|
/// Fold a single byte into the running SHA-1 digest.
///
/// The cumulative length across all updates must stay below `2^61` bytes
/// (`2^64` bits), the FIPS 180-4 / RFC 3174 message length limit.
pub fn Sha1::update_byte(self : Sha1, byte : Byte) -> Unit {
  // SAFETY: `self.buf_len` is maintained in `0..<64` and `self.buf.length() == 64`.
  self.buf.unsafe_set(self.buf_len, byte)
  self.buf_len += 1
  self.total_len += 1UL
  if self.buf_len == BLOCK_SIZE {
    self.state.compress_array_block(self.buf)
    self.buf_len = 0
  }
}

///|
/// Return the 20-byte SHA-1 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Sha1::finish(self : Sha1) -> Bytes {
  let state = self.state.copy()
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  for i in 0..<self.buf_len {
    // SAFETY: `self.buf_len` is maintained in `0..<64`, inside both `block` and `self.buf`.
    block.unsafe_set(i, self.buf.unsafe_get(i))
  }
  state.finalize_block(block, self.buf_len, self.total_len)
}

///|
/// Compute the 20-byte SHA-1 digest of `data` in one shot.
///
/// SHA-1 is cryptographically broken for collision resistance and should only
/// be used for legacy protocol compatibility (such as Git objects, WebSocket
/// handshakes, UUIDv5, or HMAC-SHA1/TOTP).
pub fn sum(data : BytesView) -> Bytes {
  let state = State::new()
  let src = data.data()
  let len = data.length()
  let start = data.start_offset()
  let end = start + len
  let offset = state.compress_bytes_blocks(src, start, end)
  let rem = end - offset
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  if rem > 0 {
    block.blit_from_bytes(0, src, offset, rem)
  }
  state.finalize_block(block, rem, len.to_uint64())
}
