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
/// Radix-2^8.5 centered signed field element in GF(2^255 - 19) for the JS
/// backend: 30 signed `Int32` limbs with alternating 9-bit (even) and 8-bit
/// (odd) radices (`15 * 9 + 15 * 8 = 255` bits).
///
/// Every limb (`|h[2k]| <= 256`, `|h[2k+1]| <= 129` after carry; `<= 512`,
/// `<= 258` after `fe_add`/`fe_sub`) and every intermediate folded product sum
/// (`<= 107,933,928 < 2^27`) stays strictly inside `[-2^30, 2^30 - 1]`. This
/// keeps JS field arithmetic in pure 32-bit integer operations without `Double`
/// conversions or `BigInt`, avoiding secret-dependent integer-width overflow on
/// typical 31-bit Smi JS engines (exact JIT representations, guards, and
/// execution timing still depend on the JS engine version and configuration).
priv struct Fe {
  limbs : FixedArray[Int32]
}

///|
const A24_I32 : Int32 = 121665

///|
fn Fe::zero() -> Fe {
  { limbs: FixedArray::make(30, 0), }
}

///|
fn Fe::one() -> Fe {
  let limbs = FixedArray::make(30, 0)
  limbs.unsafe_set(0, 1)
  { limbs, }
}

///|
#inline
fn fe_zeroize(a : Fe) -> Unit {
  for i in 0..<30 {
    a.limbs.unsafe_set(i, 0)
  }
}

///|
#inline
fn fe_copy(dst : Fe, src : Fe) -> Unit {
  for i in 0..<30 {
    dst.limbs.unsafe_set(i, src.limbs.unsafe_get(i))
  }
}

///|
/// Centered signed carry propagation on 30 `Int32` accumulators (`|h[i]| < 2^27`),
/// storing tightly reduced limbs (`|out[2k]| <= 256`, `|out[2k+1]| <= 129`)
/// into `out` and zeroing `h[0..30]`.
fn carry_store(out : Fe, h : FixedArray[Int32]) -> Unit {
  for k in 0..<14 {
    let i0 = 2 * k
    let v0 = h.unsafe_get(i0)
    let c0 = (v0 + 256) >> 9
    h.unsafe_set(i0, v0 - (c0 << 9))
    let v1 = h.unsafe_get(i0 + 1) + c0
    let c1 = (v1 + 128) >> 8
    h.unsafe_set(i0 + 1, v1 - (c1 << 8))
    h.unsafe_set(i0 + 2, h.unsafe_get(i0 + 2) + c1)
  }
  let v28 = h.unsafe_get(28)
  let c28 = (v28 + 256) >> 9
  h.unsafe_set(28, v28 - (c28 << 9))
  let v29 = h.unsafe_get(29) + c28
  let c29 = (v29 + 128) >> 8
  h.unsafe_set(29, v29 - (c29 << 8))

  // Wrap carry from bit 255 (`2^255 == 19 mod p`) and propagate through h0..h3.
  let v0 = h.unsafe_get(0) + c29 * 19
  let c0 = (v0 + 256) >> 9
  h.unsafe_set(0, v0 - (c0 << 9))
  let v1 = h.unsafe_get(1) + c0
  let c1 = (v1 + 128) >> 8
  h.unsafe_set(1, v1 - (c1 << 8))
  let v2 = h.unsafe_get(2) + c1
  let c2 = (v2 + 256) >> 9
  h.unsafe_set(2, v2 - (c2 << 9))
  h.unsafe_set(3, h.unsafe_get(3) + c2)

  for i in 0..<30 {
    out.limbs.unsafe_set(i, h.unsafe_get(i))
    h.unsafe_set(i, 0)
  }
}

