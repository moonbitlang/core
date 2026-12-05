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
/// Element of GF(2^255 - 19) using 16 signed 16-bit `Int32` limbs with exact
/// IEEE-754 `Double` multiplication accumulators (TweetNaCl-style) for the JS
/// backend, avoiding variable-time JS `BigInt` and boxed `Int64` allocations.
///
/// Value represented: sum_{i=0..15} h_i * 2^(16*i), reduced using 2^256 == 38 (mod p).
priv struct FieldElement {
  mut h0 : Int32
  mut h1 : Int32
  mut h2 : Int32
  mut h3 : Int32
  mut h4 : Int32
  mut h5 : Int32
  mut h6 : Int32
  mut h7 : Int32
  mut h8 : Int32
  mut h9 : Int32
  mut h10 : Int32
  mut h11 : Int32
  mut h12 : Int32
  mut h13 : Int32
  mut h14 : Int32
  mut h15 : Int32
}

///|
fn FieldElement::zero() -> FieldElement {
  {
    h0: 0,
    h1: 0,
    h2: 0,
    h3: 0,
    h4: 0,
    h5: 0,
    h6: 0,
    h7: 0,
    h8: 0,
    h9: 0,
    h10: 0,
    h11: 0,
    h12: 0,
    h13: 0,
    h14: 0,
    h15: 0,
  }
}

///|
fn FieldElement::one() -> FieldElement {
  {
    h0: 1,
    h1: 0,
    h2: 0,
    h3: 0,
    h4: 0,
    h5: 0,
    h6: 0,
    h7: 0,
    h8: 0,
    h9: 0,
    h10: 0,
    h11: 0,
    h12: 0,
    h13: 0,
    h14: 0,
    h15: 0,
  }
}

///|
fn FieldElement::clone(self : FieldElement) -> FieldElement {
  {
    h0: self.h0,
    h1: self.h1,
    h2: self.h2,
    h3: self.h3,
    h4: self.h4,
    h5: self.h5,
    h6: self.h6,
    h7: self.h7,
    h8: self.h8,
    h9: self.h9,
    h10: self.h10,
    h11: self.h11,
    h12: self.h12,
    h13: self.h13,
    h14: self.h14,
    h15: self.h15,
  }
}

///|
fn FieldElement::set(self : FieldElement, src : FieldElement) -> Unit {
  self.h0 = src.h0
  self.h1 = src.h1
  self.h2 = src.h2
  self.h3 = src.h3
  self.h4 = src.h4
  self.h5 = src.h5
  self.h6 = src.h6
  self.h7 = src.h7
  self.h8 = src.h8
  self.h9 = src.h9
  self.h10 = src.h10
  self.h11 = src.h11
  self.h12 = src.h12
  self.h13 = src.h13
  self.h14 = src.h14
  self.h15 = src.h15
}

///|
fn FieldElement::set_zero(self : FieldElement) -> Unit {
  self.h0 = 0
  self.h1 = 0
  self.h2 = 0
  self.h3 = 0
  self.h4 = 0
  self.h5 = 0
  self.h6 = 0
  self.h7 = 0
  self.h8 = 0
  self.h9 = 0
  self.h10 = 0
  self.h11 = 0
  self.h12 = 0
  self.h13 = 0
  self.h14 = 0
  self.h15 = 0
}

///|
fn FieldElement::set_one(self : FieldElement) -> Unit {
  self.h0 = 1
  self.h1 = 0
  self.h2 = 0
  self.h3 = 0
  self.h4 = 0
  self.h5 = 0
  self.h6 = 0
  self.h7 = 0
  self.h8 = 0
  self.h9 = 0
  self.h10 = 0
  self.h11 = 0
  self.h12 = 0
  self.h13 = 0
  self.h14 = 0
  self.h15 = 0
}

///|
fn FieldElement::cmov_mask(
  self : FieldElement,
  src : FieldElement,
  mask : Int32,
) -> Unit {
  self.h0 = self.h0 ^ (mask & (src.h0 ^ self.h0))
  self.h1 = self.h1 ^ (mask & (src.h1 ^ self.h1))
  self.h2 = self.h2 ^ (mask & (src.h2 ^ self.h2))
  self.h3 = self.h3 ^ (mask & (src.h3 ^ self.h3))
  self.h4 = self.h4 ^ (mask & (src.h4 ^ self.h4))
  self.h5 = self.h5 ^ (mask & (src.h5 ^ self.h5))
  self.h6 = self.h6 ^ (mask & (src.h6 ^ self.h6))
  self.h7 = self.h7 ^ (mask & (src.h7 ^ self.h7))
  self.h8 = self.h8 ^ (mask & (src.h8 ^ self.h8))
  self.h9 = self.h9 ^ (mask & (src.h9 ^ self.h9))
  self.h10 = self.h10 ^ (mask & (src.h10 ^ self.h10))
  self.h11 = self.h11 ^ (mask & (src.h11 ^ self.h11))
  self.h12 = self.h12 ^ (mask & (src.h12 ^ self.h12))
  self.h13 = self.h13 ^ (mask & (src.h13 ^ self.h13))
  self.h14 = self.h14 ^ (mask & (src.h14 ^ self.h14))
  self.h15 = self.h15 ^ (mask & (src.h15 ^ self.h15))
}

