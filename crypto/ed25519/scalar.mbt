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
/// Prime group order L = 2^252 + 27742317777372353535851937790883648493
/// in 16 little-endian 16-bit limbs.
let scalar_l : ReadOnlyArray[UInt32] = [
  0xD3EDU, 0x5CF5U, 0x631AU, 0x5812U, 0x9CD6U, 0xA2F7U, 0xF9DEU, 0x14DEU, 0x0000U,
  0x0000U, 0x0000U, 0x0000U, 0x0000U, 0x0000U, 0x0000U, 0x1000U,
]

///|
/// L - 1 in 32 little-endian bytes, for canonical scalar checks (`s < L`).
let scalar_l_minus_one_bytes : ReadOnlyArray[Int32] = [
  0xEC, 0xD3, 0xF5, 0x5C, 0x1A, 0x63, 0x12, 0x58, 0xD6, 0x9C, 0xF7, 0xA2, 0xDE, 0xF9,
  0xDE, 0x14, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x10,
]

///|
/// -L^(-1) mod 2^16 for radix-2^16 CIOS Montgomery reduction.
const SCALAR_L_INV : UInt32 = 0x7E1BU

///|
/// R^2 mod L where R = 2^256, in 16 little-endian 16-bit limbs.
let scalar_r2 : ReadOnlyArray[UInt32] = [
  0x0F01U, 0x449CU, 0x11E3U, 0xA406U, 0x9347U, 0x6885U, 0x1BA7U, 0xD00EU, 0xBE65U,
  0x17F5U, 0x73D2U, 0xCEECU, 0x9A3DU, 0x7C30U, 0x411BU, 0x0399U,
]

///|
/// (2^168 * R) mod L, in 16 little-endian 16-bit limbs.
let scalar_c168 : ReadOnlyArray[UInt32] = [
  0x4798U, 0xEAC7U, 0xB432U, 0x5B8AU, 0xD5D7U, 0xDE59U, 0xDDD6U, 0x38AFU, 0x1B7CU,
  0x9941U, 0x31B3U, 0xA2C1U, 0x5A30U, 0xD9CEU, 0x9A7EU, 0x0632U,
]

///|
/// (2^336 * R) mod L, in 16 little-endian 16-bit limbs.
let scalar_c336 : ReadOnlyArray[UInt32] = [
  0xECC5U, 0x2B35U, 0x108EU, 0xBD3DU, 0xC90BU, 0xBDF9U, 0x3718U, 0x5C3AU, 0xF2EEU,
  0x31B4U, 0x97A3U, 0x63AAU, 0xCB5CU, 0xBE65U, 0x17F5U, 0x03D2U,
]

///|
/// Constant-time conditional subtraction: given `t` in `[0, 2*L)`, returns
/// `t mod L` in 16 little-endian 16-bit limbs.
fn sc_cond_sub_l(t : FixedArray[UInt32]) -> FixedArray[UInt32] {
  let diff = FixedArray::make(16, 0U)
  let mut borrow = 0
  for i = 0; i < 16; i = i + 1 {
    let d = t[i].reinterpret_as_int() -
      scalar_l[i].reinterpret_as_int() -
      borrow
    diff[i] = (d & 0xFFFF).reinterpret_as_uint()
    borrow = (d >> 31) & 1
  }
  // If borrow == 0 then t >= L, so select diff; if borrow == 1 then t < L, keep t.
  let use_diff = borrow ^ 1
  let mask = @subtle.constant_time_select(use_diff, -1, 0).reinterpret_as_uint()
  let out = FixedArray::make(16, 0U)
  for i = 0; i < 16; i = i + 1 {
    out[i] = t[i] ^ (mask & (diff[i] ^ t[i]))
  }
  out
}