///|
/// Decode a 32-byte little-endian u-coordinate into `out`, masking bit 255
/// per RFC 7748 Section 5.
fn fe_from_bytes(out : Fe, src : BytesView) -> Unit {
  let data = src.data()
  let off = src.start_offset()
  // Copy into a 34-byte zero-padded buffer so 3-byte loads never read past end.
  let buf = FixedArray::make(34, 0)
  // SAFETY: Caller guarantees `src.length() == 32`.
  for i in 0..<32 {
    buf.unsafe_set(i, data.unsafe_get(off + i).to_int())
  }
  // Mask bit 255 per RFC 7748 Section 5.
  buf.unsafe_set(31, buf.unsafe_get(31) & 0x7f)

  let h = FixedArray::make(30, 0)
  for k in 0..<15 {
    let bit_pos = k * 17
    let byte_idx = bit_pos >> 3
    let bit_off = bit_pos & 7
    let word = (
        buf.unsafe_get(byte_idx) |
        (buf.unsafe_get(byte_idx + 1) << 8) |
        (buf.unsafe_get(byte_idx + 2) << 16)
      ) >>
      bit_off
    h.unsafe_set(2 * k, word & 0x1ff)
    h.unsafe_set(2 * k + 1, (word >> 9) & 0xff)
  }
  for i in 0..<32 {
    buf.unsafe_set(i, 0)
  }
  carry_store(out, h)
}

