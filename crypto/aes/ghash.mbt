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
/// Precomputed 64-bit GHASH key `H = E_K(0^128)` and its bit-reversed forms
/// for table-free carryless multiplication (constant-time on 64-bit targets
/// `native`, `wasm`, `wasm-gc`; best-effort on `js` where `UInt64` lowers to
/// `BigInt`).
priv struct GhashKey {
  h_hi : UInt64
  h_lo : UInt64
  h_xor : UInt64
  hr_hi : UInt64
  hr_lo : UInt64
  hr_xor : UInt64
}

///|
/// Reverse the bit order of a 64-bit unsigned integer.
fn rev64(x : UInt64) -> UInt64 {
  let x = ((x & 0x5555_5555_5555_5555UL) << 1) |
    ((x >> 1) & 0x5555_5555_5555_5555UL)
  let x = ((x & 0x3333_3333_3333_3333UL) << 2) |
    ((x >> 2) & 0x3333_3333_3333_3333UL)
  let x = ((x & 0x0F0F_0F0F_0F0F_0F0FUL) << 4) |
    ((x >> 4) & 0x0F0F_0F0F_0F0F_0F0FUL)
  let x = ((x & 0x00FF_00FF_00FF_00FFUL) << 8) |
    ((x >> 8) & 0x00FF_00FF_00FF_00FFUL)
  let x = ((x & 0x0000_FFFF_0000_FFFFUL) << 16) |
    ((x >> 16) & 0x0000_FFFF_0000_FFFFUL)
  x.rotl(32)
}

///|
/// Table-free low 64 bits of the carryless product of `x` and `y`.
///
/// Spacing operand bits 4 apart ensures that partial sums in ordinary integer
/// multiplication stay <= 15 at every bit position below bit 60, preventing
/// carries from crossing into the next masked lane. Uses a fixed instruction
/// sequence with no secret-indexed lookups (operand-independent timing assumes
/// constant-time 64-bit integer multiplication on the target).
fn bmul64(x : UInt64, y : UInt64) -> UInt64 {
  let x0 = x & 0x1111_1111_1111_1111UL
  let x1 = x & 0x2222_2222_2222_2222UL
  let x2 = x & 0x4444_4444_4444_4444UL
  let x3 = x & 0x8888_8888_8888_8888UL
  let y0 = y & 0x1111_1111_1111_1111UL
  let y1 = y & 0x2222_2222_2222_2222UL
  let y2 = y & 0x4444_4444_4444_4444UL
  let y3 = y & 0x8888_8888_8888_8888UL
  let z0 = ((x0 * y0) ^ (x1 * y3) ^ (x2 * y2) ^ (x3 * y1)) &
    0x1111_1111_1111_1111UL
  let z1 = ((x0 * y1) ^ (x1 * y0) ^ (x2 * y3) ^ (x3 * y2)) &
    0x2222_2222_2222_2222UL
  let z2 = ((x0 * y2) ^ (x1 * y1) ^ (x2 * y0) ^ (x3 * y3)) &
    0x4444_4444_4444_4444UL
  let z3 = ((x0 * y3) ^ (x1 * y2) ^ (x2 * y1) ^ (x3 * y0)) &
    0x8888_8888_8888_8888UL
  z0 | z1 | z2 | z3
}

///|
/// Alignment-safe big-endian 64-bit load from `Bytes`.
fn read_u64_be_bytes(src : Bytes, offset : Int32) -> UInt64 {
  (src.unsafe_get(offset).to_uint64() << 56) |
  (src.unsafe_get(offset + 1).to_uint64() << 48) |
  (src.unsafe_get(offset + 2).to_uint64() << 40) |
  (src.unsafe_get(offset + 3).to_uint64() << 32) |
  (src.unsafe_get(offset + 4).to_uint64() << 24) |
  (src.unsafe_get(offset + 5).to_uint64() << 16) |
  (src.unsafe_get(offset + 6).to_uint64() << 8) |
  src.unsafe_get(offset + 7).to_uint64()
}