///|
/// Constant-time CIOS Montgomery multiplication: returns `a * b * 2^(-256) mod L`
/// for `a, b < L` (16 little-endian 16-bit limbs).
fn sc_mont_mul(
  a : FixedArray[UInt32],
  b : ReadOnlyArray[UInt32],
) -> FixedArray[UInt32] {
  let t = FixedArray::make(17, 0U)
  for i = 0; i < 16; i = i + 1 {
    let ai = a[i]
    let mut carry = 0U
    for j = 0; j < 16; j = j + 1 {
      let u = t[j] + ai * b[j] + carry
      t[j] = u & 0xFFFFU
      carry = u >> 16
    }
    t[16] = t[16] + carry
    let m = (t[0] * SCALAR_L_INV) & 0xFFFFU
    let mut carry2 = (t[0] + m * scalar_l[0]) >> 16
    for j = 1; j < 16; j = j + 1 {
      let u = t[j] + m * scalar_l[j] + carry2
      t[j - 1] = u & 0xFFFFU
      carry2 = u >> 16
    }
    let u = t[16] + carry2
    t[15] = u & 0xFFFFU
    t[16] = u >> 16
  }
  sc_cond_sub_l(t)
}

///|
/// Constant-time CIOS Montgomery multiplication when both operands are `FixedArray`.
fn sc_mont_mul_fixed(
  a : FixedArray[UInt32],
  b : FixedArray[UInt32],
) -> FixedArray[UInt32] {
  let t = FixedArray::make(17, 0U)
  for i = 0; i < 16; i = i + 1 {
    let ai = a[i]
    let mut carry = 0U
    for j = 0; j < 16; j = j + 1 {
      let u = t[j] + ai * b[j] + carry
      t[j] = u & 0xFFFFU
      carry = u >> 16
    }
    t[16] = t[16] + carry
    let m = (t[0] * SCALAR_L_INV) & 0xFFFFU
    let mut carry2 = (t[0] + m * scalar_l[0]) >> 16
    for j = 1; j < 16; j = j + 1 {
      let u = t[j] + m * scalar_l[j] + carry2
      t[j - 1] = u & 0xFFFFU
      carry2 = u >> 16
    }
    let u = t[16] + carry2
    t[15] = u & 0xFFFFU
    t[16] = u >> 16
  }
  sc_cond_sub_l(t)
}

///|
/// Constant-time modular addition `(a + b) mod L` for `a, b < L`.
fn sc_add(a : FixedArray[UInt32], b : FixedArray[UInt32]) -> FixedArray[UInt32] {
  let sum = FixedArray::make(16, 0U)
  let mut carry = 0U
  for i = 0; i < 16; i = i + 1 {
    let u = a[i] + b[i] + carry
    sum[i] = u & 0xFFFFU
    carry = u >> 16
  }
  // Since a, b < L < 2^253, a + b < 2*L < 2^254 so carry == 0 always.
  sc_cond_sub_l(sum)
}

///|
/// Load up to 32 little-endian bytes into 16 16-bit limbs.
fn sc_limbs_from_short_bytes(src : BytesView) -> FixedArray[UInt32] {
  let out = FixedArray::make(16, 0U)
  let len = src.length()
  for i = 0; i < len; i = i + 1 {
    let limb = i >> 1
    let shift = (i & 1) << 3
    out[limb] = out[limb] | (src[i].to_uint() << shift)
  }
  out
}

///|
/// Encode 16 canonical 16-bit limbs (`< L`) into 32 little-endian bytes.
fn sc_bytes_from_limbs(limbs : FixedArray[UInt32]) -> FixedArray[Byte] {
  let out = FixedArray::make(32, b'\x00')
  for i = 0; i < 16; i = i + 1 {
    out[2 * i] = (limbs[i] & 0xFFU).to_byte()
    out[2 * i + 1] = ((limbs[i] >> 8) & 0xFFU).to_byte()
  }
  out
}

///|
/// Reduce a 64-byte little-endian integer modulo L in constant time, returning
/// the canonical 32-byte little-endian scalar `< L`.
fn sc_reduce(src : BytesView) -> FixedArray[Byte] {
  // Split 512-bit x into x0 (168b) + x1 (168b)*2^168 + x2 (176b)*2^336.
  // Each chunk is < 2^176 < L.
  let x0 = sc_limbs_from_short_bytes(src[0:21])
  let x1 = sc_limbs_from_short_bytes(src[21:42])
  let x2 = sc_limbs_from_short_bytes(src[42:64])
  let t1 = sc_mont_mul(x1, scalar_c168)
  let t2 = sc_mont_mul(x2, scalar_c336)
  let res = sc_add(sc_add(x0, t1), t2)
  sc_bytes_from_limbs(res)
}

