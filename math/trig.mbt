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

// origin: FreeBSD /usr/src/lib/msun/src/e_rem_pio2f.c
// origin: FreeBSD /usr/src/lib/msun/src/k_sinf.c
// origin: FreeBSD /usr/src/lib/msun/src/k_cosf.c
//
// Conversion to float by Ian Lance Taylor, Cygnus Support, ian@cygnus.com.
// Optimized by Bruce D. Evans.
//
// ====================================================
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.
// ====================================================

///|
/// Numeric constant `PI`.
pub const PI = 0x3.243F6A8885A308CA8A54

///|
/// Reduces a finite `x` to `(r, q)` with `x = r + q * pi/2` (modulo `2 * pi`)
/// and `|r|` at most about `pi/4`. The remainder is a `Double`: rounding it to
/// `Float` would already cost the callers more than half an ulp.
#hint_return_multi_value
fn trig_reduce(x : @float.Float) -> (Double, Int32) {
  if x.abs() < 0x1.921fb6p28 {
    // |x| < 2^28 * (pi/2), FreeBSD e_rem_pio2f.c. pio2_1 has 25 bits, so
    // n * pio2_1 is exact. Adding 1.5 * 2^52 rounds to the nearest integer.
    let inv_pio2 = 6.36619772367581382433e-01 // 0x3FE45F30, 0x6DC9C883
    let pio2_1 = 1.57079631090164184570e+00 // 0x3FF921FB, 0x50000000
    let pio2_1t = 1.58932547735281966916e-08 // 0x3E5110b4, 0x611A6263
    let to_int = 0x1.8p52
    let x = x.to_double()
    let n = x * inv_pio2 + to_int - to_int
    return (x - n * pio2_1 - n * pio2_1t, n.to_int())
  }
  // Payne-Hanek: multiply the significand by the 96 bits of 2/pi that matter.
  // The table holds (2/pi)/4 = 1/(2*pi) after a word of padding. Its last word
  // is only read for the largest exponent, where exp is 0 and tp is not used.
  let bits = x.reinterpret_as_uint()
  let exp = ((bits >> 23) & 0xff).reinterpret_as_int() - 126
  let m = (((bits & 0x007fffff) << 8) | 0x80000000).to_uint64()
  let ind = exp >> 5
  let exp = exp & 0x1f
  let two_over_pi : ReadOnlyArray[UInt32] = [
    0x00000000, 0x28be60db, 0x9391054a, 0x7f09d5f4, 0x7d4d3770, 0x36d8a566, 0x4f10e410,
    0x00000000,
  ]
  let mut hi = two_over_pi[ind]
  let mut mi = two_over_pi[ind + 1]
  let mut lo = two_over_pi[ind + 2]
  let tp = two_over_pi[ind + 3]
  if exp > 0 {
    hi = (hi << exp) | (mi >> (32 - exp))
    mi = (mi << exp) | (lo >> (32 - exp))
    lo = (lo << exp) | (tp >> (32 - exp))
  }
  // |x| * 2/pi modulo 4, with 2 integer and 62 fraction bits. The products are
  // meant to wrap: the bits lost at the top are multiples of 2 * pi.
  let p = ((m * hi.to_uint64()) << 32) +
    m * mi.to_uint64() +
    ((m * lo.to_uint64()) >> 32)
  // Round to the nearest quadrant, leaving a signed fraction in [-1/2, 1/2).
  let q = ((p + (1UL << 61)) >> 62).to_int()
  let frac = (p - (q.to_uint64() << 62)).reinterpret_as_int64()
  let r = frac.to_double() * 0x1.921fb54442d18p-62 // pi/2 * 2^-62
  if x < 0.0 {
    (-r, -q)
  } else {
    (r, q)
  }
}

