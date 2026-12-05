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
/// Radix-2^51 field element in GF(2^255 - 19):
/// `l0 + 2^51 * l1 + 2^102 * l2 + 2^153 * l3 + 2^204 * l4`.
priv struct Fe {
  mut l0 : UInt64
  mut l1 : UInt64
  mut l2 : UInt64
  mut l3 : UInt64
  mut l4 : UInt64
}

///|
const MASK51 : UInt64 = 0x7_ffff_ffff_ffffUL

///|
const A24 : UInt64 = 121665UL

///|
/// `2 * p = 2 * (2^255 - 19)` in radix-2^51:
/// `(2^52 - 38) + (2^52 - 2) * (2^51 + 2^102 + 2^153 + 2^204)`.
const TWO_P_0 : UInt64 = 0xf_ffff_ffff_ffdaUL

///|
const TWO_P_I : UInt64 = 0xf_ffff_ffff_fffeUL

///|
/// Runtime-allocated zero slot used as a constant-time mask barrier on the
/// native C backend (same strategy as `crypto/subtle`).
let native_barrier_zero : FixedArray[UInt64] = FixedArray::make(1, 0UL)

///|
#inline
fn value_barrier_u64(x : UInt64) -> UInt64 {
  // SAFETY: `native_barrier_zero` always has length 1.
  x ^ native_barrier_zero.unsafe_get(0)
}

///|
/// Reinterpret a native `Bool` (`int32_t` `0` or `1` in the C backend) as
/// `UInt32` without `Bool::to_uint64()`'s `if` branch.
fn bool_to_u32(b : Bool) -> UInt32 = "%identity"

///|
/// Branchless unsigned 64-bit carry bit (`0UL` or `1UL`) for `sum = a + b`.
/// Emits `(uint64_t)(uint32_t)(sum < a)` in C without `Bool::to_uint64()`'s
/// `if` branch (for example, Clang lowers this to `cmp`/`cset` or `cmpq`/`setb`
/// at `-O0` and `adds`/`adc` or `addq`/`adcq` at `-O2` on AArch64/x86-64; exact
/// code generation still depends on the C compiler and target architecture).
#inline
fn add_carry_u64(a : UInt64, sum : UInt64) -> UInt64 {
  bool_to_u32(sum < a).to_uint64()
}

///|
/// Result of a 64x64 -> 128-bit unsigned multiplication.
#valtype
priv struct UMul {
  lo : UInt64
  hi : UInt64
}

///|
/// `hi * 2^64 + lo == a * b`. On the native backend `#intrinsic("%u64.mul_wide")`
/// lowers to the runtime wide-multiply helper (128-bit `unsigned __int128`
/// where supported by the C compiler, with a portable 32-bit fallback).
#intrinsic("%u64.mul_wide")
fn umul_wide(a : UInt64, b : UInt64) -> UMul {
  let mask = 0xffff_ffffUL
  let alo = a & mask
  let ahi = a >> 32
  let blo = b & mask
  let bhi = b >> 32
  let ll = alo * blo
  let lh = alo * bhi
  let hl = ahi * blo
  let mid = (ll >> 32) + (lh & mask) + (hl & mask)
  let hi = ahi * bhi + (lh >> 32) + (hl >> 32) + (mid >> 32)
  { lo: a * b, hi, }
}

///|
fn Fe::zero() -> Fe {
  { l0: 0UL, l1: 0UL, l2: 0UL, l3: 0UL, l4: 0UL, }
}

///|
fn Fe::one() -> Fe {
  { l0: 1UL, l1: 0UL, l2: 0UL, l3: 0UL, l4: 0UL, }
}

///|
#inline
fn fe_zeroize(a : Fe) -> Unit {
  a.l0 = 0UL
  a.l1 = 0UL
  a.l2 = 0UL
  a.l3 = 0UL
  a.l4 = 0UL
}

///|
#inline
fn fe_copy(dst : Fe, src : Fe) -> Unit {
  dst.l0 = src.l0
  dst.l1 = src.l1
  dst.l2 = src.l2
  dst.l3 = src.l3
  dst.l4 = src.l4
}

