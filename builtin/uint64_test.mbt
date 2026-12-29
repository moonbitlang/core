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
test "UInt64::min, UInt64::max and UInt64::clamp" {
  @test.assert_eq(UInt64(1).min(2), 1)
  @test.assert_eq(UInt64(2).min(1), 1)
  @test.assert_eq(UInt64(2).max(1), 2)
  @test.assert_eq(UInt64(1).max(2), 2)
  @test.assert_eq(UInt64(1).clamp(min=0, max=2), 1)
  @test.assert_eq(UInt64(0).clamp(min=1, max=2), 1)
  @test.assert_eq(UInt64(3).clamp(min=1, max=2), 2)
  @test.assert_eq(UInt64(7).clamp(min=7, max=7), 7)
}

///|
test "UInt64::min, UInt64::max and UInt64::clamp at the extremes" {
  let zero = UInt64(0)
  let top = 0xFFFF_FFFF_FFFF_FFFFUL
  // 2^63 is negative when reinterpreted as Int64, so these pin unsigned order.
  let high_bit = 0x8000_0000_0000_0000UL
  let below_high_bit = 0x7FFF_FFFF_FFFF_FFFFUL
  @test.assert_eq(zero.min(top), zero)
  @test.assert_eq(top.min(zero), zero)
  @test.assert_eq(zero.max(top), top)
  @test.assert_eq(top.max(zero), top)
  @test.assert_eq(high_bit.min(below_high_bit), below_high_bit)
  @test.assert_eq(below_high_bit.max(high_bit), high_bit)
  @test.assert_eq(top.min(top), top)
  @test.assert_eq(top.clamp(min=zero, max=top), top)
  @test.assert_eq(zero.clamp(min=zero, max=top), zero)
  @test.assert_eq(top.clamp(min=zero, max=high_bit), high_bit)
  @test.assert_eq(zero.clamp(min=high_bit, max=top), high_bit)
  @test.assert_eq(high_bit.clamp(min=1, max=below_high_bit), below_high_bit)
  @test.assert_eq(below_high_bit.clamp(min=high_bit, max=top), high_bit)
  @test.assert_eq(top.clamp(min=top, max=top), top)
}

///|
#panic
test "UInt64::clamp with invalid range" {
  ignore(UInt64(1).clamp(min=2, max=1))
}

///|
#panic
test "UInt64::clamp with invalid range at the extremes" {
  ignore(UInt64(0).clamp(min=0xFFFF_FFFF_FFFF_FFFFUL, max=0))
}

///|
test "UInt64::mul_hi boundary and carry cases" {
  let max = 0xFFFF_FFFF_FFFF_FFFFUL
  let half = 0x1_0000_0000UL
  let top_bit = 0x8000_0000_0000_0000UL
  // Zero and identity
  @test.assert_eq(0UL.mul_hi(0UL), 0UL)
  @test.assert_eq(0UL.mul_hi(max), 0UL)
  @test.assert_eq(max.mul_hi(0UL), 0UL)
  @test.assert_eq(1UL.mul_hi(max), 0UL)
  @test.assert_eq(max.mul_hi(1UL), 0UL)
  // Exact powers of two
  @test.assert_eq(half.mul_hi(half), 1UL)
  @test.assert_eq(top_bit.mul_hi(2UL), 1UL)
  @test.assert_eq(top_bit.mul_hi(top_bit), 0x4000_0000_0000_0000UL)
  // Max * Max = (2^64 - 2) * 2^64 + 1
  @test.assert_eq(max.mul_hi(max), 0xFFFF_FFFF_FFFF_FFFEUL)
  @test.assert_eq(max * max, 1UL)
  // Max * 2 = 1 * 2^64 + (2^64 - 2)
  @test.assert_eq(max.mul_hi(2UL), 1UL)
  // Carry propagation across both 32-bit boundaries:
  // (2^32 - 1)^2 = 2^64 - 2^33 + 1 -> hi = 0
  @test.assert_eq(0xFFFF_FFFFUL.mul_hi(0xFFFF_FFFFUL), 0UL)
  // 0xFFFF_FFFF_FFFF_FFFF * 0xFFFF_FFFF = (2^32 - 1) * 2^64 - (2^32 - 1)
  // => hi = 2^32 - 2 = 0xFFFF_FFFE
  @test.assert_eq(max.mul_hi(0xFFFF_FFFFUL), 0xFFFF_FFFEUL)
  // Commutativity and non-trivial wyhash-like constants
  let a = 0xa076_1d64_78bd_642fUL
  let b = 0xe703_7ed1_a0b4_28dbUL
  @test.assert_eq(a.mul_hi(b), 0x90cc_c565_88c0_8119UL)
  @test.assert_eq(b.mul_hi(a), 0x90cc_c565_88c0_8119UL)
  // Cross-check against exact bit-by-bit 128-bit shift-and-add multiplication.
  let samples = [
    0UL, 1UL, 2UL, 0xFFFF_FFFFUL, 0x1_0000_0000UL, 0x7FFF_FFFF_FFFF_FFFFUL, top_bit,
    max, 0x0123_4567_89ab_cdefUL, 0xfedc_ba98_7654_3210UL,
  ]
  for x in samples {
    for y in samples {
      // Shift-and-add 128-bit reference: (hi, lo) = x * y
      let mut hi = 0UL
      let mut lo = 0UL
      for bit in 0..<64 {
        if ((y >> bit) & 1UL) != 0UL {
          let add_lo = if bit == 0 { x } else { x << bit }
          let add_hi = if bit == 0 { 0UL } else { x >> (64 - bit) }
          let new_lo = lo + add_lo
          let carry = if new_lo < lo { 1UL } else { 0UL }
          lo = new_lo
          hi = hi + add_hi + carry
        }
      }
      @test.assert_eq(x.mul_hi(y), hi)
      @test.assert_eq(x * y, lo)
    }
  }
}