///|
/// Canonically reduce `a` modulo `p = 2^255 - 19` in constant time and encode
/// it as 32 little-endian bytes.
fn fe_to_bytes(a : Fe) -> Bytes {
  let h = FixedArray::make(30, 0)
  for i in 0..<30 {
    h.unsafe_set(i, a.limbs.unsafe_get(i))
  }

  // Two floor-carry passes normalize every limb into [0, 511] / [0, 255],
  // guaranteeing the represented integer lies in [0, 2^255 - 1].
  for _ in 0..<2 {
    for k in 0..<14 {
      let i0 = 2 * k
      let v0 = h.unsafe_get(i0)
      h.unsafe_set(i0 + 1, h.unsafe_get(i0 + 1) + (v0 >> 9))
      h.unsafe_set(i0, v0 & 0x1ff)
      let v1 = h.unsafe_get(i0 + 1)
      h.unsafe_set(i0 + 2, h.unsafe_get(i0 + 2) + (v1 >> 8))
      h.unsafe_set(i0 + 1, v1 & 0xff)
    }
    let v28 = h.unsafe_get(28)
    h.unsafe_set(29, h.unsafe_get(29) + (v28 >> 9))
    h.unsafe_set(28, v28 & 0x1ff)
    let v29 = h.unsafe_get(29)
    h.unsafe_set(0, h.unsafe_get(0) + (v29 >> 8) * 19)
    h.unsafe_set(29, v29 & 0xff)
  }

  // Constant-time conditional subtraction of p = 2^255 - 19:
  // Compute t = v + 19 = (v - p) + 2^255; bit 8 of t[29] is 1 iff v >= p.
  let t = FixedArray::make(30, 0)
  let mut carry = 19
  for k in 0..<15 {
    let i0 = 2 * k
    let s0 = h.unsafe_get(i0) + carry
    t.unsafe_set(i0, s0 & 0x1ff)
    let s1 = h.unsafe_get(i0 + 1) + (s0 >> 9)
    t.unsafe_set(i0 + 1, s1 & 0xff)
    carry = s1 >> 8
  }

  // Select `t` when `carry == 1` (meaning `v >= p`).
  let mask = 0 - carry
  let inv_mask = mask.lnot()
  for i in 0..<30 {
    h.unsafe_set(i, (h.unsafe_get(i) & inv_mask) | (t.unsafe_get(i) & mask))
    t.unsafe_set(i, 0)
  }

  // Pack 15 consecutive 17-bit pairs (255 bits total) into 32 little-endian bytes.
  let out = FixedArray::make(X25519_KEY_LEN, b'\x00')
  let mut acc = 0
  let mut bits = 0
  let mut out_idx = 0
  for k in 0..<15 {
    let pair = h.unsafe_get(2 * k) | (h.unsafe_get(2 * k + 1) << 9)
    acc = acc | (pair << bits)
    bits += 17
    while bits >= 8 {
      out.unsafe_set(out_idx, (acc & 0xff).to_byte())
      out_idx += 1
      acc = acc >> 8
      bits -= 8
    }
  }
  // Emit the remaining 7 bits (bits 248..254; bit 255 is 0).
  out.unsafe_set(31, (acc & 0x7f).to_byte())
  for i in 0..<30 {
    h.unsafe_set(i, 0)
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
#inline
fn fe_add(out : Fe, a : Fe, b : Fe) -> Unit {
  for i in 0..<30 {
    out.limbs.unsafe_set(i, a.limbs.unsafe_get(i) + b.limbs.unsafe_get(i))
  }
}

///|
#inline
fn fe_sub(out : Fe, a : Fe, b : Fe) -> Unit {
  for i in 0..<30 {
    out.limbs.unsafe_set(i, a.limbs.unsafe_get(i) - b.limbs.unsafe_get(i))
  }
}

///|
/// Constant-time conditional swap of `a` and `b` when `swap == 1` (no-op when
/// `swap == 0`). Uses pure Smi-range 32-bit bitwise arithmetic.
#inline
fn fe_cswap(a : Fe, b : Fe, swap : Int32) -> Unit {
  let mask = 0 - swap
  for i in 0..<30 {
    let ai = a.limbs.unsafe_get(i)
    let bi = b.limbs.unsafe_get(i)
    let t = mask & (ai ^ bi)
    a.limbs.unsafe_set(i, ai ^ t)
    b.limbs.unsafe_set(i, bi ^ t)
  }
}

///|
/// Multiply `a` by `a24 = 121665` modulo `p`.
/// Max intermediate: `512 * 121665 = 62,292,480 < 2^26 << 2^30`.
fn fe_mul_a24(out : Fe, a : Fe) -> Unit {
  let h = FixedArray::make(30, 0)
  for i in 0..<30 {
    h.unsafe_set(i, a.limbs.unsafe_get(i) * A24_I32)
  }
  carry_store(out, h)
}

///|
/// Multiply `f` and `g` modulo `p = 2^255 - 19`.
/// Max folded intermediate `< 2^27 << 2^30` (strictly within V8 Smi range).
/// `out` may alias `f` or `g`.
fn fe_mul(out : Fe, f : Fe, g : Fe) -> Unit {
  let h = FixedArray::make(59, 0)
  for i in 0..<15 {
    let ie = 2 * i
    let fe = f.limbs.unsafe_get(ie)
    for j in 0..<30 {
      let idx = ie + j
      h.unsafe_set(idx, h.unsafe_get(idx) + fe * g.limbs.unsafe_get(j))
    }
    let io = ie + 1
    let fo = f.limbs.unsafe_get(io)
    let fo2 = fo * 2
    for j in 0..<15 {
      let je = 2 * j
      let idx_e = io + je
      h.unsafe_set(idx_e, h.unsafe_get(idx_e) + fo * g.limbs.unsafe_get(je))
      let idx_o = idx_e + 1
      h.unsafe_set(
        idx_o,
        h.unsafe_get(idx_o) + fo2 * g.limbs.unsafe_get(je + 1),
      )
    }
  }
  for k in 0..<29 {
    h.unsafe_set(k, h.unsafe_get(k) + 19 * h.unsafe_get(k + 30))
    h.unsafe_set(k + 30, 0)
  }
  carry_store(out, h)
}

///|
/// Square `f` modulo `p = 2^255 - 19` (465 integer multiplies instead of 900).
/// Max folded intermediate `< 2^27 << 2^30` (strictly within V8 Smi range).
/// `out` may alias `f`.
fn fe_square(out : Fe, f : Fe) -> Unit {
  let h = FixedArray::make(59, 0)
  for i in 0..<15 {
    let ie = 2 * i
    let fe = f.limbs.unsafe_get(ie)
    h.unsafe_set(2 * ie, h.unsafe_get(2 * ie) + fe * fe)
    let fe2 = fe * 2
    for j in (ie + 1)..<30 {
      let idx = ie + j
      h.unsafe_set(idx, h.unsafe_get(idx) + fe2 * f.limbs.unsafe_get(j))
    }
    let io = ie + 1
    let fo = f.limbs.unsafe_get(io)
    let fo2 = fo * 2
    h.unsafe_set(2 * io, h.unsafe_get(2 * io) + fo2 * fo)
    let fo4 = fo * 4
    for j in (i + 1)..<15 {
      let je = 2 * j
      let idx_e = io + je
      h.unsafe_set(idx_e, h.unsafe_get(idx_e) + fo2 * f.limbs.unsafe_get(je))
      let idx_o = idx_e + 1
      h.unsafe_set(
        idx_o,
        h.unsafe_get(idx_o) + fo4 * f.limbs.unsafe_get(je + 1),
      )
    }
  }
  for k in 0..<29 {
    h.unsafe_set(k, h.unsafe_get(k) + 19 * h.unsafe_get(k + 30))
    h.unsafe_set(k + 30, 0)
  }
  carry_store(out, h)
}
