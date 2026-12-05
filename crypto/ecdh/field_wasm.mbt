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
/// Radix-2^25.5 signed field element in GF(2^255 - 19) (Ref10 layout):
/// 10 signed limbs with alternating 26-bit (even) and 25-bit (odd) radices.
/// Uses native 64-bit integer multiplies on `wasm` and `wasm-gc` without
/// requiring 128-bit arithmetic.
priv struct Fe {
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
const A24_I64 : Int64 = 121665L

///|
const MASK26_I64 : Int64 = 0x3ff_ffffL

///|
const MASK25_I64 : Int64 = 0x1ff_ffffL

///|
fn Fe::zero() -> Fe {
  { h0: 0, h1: 0, h2: 0, h3: 0, h4: 0, h5: 0, h6: 0, h7: 0, h8: 0, h9: 0, }
}

///|
fn Fe::one() -> Fe {
  { h0: 1, h1: 0, h2: 0, h3: 0, h4: 0, h5: 0, h6: 0, h7: 0, h8: 0, h9: 0, }
}

///|
#inline
fn fe_zeroize(a : Fe) -> Unit {
  a.h0 = 0
  a.h1 = 0
  a.h2 = 0
  a.h3 = 0
  a.h4 = 0
  a.h5 = 0
  a.h6 = 0
  a.h7 = 0
  a.h8 = 0
  a.h9 = 0
}

///|
#inline
fn fe_copy(dst : Fe, src : Fe) -> Unit {
  dst.h0 = src.h0
  dst.h1 = src.h1
  dst.h2 = src.h2
  dst.h3 = src.h3
  dst.h4 = src.h4
  dst.h5 = src.h5
  dst.h6 = src.h6
  dst.h7 = src.h7
  dst.h8 = src.h8
  dst.h9 = src.h9
}

///|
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
/// Centered signed carry propagation on 10 `Int64` accumulators, storing the
/// reduced limbs into `out`.
#inline
fn carry_store(
  out : Fe,
  i0 : Int64,
  i1 : Int64,
  i2 : Int64,
  i3 : Int64,
  i4 : Int64,
  i5 : Int64,
  i6 : Int64,
  i7 : Int64,
  i8 : Int64,
  i9 : Int64,
) -> Unit {
  let mut h0 = i0
  let mut h1 = i1
  let mut h2 = i2
  let mut h3 = i3
  let mut h4 = i4
  let mut h5 = i5
  let mut h6 = i6
  let mut h7 = i7
  let mut h8 = i8
  let mut h9 = i9

  let c0 = (h0 + (1L << 25)) >> 26
  h1 += c0
  h0 -= c0 << 26

  let c4 = (h4 + (1L << 25)) >> 26
  h5 += c4
  h4 -= c4 << 26

  let c1 = (h1 + (1L << 24)) >> 25
  h2 += c1
  h1 -= c1 << 25

  let c5 = (h5 + (1L << 24)) >> 25
  h6 += c5
  h5 -= c5 << 25

  let c2 = (h2 + (1L << 25)) >> 26
  h3 += c2
  h2 -= c2 << 26

  let c6 = (h6 + (1L << 25)) >> 26
  h7 += c6
  h6 -= c6 << 26

  let c3 = (h3 + (1L << 24)) >> 25
  h4 += c3
  h3 -= c3 << 25

  let c7 = (h7 + (1L << 24)) >> 25
  h8 += c7
  h7 -= c7 << 25

  let c4b = (h4 + (1L << 25)) >> 26
  h5 += c4b
  h4 -= c4b << 26

  let c8 = (h8 + (1L << 25)) >> 26
  h9 += c8
  h8 -= c8 << 26

  let c9 = (h9 + (1L << 24)) >> 25
  h0 += c9 * 19L
  h9 -= c9 << 25

  let c0b = (h0 + (1L << 25)) >> 26
  h1 += c0b
  h0 -= c0b << 26

  out.h0 = h0.to_int()
  out.h1 = h1.to_int()
  out.h2 = h2.to_int()
  out.h3 = h3.to_int()
  out.h4 = h4.to_int()
  out.h5 = h5.to_int()
  out.h6 = h6.to_int()
  out.h7 = h7.to_int()
  out.h8 = h8.to_int()
  out.h9 = h9.to_int()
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
  let h0 = (w0 & 0x3ff_ffffUL).reinterpret_as_int64()
  let h1 = ((w0 >> 26) & 0x1ff_ffffUL).reinterpret_as_int64()
  let h2 = (((w0 >> 51) | (w1 << 13)) & 0x3ff_ffffUL).reinterpret_as_int64()
  let h3 = ((w1 >> 13) & 0x1ff_ffffUL).reinterpret_as_int64()
  let h4 = ((w1 >> 38) & 0x3ff_ffffUL).reinterpret_as_int64()
  let h5 = (w2 & 0x1ff_ffffUL).reinterpret_as_int64()
  let h6 = ((w2 >> 25) & 0x3ff_ffffUL).reinterpret_as_int64()
  let h7 = (((w2 >> 51) | (w3 << 13)) & 0x1ff_ffffUL).reinterpret_as_int64()
  let h8 = ((w3 >> 12) & 0x3ff_ffffUL).reinterpret_as_int64()
  // Bit 63 of `w3` (bit 255 of the input) shifts to bit 25 and is cleared by 0x1ff_ffff.
  let h9 = ((w3 >> 38) & 0x1ff_ffffUL).reinterpret_as_int64()
  carry_store(out, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}

///|
/// Canonically reduce `a` modulo `p = 2^255 - 19` in constant time and encode
/// it as 32 little-endian bytes.
fn fe_to_bytes(a : Fe) -> Bytes {
  let mut h0 = a.h0.to_int64()
  let mut h1 = a.h1.to_int64()
  let mut h2 = a.h2.to_int64()
  let mut h3 = a.h3.to_int64()
  let mut h4 = a.h4.to_int64()
  let mut h5 = a.h5.to_int64()
  let mut h6 = a.h6.to_int64()
  let mut h7 = a.h7.to_int64()
  let mut h8 = a.h8.to_int64()
  let mut h9 = a.h9.to_int64()

  // Two floor-carry passes normalize all limbs into [0, 2^26-1] / [0, 2^25-1],
  // guaranteeing the represented integer lies in [0, 2^255 - 1].
  for _ in 0..<2 {
    h1 += h0 >> 26
    h0 = h0 & MASK26_I64
    h2 += h1 >> 25
    h1 = h1 & MASK25_I64
    h3 += h2 >> 26
    h2 = h2 & MASK26_I64
    h4 += h3 >> 25
    h3 = h3 & MASK25_I64
    h5 += h4 >> 26
    h4 = h4 & MASK26_I64
    h6 += h5 >> 25
    h5 = h5 & MASK25_I64
    h7 += h6 >> 26
    h6 = h6 & MASK26_I64
    h8 += h7 >> 25
    h7 = h7 & MASK25_I64
    h9 += h8 >> 26
    h8 = h8 & MASK26_I64
    h0 += (h9 >> 25) * 19L
    h9 = h9 & MASK25_I64
  }

  // Constant-time conditional subtraction of p = 2^255 - 19:
  // Compute t = v + 19 = (v - p) + 2^255; bit 25 of t9 is 1 iff v >= p.
  let mut t0 = h0 + 19L
  let mut t1 = h1 + (t0 >> 26)
  t0 = t0 & MASK26_I64
  let mut t2 = h2 + (t1 >> 25)
  t1 = t1 & MASK25_I64
  let mut t3 = h3 + (t2 >> 26)
  t2 = t2 & MASK26_I64
  let mut t4 = h4 + (t3 >> 25)
  t3 = t3 & MASK25_I64
  let mut t5 = h5 + (t4 >> 26)
  t4 = t4 & MASK26_I64
  let mut t6 = h6 + (t5 >> 25)
  t5 = t5 & MASK25_I64
  let mut t7 = h7 + (t6 >> 26)
  t6 = t6 & MASK26_I64
  let mut t8 = h8 + (t7 >> 25)
  t7 = t7 & MASK25_I64
  let mut t9 = h9 + (t8 >> 26)
  t8 = t8 & MASK26_I64

  let mask = 0L - (t9 >> 25)
  let inv_mask = mask.lnot()
  t9 = t9 & MASK25_I64

  h0 = (h0 & inv_mask) | (t0 & mask)
  h1 = (h1 & inv_mask) | (t1 & mask)
  h2 = (h2 & inv_mask) | (t2 & mask)
  h3 = (h3 & inv_mask) | (t3 & mask)
  h4 = (h4 & inv_mask) | (t4 & mask)
  h5 = (h5 & inv_mask) | (t5 & mask)
  h6 = (h6 & inv_mask) | (t6 & mask)
  h7 = (h7 & inv_mask) | (t7 & mask)
  h8 = (h8 & inv_mask) | (t8 & mask)
  h9 = (h9 & inv_mask) | (t9 & mask)

  // Pack 10 limbs into 5 51-bit words, then 4 little-endian 64-bit words.
  let l0 = (h0 | (h1 << 26)).reinterpret_as_uint64()
  let l1 = (h2 | (h3 << 26)).reinterpret_as_uint64()
  let l2 = (h4 | (h5 << 26)).reinterpret_as_uint64()
  let l3 = (h6 | (h7 << 26)).reinterpret_as_uint64()
  let l4 = (h8 | (h9 << 26)).reinterpret_as_uint64()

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
  out.h0 = a.h0 + b.h0
  out.h1 = a.h1 + b.h1
  out.h2 = a.h2 + b.h2
  out.h3 = a.h3 + b.h3
  out.h4 = a.h4 + b.h4
  out.h5 = a.h5 + b.h5
  out.h6 = a.h6 + b.h6
  out.h7 = a.h7 + b.h7
  out.h8 = a.h8 + b.h8
  out.h9 = a.h9 + b.h9
}

///|
#inline
fn fe_sub(out : Fe, a : Fe, b : Fe) -> Unit {
  out.h0 = a.h0 - b.h0
  out.h1 = a.h1 - b.h1
  out.h2 = a.h2 - b.h2
  out.h3 = a.h3 - b.h3
  out.h4 = a.h4 - b.h4
  out.h5 = a.h5 - b.h5
  out.h6 = a.h6 - b.h6
  out.h7 = a.h7 - b.h7
  out.h8 = a.h8 - b.h8
  out.h9 = a.h9 - b.h9
}

///|
/// Constant-time conditional swap of `a` and `b` when `swap == 1` (no-op when
/// `swap == 0`).
#inline
fn fe_cswap(a : Fe, b : Fe, swap : Int32) -> Unit {
  let mask = 0 - swap
  let t0 = mask & (a.h0 ^ b.h0)
  a.h0 = a.h0 ^ t0
  b.h0 = b.h0 ^ t0
  let t1 = mask & (a.h1 ^ b.h1)
  a.h1 = a.h1 ^ t1
  b.h1 = b.h1 ^ t1
  let t2 = mask & (a.h2 ^ b.h2)
  a.h2 = a.h2 ^ t2
  b.h2 = b.h2 ^ t2
  let t3 = mask & (a.h3 ^ b.h3)
  a.h3 = a.h3 ^ t3
  b.h3 = b.h3 ^ t3
  let t4 = mask & (a.h4 ^ b.h4)
  a.h4 = a.h4 ^ t4
  b.h4 = b.h4 ^ t4
  let t5 = mask & (a.h5 ^ b.h5)
  a.h5 = a.h5 ^ t5
  b.h5 = b.h5 ^ t5
  let t6 = mask & (a.h6 ^ b.h6)
  a.h6 = a.h6 ^ t6
  b.h6 = b.h6 ^ t6
  let t7 = mask & (a.h7 ^ b.h7)
  a.h7 = a.h7 ^ t7
  b.h7 = b.h7 ^ t7
  let t8 = mask & (a.h8 ^ b.h8)
  a.h8 = a.h8 ^ t8
  b.h8 = b.h8 ^ t8
  let t9 = mask & (a.h9 ^ b.h9)
  a.h9 = a.h9 ^ t9
  b.h9 = b.h9 ^ t9
}

///|
/// Multiply `a` by `a24 = 121665` modulo `p`.
fn fe_mul_a24(out : Fe, a : Fe) -> Unit {
  carry_store(
    out,
    a.h0.to_int64() * A24_I64,
    a.h1.to_int64() * A24_I64,
    a.h2.to_int64() * A24_I64,
    a.h3.to_int64() * A24_I64,
    a.h4.to_int64() * A24_I64,
    a.h5.to_int64() * A24_I64,
    a.h6.to_int64() * A24_I64,
    a.h7.to_int64() * A24_I64,
    a.h8.to_int64() * A24_I64,
    a.h9.to_int64() * A24_I64,
  )
}

///|
/// Multiply `f` and `g` modulo `p = 2^255 - 19`.
/// `out` may alias `f` or `g`.
fn fe_mul(out : Fe, f : Fe, g : Fe) -> Unit {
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

  carry_store(out, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}

///|
/// Square `f` modulo `p = 2^255 - 19` (55 64-bit multiplies).
/// `out` may alias `f`.
fn fe_square(out : Fe, f : Fe) -> Unit {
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
  let h1 = f0 * f1_2 + f2 * f9_38 + f3_2 * f8_19 + f4 * f7_38 + f5_2 * f6_19
  let h2 = f0 * f2_2 +
    f1 * f1_2 +
    f3_2 * f9_38 +
    f4_2 * f8_19 +
    f5_2 * f7_38 +
    f6 * f6_19
  let h3 = f0 * f3_2 + f1 * f2_2 + f4 * f9_38 + f5_2 * f8_19 + f6 * f7_38
  let h4 = f0 * f4_2 +
    f1_2 * f3_2 +
    f2 * f2 +
    f5_2 * f9_38 +
    f6_2 * f8_19 +
    f7 * f7_38
  let h5 = f0 * f5_2 + f1 * f4_2 + f2 * f3_2 + f6 * f9_38 + f7_2 * f8_19
  let h6 = f0 * f6_2 +
    f1_2 * f5_2 +
    f2 * f4_2 +
    f3 * f3_2 +
    f7_2 * f9_38 +
    f8 * f8_19
  let h7 = f0 * f7_2 + f1 * f6_2 + f2 * f5_2 + f3 * f4_2 + f8 * f9_38
  let h8 = f0_2 * f8 +
    f1_2 * f7_2 +
    f2 * f6_2 +
    f3_2 * f5_2 +
    f4 * f4 +
    f9 * f9_38
  let h9 = f0_2 * f9 + f1_2 * f8 + f2_2 * f7 + f3_2 * f6 + f4_2 * f5

  carry_store(out, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9)
}
