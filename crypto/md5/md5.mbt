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
const DIGEST_SIZE : Int32 = 16

///|
/// MD5 initial state words (RFC 1321 section 3.3).
const IV_A : UInt32 = 0x67452301U

///|
const IV_B : UInt32 = 0xefcdab89U

///|
const IV_C : UInt32 = 0x98badcfeU

///|
const IV_D : UInt32 = 0x10325476U

///|
priv struct State {
  mut a : UInt32
  mut b : UInt32
  mut c : UInt32
  mut d : UInt32
}

///|
fn State::new() -> State {
  { a: IV_A, b: IV_B, c: IV_C, d: IV_D, }
}

///|
fn State::copy(self : State) -> State {
  { a: self.a, b: self.b, c: self.c, d: self.d, }
}

///|
fn rotl32(x : UInt32, n : Int32) -> UInt32 {
  (x << n) | (x >> (32 - n))
}

///|
fn read_u32_le_bytes(data : Bytes, offset : Int32) -> UInt32 {
  // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 4`.
  data.unsafe_get(offset).to_uint() |
  (data.unsafe_get(offset + 1).to_uint() << 8) |
  (data.unsafe_get(offset + 2).to_uint() << 16) |
  (data.unsafe_get(offset + 3).to_uint() << 24)
}

///|
fn read_u32_le_fixed(buf : FixedArray[Byte], offset : Int32) -> UInt32 {
  // SAFETY: callers only pass `buf` of length 64 with `offset` in `0..=60`.
  buf.unsafe_get(offset).to_uint() |
  (buf.unsafe_get(offset + 1).to_uint() << 8) |
  (buf.unsafe_get(offset + 2).to_uint() << 16) |
  (buf.unsafe_get(offset + 3).to_uint() << 24)
}