///|
/// Alignment-safe big-endian 64-bit load from `FixedArray[Byte]`.
fn read_u64_be_fixed(src : FixedArray[Byte], offset : Int32) -> UInt64 {
  (src.unsafe_get(offset).to_uint64() << 56) |
  (src.unsafe_get(offset + 1).to_uint64() << 48) |
  (src.unsafe_get(offset + 2).to_uint64() << 40) |
  (src.unsafe_get(offset + 3).to_uint64() << 32) |
  (src.unsafe_get(offset + 4).to_uint64() << 24) |
  (src.unsafe_get(offset + 5).to_uint64() << 16) |
  (src.unsafe_get(offset + 6).to_uint64() << 8) |
  src.unsafe_get(offset + 7).to_uint64()
}

///|
/// Alignment-safe big-endian 64-bit store to `FixedArray[Byte]`.
fn write_u64_be_fixed(
  dst : FixedArray[Byte],
  offset : Int32,
  v : UInt64,
) -> Unit {
  dst.unsafe_set(offset, (v >> 56).to_byte())
  dst.unsafe_set(offset + 1, (v >> 48).to_byte())
  dst.unsafe_set(offset + 2, (v >> 40).to_byte())
  dst.unsafe_set(offset + 3, (v >> 32).to_byte())
  dst.unsafe_set(offset + 4, (v >> 24).to_byte())
  dst.unsafe_set(offset + 5, (v >> 16).to_byte())
  dst.unsafe_set(offset + 6, (v >> 8).to_byte())
  dst.unsafe_set(offset + 7, v.to_byte())
}

///|
fn GhashKey::new(h : FixedArray[Byte]) -> GhashKey {
  let h_hi = read_u64_be_fixed(h, 0)
  let h_lo = read_u64_be_fixed(h, 8)
  let h_xor = h_hi ^ h_lo
  let hr_hi = rev64(h_hi)
  let hr_lo = rev64(h_lo)
  let hr_xor = hr_hi ^ hr_lo
  { h_hi, h_lo, h_xor, hr_hi, hr_lo, hr_xor, }
}

///|
/// Multiply `(y_hi, y_lo)` by `H` in GF(2^128) modulo `x^128 + x^7 + x^2 + x + 1`
/// using NIST SP 800-38D bit-reflected representation.
#warnings("-invalid_attribute")
#hint_return_multi_value
fn GhashKey::mul(
  self : GhashKey,
  y_hi : UInt64,
  y_lo : UInt64,
) -> (UInt64, UInt64) {
  let u0 = rev64(y_hi)
  let u1 = rev64(y_lo)
  let u2 = u0 ^ u1
  let y2 = y_hi ^ y_lo

  let z0_s = bmul64(u0, self.hr_hi)
  let z2_s = bmul64(u1, self.hr_lo)
  let zm_s = bmul64(u2, self.hr_xor)

  let a_hr = bmul64(y_hi, self.h_hi)
  let b_hr = bmul64(y_lo, self.h_lo)
  let c_hr = bmul64(y2, self.h_xor)

  let zw0 = rev64(z0_s)
  let zw1 = rev64(z0_s ^ z2_s ^ zm_s) ^ (a_hr << 1)
  let zw2 = rev64(z2_s) ^ ((a_hr ^ b_hr ^ c_hr) << 1)
  let zw3 = b_hr << 1

  let zw1 = zw1 ^ zw3 ^ (zw3 >> 1) ^ (zw3 >> 2) ^ (zw3 >> 7)
  let zw2 = zw2 ^ (zw3 << 63) ^ (zw3 << 62) ^ (zw3 << 57)

  let out_hi = zw0 ^ zw2 ^ (zw2 >> 1) ^ (zw2 >> 2) ^ (zw2 >> 7)
  let out_lo = zw1 ^ (zw2 << 63) ^ (zw2 << 62) ^ (zw2 << 57)
  (out_hi, out_lo)
}