///|
fn FieldElement::cswap_mask(
  self : FieldElement,
  other : FieldElement,
  mask : Int32,
) -> Unit {
  let t0 = mask & (self.h0 ^ other.h0)
  self.h0 = self.h0 ^ t0
  other.h0 = other.h0 ^ t0
  let t1 = mask & (self.h1 ^ other.h1)
  self.h1 = self.h1 ^ t1
  other.h1 = other.h1 ^ t1
  let t2 = mask & (self.h2 ^ other.h2)
  self.h2 = self.h2 ^ t2
  other.h2 = other.h2 ^ t2
  let t3 = mask & (self.h3 ^ other.h3)
  self.h3 = self.h3 ^ t3
  other.h3 = other.h3 ^ t3
  let t4 = mask & (self.h4 ^ other.h4)
  self.h4 = self.h4 ^ t4
  other.h4 = other.h4 ^ t4
  let t5 = mask & (self.h5 ^ other.h5)
  self.h5 = self.h5 ^ t5
  other.h5 = other.h5 ^ t5
  let t6 = mask & (self.h6 ^ other.h6)
  self.h6 = self.h6 ^ t6
  other.h6 = other.h6 ^ t6
  let t7 = mask & (self.h7 ^ other.h7)
  self.h7 = self.h7 ^ t7
  other.h7 = other.h7 ^ t7
  let t8 = mask & (self.h8 ^ other.h8)
  self.h8 = self.h8 ^ t8
  other.h8 = other.h8 ^ t8
  let t9 = mask & (self.h9 ^ other.h9)
  self.h9 = self.h9 ^ t9
  other.h9 = other.h9 ^ t9
  let t10 = mask & (self.h10 ^ other.h10)
  self.h10 = self.h10 ^ t10
  other.h10 = other.h10 ^ t10
  let t11 = mask & (self.h11 ^ other.h11)
  self.h11 = self.h11 ^ t11
  other.h11 = other.h11 ^ t11
  let t12 = mask & (self.h12 ^ other.h12)
  self.h12 = self.h12 ^ t12
  other.h12 = other.h12 ^ t12
  let t13 = mask & (self.h13 ^ other.h13)
  self.h13 = self.h13 ^ t13
  other.h13 = other.h13 ^ t13
  let t14 = mask & (self.h14 ^ other.h14)
  self.h14 = self.h14 ^ t14
  other.h14 = other.h14 ^ t14
  let t15 = mask & (self.h15 ^ other.h15)
  self.h15 = self.h15 ^ t15
  other.h15 = other.h15 ^ t15
}

///|
fn FieldElement::cneg_mask(self : FieldElement, mask : Int32) -> Unit {
  self.h0 = (self.h0 ^ mask) - mask
  self.h1 = (self.h1 ^ mask) - mask
  self.h2 = (self.h2 ^ mask) - mask
  self.h3 = (self.h3 ^ mask) - mask
  self.h4 = (self.h4 ^ mask) - mask
  self.h5 = (self.h5 ^ mask) - mask
  self.h6 = (self.h6 ^ mask) - mask
  self.h7 = (self.h7 ^ mask) - mask
  self.h8 = (self.h8 ^ mask) - mask
  self.h9 = (self.h9 ^ mask) - mask
  self.h10 = (self.h10 ^ mask) - mask
  self.h11 = (self.h11 ^ mask) - mask
  self.h12 = (self.h12 ^ mask) - mask
  self.h13 = (self.h13 ^ mask) - mask
  self.h14 = (self.h14 ^ mask) - mask
  self.h15 = (self.h15 ^ mask) - mask
}

