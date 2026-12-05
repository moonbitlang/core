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
const SHA256_SIZE : Int32 = 32

///|
const SHA224_SIZE : Int32 = 28

///|
/// SHA-256 initial hash values (FIPS 180-4 section 5.3.3).
const IV256_0 : UInt32 = 0x6a09e667U

///|
const IV256_1 : UInt32 = 0xbb67ae85U

///|
const IV256_2 : UInt32 = 0x3c6ef372U

///|
const IV256_3 : UInt32 = 0xa54ff53aU

///|
const IV256_4 : UInt32 = 0x510e527fU

///|
const IV256_5 : UInt32 = 0x9b05688cU

///|
const IV256_6 : UInt32 = 0x1f83d9abU

///|
const IV256_7 : UInt32 = 0x5be0cd19U

///|
/// SHA-224 initial hash values (FIPS 180-4 section 5.3.2).
const IV224_0 : UInt32 = 0xc1059ed8U

///|
const IV224_1 : UInt32 = 0x367cd507U

///|
const IV224_2 : UInt32 = 0x3070dd17U

///|
const IV224_3 : UInt32 = 0xf70e5939U

///|
const IV224_4 : UInt32 = 0xffc00b31U

///|
const IV224_5 : UInt32 = 0x68581511U

///|
const IV224_6 : UInt32 = 0x64f98fa7U

///|
const IV224_7 : UInt32 = 0xbefa4fa4U

///|
/// SHA-256 / SHA-224 round constants (FIPS 180-4 section 4.2.2).
#cfg(not(any(target="native", target="wasm")))
let k : ReadOnlyArray[UInt32] = [
  0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU, 0x59f111f1U, 0x923f82a4U,
  0xab1c5ed5U, 0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U, 0x72be5d74U, 0x80deb1feU,
  0x9bdc06a7U, 0xc19bf174U, 0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU, 0x2de92c6fU,
  0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU, 0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U,
  0xc6e00bf3U, 0xd5a79147U, 0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU,
  0x53380d13U, 0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U, 0xa2bfe8a1U, 0xa81a664bU,
  0xc24b8b70U, 0xc76c51a3U, 0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U, 0x19a4c116U,
  0x1e376c08U, 0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU, 0x682e6ff3U,
  0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U, 0x90befffaU, 0xa4506cebU, 0xbef9a3f7U,
  0xc67178f2U,
]

///|
priv struct State {
  mut h0 : UInt32
  mut h1 : UInt32
  mut h2 : UInt32
  mut h3 : UInt32
  mut h4 : UInt32
  mut h5 : UInt32
  mut h6 : UInt32
  mut h7 : UInt32
}

///|
fn State::new256() -> State {
  {
    h0: IV256_0,
    h1: IV256_1,
    h2: IV256_2,
    h3: IV256_3,
    h4: IV256_4,
    h5: IV256_5,
    h6: IV256_6,
    h7: IV256_7,
  }
}

