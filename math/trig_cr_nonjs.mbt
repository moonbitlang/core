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

// Correctly rounded sin, cos, asin, acos and atan2 for the backends whose
// `Math` is not the host's.
//
// Each function follows Ziv's strategy, as llvm-libc and CORE-MATH do. A
// fast path evaluates the function in double-double arithmetic, about 100
// bits, together with a bound on its error; if every value within the bound
// rounds to the same double, that double is the correctly rounded result.
// Otherwise, for about one argument in a million, a slow path
// (`trig_cr_slow_nonjs.mbt`) evaluates the function again in big-integer
// fixed point and rounds that, raising the precision until the rounding is
// decided.

///|
/// An unevaluated sum `hi + lo` of two doubles with `|lo|` at most half an
/// ulp of `hi`.
#valtype
priv struct DD {
  hi : Double
  lo : Double
}

///|
/// The exact sum of two doubles.
fn two_sum(a : Double, b : Double) -> DD {
  let s = a + b
  let bb = s - a
  { hi: s, lo: a - (s - bb) + (b - bb), }
}

///|
/// The exact sum of two doubles when `|a| >= |b|` (or `a` is zero).
fn fast_two_sum(a : Double, b : Double) -> DD {
  let s = a + b
  { hi: s, lo: b - (s - a), }
}

///|
fn DD::neg(self : DD) -> DD {
  { hi: -self.hi, lo: -self.lo, }
}

///|
/// Double-double addition with relative error about 2^-104.
fn DD::add(self : DD, other : DD) -> DD {
  let s = two_sum(self.hi, other.hi)
  let t = two_sum(self.lo, other.lo)
  let s = fast_two_sum(s.hi, s.lo + t.hi)
  fast_two_sum(s.hi, s.lo + t.lo)
}

///|
fn DD::sub(self : DD, other : DD) -> DD {
  self.add(other.neg())
}

///|
fn DD::mul(self : DD, other : DD) -> DD {
  let p = two_prod(self.hi, other.hi)
  fast_two_sum(p.hi, p.lo + (self.hi * other.lo + self.lo * other.hi))
}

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
/// `self` rounded to the nearest double, if every value within `err` of it
/// rounds to the same double; NaN otherwise.
fn DD::round_within(self : DD, err : Double) -> Double {
  let up = self.hi + (self.lo + err)
  if up == self.hi + (self.lo - err) {
    up
  } else {
    @double.not_a_number
  }
}

///|
/// A reduced argument: `|x| = k * pi/128 + y` (`k` mod 256), with `err`
/// bounding the absolute error of `y` on top of a relative 2^-100.
#valtype
priv struct Reduced {
  k : Int32
  y : DD
  err : Double
}

///|
#valtype
priv struct SinCos {
  sin : DD
  cos : DD
}

///|
/// A value with a bound on its absolute error.
#valtype
priv struct Approx {
  value : DD
  err : Double
}

///|
/// `2^k` for `k` in `-1074..=1023`.
fn pow2(k : Int32) -> Double {
  if k >= -1022 {
    ((k + 1023).to_uint64() << 52).reinterpret_as_double()
  } else {
    (1UL << (k + 1074)).reinterpret_as_double()
  }
}

///|
/// The relative error bound of the fast paths. The analysis gives about
/// 2^-80; the bound leaves a margin of 2^5.
const FAST_PATH_ERROR : Double = 0x1.0p-75

///|
let pi_dd : DD = { hi: PI_HI, lo: PI_LO, }

///|
let pio2_dd : DD = { hi: PIO2_HI, lo: PIO2_LO, }

///|
let pio128_dd : DD = { hi: PIO128_HI, lo: PIO128_LO, }

///|
let one_sixth_dd : DD = { hi: ONE_SIXTH_HI, lo: ONE_SIXTH_LO, }

///|
let one_third_dd : DD = { hi: ONE_THIRD_HI, lo: ONE_THIRD_LO, }

// Argument reduction for sin and cos: |x| = k * pi/128 + y with
// |y| <= pi/256 (and a little more from rounding k).

///|
/// 64 bits of `2 / pi` starting at bit `start` after the binary point
/// (counted from 1); bits before the point are zero.
fn two_over_pi_chunk(start : Int32) -> UInt64 {
  if start <= -63 {
    return 0
  }
  let p = start - 1
  if p < 0 {
    return two_over_pi_limbs[0] >> -p
  }
  let j = p / 64
  let o = p % 64
  if o == 0 {
    two_over_pi_limbs[j]
  } else {
    (two_over_pi_limbs[j] << o) | (two_over_pi_limbs[j + 1] >> (64 - o))
  }
}