///|
fn FieldElement::set_add(
  self : FieldElement,
  a : FieldElement,
  b : FieldElement,
) -> Unit {
  self.h0 = a.h0 + b.h0
  self.h1 = a.h1 + b.h1
  self.h2 = a.h2 + b.h2
  self.h3 = a.h3 + b.h3
  self.h4 = a.h4 + b.h4
  self.h5 = a.h5 + b.h5
  self.h6 = a.h6 + b.h6
  self.h7 = a.h7 + b.h7
  self.h8 = a.h8 + b.h8
  self.h9 = a.h9 + b.h9
  self.h10 = a.h10 + b.h10
  self.h11 = a.h11 + b.h11
  self.h12 = a.h12 + b.h12
  self.h13 = a.h13 + b.h13
  self.h14 = a.h14 + b.h14
  self.h15 = a.h15 + b.h15
}

///|
fn FieldElement::set_sub(
  self : FieldElement,
  a : FieldElement,
  b : FieldElement,
) -> Unit {
  self.h0 = a.h0 - b.h0
  self.h1 = a.h1 - b.h1
  self.h2 = a.h2 - b.h2
  self.h3 = a.h3 - b.h3
  self.h4 = a.h4 - b.h4
  self.h5 = a.h5 - b.h5
  self.h6 = a.h6 - b.h6
  self.h7 = a.h7 - b.h7
  self.h8 = a.h8 - b.h8
  self.h9 = a.h9 - b.h9
  self.h10 = a.h10 - b.h10
  self.h11 = a.h11 - b.h11
  self.h12 = a.h12 - b.h12
  self.h13 = a.h13 - b.h13
  self.h14 = a.h14 - b.h14
  self.h15 = a.h15 - b.h15
}

///|
fn FieldElement::set_neg(self : FieldElement, a : FieldElement) -> Unit {
  self.h0 = -a.h0
  self.h1 = -a.h1
  self.h2 = -a.h2
  self.h3 = -a.h3
  self.h4 = -a.h4
  self.h5 = -a.h5
  self.h6 = -a.h6
  self.h7 = -a.h7
  self.h8 = -a.h8
  self.h9 = -a.h9
  self.h10 = -a.h10
  self.h11 = -a.h11
  self.h12 = -a.h12
  self.h13 = -a.h13
  self.h14 = -a.h14
  self.h15 = -a.h15
}

///|
/// Carry-propagate 16 exact integer `Double` accumulators into bounded `Int32`
/// limbs (`h1..h15` in `[0, 65535]`, `h0` in `[-38, 65573]`).
fn FieldElement::carry_from_f64(
  self : FieldElement,
  t : FixedArray[Double],
) -> Unit {
  for _pass = 0; _pass < 2; _pass = _pass + 1 {
    for i = 0; i < 16; i = i + 1 {
      let c = (t[i] / 65536.0).floor()
      t[i] = t[i] - c * 65536.0
      if i < 15 {
        t[i + 1] = t[i + 1] + c
      } else {
        t[0] = t[0] + 38.0 * c
      }
    }
  }
  self.h0 = t[0].to_int()
  self.h1 = t[1].to_int()
  self.h2 = t[2].to_int()
  self.h3 = t[3].to_int()
  self.h4 = t[4].to_int()
  self.h5 = t[5].to_int()
  self.h6 = t[6].to_int()
  self.h7 = t[7].to_int()
  self.h8 = t[8].to_int()
  self.h9 = t[9].to_int()
  self.h10 = t[10].to_int()
  self.h11 = t[11].to_int()
  self.h12 = t[12].to_int()
  self.h13 = t[13].to_int()
  self.h14 = t[14].to_int()
  self.h15 = t[15].to_int()
}

///|
fn FieldElement::to_f64_array(self : FieldElement) -> FixedArray[Double] {
  [
    self.h0.to_double(),
    self.h1.to_double(),
    self.h2.to_double(),
    self.h3.to_double(),
    self.h4.to_double(),
    self.h5.to_double(),
    self.h6.to_double(),
    self.h7.to_double(),
    self.h8.to_double(),
    self.h9.to_double(),
    self.h10.to_double(),
    self.h11.to_double(),
    self.h12.to_double(),
    self.h13.to_double(),
    self.h14.to_double(),
    self.h15.to_double(),
  ]
}

///|
/// `self = f * g mod (2^255 - 19)`. Safe when `self` aliases `f` or `g`.
fn FieldElement::set_mul(
  self : FieldElement,
  f : FieldElement,
  g : FieldElement,
) -> Unit {
  let a = f.to_f64_array()
  let b = g.to_f64_array()
  let t : FixedArray[Double] = FixedArray::make(31, 0.0)
  for i = 0; i < 16; i = i + 1 {
    let ai = a[i]
    for j = 0; j < 16; j = j + 1 {
      t[i + j] = t[i + j] + ai * b[j]
    }
  }
  let out : FixedArray[Double] = FixedArray::make(16, 0.0)
  for i = 0; i < 15; i = i + 1 {
    out[i] = t[i] + 38.0 * t[i + 16]
  }
  out[15] = t[15]
  self.carry_from_f64(out)
}