///|
fn State::new224() -> State {
  {
    h0: IV224_0,
    h1: IV224_1,
    h2: IV224_2,
    h3: IV224_3,
    h4: IV224_4,
    h5: IV224_5,
    h6: IV224_6,
    h7: IV224_7,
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
fn rotr32(x : UInt32, n : Int32) -> UInt32 {
  (x >> n) | (x << (32 - n))
}

///|
fn big_sigma0(x : UInt32) -> UInt32 {
  rotr32(x, 2) ^ rotr32(x, 13) ^ rotr32(x, 22)
}

///|
fn big_sigma1(x : UInt32) -> UInt32 {
  rotr32(x, 6) ^ rotr32(x, 11) ^ rotr32(x, 25)
}

///|
#cfg(not(any(target="native", target="wasm")))
fn small_sigma0(x : UInt32) -> UInt32 {
  rotr32(x, 7) ^ rotr32(x, 18) ^ (x >> 3)
}

///|
#cfg(not(any(target="native", target="wasm")))
fn small_sigma1(x : UInt32) -> UInt32 {
  rotr32(x, 17) ^ rotr32(x, 19) ^ (x >> 10)
}

///|
fn ch(e : UInt32, f : UInt32, g : UInt32) -> UInt32 {
  g ^ (e & (f ^ g))
}

///|
fn maj(a : UInt32, b : UInt32, c : UInt32) -> UInt32 {
  (a & b) | (c & (a | b))
}

///|
#cfg(not(any(target="native", target="wasm")))
fn read_u32_be_fixed(buf : FixedArray[Byte], offset : Int32) -> UInt32 {
  // SAFETY: callers only pass `buf` of length 64 with `offset` in `0..=60`.
  (buf.unsafe_get(offset).to_uint() << 24) |
  (buf.unsafe_get(offset + 1).to_uint() << 16) |
  (buf.unsafe_get(offset + 2).to_uint() << 8) |
  buf.unsafe_get(offset + 3).to_uint()
}

///|
#cfg(not(any(target="native", target="wasm")))
fn read_u32_be_bytes(data : Bytes, offset : Int32) -> UInt32 {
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
  let mut f = self.h5
  let mut g = self.h6
  let mut h = self.h7
  for group in 0..<4 {
    let base = group * 16
    if group > 0 {
      w0 = w0 + small_sigma0(w1) + w9 + small_sigma1(w14)
    }
    // SAFETY: `base` is 0, 16, 32, or 48, so `base + 0..15` lies in `0..<64`.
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
  if (offset & 3) == 0 {
    // SAFETY: callers guarantee `offset >= 0`, `data.length() - offset >= 64`,
    // and `offset` is 4-byte aligned for C-backend word loads.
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
  } else {
    // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 64`.
    self.compress_words(
      read_u32_be_bytes(data, offset),
      read_u32_be_bytes(data, offset + 4),
      read_u32_be_bytes(data, offset + 8),
      read_u32_be_bytes(data, offset + 12),
      read_u32_be_bytes(data, offset + 16),
      read_u32_be_bytes(data, offset + 20),
      read_u32_be_bytes(data, offset + 24),
      read_u32_be_bytes(data, offset + 28),
      read_u32_be_bytes(data, offset + 32),
      read_u32_be_bytes(data, offset + 36),
      read_u32_be_bytes(data, offset + 40),
      read_u32_be_bytes(data, offset + 44),
      read_u32_be_bytes(data, offset + 48),
      read_u32_be_bytes(data, offset + 52),
      read_u32_be_bytes(data, offset + 56),
      read_u32_be_bytes(data, offset + 60),
    )
  }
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
  is_224 : Bool,
) -> Bytes {
  // SAFETY: `buf_len` is in `0..<64` and `block.length() == 64`.
  block[buf_len] = b'\x80'
  if buf_len >= 56 {
    self.compress_array_block(block)
    block.fill(b'\x00')
  }
  // SAFETY: `block.length() == 64`, so bytes `56..<64` are in bounds.
  block.unsafe_write_uint64_be(56, total_len << 3)
  self.compress_array_block(block)
  let digest_size = if is_224 { SHA224_SIZE } else { SHA256_SIZE }
  let out = FixedArray::make(digest_size, b'\x00')
  // SAFETY: `digest_size` is 28 or 32; 7 words fit in 28 bytes and 8 in 32 bytes.
  out.unsafe_write_uint32_be(0, self.h0)
  out.unsafe_write_uint32_be(4, self.h1)
  out.unsafe_write_uint32_be(8, self.h2)
  out.unsafe_write_uint32_be(12, self.h3)
  out.unsafe_write_uint32_be(16, self.h4)
  out.unsafe_write_uint32_be(20, self.h5)
  out.unsafe_write_uint32_be(24, self.h6)
  if !is_224 {
    out.unsafe_write_uint32_be(28, self.h7)
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
priv struct Engine {
  state : State
  buf : FixedArray[Byte]
  mut buf_len : Int32
  mut total_len : UInt64
}

///|
fn Engine::new(state : State) -> Engine {
  {
    state,
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len: 0UL,
  }
}

///|
fn Engine::update(self : Engine, data : BytesView) -> Unit {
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
  self.buf[self.buf_len] = byte
  self.buf_len += 1
  self.total_len += 1UL
  if self.buf_len == BLOCK_SIZE {
    self.state.compress_array_block(self.buf)
    self.buf_len = 0
  }
}

///|
fn Engine::finish(self : Engine, is_224 : Bool) -> Bytes {
  let state = self.state.copy()
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  for i in 0..<self.buf_len {
    // SAFETY: `self.buf_len` is maintained in `0..<64`.
    block.unsafe_set(i, self.buf.unsafe_get(i))
  }
  state.finalize_block(block, self.buf_len, self.total_len, is_224)
}

///|
fn sum_bytes(data : BytesView, is_224 : Bool) -> Bytes {
  let state = if is_224 { State::new224() } else { State::new256() }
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
  state.finalize_block(block, rem, len.to_uint64(), is_224)
}

///|
/// Incremental SHA-256 hash accumulator (FIPS 180-4; total input length must be
/// fewer than `2^61` bytes).
struct Sha256 {
  engine : Engine
}

///|
/// Create a fresh SHA-256 accumulator.
pub fn Sha256::Sha256() -> Sha256 {
  { engine: Engine::new(State::new256()), }
}

///|
/// Fold `data` into the running SHA-256 digest.
pub fn Sha256::update(self : Sha256, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-256 digest.
pub fn Sha256::update_byte(self : Sha256, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 32-byte SHA-256 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Sha256::finish(self : Sha256) -> Bytes {
  self.engine.finish(false)
}

///|
/// Compute the 32-byte SHA-256 digest of `data` in one shot.
pub fn sum256(data : BytesView) -> Bytes {
  sum_bytes(data, false)
}

///|
/// Incremental SHA-224 hash accumulator (FIPS 180-4; total input length must be
/// fewer than `2^61` bytes).
struct Sha224 {
  engine : Engine
}

///|
/// Create a fresh SHA-224 accumulator.
pub fn Sha224::Sha224() -> Sha224 {
  { engine: Engine::new(State::new224()), }
}

///|
/// Fold `data` into the running SHA-224 digest.
pub fn Sha224::update(self : Sha224, data : BytesView) -> Unit {
  self.engine.update(data)
}

///|
/// Fold a single byte into the running SHA-224 digest.
pub fn Sha224::update_byte(self : Sha224, byte : Byte) -> Unit {
  self.engine.update_byte(byte)
}

///|
/// Return the 28-byte SHA-224 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Sha224::finish(self : Sha224) -> Bytes {
  self.engine.finish(true)
}

///|
/// Compute the 28-byte SHA-224 digest of `data` in one shot.
pub fn sum224(data : BytesView) -> Bytes {
  sum_bytes(data, true)
}