///|
#warnings("-invalid_attribute")
#hint_return_multi_value
fn GhashKey::update_view(
  self : GhashKey,
  y_hi : UInt64,
  y_lo : UInt64,
  data : BytesView,
) -> (UInt64, UInt64) {
  let src = data.data()
  let mut offset = data.start_offset()
  let end = offset + data.length()
  let mut hi = y_hi
  let mut lo = y_lo
  while end - offset >= BLOCK_SIZE {
    hi = hi ^ read_u64_be_bytes(src, offset)
    lo = lo ^ read_u64_be_bytes(src, offset + 8)
    let (next_hi, next_lo) = self.mul(hi, lo)
    hi = next_hi
    lo = next_lo
    offset += BLOCK_SIZE
  }
  let rem = end - offset
  if rem > 0 {
    let tail = FixedArray::make(BLOCK_SIZE, b'\x00')
    tail.blit_from_bytes(0, src, offset, rem)
    hi = hi ^ read_u64_be_fixed(tail, 0)
    lo = lo ^ read_u64_be_fixed(tail, 8)
    let (next_hi, next_lo) = self.mul(hi, lo)
    hi = next_hi
    lo = next_lo
  }
  (hi, lo)
}

///|
#warnings("-invalid_attribute")
#hint_return_multi_value
fn GhashKey::update_fixed(
  self : GhashKey,
  y_hi : UInt64,
  y_lo : UInt64,
  src : FixedArray[Byte],
  len : Int32,
) -> (UInt64, UInt64) {
  let mut offset = 0
  let mut hi = y_hi
  let mut lo = y_lo
  while len - offset >= BLOCK_SIZE {
    hi = hi ^ read_u64_be_fixed(src, offset)
    lo = lo ^ read_u64_be_fixed(src, offset + 8)
    let (next_hi, next_lo) = self.mul(hi, lo)
    hi = next_hi
    lo = next_lo
    offset += BLOCK_SIZE
  }
  let rem = len - offset
  if rem > 0 {
    let tail = FixedArray::make(BLOCK_SIZE, b'\x00')
    src.blit_to(tail, len=rem, src_offset=offset, dst_offset=0)
    hi = hi ^ read_u64_be_fixed(tail, 0)
    lo = lo ^ read_u64_be_fixed(tail, 8)
    let (next_hi, next_lo) = self.mul(hi, lo)
    hi = next_hi
    lo = next_lo
  }
  (hi, lo)
}

///|
/// Compute `GHASH(aad, ct_fixed[0..ct_len]) ^ tag_mask` and write the 16-byte
/// tag into `dst[dst_offset .. dst_offset + 16]`.
fn GhashKey::tag_from_fixed(
  self : GhashKey,
  aad : BytesView,
  ct : FixedArray[Byte],
  ct_len : Int32,
  tag_mask : FixedArray[Byte],
  dst : FixedArray[Byte],
  dst_offset : Int32,
) -> Unit {
  let (hi, lo) = self.update_view(0UL, 0UL, aad)
  let (hi, lo) = self.update_fixed(hi, lo, ct, ct_len)
  let aad_bits = aad.length().to_uint64() << 3
  let ct_bits = ct_len.to_uint64() << 3
  let (hi, lo) = self.mul(hi ^ aad_bits, lo ^ ct_bits)
  write_u64_be_fixed(dst, dst_offset, hi ^ read_u64_be_fixed(tag_mask, 0))
  write_u64_be_fixed(dst, dst_offset + 8, lo ^ read_u64_be_fixed(tag_mask, 8))
}

///|
/// Compute `GHASH(aad, ct_view) ^ tag_mask` and write the 16-byte tag into
/// `dst[0..16]`.
fn GhashKey::tag_from_view(
  self : GhashKey,
  aad : BytesView,
  ct : BytesView,
  tag_mask : FixedArray[Byte],
  dst : FixedArray[Byte],
) -> Unit {
  let (hi, lo) = self.update_view(0UL, 0UL, aad)
  let (hi, lo) = self.update_view(hi, lo, ct)
  let aad_bits = aad.length().to_uint64() << 3
  let ct_bits = ct.length().to_uint64() << 3
  let (hi, lo) = self.mul(hi ^ aad_bits, lo ^ ct_bits)
  write_u64_be_fixed(dst, 0, hi ^ read_u64_be_fixed(tag_mask, 0))
  write_u64_be_fixed(dst, 8, lo ^ read_u64_be_fixed(tag_mask, 8))
}