///|
/// `self = f^2 mod (2^255 - 19)`. Safe when `self` aliases `f`.
fn FieldElement::set_square(self : FieldElement, f : FieldElement) -> Unit {
  self.set_mul(f, f)
}

///|
/// `self = 2 * f^2 mod (2^255 - 19)`. Safe when `self` aliases `f`.
fn FieldElement::set_square2(self : FieldElement, f : FieldElement) -> Unit {
  self.set_mul(f, f)
  self.set_add(self, self)
}

///|
fn FieldElement::from_bytes_unchecked(src : BytesView) -> FieldElement {
  let fe = FieldElement::zero()
  fe.h0 = src[0].to_int() | (src[1].to_int() << 8)
  fe.h1 = src[2].to_int() | (src[3].to_int() << 8)
  fe.h2 = src[4].to_int() | (src[5].to_int() << 8)
  fe.h3 = src[6].to_int() | (src[7].to_int() << 8)
  fe.h4 = src[8].to_int() | (src[9].to_int() << 8)
  fe.h5 = src[10].to_int() | (src[11].to_int() << 8)
  fe.h6 = src[12].to_int() | (src[13].to_int() << 8)
  fe.h7 = src[14].to_int() | (src[15].to_int() << 8)
  fe.h8 = src[16].to_int() | (src[17].to_int() << 8)
  fe.h9 = src[18].to_int() | (src[19].to_int() << 8)
  fe.h10 = src[20].to_int() | (src[21].to_int() << 8)
  fe.h11 = src[22].to_int() | (src[23].to_int() << 8)
  fe.h12 = src[24].to_int() | (src[25].to_int() << 8)
  fe.h13 = src[26].to_int() | (src[27].to_int() << 8)
  fe.h14 = src[28].to_int() | (src[29].to_int() << 8)
  fe.h15 = src[30].to_int() | ((src[31].to_int() & 0x7F) << 8)
  fe
}

///|
/// Write the canonical 32-byte little-endian encoding of `self` mod `2^255 - 19`
/// into `out[0..32]` in constant time.
fn FieldElement::write_bytes(
  self : FieldElement,
  out : FixedArray[Byte],
) -> Unit {
  let tmp = FieldElement::zero()
  tmp.carry_from_f64(self.to_f64_array())
  // tmp.h1..h15 in [0, 65535], tmp.h0 in [-38, 65573].
  // Add p = 2^255 - 19 so every limb is strictly non-negative.
  let t : FixedArray[Int32] = [
    tmp.h0 + 0xFFED,
    tmp.h1 + 0xFFFF,
    tmp.h2 + 0xFFFF,
    tmp.h3 + 0xFFFF,
    tmp.h4 + 0xFFFF,
    tmp.h5 + 0xFFFF,
    tmp.h6 + 0xFFFF,
    tmp.h7 + 0xFFFF,
    tmp.h8 + 0xFFFF,
    tmp.h9 + 0xFFFF,
    tmp.h10 + 0xFFFF,
    tmp.h11 + 0xFFFF,
    tmp.h12 + 0xFFFF,
    tmp.h13 + 0xFFFF,
    tmp.h14 + 0xFFFF,
    tmp.h15 + 0x7FFF,
  ]
  for i = 0; i < 15; i = i + 1 {
    t[i + 1] = t[i + 1] + (t[i] >> 16)
    t[i] = t[i] & 0xFFFF
  }
  let c15 = t[15] >> 15
  t[15] = t[15] & 0x7FFF
  t[0] = t[0] + 19 * c15
  for i = 0; i < 15; i = i + 1 {
    t[i + 1] = t[i + 1] + (t[i] >> 16)
    t[i] = t[i] & 0xFFFF
  }
  // Now 0 <= T < 2^255 + 57. Compute c = (T + 19) >> 255 in {0, 1}.
  let mut c = (t[0] + 19) >> 16
  for i = 1; i < 15; i = i + 1 {
    c = (t[i] + c) >> 16
  }
  c = (t[15] + c) >> 15
  // Subtract p iff T >= p by adding 19*c and masking bit 255.
  t[0] = t[0] + 19 * c
  for i = 0; i < 15; i = i + 1 {
    t[i + 1] = t[i + 1] + (t[i] >> 16)
    t[i] = t[i] & 0xFFFF
  }
  t[15] = t[15] & 0x7FFF
  for i = 0; i < 16; i = i + 1 {
    out[2 * i] = (t[i] & 0xFF).to_byte()
    out[2 * i + 1] = ((t[i] >> 8) & 0xFF).to_byte()
  }
}
