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
/// Double-double times double, with relative error under 3u^2 (u = 2^-53):
/// the product of the high parts is exact, and the two roundings in the low
/// part each lose under u times a quantity at most 2u of the result.
fn DD::mul_double(self : DD, other : Double) -> DD {
  let p = two_prod(self.hi, other)
  fast_two_sum(p.hi, p.lo + self.lo * other)
}

///|
/// Double-double division, with relative error under 13u^2: q1 is within
/// 3.001u of the quotient Q, the residual is computed to within 3u^2 Q of the
/// divisor (`mul_double`, and `DD::sub` to 3u^2 of a residual of 3u), and
/// the correction q2 inherits under 3u of its 3u Q from rounding the
/// residual and the divisor to their high parts and from the division.
fn DD::div(self : DD, other : DD) -> DD {
  let q1 = self.hi / other.hi
  let r = self.sub(other.mul_double(q1))
  fast_two_sum(q1, r.hi / other.hi)
}

///|
/// The square root of a positive double-double, with relative error under
/// 7u^2 plus half that of the operand: one Newton step from the correctly
/// rounded `s`, whose residual is within 7u^2 of the operand (the
/// subtraction of `p.hi` is exact by Sterbenz's lemma, and two roundings
/// follow) and is divided by 2s rather than sqrt(v) + s.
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
/// The arctangent of `t`, `0 <= t <= 1 + 2^-51`, with relative error under
/// 2^-79.9 (see `atan2_angle`).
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
///
/// Every fast path of asin, acos and atan2 ends here, and rounds the result
/// R with `FAST_PATH_ERROR`, 2^-75 of R. The error is below 2^-79.9 of R:
/// with u = 2^-53 and the bounds of `DD::add` (3u^2 + 13u^3), `DD::mul`
/// (8u^2), `mul_double`, `DD::div` and `DD::sqrt` (see there),
///
/// * n and d. For atan2 they are the operands, exact after scaling (only
///   when R >= pi/4, below, can the smaller underflow). For asin and acos
///   one is |x| and the other sqrt((1 - |x|)(1 + |x|)): both factors are
///   exact, their product within 8u^2 and its square root within 11u^2.
/// * t = n / d, `0 <= t <= 1 + 2u` (`n.hi <= d.hi`), within 24u^2, which
///   moves atan(t) by no more, as `t atan'(t) <= atan(t)`.
/// * In `atan_dd`, c = i/64 is within 1/128 of `t.hi`, so t.hi - c is exact
///   (Sterbenz), and the numerator of u = (t - c) / (1 + t c) is exact, the
///   denominator (at least 1) within 10u^2, and u within 23u^2; then
///   `|u| <= U = 1/128 + 2u`, and atan(t) = atan(c) + atan(u) exactly.
/// * The series of atan(u) stops before u^13/13, under U^12/13 < 2^-87.7 of
///   |u|. Its part from u^5/5 on, at most U^4/5 < 2^-30.32 of |u|, is in
///   double arithmetic: from u.hi (within u of u), z (within u + 8u^2 of
///   u^2, and squared), the polynomial (within 2.01u) and three products,
///   it is within 8.01u of itself, so 2^-80.32 of |u|. The double-double
///   u^3/3 is within 25u^2 of itself, 2^-116 of |u|, and the final sum of
///   low parts rounds three times: once under u^2 |u| and twice under
///   u (2^-30.32 + 2u) |u|, so 2^-82.32 of |u| in all. The total is under 2^-79.99 |u|.
/// * `|u| <= 1.00003 atan(t)`: for i = 0, u = t, and otherwise
///   `|u| <= 1/128 + 2u` against `atan(t) >= atan(1/128 - 2u)` (i is
///   chosen from t.hi, so t itself may lie a hair below 1/128). The table
///   is within 2^-107.2 of atan(i/64), and adding it loses 3u^2.
/// * The angle is R = atan(t), pi/2 - atan(t), pi - atan(t) or
///   pi/2 + atan(t), with `atan(t) <= pi/4 + 2u`, so `atan(t) <= (1 + 2u) R`
///   and its error is at most about as large a fraction of R. pi and pi/2 are within 2^-109.6,
///   and the last addition loses 3u^2.
///
/// The terms other than the series sum to under 2^-100 of R, so the total
/// is below 2^-79.9 |R|, and `|R| <= 1.0001 |v.hi|` leaves a margin of more
/// than 2^4. (The largest error measured is about 2^-81.8, at |u| near
/// 1/128, where the double part of the series is largest.)
///
/// Underflow and Dekker's `two_prod`, which is not exact near it, matter
/// only where every result is at least pi/4. When R = atan(t) the smallest
/// t is 2^-62 for atan2 (smaller angles take `atan2_tiny`, whose threshold
/// `b * 2^-61` may round when it underflows) and about 2^-27 for asin
/// (`|x| >= 2^-26`) and acos (`|x| < 1`). The reduced argument u is then
/// zero or at least about 2^-63 from the dyadic spacing of the operands
/// (for asin and acos, checked at the neighbours of every table entry), so
/// the products stay far above underflow and are exact. Otherwise t can be as small as
/// the operands allow, and parts of the computation underflow. Each
/// operation then errs by at most a few units of 2^-1074 beyond its
/// relative bound, and the divisions, by numbers of at least 2^-51, enlarge
/// that to under 2^-1000 in all, nothing against R >= pi/4.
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

///|
/// The arctangent of `x`, in `[-pi/2, pi/2]`, correctly rounded: the double
/// nearest the exact value, on every backend.
///
/// Parameters:
///
/// * `x` : The tangent of the angle.
///
/// Returns NaN if `x` is NaN, and `+-pi/2` (rounded) for infinite `x`.
///
/// It is `atan2(x, 1.0)`, whose argument covers it. `@math.atan` is faster
/// but can differ from it by one ulp, differently on different platforms.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.atan(0.0), content="0")
///   inspect(@correctly_rounded.atan(1.0), content="0.7853981633974483")
///   inspect(@correctly_rounded.atan(-0.5), content="-0.4636476090008061")
///   inspect(@correctly_rounded.atan(1.0e300), content="1.5707963267948966")
///   inspect(
///     @correctly_rounded.atan(@double.neg_infinity),
///     content="-1.5707963267948966",
///   )
///   inspect(@correctly_rounded.atan(@double.not_a_number), content="NaN")
/// }
/// ```
pub fn atan(x : Double) -> Double {
  atan2(x, 1.0)
}