///|
/// Alignment-safe little-endian 64-bit load from `Bytes`.
#inline
fn read_u64_le_bytes(src : Bytes, off : Int32) -> UInt64 {
  src.unsafe_get(off).to_uint64() |
  (src.unsafe_get(off + 1).to_uint64() << 8) |
  (src.unsafe_get(off + 2).to_uint64() << 16) |
  (src.unsafe_get(off + 3).to_uint64() << 24) |
  (src.unsafe_get(off + 4).to_uint64() << 32) |
  (src.unsafe_get(off + 5).to_uint64() << 40) |
  (src.unsafe_get(off + 6).to_uint64() << 48) |
  (src.unsafe_get(off + 7).to_uint64() << 56)
}

///|
/// Alignment-safe little-endian 64-bit store to `FixedArray[Byte]`.
#inline
fn write_u64_le_fixed(dst : FixedArray[Byte], off : Int32, v : UInt64) -> Unit {
  dst.unsafe_set(off, v.to_byte())
  dst.unsafe_set(off + 1, (v >> 8).to_byte())
  dst.unsafe_set(off + 2, (v >> 16).to_byte())
  dst.unsafe_set(off + 3, (v >> 24).to_byte())
  dst.unsafe_set(off + 4, (v >> 32).to_byte())
  dst.unsafe_set(off + 5, (v >> 40).to_byte())
  dst.unsafe_set(off + 6, (v >> 48).to_byte())
  dst.unsafe_set(off + 7, (v >> 56).to_byte())
}

///|
/// Decode a 32-byte little-endian u-coordinate into `out`, masking bit 255
/// per RFC 7748 Section 5.
fn fe_from_bytes(out : Fe, src : BytesView) -> Unit {
  let data = src.data()
  let off = src.start_offset()
  // SAFETY: Caller guarantees `src.length() == 32`.
  let w0 = read_u64_le_bytes(data, off)
  let w1 = read_u64_le_bytes(data, off + 8)
  let w2 = read_u64_le_bytes(data, off + 16)
  let w3 = read_u64_le_bytes(data, off + 24)
  out.l0 = w0 & MASK51
  out.l1 = ((w0 >> 51) | (w1 << 13)) & MASK51
  out.l2 = ((w1 >> 38) | (w2 << 26)) & MASK51
  out.l3 = ((w2 >> 25) | (w3 << 39)) & MASK51
  // Bit 63 of `w3` (bit 255 of the input) shifts to bit 51 and is cleared by MASK51.
  out.l4 = (w3 >> 12) & MASK51
}

///|
/// Canonically reduce `a` modulo `p = 2^255 - 19` in constant time and encode
/// it as 32 little-endian bytes.
fn fe_to_bytes(a : Fe) -> Bytes {
  let mut l0 = a.l0
  let mut l1 = a.l1
  let mut l2 = a.l2
  let mut l3 = a.l3
  let mut l4 = a.l4

  // Carry pass 1.
  l1 += l0 >> 51
  l0 = l0 & MASK51
  l2 += l1 >> 51
  l1 = l1 & MASK51
  l3 += l2 >> 51
  l2 = l2 & MASK51
  l4 += l3 >> 51
  l3 = l3 & MASK51
  l0 += (l4 >> 51) * 19UL
  l4 = l4 & MASK51

  // Carry pass 2: guarantees every limb < 2^51, so the value lies in [0, 2^255 - 1].
  l1 += l0 >> 51
  l0 = l0 & MASK51
  l2 += l1 >> 51
  l1 = l1 & MASK51
  l3 += l2 >> 51
  l2 = l2 & MASK51
  l4 += l3 >> 51
  l3 = l3 & MASK51
  l0 += (l4 >> 51) * 19UL
  l4 = l4 & MASK51

  // Constant-time conditional subtraction of p = 2^255 - 19:
  // Compute t = v + 19 = (v - p) + 2^255; bit 51 of t4 is 1 iff v >= p.
  let mut t0 = l0 + 19UL
  let mut t1 = l1 + (t0 >> 51)
  t0 = t0 & MASK51
  let mut t2 = l2 + (t1 >> 51)
  t1 = t1 & MASK51
  let mut t3 = l3 + (t2 >> 51)
  t2 = t2 & MASK51
  let mut t4 = l4 + (t3 >> 51)
  t3 = t3 & MASK51

  let mask = value_barrier_u64(0UL - (t4 >> 51))
  let inv_mask = mask.lnot()
  t4 = t4 & MASK51
  l0 = (l0 & inv_mask) | (t0 & mask)
  l1 = (l1 & inv_mask) | (t1 & mask)
  l2 = (l2 & inv_mask) | (t2 & mask)
  l3 = (l3 & inv_mask) | (t3 & mask)
  l4 = (l4 & inv_mask) | (t4 & mask)

  let w0 = l0 | (l1 << 51)
  let w1 = (l1 >> 13) | (l2 << 38)
  let w2 = (l2 >> 26) | (l3 << 25)
  let w3 = (l3 >> 39) | (l4 << 12)

  let out = FixedArray::make(X25519_KEY_LEN, b'\x00')
  write_u64_le_fixed(out, 0, w0)
  write_u64_le_fixed(out, 8, w1)
  write_u64_le_fixed(out, 16, w2)
  write_u64_le_fixed(out, 24, w3)
  out.unsafe_reinterpret_as_bytes()
}