///|
fn State::compress_words(
  self : State,
  x0 : UInt32,
  x1 : UInt32,
  x2 : UInt32,
  x3 : UInt32,
  x4 : UInt32,
  x5 : UInt32,
  x6 : UInt32,
  x7 : UInt32,
  x8 : UInt32,
  x9 : UInt32,
  x10 : UInt32,
  x11 : UInt32,
  x12 : UInt32,
  x13 : UInt32,
  x14 : UInt32,
  x15 : UInt32,
) -> Unit {
  let mut a = self.a
  let mut b = self.b
  let mut c = self.c
  let mut d = self.d

  // Round 1: F(b, c, d) = d ^ (b & (c ^ d))
  a = b + rotl32(a + (d ^ (b & (c ^ d))) + x0 + 0xd76aa478U, 7)
  d = a + rotl32(d + (c ^ (a & (b ^ c))) + x1 + 0xe8c7b756U, 12)
  c = d + rotl32(c + (b ^ (d & (a ^ b))) + x2 + 0x242070dbU, 17)
  b = c + rotl32(b + (a ^ (c & (d ^ a))) + x3 + 0xc1bdceeeU, 22)
  a = b + rotl32(a + (d ^ (b & (c ^ d))) + x4 + 0xf57c0fafU, 7)
  d = a + rotl32(d + (c ^ (a & (b ^ c))) + x5 + 0x4787c62aU, 12)
  c = d + rotl32(c + (b ^ (d & (a ^ b))) + x6 + 0xa8304613U, 17)
  b = c + rotl32(b + (a ^ (c & (d ^ a))) + x7 + 0xfd469501U, 22)
  a = b + rotl32(a + (d ^ (b & (c ^ d))) + x8 + 0x698098d8U, 7)
  d = a + rotl32(d + (c ^ (a & (b ^ c))) + x9 + 0x8b44f7afU, 12)
  c = d + rotl32(c + (b ^ (d & (a ^ b))) + x10 + 0xffff5bb1U, 17)
  b = c + rotl32(b + (a ^ (c & (d ^ a))) + x11 + 0x895cd7beU, 22)
  a = b + rotl32(a + (d ^ (b & (c ^ d))) + x12 + 0x6b901122U, 7)
  d = a + rotl32(d + (c ^ (a & (b ^ c))) + x13 + 0xfd987193U, 12)
  c = d + rotl32(c + (b ^ (d & (a ^ b))) + x14 + 0xa679438eU, 17)
  b = c + rotl32(b + (a ^ (c & (d ^ a))) + x15 + 0x49b40821U, 22)

  // Round 2: G(b, c, d) = c ^ (d & (b ^ c))
  a = b + rotl32(a + (c ^ (d & (b ^ c))) + x1 + 0xf61e2562U, 5)
  d = a + rotl32(d + (b ^ (c & (a ^ b))) + x6 + 0xc040b340U, 9)
  c = d + rotl32(c + (a ^ (b & (d ^ a))) + x11 + 0x265e5a51U, 14)
  b = c + rotl32(b + (d ^ (a & (c ^ d))) + x0 + 0xe9b6c7aaU, 20)
  a = b + rotl32(a + (c ^ (d & (b ^ c))) + x5 + 0xd62f105dU, 5)
  d = a + rotl32(d + (b ^ (c & (a ^ b))) + x10 + 0x02441453U, 9)
  c = d + rotl32(c + (a ^ (b & (d ^ a))) + x15 + 0xd8a1e681U, 14)
  b = c + rotl32(b + (d ^ (a & (c ^ d))) + x4 + 0xe7d3fbc8U, 20)
  a = b + rotl32(a + (c ^ (d & (b ^ c))) + x9 + 0x21e1cde6U, 5)
  d = a + rotl32(d + (b ^ (c & (a ^ b))) + x14 + 0xc33707d6U, 9)
  c = d + rotl32(c + (a ^ (b & (d ^ a))) + x3 + 0xf4d50d87U, 14)
  b = c + rotl32(b + (d ^ (a & (c ^ d))) + x8 + 0x455a14edU, 20)
  a = b + rotl32(a + (c ^ (d & (b ^ c))) + x13 + 0xa9e3e905U, 5)
  d = a + rotl32(d + (b ^ (c & (a ^ b))) + x2 + 0xfcefa3f8U, 9)
  c = d + rotl32(c + (a ^ (b & (d ^ a))) + x7 + 0x676f02d9U, 14)
  b = c + rotl32(b + (d ^ (a & (c ^ d))) + x12 + 0x8d2a4c8aU, 20)

  // Round 3: H(b, c, d) = b ^ c ^ d
  a = b + rotl32(a + (b ^ c ^ d) + x5 + 0xfffa3942U, 4)
  d = a + rotl32(d + (a ^ b ^ c) + x8 + 0x8771f681U, 11)
  c = d + rotl32(c + (d ^ a ^ b) + x11 + 0x6d9d6122U, 16)
  b = c + rotl32(b + (c ^ d ^ a) + x14 + 0xfde5380cU, 23)
  a = b + rotl32(a + (b ^ c ^ d) + x1 + 0xa4beea44U, 4)
  d = a + rotl32(d + (a ^ b ^ c) + x4 + 0x4bdecfa9U, 11)
  c = d + rotl32(c + (d ^ a ^ b) + x7 + 0xf6bb4b60U, 16)
  b = c + rotl32(b + (c ^ d ^ a) + x10 + 0xbebfbc70U, 23)
  a = b + rotl32(a + (b ^ c ^ d) + x13 + 0x289b7ec6U, 4)
  d = a + rotl32(d + (a ^ b ^ c) + x0 + 0xeaa127faU, 11)
  c = d + rotl32(c + (d ^ a ^ b) + x3 + 0xd4ef3085U, 16)
  b = c + rotl32(b + (c ^ d ^ a) + x6 + 0x04881d05U, 23)
  a = b + rotl32(a + (b ^ c ^ d) + x9 + 0xd9d4d039U, 4)
  d = a + rotl32(d + (a ^ b ^ c) + x12 + 0xe6db99e5U, 11)
  c = d + rotl32(c + (d ^ a ^ b) + x15 + 0x1fa27cf8U, 16)
  b = c + rotl32(b + (c ^ d ^ a) + x2 + 0xc4ac5665U, 23)

  // Round 4: I(b, c, d) = c ^ (b | ~d)
  a = b + rotl32(a + (c ^ (b | d.lnot())) + x0 + 0xf4292244U, 6)
  d = a + rotl32(d + (b ^ (a | c.lnot())) + x7 + 0x432aff97U, 10)
  c = d + rotl32(c + (a ^ (d | b.lnot())) + x14 + 0xab9423a7U, 15)
  b = c + rotl32(b + (d ^ (c | a.lnot())) + x5 + 0xfc93a039U, 21)
  a = b + rotl32(a + (c ^ (b | d.lnot())) + x12 + 0x655b59c3U, 6)
  d = a + rotl32(d + (b ^ (a | c.lnot())) + x3 + 0x8f0ccc92U, 10)
  c = d + rotl32(c + (a ^ (d | b.lnot())) + x10 + 0xffeff47dU, 15)
  b = c + rotl32(b + (d ^ (c | a.lnot())) + x1 + 0x85845dd1U, 21)
  a = b + rotl32(a + (c ^ (b | d.lnot())) + x8 + 0x6fa87e4fU, 6)
  d = a + rotl32(d + (b ^ (a | c.lnot())) + x15 + 0xfe2ce6e0U, 10)
  c = d + rotl32(c + (a ^ (d | b.lnot())) + x6 + 0xa3014314U, 15)
  b = c + rotl32(b + (d ^ (c | a.lnot())) + x13 + 0x4e0811a1U, 21)
  a = b + rotl32(a + (c ^ (b | d.lnot())) + x4 + 0xf7537e82U, 6)
  d = a + rotl32(d + (b ^ (a | c.lnot())) + x11 + 0xbd3af235U, 10)
  c = d + rotl32(c + (a ^ (d | b.lnot())) + x2 + 0x2ad7d2bbU, 15)
  b = c + rotl32(b + (d ^ (c | a.lnot())) + x9 + 0xeb86d391U, 21)

  self.a += a
  self.b += b
  self.c += c
  self.d += d
}