///|
/// `sin(x)` for `|x|` up to about `pi/4`, FreeBSD k_sinf.c:
/// |sin(x)/x - s(x)| < 2**-37.5.
fn sinf_poly(x : Double) -> Double {
  let s1 = -0.166666666416265235595 // -0x15555554cbac77.0p-55
  let s2 = 0.0083333293858894631756 // 0x111110896efbb2.0p-59
  let s3 = -0.000198393348360966317347 // -0x1a00f9e2cae774.0p-65
  let s4 = 0.0000027183114939898219064 // 0x16cd878c3b46a7.0p-71
  let z = x * x
  let w = z * z
  let r = s3 + z * s4
  let s = z * x
  x + s * (s1 + z * s2) + s * w * r
}

///|
/// `cos(x)` for `|x|` up to about `pi/4`, FreeBSD k_cosf.c:
/// |cos(x) - c(x)| < 2**-34.1.
fn cosf_poly(x : Double) -> Double {
  let c0 = -0.499999997251031003120 // -0x1ffffffd0c5e81.0p-54
  let c1 = 0.0416666233237390631894 // 0x155553e1053a42.0p-57
  let c2 = -0.00138867637746099294692 // -0x16c087e80f1e27.0p-62
  let c3 = 0.0000243904487962774090654 // 0x199342e0ee5069.0p-68
  let z = x * x
  let w = z * z
  let r = c2 + z * c3
  1.0 + z * c0 + w * c1 + w * z * r
}

///|
fn sin_cos_core(x : Double, q : Int32) -> @float.Float {
  let r = if (q & 1) != 0 { cosf_poly(x) } else { sinf_poly(x) }
  @float.Float::from_double(if (q & 2) != 0 { -r } else { r })
}

///|
/// Calculates the sine of a floating-point number in radians.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the sine.
///
/// Returns the sine of the angle `x`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.sinf(0), content="0")
///   inspect(
///     @math.sinf(2),
///     content=(
///       #|0.9092974
///     ),
///   )
///   inspect(
///     @math.sinf(-5),
///     content=(
///       #|0.9589243
///     ),
///   )
///   inspect(@math.sinf(@float.not_a_number), content="NaN")
///   inspect(@math.sinf(@float.infinity), content="NaN")
///   inspect(@math.sinf(@float.neg_infinity), content="NaN")
/// }
/// ```
pub fn sinf(x : @float.Float) -> @float.Float {
  if !x.is_finite() {
    return @float.not_a_number
  }
  if x == 0.0 {
    return x
  }
  let (x, q) = trig_reduce(x)
  sin_cos_core(x, q)
}

///|
/// Calculates the cosine of a floating-point number in radians.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the cosine.
///
/// Returns the cosine of the angle `x`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.cosf(0), content="1")
///   inspect(
///     @math.cosf(2),
///     content=(
///       #|-0.41614684
///     ),
///   )
///   inspect(
///     @math.cosf(-5),
///     content=(
///       #|0.2836622
///     ),
///   )
///   inspect(@math.cosf(@float.not_a_number), content="NaN")
///   inspect(@math.cosf(@float.infinity), content="NaN")
///   inspect(@math.cosf(@float.neg_infinity), content="NaN")
/// }
/// ```
pub fn cosf(x : @float.Float) -> @float.Float {
  if !x.is_finite() {
    return @float.not_a_number
  }
  if x == 0.0 {
    return 1.0
  }
  let (x, q) = trig_reduce(x)
  sin_cos_core(x, q + 1)
}

///|
/// Calculates the tangent of a floating-point number in radians.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the tangent.
///
/// Returns the tangent of the angle `x`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.tanf(0), content="0")
///   inspect(
///     @math.tanf(2),
///     content=(
///       #|-2.1850398
///     ),
///   )
///   inspect(
///     @math.tanf(-5),
///     content=(
///       #|3.380515
///     ),
///   )
///   inspect(@math.tanf(@float.not_a_number), content="NaN")
///   inspect(@math.tanf(@float.infinity), content="NaN")
///   inspect(@math.tanf(@float.neg_infinity), content="NaN")
/// }
/// ```
pub fn tanf(x : @float.Float) -> @float.Float {
  if !x.is_finite() {
    return @float.not_a_number
  }
  if x == 0.0 {
    return x
  }
  let (x, q) = trig_reduce(x)
  // sinf_poly and cosf_poly are accurate to about 2**-33.6 relative, so their
  // quotient rounds correctly unless the exact result is very close to a tie.
  let sin = sinf_poly(x)
  let cos = cosf_poly(x)
  @float.Float::from_double(if (q & 1) != 0 { -cos / sin } else { sin / cos })
}

