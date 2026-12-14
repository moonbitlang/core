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

// Correctly rounded asin, acos and atan2, on the double-double arithmetic
// and in the style of the sin and cos of `sin_cos.mbt`. Each angle is
// an arctangent: asin |x| = atan2(|x|, sqrt(1 - x^2)) and
// acos x = atan2(sqrt(1 - x^2), x).

///|
fn DD::mul_double(self : DD, other : Double) -> DD {
  let p = two_prod(self.hi, other)
  fast_two_sum(p.hi, p.lo + self.lo * other)
}

///|
fn DD::div(self : DD, other : DD) -> DD {
  let q1 = self.hi / other.hi
  let r = self.sub(other.mul_double(q1))
  fast_two_sum(q1, r.hi / other.hi)
}

///|
/// The square root of a positive double-double.
fn DD::sqrt(self : DD) -> DD {
  let s = self.hi.sqrt()
  let p = two_prod(s, s)
  fast_two_sum(s, (self.hi - p.hi - p.lo + self.lo) / (2.0 * s))
}

///|
let pi_dd : DD = { hi: PI_HI, lo: PI_LO, }

///|
let pio2_dd : DD = { hi: PIO2_HI, lo: PIO2_LO, }

///|
let one_third_dd : DD = { hi: ONE_THIRD_HI, lo: ONE_THIRD_LO, }

///|
/// The arctangent of `t`, `0 <= t <= 1` (to within 2^-100), with relative
/// error below 2^-80.
///
/// asin, acos and atan2 round their fast paths with the bound that
/// `FAST_PATH_ERROR` derives for sin and cos. For them it rests on
/// measurement: the largest error found, over tens of thousands of random,
/// hard and boundary arguments, is about 2^-81. A derivation like that for
/// sin and cos is still to be written.
fn atan_dd(t : DD) -> DD {
  // atan(t) = atan(c) + atan(u) for c = i/64 nearest t.hi and
  // u = (t - c) / (1 + t c), |u| <= 1/128 (or a hair more when t.hi
  // rounds onto a midpoint between two entries).
  let i = (t.hi * 64.0).round().to_int()
  let u = if i == 0 {
    t
  } else {
    let c = i.to_double() * 0.015625
    let num = two_sum(t.hi - c, t.lo)
    let p = two_prod(t.hi, c)
    let den = fast_two_sum(1.0, p.hi)
    num.div(fast_two_sum(den.hi, den.lo + p.lo + t.lo * c))
  }
  // atan(u) = u - u^3/3 + u^5/5 - u^7/7 + u^9/9 - u^11/11; u^13/13 is
  // below 2^-87 |u|.
  let u2 = u.mul(u)
  let z = u2.hi
  let s3 = u2.mul(u).mul(one_third_dd)
  let s5 = u.hi *
    z *
    z *
    (1.0 / 5.0 + z * (-1.0 / 7.0 + z * (1.0 / 9.0 + z * (-1.0 / 11.0))))
  let a = fast_two_sum(u.hi, -s3.hi)
  let atan_u = fast_two_sum(a.hi, a.lo + (u.lo - s3.lo + s5))
  if i == 0 {
    atan_u
  } else {
    { hi: atan_table[2 * i], lo: atan_table[2 * i + 1], }.add(atan_u)
  }
}

///|
/// `asin |x|` (`cosine` false) or `acos x`, for `2^-26 <= |x| < 1` (asin) or
/// `|x| < 1` (acos), in double-double.
fn asin_acos_dd(x : Double, cosine : Bool) -> DD {
  let a = x.abs()
  // sqrt(1 - x^2) from (1 - |x|)(1 + |x|): both factors are exact, so
  // the product loses nothing to cancellation near |x| = 1.
  let c = fast_two_sum(1.0, -a).mul(fast_two_sum(1.0, a)).sqrt()
  let s : DD = { hi: a, lo: 0.0, }
  // asin |x| = atan2(|x|, c) and acos x = atan2(c, x).
  let (n, d) = if cosine { (c, s) } else { (s, c) }
  if n.hi <= d.hi {
    atan2_angle(n, d, false, cosine && x < 0.0)
  } else {
    atan2_angle(d, n, true, cosine && x < 0.0)
  }
}