///|
fn State::compress_bytes_block(
  self : State,
  data : Bytes,
  offset : Int32,
) -> Unit {
  if (offset & 3) == 0 {
    // SAFETY: callers guarantee `offset >= 0` and `data.length() - offset >= 64`;
    // `(offset & 3) == 0` ensures 4-byte alignment for native C reads.
    self.compress_words(
      data.unsafe_read_uint32_le(offset),
      data.unsafe_read_uint32_le(offset + 4),
      data.unsafe_read_uint32_le(offset + 8),
      data.unsafe_read_uint32_le(offset + 12),
      data.unsafe_read_uint32_le(offset + 16),
      data.unsafe_read_uint32_le(offset + 20),
      data.unsafe_read_uint32_le(offset + 24),
      data.unsafe_read_uint32_le(offset + 28),
      data.unsafe_read_uint32_le(offset + 32),
      data.unsafe_read_uint32_le(offset + 36),
      data.unsafe_read_uint32_le(offset + 40),
      data.unsafe_read_uint32_le(offset + 44),
      data.unsafe_read_uint32_le(offset + 48),
      data.unsafe_read_uint32_le(offset + 52),
      data.unsafe_read_uint32_le(offset + 56),
      data.unsafe_read_uint32_le(offset + 60),
    )
  } else {
    // Unaligned view offset: read bytewise to avoid unaligned pointer loads on native C.
    self.compress_words(
      read_u32_le_bytes(data, offset),
      read_u32_le_bytes(data, offset + 4),
      read_u32_le_bytes(data, offset + 8),
      read_u32_le_bytes(data, offset + 12),
      read_u32_le_bytes(data, offset + 16),
      read_u32_le_bytes(data, offset + 20),
      read_u32_le_bytes(data, offset + 24),
      read_u32_le_bytes(data, offset + 28),
      read_u32_le_bytes(data, offset + 32),
      read_u32_le_bytes(data, offset + 36),
      read_u32_le_bytes(data, offset + 40),
      read_u32_le_bytes(data, offset + 44),
      read_u32_le_bytes(data, offset + 48),
      read_u32_le_bytes(data, offset + 52),
      read_u32_le_bytes(data, offset + 56),
      read_u32_le_bytes(data, offset + 60),
    )
  }
}