///|
/// Calculates the arcsine of a floating-point number.
///
/// Parameters:
///
/// * `x` : The number for which to calculate the arcsine.
///
/// Returns the arcsine of the number `x`.
///
/// * Returns NaN if the input is NaN.
/// * Returns NaN if the input is less than -1 or greater than 1.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.asinf(0), content="0")
///   inspect(
///     @math.asinf(1),
///     content=(
///       #|1.5707964
///     ),
///   )
///   inspect(
///     @math.asinf(-1),
///     content=(
///       #|-1.5707964
///     ),
///   )
///   inspect(@math.asinf(@float.not_a_number), content="NaN")
///   inspect(@math.asinf(@float.infinity), content="NaN")
///   inspect(@math.asinf(@float.neg_infinity), content="NaN")
/// }
/// ```
pub fn asinf(x : @float.Float) -> @float.Float {
  let x1p120 = 0x3870000000000000UL.reinterpret_as_double()
  let pio2 : Double = 1.570796326794896558e+00

  // coefficients for R(x^2)
  let ps0 : @float.Float = 1.6666586697e-01
  let ps1 : @float.Float = -4.2743422091e-02
  let ps2 : @float.Float = -8.6563630030e-03
  let qs2 : @float.Float = -7.0662963390e-01
  fn r(z : @float.Float) -> @float.Float {
    let p = z * (ps0 + z * (ps1 + z * ps2))
    let q = z * qs2 + 1.0
    p / q
  }

  let hx = x.reinterpret_as_uint()
  let ix = hx & 0x7fffffff
  if ix >= 0x3f800000 {
    if ix == 0x3f800000 {
      return @float.Float::from_double(x.to_double() * pio2 + x1p120)
    }
    return @float.not_a_number // asin(|x|>1) is NaN
  }
  if ix < 0x3f000000 {
    if ix is (0x00800000..<=0x39800000) {
      return x
    }
    return x + x * r(x * x)
  }
  let z = (@float.Float(1.0) - x.abs()) * 0.5
  let s = z.to_double().sqrt()
  let x = @float.Float::from_double(pio2 - 2.0 * (s + s * r(z).to_double()))
  if hx >> 31 != 0 {
    -x
  } else {
    x
  }
}

///|
/// Calculates the arccosine of a floating-point number.
///
/// Parameters:
///
/// * `x` : The number for which to calculate the arccosine.
///
/// Returns the arccosine of the number `x`.
///
/// * Returns NaN if the input is NaN.
/// * Returns NaN if the input is less than -1 or greater than 1.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     @math.acosf(0),
///     content=(
///       #|1.5707964
///     ),
///   )
///   inspect(@math.acosf(1), content="0")
///   inspect(
///     @math.acosf(-1),
///     content=(
///       #|3.1415927
///     ),
///   )
///   inspect(@math.acosf(@float.not_a_number), content="NaN")
///   inspect(@math.acosf(@float.infinity), content="NaN")
///   inspect(@math.acosf(@float.neg_infinity), content="NaN")
/// }
/// ```
pub fn acosf(x : @float.Float) -> @float.Float {
  let pio2_hi : @float.Float = 1.5707962513
  let pio2_lo : @float.Float = 7.5497894159e-08
  let ps0 : @float.Float = 1.6666586697e-01
  let ps1 : @float.Float = -4.2743422091e-02
  let ps2 : @float.Float = -8.6563630030e-03
  let qs1 : @float.Float = -7.0662963390e-01
  let one : @float.Float = 1.0
  let two : @float.Float = 2.0
  fn r(z : @float.Float) -> @float.Float {
    let p = z * (ps0 + z * (ps1 + z * ps2))
    let q = z * qs1 + 1.0
    p / q
  }

  let hx = x.reinterpret_as_int()
  let ix = hx & 0x7fffffff
  if ix >= 0x3f800000 {
    if ix == 0x3f800000 {
      if hx >> 31 != 0 {
        return two * (pio2_hi + pio2_lo)
      }
      return 0.0
    }
    return @float.not_a_number
  }
  if ix < 0x3f000000 {
    if ix <= 0x32800000 {
      return pio2_hi + pio2_lo
    }
    return pio2_hi - (x - (pio2_lo - x * r(x * x)))
  }
  if hx >> 31 != 0 {
    let z = (x + 1.0) * 0.5
    let s = z.sqrt()
    let w = r(z) * s - pio2_lo
    return two * (pio2_hi - (s + w))
  }
  let z = (one - x) * 0.5
  let s = z.sqrt()
  // musl acosf.c: SET_FLOAT_WORD(df, hx & 0xfffff000), which makes df*df exact
  let df = @float.Float::reinterpret_from_uint(
    s.reinterpret_as_uint() & 0xfffff000,
  )
  let c = (z - df * df) / (s + df)
  let w = r(z) * s + c
  two * (df + w)
}

