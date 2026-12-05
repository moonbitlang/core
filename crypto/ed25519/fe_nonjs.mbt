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
/// Element of GF(2^255 - 19) using ref10's 10-limb signed radix-2^25.5
/// representation (alternating 26-bit and 25-bit limbs) for 64-bit-capable
/// targets (`native`, `wasm`, `wasm-gc`).
///
/// Value represented:
///   h0 + h1*2^26 + h2*2^51 + h3*2^77 + h4*2^102
///      + h5*2^128 + h6*2^153 + h7*2^179 + h8*2^204 + h9*2^230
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
}

///|
fn FieldElement::zero() -> FieldElement {
  { h0: 0, h1: 0, h2: 0, h3: 0, h4: 0, h5: 0, h6: 0, h7: 0, h8: 0, h9: 0, }
}

///|
fn FieldElement::one() -> FieldElement {
  { h0: 1, h1: 0, h2: 0, h3: 0, h4: 0, h5: 0, h6: 0, h7: 0, h8: 0, h9: 0, }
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
}

///|
/// Constant-time conditional move using a precomputed mask (`-1` to copy, `0` to keep).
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
}

///|
/// Constant-time conditional swap using a precomputed mask (`-1` to swap, `0` to keep).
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
}

///|
/// Constant-time conditional negation using a precomputed mask (`-1` to negate, `0` to keep).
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
}

///|
/// Carry-propagate 10 signed `Int64` accumulators back into ref10-bounded
/// `Int32` limbs.
fn FieldElement::carry_from_i64(
  self : FieldElement,
  h0 : Int64,
  h1 : Int64,
  h2 : Int64,
  h3 : Int64,
  h4 : Int64,
  h5 : Int64,
  h6 : Int64,
  h7 : Int64,
  h8 : Int64,
  h9 : Int64,
) -> Unit {
  let mut h0 = h0
  let mut h1 = h1
  let mut h2 = h2
  let mut h3 = h3
  let mut h4 = h4
  let mut h5 = h5
  let mut h6 = h6
  let mut h7 = h7
  let mut h8 = h8
  let mut h9 = h9
  let carry0 = (h0 + (1L << 25)) >> 26
  h1 += carry0
  h0 -= carry0 * 67108864L
  let carry4 = (h4 + (1L << 25)) >> 26
  h5 += carry4
  h4 -= carry4 * 67108864L
  let carry1 = (h1 + (1L << 24)) >> 25
  h2 += carry1
  h1 -= carry1 * 33554432L
  let carry5 = (h5 + (1L << 24)) >> 25
  h6 += carry5
  h5 -= carry5 * 33554432L
  let carry2 = (h2 + (1L << 25)) >> 26
  h3 += carry2
  h2 -= carry2 * 67108864L
  let carry6 = (h6 + (1L << 25)) >> 26
  h7 += carry6
  h6 -= carry6 * 67108864L
  let carry3 = (h3 + (1L << 24)) >> 25
  h4 += carry3
  h3 -= carry3 * 33554432L
  let carry7 = (h7 + (1L << 24)) >> 25
  h8 += carry7
  h7 -= carry7 * 33554432L
  let carry4_2 = (h4 + (1L << 25)) >> 26
  h5 += carry4_2
  h4 -= carry4_2 * 67108864L
  let carry8 = (h8 + (1L << 25)) >> 26
  h9 += carry8
  h8 -= carry8 * 67108864L
  let carry9 = (h9 + (1L << 24)) >> 25
  h0 += carry9 * 19L
  h9 -= carry9 * 33554432L
  let carry0_2 = (h0 + (1L << 25)) >> 26
  h1 += carry0_2
  h0 -= carry0_2 * 67108864L
  self.h0 = h0.to_int()
  self.h1 = h1.to_int()
  self.h2 = h2.to_int()
  self.h3 = h3.to_int()
  self.h4 = h4.to_int()
  self.h5 = h5.to_int()
  self.h6 = h6.to_int()
  self.h7 = h7.to_int()
  self.h8 = h8.to_int()
  self.h9 = h9.to_int()
}

