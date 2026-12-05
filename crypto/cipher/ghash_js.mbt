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
/// Precomputed 32-bit GHASH key `H = E_K(0^128)` and its bit-reversed forms
/// for the JS backend. Uses only fixed-width 32-bit `UInt32` (`Math.imul` and
/// bitwise operations) so GHASH never touches variable-time JS `BigInt`.
priv struct GhashKey {
  h0 : UInt32
  h1 : UInt32
  h2 : UInt32
  h3 : UInt32
  hr0 : UInt32
  hr1 : UInt32
  hr2 : UInt32
  hr3 : UInt32
}

///|
/// Reverse the bit order of a 32-bit unsigned integer.
fn rev32(x : UInt32) -> UInt32 {
  let x = ((x & 0x5555_5555U) << 1) | ((x >> 1) & 0x5555_5555U)
  let x = ((x & 0x3333_3333U) << 2) | ((x >> 2) & 0x3333_3333U)
  let x = ((x & 0x0F0F_0F0FU) << 4) | ((x >> 4) & 0x0F0F_0F0FU)
  let x = ((x & 0x00FF_00FFU) << 8) | ((x >> 8) & 0x00FF_00FFU)
  (x << 16) | (x >> 16)
}

///|
/// Low 32 bits of the carryless product of `x` and `y` using only 32-bit
/// integer multiplication (`Math.imul` on JS), with no lookup tables.
fn bmul32(x : UInt32, y : UInt32) -> UInt32 {
  let x0 = x & 0x1111_1111U
  let x1 = x & 0x2222_2222U
  let x2 = x & 0x4444_4444U
  let x3 = x & 0x8888_8888U
  let y0 = y & 0x1111_1111U
  let y1 = y & 0x2222_2222U
  let y2 = y & 0x4444_4444U
  let y3 = y & 0x8888_8888U
  let z0 = ((x0 * y0) ^ (x1 * y3) ^ (x2 * y2) ^ (x3 * y1)) & 0x1111_1111U
  let z1 = ((x0 * y1) ^ (x1 * y0) ^ (x2 * y3) ^ (x3 * y2)) & 0x2222_2222U
  let z2 = ((x0 * y2) ^ (x1 * y1) ^ (x2 * y0) ^ (x3 * y3)) & 0x4444_4444U
  let z3 = ((x0 * y3) ^ (x1 * y2) ^ (x2 * y1) ^ (x3 * y0)) & 0x8888_8888U
  z0 | z1 | z2 | z3
}

///|
/// Carryless 64x64 -> 128-bit product returning 4 bit-reflected `UInt32` words.
fn clmul64_br(
  a0_br : UInt32,
  a1_br : UInt32,
  a0_s : UInt32,
  a1_s : UInt32,
  b0_br : UInt32,
  b1_br : UInt32,
  b0_s : UInt32,
  b1_s : UInt32,
) -> (UInt32, UInt32, UInt32, UInt32) {
  let a2_br = a0_br ^ a1_br
  let a2_s = a0_s ^ a1_s
  let b2_br = b0_br ^ b1_br
  let b2_s = b0_s ^ b1_s
  let p0_s = bmul32(a0_s, b0_s)
  let p2_s = bmul32(a1_s, b1_s)
  let pm_s = bmul32(a2_s, b2_s)
  let p0_h = bmul32(a0_br, b0_br) << 1
  let p2_h = bmul32(a1_br, b1_br) << 1
  let pm_h = bmul32(a2_br, b2_br) << 1
  let w0 = rev32(p0_s)
  let w1 = rev32(p0_s ^ p2_s ^ pm_s) ^ p0_h
  let w2 = rev32(p2_s) ^ (p0_h ^ p2_h ^ pm_h)
  let w3 = p2_h
  (w0, w1, w2, w3)
}

///|
fn read_u32_be_bytes(src : Bytes, offset : Int32) -> UInt32 {
  (src.unsafe_get(offset).to_uint() << 24) |
  (src.unsafe_get(offset + 1).to_uint() << 16) |
  (src.unsafe_get(offset + 2).to_uint() << 8) |
  src.unsafe_get(offset + 3).to_uint()
}

///|
fn read_u32_be_fixed(src : FixedArray[Byte], offset : Int32) -> UInt32 {
  (src.unsafe_get(offset).to_uint() << 24) |
  (src.unsafe_get(offset + 1).to_uint() << 16) |
  (src.unsafe_get(offset + 2).to_uint() << 8) |
  src.unsafe_get(offset + 3).to_uint()
}