///|
/// Calculates the arctangent of a floating-point number.
///
/// Parameters:
///
/// * `x` : The number for which to calculate the arctangent.
///
/// Returns the arctangent of the number `x`.
///
/// * Returns NaN if the input is NaN.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.atanf(0), content="0")
///   inspect(
///     @math.atanf(1),
///     content=(
///       #|0.7853982
///     ),
///   )
///   inspect(
///     @math.atanf(-1),
///     content=(
///       #|-0.7853982
///     ),
///   )
///   inspect(@math.atanf(@float.not_a_number), content="NaN")
///   inspect(
///     @math.atanf(@float.infinity),
///     content=(
///       #|1.5707964
///     ),
///   )
///   inspect(
///     @math.atanf(@float.neg_infinity),
///     content=(
///       #|-1.5707964
///     ),
///   )
/// }
/// ```
pub fn atanf(x : @float.Float) -> @float.Float {
  let atanhi : ReadOnlyArray[@float.Float] = [
    4.6364760399e-01, 7.8539812565e-01, 9.8279368877e-01, 1.5707962513e+00,
  ]
  let atanlo : ReadOnlyArray[@float.Float] = [
    5.0121582440e-09, 3.7748947079e-08, 3.4473217170e-08, 7.5497894159e-08,
  ]
  let a_t : ReadOnlyArray[@float.Float] = [
    3.3333328366e-01, -1.9999158382e-01, 1.4253635705e-01, -1.0648017377e-01, 6.1687607318e-02,
  ]
  let ix = x.reinterpret_as_int()
  let sign = ix >> 31
  let ix = ix & 0x7fffffff
  let mut id = 0
  let mut x = x
  let one : @float.Float = 1.0
  let two : @float.Float = 2.0
  if ix >= 0x4c800000 {
    if x.is_nan() {
      return x
    }
    let z = atanhi[3] + atanlo[3]
    let z = if sign != 0 { -z } else { z }
    return z
  }
  if ix < 0x3ee00000 {
    if ix < 0x39800000 {
      return x
    }
    id = -1
  } else {
    x = x.abs()
    if ix < 0x3f980000 {
      if ix < 0x3f300000 {
        id = 0
        x = (two * x - one) / (two + x)
      } else {
        id = 1
        x = (x - one) / (x + one)
      }
    } else if ix < 0x401c0000 {
      id = 2
      x = (x - 1.5) / (one + x * 1.5)
    } else {
      id = 3
      x = -one / x
    }
  }
  let z = x * x
  let w = z * z
  let s1 = z * (a_t[0] + w * (a_t[2] + w * a_t[4]))
  let s2 = w * (a_t[1] + w * a_t[3])
  if id < 0 {
    return x - x * (s1 + s2)
  }
  let z = atanhi[id] - (x * (s1 + s2) - atanlo[id] - x)
  if sign != 0 {
    -z
  } else {
    z
  }
}