///|
/// `atan2(a, x)` for finite positive `a` and `b = |x|`, in double-double.
fn atan2_dd(a : Double, b : Double, x_negative : Bool) -> DD {
  // Scale the larger magnitude to [1, 2) (or down to 2^-51 when it is
  // subnormal): the angle depends only on the ratio, and the double-double
  // arithmetic stays clear of overflow. The smaller may underflow when the
  // ratio is below 2^-1022, but then the angle is pi/2 or pi to within far
  // less than an ulp (tiny angles with x > 0 never get here).
  let swap = a > b
  let n = if swap { b } else { a }
  let d = if swap { a } else { b }
  // The biased exponent of d less 1023 is in -1023..=1023, and so 2^-shift
  // is a double.
  let factor = pow2(1023 - (d.reinterpret_as_uint64() >> 52).to_int())
  atan2_angle(
    { hi: n * factor, lo: 0.0, },
    { hi: d * factor, lo: 0.0, },
    swap,
    x_negative,
  )
}

///|
/// `atan2(n, d)` for `0 <= n <= d` and `d` finite and positive, or its
/// complement `pi/2 - atan2(n, d)` when `swap`, adjusted to `pi - angle`
/// when `negative_x`.
fn atan2_angle(n : DD, d : DD, swap : Bool, negative_x : Bool) -> DD {
  let a = atan_dd(n.div(d))
  match (swap, negative_x) {
    (false, false) => a
    (true, false) => pio2_dd.sub(a)
    (false, true) => pi_dd.sub(a)
    // pi - (pi/2 - a)
    (true, true) => pio2_dd.add(a)
  }
}

///|
/// Calculates the arcsine of a number. Handles special cases and edge conditions
/// according to IEEE 754 standards.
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
/// The result is correctly rounded, the double nearest the exact value, on
/// every backend. `@math.asin` is faster but can differ from it by one ulp,
/// differently on different platforms.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.asin(0.0), content="0")
///   inspect(@correctly_rounded.asin(1.0), content="1.5707963267948966")
///   inspect(@correctly_rounded.asin(-1.0), content="-1.5707963267948966")
///   inspect(@correctly_rounded.asin(@double.not_a_number), content="NaN")
///   inspect(@correctly_rounded.asin(@double.infinity), content="NaN")
///   inspect(@correctly_rounded.asin(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn asin(x : Double) -> Double {
  let a = x.abs()
  if x.is_nan() || a > 1.0 {
    return @double.not_a_number
  }
  // asin x = x + x^3/6 + ...: below 2^-26 x is the nearest double.
  if a < 0x1.0p-26 {
    return x
  }
  if a == 1.0 {
    return if x < 0.0 { -PIO2_HI } else { PIO2_HI }
  }
  let v = asin_acos_dd(x, false)
  let r = v.round_within(v.hi * FAST_PATH_ERROR)
  if r.is_nan() {
    asin_acos_slow(x, false)
  } else if x < 0.0 {
    -r
  } else {
    r
  }
}

///|
/// Calculates the arccosine of a number.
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
/// The result is correctly rounded, the double nearest the exact value, on
/// every backend. `@math.acos` is faster but can differ from it by one ulp,
/// differently on different platforms.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.acos(0.0), content="1.5707963267948966")
///   inspect(@correctly_rounded.acos(1.0), content="0")
///   inspect(@correctly_rounded.acos(-1.0), content="3.141592653589793")
///   inspect(@correctly_rounded.acos(@double.not_a_number), content="NaN")
///   inspect(@correctly_rounded.acos(@double.infinity), content="NaN")
///   inspect(@correctly_rounded.acos(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn acos(x : Double) -> Double {
  let a = x.abs()
  if x.is_nan() || a > 1.0 {
    return @double.not_a_number
  }
  if x == 1.0 {
    return 0.0
  }
  if x == -1.0 {
    return PI_HI
  }
  let v = asin_acos_dd(x, true)
  let r = v.round_within(v.hi * FAST_PATH_ERROR)
  if r.is_nan() {
    asin_acos_slow(x, true)
  } else {
    r
  }
}