///|
/// Apply RFC 8032 §5.1.5 clamping to the 32-byte first half of `SHA-512(seed)`
/// and reduce modulo L in constant time.
fn sc_from_clamped(src : BytesView) -> FixedArray[Byte] {
  let wide = FixedArray::make(64, b'\x00')
  for i = 0; i < 32; i = i + 1 {
    wide[i] = src[i]
  }
  wide[0] = (wide[0].to_int() & 248).to_byte()
  wide[31] = ((wide[31].to_int() & 63) | 64).to_byte()
  sc_reduce(wide.unsafe_reinterpret_as_bytes())
}

///|
/// Compute `(a * b + c) mod L` in constant time for canonical 32-byte scalars
/// `a, b, c < L`, returning the canonical 32-byte little-endian encoding.
fn sc_muladd(a : BytesView, b : BytesView, c : BytesView) -> FixedArray[Byte] {
  let al = sc_limbs_from_short_bytes(a)
  let bl = sc_limbs_from_short_bytes(b)
  let cl = sc_limbs_from_short_bytes(c)
  let ab_mont = sc_mont_mul_fixed(al, bl)
  let ab = sc_mont_mul(ab_mont, scalar_r2)
  let res = sc_add(ab, cl)
  sc_bytes_from_limbs(res)
}

///|
/// Return `true` iff `s` is a 32-byte canonical little-endian scalar `< L`.
fn sc_is_canonical(s : BytesView) -> Bool {
  if s.length() != 32 {
    return false
  }
  // Constant-time subtraction (L - 1) - s; s < L iff final borrow == 0.
  let mut borrow = 0
  for i = 0; i < 32; i = i + 1 {
    let diff = scalar_l_minus_one_bytes[i] - s[i].to_int() - borrow
    borrow = (diff >> 31) & 1
  }
  borrow == 0
}

///|
/// Convert a canonical 32-byte little-endian scalar (`< L < 2^253`) into 64
/// signed radix-16 digits in `[-8, 8]` in constant time (branchless).
fn sc_signed_radix16(s : BytesView) -> FixedArray[Int32] {
  let digits = FixedArray::make(64, 0)
  for i = 0; i < 32; i = i + 1 {
    let b = s[i].to_int()
    digits[2 * i] = b & 15
    digits[2 * i + 1] = (b >> 4) & 15
  }
  for i = 0; i < 63; i = i + 1 {
    let carry = (digits[i] + 8) >> 4
    digits[i] = digits[i] - (carry << 4)
    digits[i + 1] = digits[i + 1] + carry
  }
  digits
}

///|
/// Compute the width-`w` (`2 <= w <= 8`) non-adjacent form of a canonical
/// 32-byte little-endian scalar (`< L`). Variable-time (for verification only).
fn sc_naf(s : BytesView, w : Int32) -> FixedArray[Int32] {
  let naf = FixedArray::make(256, 0)
  let words = FixedArray::make(9, 0U)
  for i = 0; i < 8; i = i + 1 {
    let off = i * 4
    words[i] = s[off].to_uint() |
      (s[off + 1].to_uint() << 8) |
      (s[off + 2].to_uint() << 16) |
      (s[off + 3].to_uint() << 24)
  }
  let width = 1 << w
  let half_width = width >> 1
  let window_mask = (width - 1).reinterpret_as_uint()
  let mut pos = 0
  let mut carry = 0
  while pos < 256 {
    let idx = pos >> 5
    let bit = pos & 31
    let bit_buf = if bit <= 32 - w {
      words[idx] >> bit
    } else {
      (words[idx] >> bit) | (words[idx + 1] << (32 - bit))
    }
    let window = carry + (bit_buf & window_mask).reinterpret_as_int()
    if (window & 1) == 0 {
      pos = pos + 1
      continue
    }
    if window < half_width {
      carry = 0
      naf[pos] = window
    } else {
      carry = 1
      naf[pos] = window - width
    }
    pos = pos + w
  }
  naf
}