///|
/// Calculates the arctangent of the quotient of two floating-point numbers.
///
/// Parameters:
///
/// * `y` : The numerator of the quotient.
/// * `x` : The denominator of the quotient.
///
/// Returns the arctangent of the quotient `y / x`.
///
/// * Returns NaN if x or y is NaN.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     @math.atan2f(0.0, -1.0),
///     content=(
///       #|3.1415927
///     ),
///   )
///   inspect(
///     @math.atan2f(1.0, 0.0),
///     content=(
///       #|1.5707964
///     ),
///   )
///   inspect(
///     @math.atan2f(1.0, 1.0),
///     content=(
///       #|0.7853982
///     ),
///   )
///   inspect(@math.atan2f(@float.not_a_number, 1.0), content="NaN")
///   inspect(@math.atan2f(1.0, @float.not_a_number), content="NaN")
///   inspect(
///     @math.atan2f(@float.infinity, 1.0),
///     content=(
///       #|1.5707964
///     ),
///   )
///   inspect(@math.atan2f(1.0, @float.infinity), content="0")
///   inspect(
///     @math.atan2f(@float.neg_infinity, 1.0),
///     content=(
///       #|-1.5707964
///     ),
///   )
///   inspect(
///     @math.atan2f(1.0, @float.neg_infinity),
///     content=(
///       #|3.1415927
///     ),
///   )
///   inspect(
///     @math.atan2f(@float.infinity, @float.infinity),
///     content=(
///       #|0.7853982
///     ),
///   )
///   inspect(
///     @math.atan2f(@float.neg_infinity, @float.neg_infinity),
///     content=(
///       #|-2.3561945
///     ),
///   )
///   inspect(
///     @math.atan2f(@float.infinity, @float.neg_infinity),
///     content=(
///       #|2.3561945
///     ),
///   )
///   inspect(
///     @math.atan2f(@float.neg_infinity, @float.infinity),
///     content=(
///       #|-0.7853982
///     ),
///   )
/// }
/// ```
pub fn atan2f(y : @float.Float, x : @float.Float) -> @float.Float {
  if x.is_nan() || y.is_nan() {
    return @float.not_a_number
  }
  let pi : @float.Float = 3.1415927410e+00
  let pi_lo : @float.Float = -8.7422776573e-08
  let zero : @float.Float = 0.0
  let ix = x.reinterpret_as_uint()
  let iy = y.reinterpret_as_uint()
  if ix == 0x3f800000 {
    return atanf(y)
  }
  let m = ((iy >> 31) & 1) | ((ix >> 30) & 2)
  let ix = ix & 0x7fffffff
  let iy = iy & 0x7fffffff
  if iy == 0 {
    match m {
      0 | 1 => return y
      2 => return pi
      _ => return -pi
    }
  }
  if ix == 0 {
    let res = if (m & 1) != 0 { -pi / 2 } else { pi / 2 }
    return res
  }
  if ix == 0x7f800000 {
    if iy == 0x7f800000 {
      match m {
        0 => return pi / 4
        1 => return -pi / 4
        2 => return pi * 3.0 / 4
        _ => return -pi * 3.0 / 4
      }
    } else {
      match m {
        0 => return 0.0
        1 => return -0.0
        2 => return pi
        _ => return -pi
      }
    }
  }
  // `atanf(ratio)` is pi/2 from 2^26 on, infinity included. Adding `pi_lo` to
  // that below would misround. Compare the quotient, not the exponents: `x` may
  // be subnormal.
  let ratio = y.abs() / x.abs()
  if ratio >= 0x1.0p26 {
    let res = if (m & 1) != 0 { -pi / 2 } else { pi / 2 }
    return res
  }
  let z = if (m & 2) != 0 && iy + (26U << 23) < ix {
    zero
  } else {
    atanf(ratio)
  }
  match m {
    0 => z
    1 => -z
    2 => pi - (z - pi_lo)
    _ => z - pi_lo - pi
  }
}