///|
/// Calculates the angle of the point `(x, y)` from the positive x-axis, the
/// arctangent of `y / x` taken in the quadrant of the point.
///
/// Parameters:
///
/// * `y` : The y coordinate.
/// * `x` : The x coordinate.
///
/// Returns the angle in `[-pi, pi]`, with the sign of `y` (also when `y` is
/// a zero: `atan2(-0.0, -1.0)` is `-pi`).
///
/// * Returns NaN if y or x is NaN.
///
/// The result is correctly rounded, the double nearest the exact value, on
/// every backend. `@math.atan2` is faster but can differ from it by one ulp,
/// differently on different platforms.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.atan2(0.0, -1.0), content="3.141592653589793")
///   inspect(@correctly_rounded.atan2(1.0, 0.0), content="1.5707963267948966")
///   inspect(@correctly_rounded.atan2(1.0, 1.0), content="0.7853981633974483")
///   inspect(@correctly_rounded.atan2(@double.not_a_number, 1.0), content="NaN")
///   inspect(@correctly_rounded.atan2(1.0, @double.not_a_number), content="NaN")
///   inspect(
///     @correctly_rounded.atan2(@double.infinity, 1.0),
///     content="1.5707963267948966",
///   )
///   inspect(@correctly_rounded.atan2(1.0, @double.infinity), content="0")
///   inspect(
///     @correctly_rounded.atan2(@double.neg_infinity, 1.0),
///     content="-1.5707963267948966",
///   )
///   inspect(
///     @correctly_rounded.atan2(1.0, @double.neg_infinity),
///     content="3.141592653589793",
///   )
///   inspect(
///     @correctly_rounded.atan2(@double.infinity, @double.infinity),
///     content="0.7853981633974483",
///   )
///   inspect(
///     @correctly_rounded.atan2(@double.neg_infinity, @double.neg_infinity),
///     content="-2.356194490192345",
///   )
///   inspect(
///     @correctly_rounded.atan2(@double.infinity, @double.neg_infinity),
///     content="2.356194490192345",
///   )
///   inspect(
///     @correctly_rounded.atan2(@double.neg_infinity, @double.infinity),
///     content="-0.7853981633974483",
///   )
/// }
/// ```
pub fn atan2(y : Double, x : Double) -> Double {
  if x.is_nan() || y.is_nan() {
    return @double.not_a_number
  }
  let x_negative = x.reinterpret_as_int64() < 0L
  let a = y.abs()
  let b = x.abs()
  // The angle for |y|, then given the sign of y.
  let angle = if y == 0.0 {
    if x_negative {
      PI_HI
    } else {
      0.0
    }
  } else if x == 0.0 || y.is_inf() {
    if x.is_inf() {
      // Both infinite: 3pi/4 or pi/4.
      if x_negative {
        0x1.2d97c7f3321d2p+1
      } else {
        0.5 * PIO2_HI
      }
    } else {
      PIO2_HI
    }
  } else if x.is_inf() {
    if x_negative {
      PI_HI
    } else {
      0.0
    }
  } else if !x_negative && a < b * 0x1.0p-61 {
    atan2_tiny(a, x)
  } else {
    let v = atan2_dd(a, b, x_negative)
    let r = v.round_within(v.hi * FAST_PATH_ERROR)
    if r.is_nan() {
      atan2_slow(a, x)
    } else {
      r
    }
  }
  if y.reinterpret_as_int64() < 0L {
    -angle
  } else {
    angle
  }
}
