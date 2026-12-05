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
/// Edwards25519 curve constant `d = -121665 / 121666 mod p`.
let fe_d : FieldElement = FieldElement::from_bytes_unchecked(
  b"\xa3\x78\x59\x13\xca\x4d\xeb\x75\xab\xd8\x41\x41\x4d\x0a\x70\x00\x98\xe8\x79\x77\x79\x40\xc7\x8c\x73\xfe\x6f\x2b\xee\x6c\x03\x52",
)

///|
/// `2 * d mod p`.
let fe_d2 : FieldElement = {
  let out = FieldElement::zero()
  out.set_add(fe_d, fe_d)
  out
}

///|
/// Principal square root of -1 modulo `p = 2^255 - 19`, `2^((p - 1) / 4) mod p`.
let fe_sqrt_m1 : FieldElement = FieldElement::from_bytes_unchecked(
  b"\xb0\xa0\x0e\x4a\x27\x1b\xee\xc4\x78\xe4\x2f\xad\x06\x18\x43\x2f\xa7\xd7\xfb\x3d\x99\x00\x4d\x2b\x0b\xdf\xc1\x4f\x80\x24\x83\x2b",
)

///|
/// Decode a 32-byte little-endian canonical field element `< p = 2^255 - 19`
/// (bit 255 is ignored because it carries the Edwards point sign bit).
/// Returns `None` if `src.length() != 32` or if the 255-bit integer is `>= p`.
fn FieldElement::from_bytes_canonical(src : BytesView) -> FieldElement? {
  if src.length() != 32 {
    return None
  }
  let b31 = src[31].to_int() & 0x7F
  let mut high_diff = b31 ^ 0x7F
  for i = 1; i < 31; i = i + 1 {
    high_diff = high_diff | (src[i].to_int() ^ 0xFF)
  }
  // p = 2^255 - 19 = [0xed, 0xff, ..., 0xff, 0x7f] in little-endian.
  if high_diff == 0 && src[0].to_int() >= 0xED {
    return None
  }
  Some(FieldElement::from_bytes_unchecked(src))
}

///|
/// Return `1` if `self` is negative (LSB of canonical encoding is 1), else `0`.
fn FieldElement::is_negative(self : FieldElement) -> Int32 {
  let out = FixedArray::make(32, b'\x00')
  self.write_bytes(out)
  out[0].to_int() & 1
}

///|
/// Return `1` if `self == 0 (mod p)`, else `0`, in constant time.
fn FieldElement::is_zero(self : FieldElement) -> Int32 {
  let out = FixedArray::make(32, b'\x00')
  self.write_bytes(out)
  let mut acc = 0
  for i = 0; i < 32; i = i + 1 {
    acc = acc | out[i].to_int()
  }
  @subtle.constant_time_eq(acc, 0)
}

///|
/// Return `1` if `self == other (mod p)`, else `0`, in constant time.
fn FieldElement::equal(self : FieldElement, other : FieldElement) -> Int32 {
  let a = FixedArray::make(32, b'\x00')
  let b = FixedArray::make(32, b'\x00')
  self.write_bytes(a)
  other.write_bytes(b)
  @subtle.constant_time_compare(
    a.unsafe_reinterpret_as_bytes(),
    b.unsafe_reinterpret_as_bytes(),
  )
}

///|
/// `self = z^(p - 2) = z^(2^255 - 21) mod p` (`0` maps to `0`).
fn FieldElement::set_invert(self : FieldElement, z : FieldElement) -> Unit {
  let z2 = FieldElement::zero()
  let z9 = FieldElement::zero()
  let z11 = FieldElement::zero()
  let z2_5_0 = FieldElement::zero()
  let z2_10_0 = FieldElement::zero()
  let z2_20_0 = FieldElement::zero()
  let z2_50_0 = FieldElement::zero()
  let z2_100_0 = FieldElement::zero()
  let t = FieldElement::zero()
  z2.set_square(z) // 2
  t.set_square(z2) // 4
  t.set_square(t) // 8
  z9.set_mul(t, z) // 9
  z11.set_mul(z9, z2) // 11
  t.set_square(z11) // 22
  z2_5_0.set_mul(t, z9) // 2^5 - 1
  t.set_square(z2_5_0)
  for _i = 0; _i < 4; _i = _i + 1 {
    t.set_square(t)
  }
  z2_10_0.set_mul(t, z2_5_0) // 2^10 - 1
  t.set_square(z2_10_0)
  for _i = 0; _i < 9; _i = _i + 1 {
    t.set_square(t)
  }
  z2_20_0.set_mul(t, z2_10_0) // 2^20 - 1
  t.set_square(z2_20_0)
  for _i = 0; _i < 19; _i = _i + 1 {
    t.set_square(t)
  }
  t.set_mul(t, z2_20_0) // 2^40 - 1
  t.set_square(t)
  for _i = 0; _i < 9; _i = _i + 1 {
    t.set_square(t)
  }
  z2_50_0.set_mul(t, z2_10_0) // 2^50 - 1
  t.set_square(z2_50_0)
  for _i = 0; _i < 49; _i = _i + 1 {
    t.set_square(t)
  }
  z2_100_0.set_mul(t, z2_50_0) // 2^100 - 1
  t.set_square(z2_100_0)
  for _i = 0; _i < 99; _i = _i + 1 {
    t.set_square(t)
  }
  t.set_mul(t, z2_100_0) // 2^200 - 1
  t.set_square(t)
  for _i = 0; _i < 49; _i = _i + 1 {
    t.set_square(t)
  }
  t.set_mul(t, z2_50_0) // 2^250 - 1
  for _i = 0; _i < 5; _i = _i + 1 {
    t.set_square(t) // 2^255 - 2^5
  }
  self.set_mul(t, z11) // 2^255 - 21
}