///|
fn GhashKey::new(h : FixedArray[Byte]) -> GhashKey {
  let h0 = read_u32_be_fixed(h, 0)
  let h1 = read_u32_be_fixed(h, 4)
  let h2 = read_u32_be_fixed(h, 8)
  let h3 = read_u32_be_fixed(h, 12)
  {
    h0,
    h1,
    h2,
    h3,
    hr0: rev32(h0),
    hr1: rev32(h1),
    hr2: rev32(h2),
    hr3: rev32(h3),
  }
}

///|
/// Multiply `(y0, y1, y2, y3)` by `H` in GF(2^128) modulo
/// `x^128 + x^7 + x^2 + x + 1` using NIST SP 800-38D bit-reflected order.
fn GhashKey::mul(
  self : GhashKey,
  y0 : UInt32,
  y1 : UInt32,
  y2 : UInt32,
  y3 : UInt32,
) -> (UInt32, UInt32, UInt32, UInt32) {
  let u0 = rev32(y0)
  let u1 = rev32(y1)
  let u2 = rev32(y2)
  let u3 = rev32(y3)

  let (a0, a1, a2, a3) = clmul64_br(
    y0,
    y1,
    u0,
    u1,
    self.h0,
    self.h1,
    self.hr0,
    self.hr1,
  )
  let (b0, b1, b2, b3) = clmul64_br(
    y2,
    y3,
    u2,
    u3,
    self.h2,
    self.h3,
    self.hr2,
    self.hr3,
  )
  let (c0, c1, c2, c3) = clmul64_br(
    y0 ^ y2,
    y1 ^ y3,
    u0 ^ u2,
    u1 ^ u3,
    self.h0 ^ self.h2,
    self.h1 ^ self.h3,
    self.hr0 ^ self.hr2,
    self.hr1 ^ self.hr3,
  )

  let zw0 = a0
  let zw1 = a1
  let zw2 = a2 ^ a0 ^ b0 ^ c0
  let zw3 = a3 ^ a1 ^ b1 ^ c1
  let zw4 = b0 ^ a2 ^ b2 ^ c2
  let zw5 = b1 ^ a3 ^ b3 ^ c3
  let zw6 = b2
  let zw7 = b3

  let zw3 = zw3 ^ zw7 ^ (zw7 >> 1) ^ (zw7 >> 2) ^ (zw7 >> 7)
  let zw4 = zw4 ^ (zw7 << 31) ^ (zw7 << 30) ^ (zw7 << 25)

  let zw2 = zw2 ^ zw6 ^ (zw6 >> 1) ^ (zw6 >> 2) ^ (zw6 >> 7)
  let zw3 = zw3 ^ (zw6 << 31) ^ (zw6 << 30) ^ (zw6 << 25)

  let zw1 = zw1 ^ zw5 ^ (zw5 >> 1) ^ (zw5 >> 2) ^ (zw5 >> 7)
  let zw2 = zw2 ^ (zw5 << 31) ^ (zw5 << 30) ^ (zw5 << 25)

  let out0 = zw0 ^ zw4 ^ (zw4 >> 1) ^ (zw4 >> 2) ^ (zw4 >> 7)
  let out1 = zw1 ^ (zw4 << 31) ^ (zw4 << 30) ^ (zw4 << 25)
  (out0, out1, zw2, zw3)
}

///|
fn GhashKey::update_view(
  self : GhashKey,
  y0 : UInt32,
  y1 : UInt32,
  y2 : UInt32,
  y3 : UInt32,
  data : BytesView,
) -> (UInt32, UInt32, UInt32, UInt32) {
  let src = data.data()
  let mut offset = data.start_offset()
  let end = offset + data.length()
  let mut w0 = y0
  let mut w1 = y1
  let mut w2 = y2
  let mut w3 = y3
  while end - offset >= GCM_BLOCK_SIZE {
    let (n0, n1, n2, n3) = self.mul(
      w0 ^ read_u32_be_bytes(src, offset),
      w1 ^ read_u32_be_bytes(src, offset + 4),
      w2 ^ read_u32_be_bytes(src, offset + 8),
      w3 ^ read_u32_be_bytes(src, offset + 12),
    )
    w0 = n0
    w1 = n1
    w2 = n2
    w3 = n3
    offset += GCM_BLOCK_SIZE
  }
  let rem = end - offset
  if rem > 0 {
    let tail = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
    tail.blit_from_bytes(0, src, offset, rem)
    let (n0, n1, n2, n3) = self.mul(
      w0 ^ read_u32_be_fixed(tail, 0),
      w1 ^ read_u32_be_fixed(tail, 4),
      w2 ^ read_u32_be_fixed(tail, 8),
      w3 ^ read_u32_be_fixed(tail, 12),
    )
    w0 = n0
    w1 = n1
    w2 = n2
    w3 = n3
  }
  (w0, w1, w2, w3)
}