///|
fn State::compress_array_block(self : State, buf : FixedArray[Byte]) -> Unit {
  self.compress_words(
    read_u32_le_fixed(buf, 0),
    read_u32_le_fixed(buf, 4),
    read_u32_le_fixed(buf, 8),
    read_u32_le_fixed(buf, 12),
    read_u32_le_fixed(buf, 16),
    read_u32_le_fixed(buf, 20),
    read_u32_le_fixed(buf, 24),
    read_u32_le_fixed(buf, 28),
    read_u32_le_fixed(buf, 32),
    read_u32_le_fixed(buf, 36),
    read_u32_le_fixed(buf, 40),
    read_u32_le_fixed(buf, 44),
    read_u32_le_fixed(buf, 48),
    read_u32_le_fixed(buf, 52),
    read_u32_le_fixed(buf, 56),
    read_u32_le_fixed(buf, 60),
  )
}

///|
fn State::finalize_block(
  self : State,
  block : FixedArray[Byte],
  buf_len : Int32,
  total_len : UInt64,
) -> Bytes {
  // SAFETY: callers guarantee `buf_len` is in `0..<64`, `block.length() == 64`,
  // and `block[buf_len..<64]` is zeroed.
  block.unsafe_set(buf_len, b'\x80')
  if buf_len >= 56 {
    self.compress_array_block(block)
    block.fill(b'\x00')
  }
  // SAFETY: `block.length() == 64`, so bytes `56..<64` are in bounds and 8-byte aligned.
  block.unsafe_write_uint64_le(56, total_len << 3)
  self.compress_array_block(block)
  let out = FixedArray::make(DIGEST_SIZE, b'\x00')
  // SAFETY: `out.length() == 16`, so four 4-byte aligned writes at 0, 4, 8, 12 are in bounds.
  out.unsafe_write_uint32_le(0, self.a)
  out.unsafe_write_uint32_le(4, self.b)
  out.unsafe_write_uint32_le(8, self.c)
  out.unsafe_write_uint32_le(12, self.d)
  // SAFETY: `out` is freshly allocated and never mutated after this conversion.
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Incremental MD5 hash accumulator (RFC 1321).
///
/// MD5 is cryptographically broken and must not be used for security
/// applications. Use it only for legacy interoperability such as checksums,
/// ETags, Content-MD5, or UUIDv3.
///
/// Supports streaming inputs up to 2^61 - 1 bytes with exact 64-bit bit-length
/// encoding; longer messages wrap the encoded bit count modulo 2^64 per
/// RFC 1321 section 3.2.
struct Md5 {
  state : State
  buf : FixedArray[Byte]
  mut buf_len : Int32
  mut total_len : UInt64
}

///|
/// Create a fresh MD5 accumulator.
///
/// MD5 is cryptographically broken and should not be used for security
/// applications.
pub fn Md5::Md5() -> Md5 {
  {
    state: State::new(),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len: 0UL,
  }
}

///|
/// Fold `data` into the running MD5 digest.
pub fn Md5::update(self : Md5, data : BytesView) -> Unit {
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
/// Fold a single byte into the running MD5 digest.
pub fn Md5::update_byte(self : Md5, byte : Byte) -> Unit {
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
/// Return the 16-byte MD5 digest of everything fed so far. Non-destructive:
/// subsequent `update` calls continue the same hash.
pub fn Md5::finish(self : Md5) -> Bytes {
  let state = self.state.copy()
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  if self.buf_len > 0 {
    // SAFETY: `self.buf_len` is maintained in `0..<64`, and both `block` and
    // `self.buf` have length 64.
    FixedArray::unsafe_blit(block, 0, self.buf, 0, self.buf_len)
  }
  state.finalize_block(block, self.buf_len, self.total_len)
}

///|
/// Compute the 16-byte MD5 digest of `data` in one shot (RFC 1321).
///
/// MD5 is cryptographically broken and must not be used for security
/// applications. Use it only for legacy interoperability such as checksums,
/// ETags, Content-MD5, or UUIDv3.
pub fn sum(data : BytesView) -> Bytes {
  let state = State::new()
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
  state.finalize_block(block, rem, len.to_uint64())
}