///|
/// `self = z^((p - 5) / 8) = z^(2^252 - 3) mod p`.
fn FieldElement::set_pow22523(self : FieldElement, z : FieldElement) -> Unit {
  let t0 = FieldElement::zero()
  let t1 = FieldElement::zero()
  let t2 = FieldElement::zero()
  t0.set_square(z) // 2
  t1.set_square(t0) // 4
  t1.set_square(t1) // 8
  t1.set_mul(z, t1) // 9
  t0.set_mul(t0, t1) // 11
  t0.set_square(t0) // 22
  t0.set_mul(t1, t0) // 31 = 2^5 - 1
  t1.set_square(t0)
  for _i = 0; _i < 4; _i = _i + 1 {
    t1.set_square(t1)
  }
  t0.set_mul(t1, t0) // 2^10 - 1
  t1.set_square(t0)
  for _i = 0; _i < 9; _i = _i + 1 {
    t1.set_square(t1)
  }
  t1.set_mul(t1, t0) // 2^20 - 1
  t2.set_square(t1)
  for _i = 0; _i < 19; _i = _i + 1 {
    t2.set_square(t2)
  }
  t1.set_mul(t2, t1) // 2^40 - 1
  t1.set_square(t1)
  for _i = 0; _i < 9; _i = _i + 1 {
    t1.set_square(t1)
  }
  t0.set_mul(t1, t0) // 2^50 - 1
  t1.set_square(t0)
  for _i = 0; _i < 49; _i = _i + 1 {
    t1.set_square(t1)
  }
  t1.set_mul(t1, t0) // 2^100 - 1
  t2.set_square(t1)
  for _i = 0; _i < 99; _i = _i + 1 {
    t2.set_square(t2)
  }
  t1.set_mul(t2, t1) // 2^200 - 1
  t1.set_square(t1)
  for _i = 0; _i < 49; _i = _i + 1 {
    t1.set_square(t1)
  }
  t0.set_mul(t1, t0) // 2^250 - 1
  t0.set_square(t0) // 2^251 - 2
  t0.set_square(t0) // 2^252 - 4
  self.set_mul(t0, z) // 2^252 - 3
}

///|
/// Compute the non-negative square root `sqrt(u / v) mod p`, returning
/// `(root, 1)` if `u / v` is a quadratic residue (with `v != 0`), or
/// `(_, 0)` otherwise.
fn FieldElement::sqrt_ratio(
  u : FieldElement,
  v : FieldElement,
) -> (FieldElement, Int32) {
  let v2 = FieldElement::zero()
  let v3 = FieldElement::zero()
  let v6 = FieldElement::zero()
  let v7 = FieldElement::zero()
  let uv3 = FieldElement::zero()
  let uv7 = FieldElement::zero()
  let r = FieldElement::zero()
  let check = FieldElement::zero()
  let u_neg = FieldElement::zero()
  v2.set_square(v)
  v3.set_mul(v2, v)
  v6.set_square(v3)
  v7.set_mul(v6, v)
  uv3.set_mul(u, v3)
  uv7.set_mul(u, v7)
  r.set_pow22523(uv7)
  r.set_mul(uv3, r)
  check.set_square(r)
  check.set_mul(v, check)
  u_neg.set_neg(u)
  let correct_sign = check.equal(u)
  let flipped_sign = check.equal(u_neg)
  let r_prime = FieldElement::zero()
  r_prime.set_mul(r, fe_sqrt_m1)
  let flip_mask = @subtle.constant_time_select(flipped_sign, -1, 0)
  r.cmov_mask(r_prime, flip_mask)
  // Normalize to the non-negative square root (LSB == 0).
  let neg_mask = @subtle.constant_time_select(r.is_negative(), -1, 0)
  r.cneg_mask(neg_mask)
  let v_nonzero = 1 ^ v.is_zero()
  (r, (correct_sign | flipped_sign) & v_nonzero)
}