///|
/// Payne-Hanek reduction of `ax >= 2^24`: `k mod 256` and `y`, with a
/// relative error below 2^-100.
fn reduce_large(ax : Double) -> Reduced {
  let bits = ax.reinterpret_as_uint64()
  let m = (bits & 0xFFFFFFFFFFFFFUL) | 0x10000000000000UL
  let e = (bits >> 52).to_int() - 1075
  // ax * 128/pi = m * 2^(e + 6) * (2/pi). Bits of 2/pi before position
  // e - 1 contribute multiples of 256 and are dropped; the 256 bits from
  // there on give the product m * window * 2^-248, exact to 2^-195.
  let start = e - 1
  let w0 = two_over_pi_chunk(start)
  let w1 = two_over_pi_chunk(start + 64)
  let w2 = two_over_pi_chunk(start + 128)
  let w3 = two_over_pi_chunk(start + 192)
  // The 320-bit product, in 64-bit limbs r3..r0 (the fifth, above, holds
  // only multiples of 256). Each m * w has a high part below 2^53, so
  // adding a carry to it cannot overflow.
  let r0 = m * w3
  let l2 = m * w2
  let r1 = l2 + m.mul_hi(w3)
  let l1 = m * w1
  let r2 = l1 + (m.mul_hi(w2) + (if r1 < l2 { 1UL } else { 0 }))
  let r3 = m * w0 + (m.mul_hi(w1) + (if r2 < l1 { 1UL } else { 0 }))
  // Bits 248..255 are k mod 256; bits 0..247 the fraction, of which the
  // top 192 are kept in a, b, c.
  let mut k = (r3 >> 56).to_int()
  let mut a = ((r3 & 0xFFFFFFFFFFFFFFUL) << 8) | (r2 >> 56)
  let mut b = (r2 << 8) | (r1 >> 56)
  let mut c = (r1 << 8) | (r0 >> 56)
  let negative = a >> 63 != 0
  if negative {
    // Take the fraction minus one instead, so that |y| <= pi/256.
    k += 1
    c = 0UL - c
    b = 0UL - b - (if c != 0 { 1UL } else { 0 })
    a = 0UL - a - (if b != 0 || c != 0 { 1UL } else { 0 })
  }
  let mut shift = 0
  while a == 0 && shift < 128 {
    a = b
    b = c
    c = 0
    shift += 64
  }
  if a == 0 {
    return { k: k & 255, y: { hi: 0.0, lo: 0.0, }, err: 0x1.0p-180, }
  }
  let l = a.clz()
  if l > 0 {
    a = (a << l) | (b >> (64 - l))
    b = (b << l) | (c >> (64 - l))
  }
  let shift = shift + l
  let hi = (a >> 11).to_double() * pow2(-53 - shift)
  let lo = (((a & 0x7FFUL) << 42) | (b >> 22)).to_double() * pow2(-106 - shift)
  let f = fast_two_sum(hi, lo)
  let y = f.mul(pio128_dd)
  { k: k & 255, y: if negative { y.neg() } else { y }, err: 0.0, }
}

///|
/// Reduce `ax`, `2^-27 <= ax < infinity`: `k mod 256` and `y` with
/// `ax = k * pi/128 + y` and `err` a bound on the absolute error of `y` on
/// top of a relative error of 2^-100.
fn reduce_pio128(ax : Double) -> Reduced {
  if ax < 0x1.0p24 {
    // Cody-Waite: k < 2^30, and the first two pieces of pi/128 have 23
    // bits, so `k * PIO128_1` and `k * PIO128_2` are exact, and so is
    // `ax - k * PIO128_1`.
    let k = (ax * INV_PIO128).round()
    let t = ax - k * PIO128_1
    let s = two_sum(t, -(k * PIO128_2))
    let p = two_prod(k, PIO128_3_HI)
    let y = s.add({ hi: -p.hi, lo: -p.lo - k * PIO128_3_LO, })
    { k: k.to_int() & 255, y, err: 0x1.0p-128, }
  } else {
    reduce_large(ax)
  }
}

