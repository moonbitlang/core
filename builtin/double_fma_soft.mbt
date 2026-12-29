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

// A software fused multiply-add for the backends without a native one. It
// is a port of musl's `fma` (src/math/fma.c, MIT license), which computes
// the exact product in 128-bit integer arithmetic, adds the aligned addend
// with a sticky bit, and rounds once.

///|
/// A finite nonzero double as `m * 2^e`, with `m` holding the significand
/// shifted left by one so that its top ten bits and its lowest bit are
/// clear. Zero, infinity and NaN get exponents of at least
/// `FMA_ZERO_INF_NAN`.
#valtype
priv struct FmaNum {
  m : UInt64
  e : Int32
  sign : Bool
}

///|
/// The smallest exponent `fma_normalize` gives to zero, infinity or NaN
/// (`0x7ff - 0x3ff - 52 - 1`); zero alone gets a larger one.
const FMA_ZERO_INF_NAN : Int32 = 971

///|
fn fma_normalize(x : Double) -> FmaNum {
  let mut ix = x.reinterpret_as_uint64()
  let mut e = (ix >> 52).to_int()
  let sign = (e & 0x800) != 0
  e = e & 0x7ff
  if e == 0 {
    // Subnormal or zero: scale into the normal range.
    ix = (x * 0x1.0p63).reinterpret_as_uint64()
    e = (ix >> 52).to_int() & 0x7ff
    e = if e != 0 { e - 63 } else { 0x800 }
  }
  ix = ix & ((1UL << 52) - 1)
  ix = ix | (1UL << 52)
  ix = ix << 1
  e -= 0x3ff + 52 + 1
  { m: ix, e, sign, }
}

///|
/// 1 if any bit of `x` is set: the sticky bit of shifted-out bits.
fn fma_sticky(x : UInt64) -> UInt64 {
  if x != 0 {
    1
  } else {
    0
  }
}

///|
/// `x * y + z`, rounded once.
fn fused_multiply_add(x : Double, y : Double, z : Double) -> Double {
  let nx = fma_normalize(x)
  let ny = fma_normalize(y)
  let nz = fma_normalize(z)
  if nx.e >= FMA_ZERO_INF_NAN || ny.e >= FMA_ZERO_INF_NAN {
    // A zero, infinite or NaN factor: the product is exact (or not a
    // number), so the ordinary expression rounds only once.
    return x * y + z
  }
  if nz.e >= FMA_ZERO_INF_NAN {
    if nz.e > FMA_ZERO_INF_NAN {
      // `z` is a zero and the exact product is not, so the result is the
      // product rounded, with its own sign even when it underflows to
      // zero.
      return x * y
    }
    // `z` is infinite or NaN. A NaN result must be quiet, as the native
    // `fma` makes it.
    if z.is_nan() {
      return (z.reinterpret_as_uint64() | 0x0008_0000_0000_0000UL).reinterpret_as_double()
    }
    return z
  }

  // The exact product: either top 20 or 21 bits of `rhi` and the last two
  // bits of `rlo` are clear.
  let (xhi, xlo) = (nx.m >> 32, nx.m & 0xffffffffUL)
  let (yhi, ylo) = (ny.m >> 32, ny.m & 0xffffffffUL)
  let t1 = xlo * ylo
  let t2 = xlo * yhi + xhi * ylo
  let t3 = xhi * yhi
  let mut rlo = t1 + (t2 << 32)
  let mut rhi = t3 + (t2 >> 32) + (if t1 > rlo { 1UL } else { 0 })

  // Align the exponents: shift `z` left by `kz` and the product right by
  // `kr`, with `kz + kr == d`.
  let mut e = nx.e + ny.e
  let mut d = nz.e - e
  let mut zhi = 0UL
  let mut zlo = 0UL
  if d > 0 {
    if d < 64 {
      zlo = nz.m << d
      zhi = nz.m >> (64 - d)
    } else {
      zhi = nz.m
      e = nz.e - 64
      d -= 64
      if d == 0 {
        ()
      } else if d < 64 {
        rlo = (rhi << (64 - d)) | (rlo >> d) | fma_sticky(rlo << (64 - d))
        rhi = rhi >> d
      } else {
        rlo = 1
        rhi = 0
      }
    }
  } else {
    d = -d
    if d == 0 {
      zlo = nz.m
    } else if d < 64 {
      zlo = (nz.m >> d) | fma_sticky(nz.m << (64 - d))
    } else {
      zlo = 1
    }
  }

  // Add or subtract.
  let mut sign = nx.sign != ny.sign
  let mut nonzero = true
  if sign == nz.sign {
    rlo += zlo
    rhi += zhi + (if rlo < zlo { 1UL } else { 0 })
  } else {
    let t = rlo
    rlo -= zlo
    rhi = rhi - zhi - (if t < rlo { 1UL } else { 0 })
    if rhi >> 63 != 0 {
      rlo = 0UL - rlo
      rhi = 0UL - rhi - fma_sticky(rlo)
      sign = !sign
    }
    nonzero = rhi != 0
  }

  // Put the top 63 bits of the result in `rhi`, the last one sticky.
  if nonzero {
    e += 64
    d = rhi.clz() - 1
    // `d > 0` here.
    rhi = (rhi << d) | (rlo >> (64 - d)) | fma_sticky(rlo << d)
  } else if rlo != 0 {
    d = rlo.clz() - 1
    rhi = if d < 0 { (rlo >> 1) | (rlo & 1) } else { rlo << d }
  } else {
    // The exact result is zero, and rounding to nearest makes it +0.
    return x * y + z
  }
  e -= d

  // Convert to double: `rhi` is in [2^62, 2^63).
  let mut i = rhi.reinterpret_as_int64()
  if sign {
    i = -i
  }
  let mut r = i.to_double()
  if e < -1022 - 62 {
    // The result is subnormal before rounding.
    if e == -1022 - 63 {
      let c = if sign { -0x1.0p63 } else { 0x1.0p63 }
      if r == c {
        // Rounded up to the smallest normal number.
        return if sign { -0x1.0p-1022 } else { 0x1.0p-1022 }
      }
      // One bit is lost when scaled: add another top bit so that the
      // conversion is the only inexact step.
      if rhi << 53 != 0 {
        i = ((rhi >> 1) | (rhi & 1) | (1UL << 62)).reinterpret_as_int64()
        if sign {
          i = -i
        }
        r = i.to_double()
        // Remove the extra top bit.
        r = 2.0 * r - c
      }
    } else {
      // Round only once when scaled.
      i = (((rhi >> 10) | fma_sticky(rhi << 54)) << 10).reinterpret_as_int64()
      if sign {
        i = -i
      }
      r = i.to_double()
    }
  }
  scalbn(r, e)
}