///|
#inline
fn fe_add(out : Fe, a : Fe, b : Fe) -> Unit {
  out.l0 = a.l0 + b.l0
  out.l1 = a.l1 + b.l1
  out.l2 = a.l2 + b.l2
  out.l3 = a.l3 + b.l3
  out.l4 = a.l4 + b.l4
}

///|
/// Subtract `b` from `a` modulo `p` by adding `2 * p`.
/// Requires `b`'s limbs to be reduced (`< 2^52 - 38`, guaranteed for outputs of
/// `fe_mul`, `fe_square`, `fe_mul_a24`, and `fe_from_bytes`).
#inline
fn fe_sub(out : Fe, a : Fe, b : Fe) -> Unit {
  out.l0 = a.l0 + TWO_P_0 - b.l0
  out.l1 = a.l1 + TWO_P_I - b.l1
  out.l2 = a.l2 + TWO_P_I - b.l2
  out.l3 = a.l3 + TWO_P_I - b.l3
  out.l4 = a.l4 + TWO_P_I - b.l4
}

///|
/// Constant-time conditional swap of `a` and `b` when `swap == 1` (no-op when
/// `swap == 0`).
#inline
fn fe_cswap(a : Fe, b : Fe, swap : Int32) -> Unit {
  let mask = value_barrier_u64(0UL - swap.to_uint64())
  let t0 = mask & (a.l0 ^ b.l0)
  a.l0 = a.l0 ^ t0
  b.l0 = b.l0 ^ t0
  let t1 = mask & (a.l1 ^ b.l1)
  a.l1 = a.l1 ^ t1
  b.l1 = b.l1 ^ t1
  let t2 = mask & (a.l2 ^ b.l2)
  a.l2 = a.l2 ^ t2
  b.l2 = b.l2 ^ t2
  let t3 = mask & (a.l3 ^ b.l3)
  a.l3 = a.l3 ^ t3
  b.l3 = b.l3 ^ t3
  let t4 = mask & (a.l4 ^ b.l4)
  a.l4 = a.l4 ^ t4
  b.l4 = b.l4 ^ t4
}

///|
/// Multiply `a` by `a24 = 121665` modulo `p`.
/// Accepts inputs with limbs `< 2^53`; outputs limbs `< 2^51 + 2`.
fn fe_mul_a24(out : Fe, a : Fe) -> Unit {
  let p0 = umul_wide(a.l0, A24)
  let p1 = umul_wide(a.l1, A24)
  let p2 = umul_wide(a.l2, A24)
  let p3 = umul_wide(a.l3, A24)
  let p4 = umul_wide(a.l4, A24)

  let mut r0 = p0.lo & MASK51
  let c0 = (p0.hi << 13) | (p0.lo >> 51)

  let lo1 = p1.lo + c0
  let hi1 = p1.hi + add_carry_u64(p1.lo, lo1)
  let mut r1 = lo1 & MASK51
  let c1 = (hi1 << 13) | (lo1 >> 51)

  let lo2 = p2.lo + c1
  let hi2 = p2.hi + add_carry_u64(p2.lo, lo2)
  let r2 = lo2 & MASK51
  let c2 = (hi2 << 13) | (lo2 >> 51)

  let lo3 = p3.lo + c2
  let hi3 = p3.hi + add_carry_u64(p3.lo, lo3)
  let r3 = lo3 & MASK51
  let c3 = (hi3 << 13) | (lo3 >> 51)

  let lo4 = p4.lo + c3
  let hi4 = p4.hi + add_carry_u64(p4.lo, lo4)
  let r4 = lo4 & MASK51
  let c4 = (hi4 << 13) | (lo4 >> 51)

  r0 += c4 * 19UL
  let c0_2 = r0 >> 51
  r0 = r0 & MASK51
  r1 += c0_2

  out.l0 = r0
  out.l1 = r1
  out.l2 = r2
  out.l3 = r3
  out.l4 = r4
}