///|
/// `(sin y, cos y)` for `|y| <= pi/256 + 2^-30`, with errors below 2^-83
/// relative to `|y|` and to 1.
fn sin_cos_poly(y : DD) -> SinCos {
  let y2 = y.mul(y)
  let z = y2.hi
  // sin y = y - y^3/6 + y^5/120 - y^7/5040 + y^9/362880; y^11/11! is below
  // 2^-88 |y|.
  let s3 = y2.mul(y).mul(one_sixth_dd)
  let s5 = y.hi *
    z *
    z *
    (1.0 / 120.0 + z * (-1.0 / 5040.0 + z * (1.0 / 362880.0)))
  let a = two_sum(y.hi, -s3.hi)
  let sin_y = fast_two_sum(a.hi, a.lo + (y.lo - s3.lo + s5))
  // cos y = 1 - y^2/2 + y^4/24 - y^6/720 + y^8/40320 - y^10/3628800.
  let c4 = z *
    z *
    (
      1.0 / 24.0 +
      z * (-1.0 / 720.0 + z * (1.0 / 40320.0 + z * (-1.0 / 3628800.0)))
    )
  let h = two_sum(1.0, -0.5 * y2.hi)
  let cos_y = fast_two_sum(h.hi, h.lo + (c4 - 0.5 * y2.lo))
  { sin: sin_y, cos: cos_y, }
}

///|
/// sin (`cosine` false) or cos of finite `x`, `|x| >= 2^-27`, in double-double,
/// and a bound on its absolute error.
fn sin_cos_dd(x : Double, cosine : Bool) -> Approx {
  let { k, y, err, } = reduce_pio128(x.abs())
  let j = k & 63
  // sin(x) for x = (q * 64 + j) * pi/128 + y is sin(theta), cos(theta),
  // -sin(theta) or -cos(theta) for q mod 4, where theta = j * pi/128 + y;
  // cos(x) is sin(x + pi/2).
  let q = (k >> 6) + (if cosine { 1 } else { 0 })
  let { sin: sin_y, cos: cos_y, } = sin_cos_poly(y)
  let sin_j : DD = { hi: sin_table[2 * j], lo: sin_table[2 * j + 1], }
  let cos_j : DD = { hi: sin_table[128 - 2 * j], lo: sin_table[129 - 2 * j], }
  let r = if (q & 1) == 0 {
    sin_j.mul(cos_y).add(cos_j.mul(sin_y))
  } else {
    cos_j.mul(cos_y).sub(sin_j.mul(sin_y))
  }
  let negate = ((q & 2) != 0) != (x < 0.0 && !cosine)
  {
    value: if negate {
      r.neg()
    } else {
      r
    },
    err: r.hi.abs() * FAST_PATH_ERROR + err,
  }
}

///|
/// The arctangent of `t`, `0 <= t <= 1` (to within 2^-100), with relative
/// error below 2^-80.
fn atan_dd(t : DD) -> DD {
  // atan(t) = atan(c) + atan(u) for c = i/64 nearest t and
  // u = (t - c) / (1 + t c), |u| <= 1/128.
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
  let a = two_sum(u.hi, -s3.hi)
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
  // sqrt(1 - x^2), with 1 - x^2 = (1 - |x|)(1 + |x|) taken exactly.
  let c = two_sum(1.0, -a).mul(two_sum(1.0, a)).sqrt()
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
  // Scale the larger magnitude to about [1, 2): the angle depends only on
  // the ratio, and the double-double arithmetic stays clear of underflow
  // and overflow.
  let swap = a > b
  let n = if swap { b } else { a }
  let d = if swap { a } else { b }
  // 2^-shift, as two factors when it is too large for one double.
  let shift = (d.reinterpret_as_uint64() >> 52).to_int() - 1023
  let f1 = pow2(if shift > 0 { -shift } else { -shift / 2 })
  let f2 = if shift > 0 { 1.0 } else { pow2(-shift + shift / 2) }
  atan2_angle(
    { hi: n * f1 * f2, lo: 0.0, },
    { hi: d * f1 * f2, lo: 0.0, },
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
  let a = if swap { pio2_dd.sub(a) } else { a }
  if negative_x {
    pi_dd.sub(a)
  } else {
    a
  }
}

///|
/// Calculates the sine of a number in radians. Handles special cases and edge
/// conditions according to IEEE 754 standards.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the sine.
///
/// Returns the sine of the angle `x`.
///
/// On every backend but JavaScript the result is correctly rounded: it is
/// the double nearest the exact value. (JavaScript calls the host's
/// `Math.sin`.)
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.sin(0.0), content="0")
///   inspect(@math.sin(1.570796326794897), content="1") // pi / 2
///   inspect(@math.sin(2.0), content="0.9092974268256817")
///   inspect(@math.sin(-5.0), content="0.9589242746631385")
///   inspect(@math.sin(31415926535897.9323846), content="0.0012091232715481885")
///   inspect(@math.sin(@double.not_a_number), content="NaN")
///   inspect(@math.sin(@double.infinity), content="NaN")
///   inspect(@math.sin(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn sin(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  // sin x = x - x^3/6 + ...: below 2^-26 the correction is under a quarter
  // of an ulp, and x is a double, so it is the nearest one.
  if x.abs() < 0x1.0p-26 {
    return x
  }
  let { value, err, } = sin_cos_dd(x, false)
  let r = value.round_within(err)
  if r.is_nan() {
    sin_cos_slow(x, false)
  } else {
    r
  }
}