///|
/// `self = f * g mod (2^255 - 19)`. Safe when `self` aliases `f` or `g`.
fn FieldElement::set_mul(
  self : FieldElement,
  f : FieldElement,
  g : FieldElement,
) -> Unit {
  let f0 = f.h0.to_int64()
  let f1 = f.h1.to_int64()
  let f2 = f.h2.to_int64()
  let f3 = f.h3.to_int64()
  let f4 = f.h4.to_int64()
  let f5 = f.h5.to_int64()
  let f6 = f.h6.to_int64()
  let f7 = f.h7.to_int64()
  let f8 = f.h8.to_int64()
  let f9 = f.h9.to_int64()
  let g0 = g.h0.to_int64()
  let g1 = g.h1.to_int64()
  let g2 = g.h2.to_int64()
  let g3 = g.h3.to_int64()
  let g4 = g.h4.to_int64()
  let g5 = g.h5.to_int64()
  let g6 = g.h6.to_int64()
  let g7 = g.h7.to_int64()
  let g8 = g.h8.to_int64()
  let g9 = g.h9.to_int64()
  let g1_19 = 19L * g1
  let g2_19 = 19L * g2
  let g3_19 = 19L * g3
  let g4_19 = 19L * g4
  let g5_19 = 19L * g5
  let g6_19 = 19L * g6
  let g7_19 = 19L * g7
  let g8_19 = 19L * g8
  let g9_19 = 19L * g9
  let f1_2 = 2L * f1
  let f3_2 = 2L * f3
  let f5_2 = 2L * f5
  let f7_2 = 2L * f7
  let f9_2 = 2L * f9
  let h0 = f0 * g0 +
    f1_2 * g9_19 +
    f2 * g8_19 +
    f3_2 * g7_19 +
    f4 * g6_19 +
    f5_2 * g5_19 +
    f6 * g4_19 +
    f7_2 * g3_19 +
    f8 * g2_19 +
    f9_2 * g1_19
  let h1 = f0 * g1 +
    f1 * g0 +
    f2 * g9_19 +
    f3 * g8_19 +
    f4 * g7_19 +
    f5 * g6_19 +
    f6 * g5_19 +
    f7 * g4_19 +
    f8 * g3_19 +
    f9 * g2_19
  let h2 = f0 * g2 +
    f1_2 * g1 +
    f2 * g0 +
    f3_2 * g9_19 +
    f4 * g8_19 +
    f5_2 * g7_19 +
    f6 * g6_19 +
    f7_2 * g5_19 +
    f8 * g4_19 +
    f9_2 * g3_19
  let h3 = f0 * g3 +
    f1 * g2 +
    f2 * g1 +
    f3 * g0 +
    f4 * g9_19 +
    f5 * g8_19 +
    f6 * g7_19 +
    f7 * g6_19 +
    f8 * g5_19 +
    f9 * g4_19
  let h4 = f0 * g4 +
    f1_2 * g3 +
    f2 * g2 +
    f3_2 * g1 +
    f4 * g0 +
    f5_2 * g9_19 +
    f6 * g8_19 +
    f7_2 * g7_19 +
    f8 * g6_19 +
    f9_2 * g5_19
  let h5 = f0 * g5 +
    f1 * g4 +
    f2 * g3 +
    f3 * g2 +
    f4 * g1 +
    f5 * g0 +
    f6 * g9_19 +
    f7 * g8_19 +
    f8 * g7_19 +
    f9 * g6_19
  let h6 = f0 * g6 +
    f1_2 * g5 +
    f2 * g4 +
    f3_2 * g3 +
    f4 * g2 +
    f5_2 * g1 +
    f6 * g0 +
    f7_2 * g9_19 +
    f8 * g8_19 +
    f9_2 * g7_19
  let h7 = f0 * g7 +
    f1 * g6 +
    f2 * g5 +
    f3 * g4 +
    f4 * g3 +
    f5 * g2 +
    f6 * g1 +
    f7 * g0 +
    f8 * g9_19 +
    f9 * g8_19
  let h8 = f0 * g8 +
    f1_2 * g7 +
    f2 * g6 +
    f3_2 * g5 +
    f4 * g4 +
    f5_2 * g3 +
    f6 * g2 +
    f7_2 * g1 +
    f8 * g0 +
    f9_2 * g9_19
  let h9 = f0 * g9 +
    f1 * g8 +
    f2 * g7 +
    f3 * g6 +
    f4 * g5 +
    f5 * g4 +
    f6 * g3 +
    f7 * g2 +
    f8 * g1 +
    f9 * g0
  self.carry_from_i64(h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}

///|
/// `self = f^2 mod (2^255 - 19)`. Safe when `self` aliases `f`.
fn FieldElement::set_square(self : FieldElement, f : FieldElement) -> Unit {
  let f0 = f.h0.to_int64()
  let f1 = f.h1.to_int64()
  let f2 = f.h2.to_int64()
  let f3 = f.h3.to_int64()
  let f4 = f.h4.to_int64()
  let f5 = f.h5.to_int64()
  let f6 = f.h6.to_int64()
  let f7 = f.h7.to_int64()
  let f8 = f.h8.to_int64()
  let f9 = f.h9.to_int64()
  let f0_2 = 2L * f0
  let f1_2 = 2L * f1
  let f2_2 = 2L * f2
  let f3_2 = 2L * f3
  let f4_2 = 2L * f4
  let f5_2 = 2L * f5
  let f6_2 = 2L * f6
  let f7_2 = 2L * f7
  let f5_38 = 38L * f5
  let f6_19 = 19L * f6
  let f7_38 = 38L * f7
  let f8_19 = 19L * f8
  let f9_38 = 38L * f9
  let h0 = f0 * f0 +
    f1_2 * f9_38 +
    f2_2 * f8_19 +
    f3_2 * f7_38 +
    f4_2 * f6_19 +
    f5 * f5_38
  let h1 = f0_2 * f1 + f2 * f9_38 + f3_2 * f8_19 + f4 * f7_38 + f5_2 * f6_19
  let h2 = f0_2 * f2 +
    f1_2 * f1 +
    f3_2 * f9_38 +
    f4_2 * f8_19 +
    f5_2 * f7_38 +
    f6 * f6_19
  let h3 = f0_2 * f3 + f1_2 * f2 + f4 * f9_38 + f5_2 * f8_19 + f6 * f7_38
  let h4 = f0_2 * f4 +
    f1_2 * (2L * f3) +
    f2 * f2 +
    f5_2 * f9_38 +
    f6_2 * f8_19 +
    f7 * f7_38
  let h5 = f0_2 * f5 + f1_2 * f4 + f2_2 * f3 + f6 * f9_38 + f7_2 * f8_19
  let h6 = f0_2 * f6 +
    f1_2 * (2L * f5) +
    f2_2 * f4 +
    f3_2 * f3 +
    f7_2 * f9_38 +
    f8 * f8_19
  let h7 = f0_2 * f7 + f1_2 * f6 + f2_2 * f5 + f3_2 * f4 + f8 * f9_38
  let h8 = f0_2 * f8 +
    f1_2 * (2L * f7) +
    f2_2 * f6 +
    f3_2 * (2L * f5) +
    f4 * f4 +
    f9 * f9_38
  let h9 = f0_2 * f9 + f1_2 * f8 + f2_2 * f7 + f3_2 * f6 + f4_2 * f5
  self.carry_from_i64(h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}

///|
/// `self = 2 * f^2 mod (2^255 - 19)`. Safe when `self` aliases `f`.
fn FieldElement::set_square2(self : FieldElement, f : FieldElement) -> Unit {
  let f0 = f.h0.to_int64()
  let f1 = f.h1.to_int64()
  let f2 = f.h2.to_int64()
  let f3 = f.h3.to_int64()
  let f4 = f.h4.to_int64()
  let f5 = f.h5.to_int64()
  let f6 = f.h6.to_int64()
  let f7 = f.h7.to_int64()
  let f8 = f.h8.to_int64()
  let f9 = f.h9.to_int64()
  let f0_2 = 2L * f0
  let f1_2 = 2L * f1
  let f2_2 = 2L * f2
  let f3_2 = 2L * f3
  let f4_2 = 2L * f4
  let f5_2 = 2L * f5
  let f6_2 = 2L * f6
  let f7_2 = 2L * f7
  let f5_38 = 38L * f5
  let f6_19 = 19L * f6
  let f7_38 = 38L * f7
  let f8_19 = 19L * f8
  let f9_38 = 38L * f9
  let h0 = 2L *
    (
      f0 * f0 +
      f1_2 * f9_38 +
      f2_2 * f8_19 +
      f3_2 * f7_38 +
      f4_2 * f6_19 +
      f5 * f5_38
    )
  let h1 = 2L *
    (f0_2 * f1 + f2 * f9_38 + f3_2 * f8_19 + f4 * f7_38 + f5_2 * f6_19)
  let h2 = 2L *
    (
      f0_2 * f2 +
      f1_2 * f1 +
      f3_2 * f9_38 +
      f4_2 * f8_19 +
      f5_2 * f7_38 +
      f6 * f6_19
    )
  let h3 = 2L * (f0_2 * f3 + f1_2 * f2 + f4 * f9_38 + f5_2 * f8_19 + f6 * f7_38)
  let h4 = 2L *
    (
      f0_2 * f4 +
      f1_2 * (2L * f3) +
      f2 * f2 +
      f5_2 * f9_38 +
      f6_2 * f8_19 +
      f7 * f7_38
    )
  let h5 = 2L * (f0_2 * f5 + f1_2 * f4 + f2_2 * f3 + f6 * f9_38 + f7_2 * f8_19)
  let h6 = 2L *
    (
      f0_2 * f6 +
      f1_2 * (2L * f5) +
      f2_2 * f4 +
      f3_2 * f3 +
      f7_2 * f9_38 +
      f8 * f8_19
    )
  let h7 = 2L * (f0_2 * f7 + f1_2 * f6 + f2_2 * f5 + f3_2 * f4 + f8 * f9_38)
  let h8 = 2L *
    (
      f0_2 * f8 +
      f1_2 * (2L * f7) +
      f2_2 * f6 +
      f3_2 * (2L * f5) +
      f4 * f4 +
      f9 * f9_38
    )
  let h9 = 2L * (f0_2 * f9 + f1_2 * f8 + f2_2 * f7 + f3_2 * f6 + f4_2 * f5)
  self.carry_from_i64(h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}

///|
/// Alignment-safe 3-byte little-endian load.
fn load3_le(src : BytesView, off : Int32) -> Int64 {
  src[off].to_int64() |
  (src[off + 1].to_int64() << 8) |
  (src[off + 2].to_int64() << 16)
}

///|
/// Alignment-safe 4-byte little-endian load.
fn load4_le(src : BytesView, off : Int32) -> Int64 {
  src[off].to_int64() |
  (src[off + 1].to_int64() << 8) |
  (src[off + 2].to_int64() << 16) |
  (src[off + 3].to_int64() << 24)
}

///|
/// Decode 32 little-endian bytes (ignoring bit 255) into a `FieldElement`.
/// Callers needing RFC 8032 canonical input validation should use
/// `FieldElement::from_bytes_canonical`.
fn FieldElement::from_bytes_unchecked(src : BytesView) -> FieldElement {
  let h0 = load4_le(src, 0)
  let h1 = load3_le(src, 4) << 6
  let h2 = load3_le(src, 7) << 5
  let h3 = load3_le(src, 10) << 3
  let h4 = load3_le(src, 13) << 2
  let h5 = load4_le(src, 16)
  let h6 = load3_le(src, 20) << 7
  let h7 = load3_le(src, 23) << 5
  let h8 = load3_le(src, 26) << 4
  let h9 = (load3_le(src, 29) & 0x7FFFFFL) << 2
  let fe = FieldElement::zero()
  fe.carry_from_i64(h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
  fe
}

///|
/// Write the canonical 32-byte little-endian encoding of `self` mod `2^255 - 19`
/// into `out[0..32]` in constant time.
fn FieldElement::write_bytes(
  self : FieldElement,
  out : FixedArray[Byte],
) -> Unit {
  // First carry-propagate into tightly bounded signed limbs.
  let tmp = FieldElement::zero()
  tmp.carry_from_i64(
    self.h0.to_int64(),
    self.h1.to_int64(),
    self.h2.to_int64(),
    self.h3.to_int64(),
    self.h4.to_int64(),
    self.h5.to_int64(),
    self.h6.to_int64(),
    self.h7.to_int64(),
    self.h8.to_int64(),
    self.h9.to_int64(),
  )
  // Shift into strictly non-negative limbs by adding 2*p = 2*(2^255 - 19).
  let mut t0 = tmp.h0.to_int64() + 0x7FFFFDAL
  let mut t1 = tmp.h1.to_int64() + 0x3FFFFFEL
  let mut t2 = tmp.h2.to_int64() + 0x7FFFFFEL
  let mut t3 = tmp.h3.to_int64() + 0x3FFFFFEL
  let mut t4 = tmp.h4.to_int64() + 0x7FFFFFEL
  let mut t5 = tmp.h5.to_int64() + 0x3FFFFFEL
  let mut t6 = tmp.h6.to_int64() + 0x7FFFFFEL
  let mut t7 = tmp.h7.to_int64() + 0x3FFFFFEL
  let mut t8 = tmp.h8.to_int64() + 0x7FFFFFEL
  let mut t9 = tmp.h9.to_int64() + 0x3FFFFFEL
  // Unsigned carry propagation wrapping bits above 2^255 via 2^255 == 19 (mod p).
  t1 += t0 >> 26
  t0 = t0 & 0x3FFFFFFL
  t2 += t1 >> 25
  t1 = t1 & 0x1FFFFFFL
  t3 += t2 >> 26
  t2 = t2 & 0x3FFFFFFL
  t4 += t3 >> 25
  t3 = t3 & 0x1FFFFFFL
  t5 += t4 >> 26
  t4 = t4 & 0x3FFFFFFL
  t6 += t5 >> 25
  t5 = t5 & 0x1FFFFFFL
  t7 += t6 >> 26
  t6 = t6 & 0x3FFFFFFL
  t8 += t7 >> 25
  t7 = t7 & 0x1FFFFFFL
  t9 += t8 >> 26
  t8 = t8 & 0x3FFFFFFL
  let c9 = t9 >> 25
  t9 = t9 & 0x1FFFFFFL
  t0 += 19L * c9
  t1 += t0 >> 26
  t0 = t0 & 0x3FFFFFFL
  t2 += t1 >> 25
  t1 = t1 & 0x1FFFFFFL
  t3 += t2 >> 26
  t2 = t2 & 0x3FFFFFFL
  t4 += t3 >> 25
  t3 = t3 & 0x1FFFFFFL
  t5 += t4 >> 26
  t4 = t4 & 0x3FFFFFFL
  t6 += t5 >> 25
  t5 = t5 & 0x1FFFFFFL
  t7 += t6 >> 26
  t6 = t6 & 0x3FFFFFFL
  t8 += t7 >> 25
  t7 = t7 & 0x1FFFFFFL
  t9 += t8 >> 26
  t8 = t8 & 0x3FFFFFFL
  // Now 0 <= T < 2^255 + 57. Compute c = (T + 19) >> 255 in {0, 1}.
  let mut c = (t0 + 19L) >> 26
  c = (t1 + c) >> 25
  c = (t2 + c) >> 26
  c = (t3 + c) >> 25
  c = (t4 + c) >> 26
  c = (t5 + c) >> 25
  c = (t6 + c) >> 26
  c = (t7 + c) >> 25
  c = (t8 + c) >> 26
  c = (t9 + c) >> 25
  // Subtract p iff T >= p by adding 19*c and masking bit 255.
  t0 += 19L * c
  t1 += t0 >> 26
  t0 = t0 & 0x3FFFFFFL
  t2 += t1 >> 25
  t1 = t1 & 0x1FFFFFFL
  t3 += t2 >> 26
  t2 = t2 & 0x3FFFFFFL
  t4 += t3 >> 25
  t3 = t3 & 0x1FFFFFFL
  t5 += t4 >> 26
  t4 = t4 & 0x3FFFFFFL
  t6 += t5 >> 25
  t5 = t5 & 0x1FFFFFFL
  t7 += t6 >> 26
  t6 = t6 & 0x3FFFFFFL
  t8 += t7 >> 25
  t7 = t7 & 0x1FFFFFFL
  t9 += t8 >> 26
  t8 = t8 & 0x3FFFFFFL
  t9 = t9 & 0x1FFFFFFL
  // Pack 10 canonical limbs (26,25,...) into 5x51-bit -> 4x64-bit -> 32 LE bytes.
  let l0 = (t0 | (t1 << 26)).reinterpret_as_uint64()
  let l1 = (t2 | (t3 << 26)).reinterpret_as_uint64()
  let l2 = (t4 | (t5 << 26)).reinterpret_as_uint64()
  let l3 = (t6 | (t7 << 26)).reinterpret_as_uint64()
  let l4 = (t8 | (t9 << 26)).reinterpret_as_uint64()
  let u0 = l0 | (l1 << 51)
  let u1 = (l1 >> 13) | (l2 << 38)
  let u2 = (l2 >> 26) | (l3 << 25)
  let u3 = (l3 >> 39) | (l4 << 12)
  write_u64_le(out, 0, u0)
  write_u64_le(out, 8, u1)
  write_u64_le(out, 16, u2)
  write_u64_le(out, 24, u3)
}

///|
fn write_u64_le(dst : FixedArray[Byte], off : Int32, v : UInt64) -> Unit {
  dst[off] = v.to_byte()
  dst[off + 1] = (v >> 8).to_byte()
  dst[off + 2] = (v >> 16).to_byte()
  dst[off + 3] = (v >> 24).to_byte()
  dst[off + 4] = (v >> 32).to_byte()
  dst[off + 5] = (v >> 40).to_byte()
  dst[off + 6] = (v >> 48).to_byte()
  dst[off + 7] = (v >> 56).to_byte()
}