///|
/// Multiply `a` and `b` modulo `p = 2^255 - 19`.
/// Accepts inputs with limbs `< 2^53`; outputs limbs `< 2^51 + 2^12`.
/// `out` may alias `a` or `b`.
fn fe_mul(out : Fe, a : Fe, b : Fe) -> Unit {
  let a0 = a.l0
  let a1 = a.l1
  let a2 = a.l2
  let a3 = a.l3
  let a4 = a.l4
  let b0 = b.l0
  let b1 = b.l1
  let b2 = b.l2
  let b3 = b.l3
  let b4 = b.l4

  let b1_19 = b1 * 19UL
  let b2_19 = b2 * 19UL
  let b3_19 = b3 * 19UL
  let b4_19 = b4 * 19UL

  // r0 = a0*b0 + a1*b4_19 + a2*b3_19 + a3*b2_19 + a4*b1_19
  let p = umul_wide(a0, b0)
  let mut r0_lo = p.lo
  let mut r0_hi = p.hi
  let p = umul_wide(a1, b4_19)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo
  let p = umul_wide(a2, b3_19)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo
  let p = umul_wide(a3, b2_19)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo
  let p = umul_wide(a4, b1_19)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo

  // r1 = a0*b1 + a1*b0 + a2*b4_19 + a3*b3_19 + a4*b2_19
  let p = umul_wide(a0, b1)
  let mut r1_lo = p.lo
  let mut r1_hi = p.hi
  let p = umul_wide(a1, b0)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo
  let p = umul_wide(a2, b4_19)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo
  let p = umul_wide(a3, b3_19)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo
  let p = umul_wide(a4, b2_19)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo

  // r2 = a0*b2 + a1*b1 + a2*b0 + a3*b4_19 + a4*b3_19
  let p = umul_wide(a0, b2)
  let mut r2_lo = p.lo
  let mut r2_hi = p.hi
  let p = umul_wide(a1, b1)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo
  let p = umul_wide(a2, b0)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo
  let p = umul_wide(a3, b4_19)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo
  let p = umul_wide(a4, b3_19)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo

  // r3 = a0*b3 + a1*b2 + a2*b1 + a3*b0 + a4*b4_19
  let p = umul_wide(a0, b3)
  let mut r3_lo = p.lo
  let mut r3_hi = p.hi
  let p = umul_wide(a1, b2)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo
  let p = umul_wide(a2, b1)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo
  let p = umul_wide(a3, b0)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo
  let p = umul_wide(a4, b4_19)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo

  // r4 = a0*b4 + a1*b3 + a2*b2 + a3*b1 + a4*b0
  let p = umul_wide(a0, b4)
  let mut r4_lo = p.lo
  let mut r4_hi = p.hi
  let p = umul_wide(a1, b3)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo
  let p = umul_wide(a2, b2)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo
  let p = umul_wide(a3, b1)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo
  let p = umul_wide(a4, b0)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo

  // Carry propagation.
  let mut l0 = r0_lo & MASK51
  let c0 = (r0_hi << 13) | (r0_lo >> 51)

  let lo = r1_lo + c0
  r1_hi += add_carry_u64(r1_lo, lo)
  let mut l1 = lo & MASK51
  let c1 = (r1_hi << 13) | (lo >> 51)

  let lo = r2_lo + c1
  r2_hi += add_carry_u64(r2_lo, lo)
  let l2 = lo & MASK51
  let c2 = (r2_hi << 13) | (lo >> 51)

  let lo = r3_lo + c2
  r3_hi += add_carry_u64(r3_lo, lo)
  let l3 = lo & MASK51
  let c3 = (r3_hi << 13) | (lo >> 51)

  let lo = r4_lo + c3
  r4_hi += add_carry_u64(r4_lo, lo)
  let l4 = lo & MASK51
  let c4 = (r4_hi << 13) | (lo >> 51)

  l0 += c4 * 19UL
  let c0_2 = l0 >> 51
  l0 = l0 & MASK51
  l1 += c0_2

  out.l0 = l0
  out.l1 = l1
  out.l2 = l2
  out.l3 = l3
  out.l4 = l4
}