///|
/// Calculates the cosine of a number in radians. Handles special cases and edge
/// conditions according to IEEE 754 standards.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the cosine.
///
/// Returns the cosine of the angle `x`.
///
/// On every backend but JavaScript the result is correctly rounded: it is
/// the double nearest the exact value. (JavaScript calls the host's
/// `Math.cos`.)
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.cos(0.0), content="1")
///   inspect(@math.cos(2.5), content="-0.8011436155469337")
///   inspect(@math.cos(-3.141592653589793), content="-1") // -pi
///   inspect(@math.cos(-5.0), content="0.28366218546322625")
///   inspect(@math.cos(31415926535897.9323846), content="0.9999992690101899")
///   inspect(@math.cos(@double.not_a_number), content="NaN")
///   inspect(@math.cos(@double.infinity), content="NaN")
///   inspect(@math.cos(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn cos(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  // cos x > 1 - 2^-55 here, nearer 1 than 1 - 2^-53.
  if x.abs() < 0x1.0p-27 {
    return 1.0
  }
  let { value, err, } = sin_cos_dd(x, true)
  let r = value.round_within(err)
  if r.is_nan() {
    sin_cos_slow(x, true)
  } else {
    r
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
/// On every backend but JavaScript the result is correctly rounded: it is
/// the double nearest the exact value. (JavaScript calls the host's
/// `Math.asin`.)
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.asin(0.0), content="0")
///   inspect(@math.asin(1.0), content="1.5707963267948966")
///   inspect(@math.asin(-1.0), content="-1.5707963267948966")
///   inspect(@math.asin(@double.not_a_number), content="NaN")
///   inspect(@math.asin(@double.infinity), content="NaN")
///   inspect(@math.asin(@double.neg_infinity), content="NaN")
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
/// On every backend but JavaScript the result is correctly rounded: it is
/// the double nearest the exact value. (JavaScript calls the host's
/// `Math.acos`.)
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.acos(0.0), content="1.5707963267948966")
///   inspect(@math.acos(1.0), content="0")
///   inspect(@math.acos(-1.0), content="3.141592653589793")
///   inspect(@math.acos(@double.not_a_number), content="NaN")
///   inspect(@math.acos(@double.infinity), content="NaN")
///   inspect(@math.acos(@double.neg_infinity), content="NaN")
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
/// Calculates the arctangent of the quotient of two numbers.
///
/// Parameters:
///
/// * `y` : The numerator of the quotient.
/// * `x` : The denominator of the quotient.
///
/// Returns the arctangent of the quotient `y / x`.
///
/// * Returns NaN if y or x is NaN.
///
/// On every backend but JavaScript the result is correctly rounded: it is
/// the double nearest the exact value. (JavaScript calls the host's
/// `Math.atan2`.)
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@math.atan2(0.0, -1.0), content="3.141592653589793")
///   inspect(@math.atan2(1.0, 0.0), content="1.5707963267948966")
///   inspect(@math.atan2(1.0, 1.0), content="0.7853981633974483")
///   inspect(@math.atan2(@double.not_a_number, 1.0), content="NaN")
///   inspect(@math.atan2(1.0, @double.not_a_number), content="NaN")
///   inspect(@math.atan2(@double.infinity, 1.0), content="1.5707963267948966")
///   inspect(@math.atan2(1.0, @double.infinity), content="0")
///   inspect(@math.atan2(@double.neg_infinity, 1.0), content="-1.5707963267948966")
///   inspect(@math.atan2(1.0, @double.neg_infinity), content="3.141592653589793")
///   inspect(
///     @math.atan2(@double.infinity, @double.infinity),
///     content="0.7853981633974483",
///   )
///   inspect(
///     @math.atan2(@double.neg_infinity, @double.neg_infinity),
///     content="-2.356194490192345",
///   )
///   inspect(
///     @math.atan2(@double.infinity, @double.neg_infinity),
///     content="2.356194490192345",
///   )
///   inspect(
///     @math.atan2(@double.neg_infinity, @double.infinity),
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