///|
fn GhashKey::update_fixed(
  self : GhashKey,
  y0 : UInt32,
  y1 : UInt32,
  y2 : UInt32,
  y3 : UInt32,
  src : FixedArray[Byte],
  len : Int32,
) -> (UInt32, UInt32, UInt32, UInt32) {
  let mut offset = 0
  let mut w0 = y0
  let mut w1 = y1
  let mut w2 = y2
  let mut w3 = y3
  while len - offset >= GCM_BLOCK_SIZE {
    let (n0, n1, n2, n3) = self.mul(
      w0 ^ read_u32_be_fixed(src, offset),
      w1 ^ read_u32_be_fixed(src, offset + 4),
      w2 ^ read_u32_be_fixed(src, offset + 8),
      w3 ^ read_u32_be_fixed(src, offset + 12),
    )
    w0 = n0
    w1 = n1
    w2 = n2
    w3 = n3
    offset += GCM_BLOCK_SIZE
  }
  let rem = len - offset
  if rem > 0 {
    let tail = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
    src.blit_to(tail, len=rem, src_offset=offset, dst_offset=0)
    let (n0, n1, n2, n3) = self.mul(
      w0 ^ read_u32_be_fixed(tail, 0),
      w1 ^ read_u32_be_fixed(tail, 4),
      w2 ^ read_u32_be_fixed(tail, 8),
      w3 ^ read_u32_be_fixed(tail, 12),
    )
    w0 = n0
    w1 = n1
    w2 = n2
    w3 = n3
  }
  (w0, w1, w2, w3)
}

///|
/// Split a non-negative byte length into the big-endian `(hi, lo)` 32-bit
/// words of its 64-bit bit length (`byte_len * 8`).
fn encode_bit_len_u32(byte_len : Int32) -> (UInt32, UInt32) {
  let u = byte_len.reinterpret_as_uint()
  (u >> 29, u << 3)
}

///|
fn GhashKey::tag_from_fixed(
  self : GhashKey,
  aad : BytesView,
  ct : FixedArray[Byte],
  ct_len : Int32,
  tag_mask : FixedArray[Byte],
  dst : FixedArray[Byte],
  dst_offset : Int32,
) -> Unit {
  let (w0, w1, w2, w3) = self.update_view(0U, 0U, 0U, 0U, aad)
  let (w0, w1, w2, w3) = self.update_fixed(w0, w1, w2, w3, ct, ct_len)
  let (aad_hi, aad_lo) = encode_bit_len_u32(aad.length())
  let (ct_hi, ct_lo) = encode_bit_len_u32(ct_len)
  let (w0, w1, w2, w3) = self.mul(
    w0 ^ aad_hi,
    w1 ^ aad_lo,
    w2 ^ ct_hi,
    w3 ^ ct_lo,
  )
  write_u32_be_fixed(dst, dst_offset, w0 ^ read_u32_be_fixed(tag_mask, 0))
  write_u32_be_fixed(dst, dst_offset + 4, w1 ^ read_u32_be_fixed(tag_mask, 4))
  write_u32_be_fixed(dst, dst_offset + 8, w2 ^ read_u32_be_fixed(tag_mask, 8))
  write_u32_be_fixed(dst, dst_offset + 12, w3 ^ read_u32_be_fixed(tag_mask, 12))
}

///|
fn GhashKey::tag_from_view(
  self : GhashKey,
  aad : BytesView,
  ct : BytesView,
  tag_mask : FixedArray[Byte],
  dst : FixedArray[Byte],
) -> Unit {
  let (w0, w1, w2, w3) = self.update_view(0U, 0U, 0U, 0U, aad)
  let (w0, w1, w2, w3) = self.update_view(w0, w1, w2, w3, ct)
  let (aad_hi, aad_lo) = encode_bit_len_u32(aad.length())
  let (ct_hi, ct_lo) = encode_bit_len_u32(ct.length())
  let (w0, w1, w2, w3) = self.mul(
    w0 ^ aad_hi,
    w1 ^ aad_lo,
    w2 ^ ct_hi,
    w3 ^ ct_lo,
  )
  write_u32_be_fixed(dst, 0, w0 ^ read_u32_be_fixed(tag_mask, 0))
  write_u32_be_fixed(dst, 4, w1 ^ read_u32_be_fixed(tag_mask, 4))
  write_u32_be_fixed(dst, 8, w2 ^ read_u32_be_fixed(tag_mask, 8))
  write_u32_be_fixed(dst, 12, w3 ^ read_u32_be_fixed(tag_mask, 12))
}