///|
/// Square `a` modulo `p = 2^255 - 19` (15 wide multiplies).
/// Accepts inputs with limbs `< 2^53`; outputs limbs `< 2^51 + 2^12`.
/// `out` may alias `a`.
fn fe_square(out : Fe, a : Fe) -> Unit {
  let a0 = a.l0
  let a1 = a.l1
  let a2 = a.l2
  let a3 = a.l3
  let a4 = a.l4

  let a0_2 = a0 * 2UL
  let a1_2 = a1 * 2UL
  let a1_38 = a1 * 38UL
  let a2_38 = a2 * 38UL
  let a3_19 = a3 * 19UL
  let a3_38 = a3 * 38UL
  let a4_19 = a4 * 19UL

  // r0 = a0*a0 + a1_38*a4 + a2_38*a3
  let p = umul_wide(a0, a0)
  let mut r0_lo = p.lo
  let mut r0_hi = p.hi
  let p = umul_wide(a1_38, a4)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo
  let p = umul_wide(a2_38, a3)
  let lo = r0_lo + p.lo
  r0_hi += p.hi + add_carry_u64(r0_lo, lo)
  r0_lo = lo

  // r1 = a0_2*a1 + a2_38*a4 + a3_19*a3
  let p = umul_wide(a0_2, a1)
  let mut r1_lo = p.lo
  let mut r1_hi = p.hi
  let p = umul_wide(a2_38, a4)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo
  let p = umul_wide(a3_19, a3)
  let lo = r1_lo + p.lo
  r1_hi += p.hi + add_carry_u64(r1_lo, lo)
  r1_lo = lo

  // r2 = a0_2*a2 + a1*a1 + a3_38*a4
  let p = umul_wide(a0_2, a2)
  let mut r2_lo = p.lo
  let mut r2_hi = p.hi
  let p = umul_wide(a1, a1)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo
  let p = umul_wide(a3_38, a4)
  let lo = r2_lo + p.lo
  r2_hi += p.hi + add_carry_u64(r2_lo, lo)
  r2_lo = lo

  // r3 = a0_2*a3 + a1_2*a2 + a4_19*a4
  let p = umul_wide(a0_2, a3)
  let mut r3_lo = p.lo
  let mut r3_hi = p.hi
  let p = umul_wide(a1_2, a2)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo
  let p = umul_wide(a4_19, a4)
  let lo = r3_lo + p.lo
  r3_hi += p.hi + add_carry_u64(r3_lo, lo)
  r3_lo = lo

  // r4 = a0_2*a4 + a1_2*a3 + a2*a2
  let p = umul_wide(a0_2, a4)
  let mut r4_lo = p.lo
  let mut r4_hi = p.hi
  let p = umul_wide(a1_2, a3)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo
  let p = umul_wide(a2, a2)
  let lo = r4_lo + p.lo
  r4_hi += p.hi + add_carry_u64(r4_lo, lo)
  r4_lo = lo

  // Carry propagation.
  let mut l0 = r0_lo & MASK51
  let c0 = (r0_hi << 13) | (r0_lo >> 51)

  let lo = r1_lo + c0
  r1_hi += add_carry_u64(r1_lo, lo)
  let mut l1 = lo & MASK51
  let c1 = (r1_hi << 13) | (lo >> 51)

  let lo = r2_lo + c1
  r2_hi += add_carry_u64(r2_lo, lo)
  let l2 = lo & MASK51
  let c2 = (r2_hi << 13) | (lo >> 51)

  let lo = r3_lo + c2
  r3_hi += add_carry_u64(r3_lo, lo)
  let l3 = lo & MASK51
  let c3 = (r3_hi << 13) | (lo >> 51)

  let lo = r4_lo + c3
  r4_hi += add_carry_u64(r4_lo, lo)
  let l4 = lo & MASK51
  let c4 = (r4_hi << 13) | (lo >> 51)

  l0 += c4 * 19UL
  let c0_2 = l0 >> 51
  l0 = l0 & MASK51
  l1 += c0_2

  out.l0 = l0
  out.l1 = l1
  out.l2 = l2
  out.l3 = l3
  out.l4 = l4
}
