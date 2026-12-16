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

// Correctly rounded sin and cos, the same on every backend; tan
// (`tan.mbt`) divides them, and asin, acos, atan and atan2 (`atan.mbt`) use
// the same double-double arithmetic.
//
// Each function follows Ziv's strategy, as llvm-libc and CORE-MATH do. A
// fast path evaluates the function in double-double arithmetic, about 100
// bits, together with a bound on its error; if every value within the bound
// rounds to the same double, that double is the correctly rounded result.
// Otherwise (the error bound spans about 2^-22 ulp, so for roughly one
// random argument in a few million) a slow path (`slow.mbt`) evaluates
// the function again in big-integer fixed point and rounds that, raising the precision until the rounding is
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
/// `self` rounded to the nearest double, if every value within `err` of it
/// rounds to the same double; NaN otherwise.
fn DD::round_within(self : DD, err : Double) -> Double {
  // `lo +- err` rounds before it is added to `hi`, by at most 2^-105 |hi|
  // since `|lo| <= 2^-53 |hi|`; widening `err` by 2^-104 |hi| keeps the
  // computed endpoints outside the exact ones, so the test never accepts an
  // interval that straddles a rounding boundary.
  let err = err + self.hi.abs() * 0x1.0p-104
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
/// The relative error bound of the fast path of sin and cos, apart from the
/// absolute error `err` of the reduced argument, which `sin_cos_dd` adds.
///
/// With u = 2^-53, write the result as R = +-sin(t) or +-cos(t) for
/// t = j * pi/128 + y, `0 <= j <= 63`, `|y| <= Y = pi/256 + 2^-27`. The
/// computed y is off by under `2^-100 |y| + err` (`reduce_pio128`).
///
/// * `sin_cos_poly` (see there) gives sin y with an error below 2^-81 |y|
///   and cos y with an error below 2^-79.9.
/// * For j = 0 the table entries are exactly 0 and 1, so the result is
///   that sin y or cos y unchanged, and `|R| >= 0.9997 |y|` or `0.9999`.
/// * For j >= 1, R = A cos y +- B sin y with table entries A, B, and
///   `|R| >= sin(pi/256 - 2^-27)`. Then `|A| <= 2 |R|`, `|B y| <= |R|` and
///   `|A cos y| + |B sin y| <= 3 |R|` (the worst case is j = 1 against
///   y = -Y, or the mirror image at j = 63). So the polynomials contribute
///   under `2 * 2^-79.9 + 2^-81 < 2^-78.5` of |R|. The table entries are
///   double-doubles accurate to 2^-105, each `DD::mul` loses under 8u^2 and
///   `DD::add` under `3u^2 + 13u^3` of its result (Joldes, Muller and
///   Popescu, "Tight and rigorous error bounds for basic building blocks of
///   double-word arithmetic", 2017): together under
///   `3 (2^-105 + 2 * 8u^2) + 4u^2 < 2^-100` of |R|.
/// * The relative error of y moves R by under 2^-99.9 |R|, since
///   `|y| <= 1.0001 |R|` in every case.
///
/// The sum is below 2^-78.4 |R|; with `|R| <= 1.0001 |r.hi|` the bound
/// 2^-75 leaves a margin of more than 2^3. (The largest error measured,
/// over hundreds of thousands of random and hard arguments, is about
/// 2^-80.)
const FAST_PATH_ERROR : Double = 0x1.0p-75

///|
let pio128_dd : DD = { hi: PIO128_HI, lo: PIO128_LO, }

///|
let one_sixth_dd : DD = { hi: ONE_SIXTH_HI, lo: ONE_SIXTH_LO, }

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
/// Payne-Hanek reduction of `ax >= 2^24`: `k mod 256` and `y`, with an
/// error below `2^-100 |y| + 2^-190`.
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
  // The window of 2/pi and the 192-bit fraction are truncated, by less than
  // 2^-195 and 2^-192 turns of pi/128: under 2^-190 in y.
  { k: k & 255, y: if negative { y.neg() } else { y }, err: 0x1.0p-190, }
}

///|
/// Reduce `ax`, `2^-27 <= ax < infinity`: `k mod 256` and `y` with
/// `ax = k * pi/128 + y` and `err` a bound on the absolute error of `y` on
/// top of a relative error of 2^-100.
fn reduce_pio128(ax : Double) -> Reduced {
  if ax < 0x1.0p24 {
    // Cody-Waite: k < 2^29.4, and the first two pieces of pi/128 have 23
    // and 21 bits, so `k * PIO128_1` and `k * PIO128_2` are exact, and so
    // is `ax - k * PIO128_1`. The product `ax * INV_PIO128` is off by under
    // 2^-23, so |y| <= pi/256 + 2^-27.
    //
    // The error of y, with u = 2^-53, for k >= 1 (k = 0 gives y = ax):
    // * The four pieces sum to pi/128 within 2^-163: under 2^-133 times k.
    // * `s` is exact with `s.lo = 0`: `t` and `k * PIO128_2` are multiples
    //   of 2^-59 (as `ax >= 2^-7`, and the pieces are multiples of 2^-28
    //   and 2^-50) and `|s| < 2^-6`.
    // * `|k * PIO128_3_LO| < 2^-79.8` and `|p.lo| <= 2^-78`, so forming the
    //   low part rounds by at most 2^-133 and 2^-131, and leaves it below
    //   2^-77.4. (It may exceed half an ulp of `p.hi`, so `DD::add` is
    //   analysed here directly rather than through its general bound.)
    // * In `s.add(..)` the `two_sum`s are exact (the second, of the low
    //   parts, with no residual since `s.lo = 0`); adding the residuals
    //   rounds by at most `u (u |y| + 2^-77.4)`, under
    //   `2^-106 |y| + 2^-130.4`. The first `fast_two_sum` is exact: its
    //   correction is at most `(1 + u) (u |y| + 2^-77.4)`, far below its
    //   high part, as `|y| >= 2^-66.5` for every `ax` here (from the
    //   continued fractions of 128 / pi; the minimum, about 2^-66.487, is
    //   at `ax = 0x1.6c6cbc45dc8dep-1`, k = 29). The second gets that
    //   normalized pair unchanged.
    // In all, under `2^-106 |y| + 2^-129.2`, within `err = 2^-128`.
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
/// `(sin y, cos y)` for `|y| <= Y = pi/256 + 2^-27`, with errors below
/// `2^-81 |y|` and `2^-79.9`.
///
/// With u = 2^-53: the double-double products lose under 8u^2 each, so
/// `y2` and `s3` are accurate to about 2^-101, and the terms built on them
/// contribute under 2^-112. The tails `s5` and `c4` are evaluated in plain
/// doubles from `y.hi` and `z = y2.hi`, off relatively by at most u and
/// `u + 8u^2`.
///
/// * `|s5| <= Y^4/120 |y| < 2^-32.3 |y|`, with a relative error under
///   8.01u: two factors of `z`, `y.hi`, three products, the coefficient and
///   its Horner step (the higher terms are smaller by `Y^2/42`).
/// * `|c4| <= Y^4/24 < 2^-29.97`, with a relative error under 6.01u.
///
/// Each tail is then added to the low parts with roundings of at most u
/// times the sum, three for sin and two for cos, and the leading
/// `fast_two_sum`s are exact. The first terms the series leave out are below
/// `2^-88 |y|` and 2^-104. So sin y is off by under
/// `(8.01u 2^-32.3 + 3u 2^-32.2 + 2^-88 + 2^-112) |y| < 2^-81 |y|`, and
/// cos y by under `6.01u 2^-29.97 + 2u 2^-29.9 + 2^-104 + 2^-112`, below
/// 2^-79.9.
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
  let a = fast_two_sum(y.hi, -s3.hi)
  let sin_y = fast_two_sum(a.hi, a.lo + (y.lo - s3.lo + s5))
  // cos y = 1 - y^2/2 + y^4/24 - y^6/720 + y^8/40320 - y^10/3628800.
  let c4 = z *
    z *
    (
      1.0 / 24.0 +
      z * (-1.0 / 720.0 + z * (1.0 / 40320.0 + z * (-1.0 / 3628800.0)))
    )
  let h = fast_two_sum(1.0, -0.5 * y2.hi)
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
/// The sine of `x` in radians, correctly rounded: the double nearest the
/// exact value, on every backend.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the sine.
///
/// Returns the sine of the angle `x`, or NaN if `x` is NaN or infinite.
///
/// `@math.sin` is faster but takes its last bit from the platform (the C
/// library on native, the host's `Math.sin` on JavaScript), so its results
/// can differ by one ulp between platforms; these cannot.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.sin(0.0), content="0")
///   inspect(@correctly_rounded.sin(1.570796326794897), content="1") // pi / 2
///   inspect(@correctly_rounded.sin(2.0), content="0.9092974268256817")
///   inspect(@correctly_rounded.sin(-5.0), content="0.9589242746631385")
///   inspect(
///     @correctly_rounded.sin(31415926535897.9323846),
///     content="0.0012091232715481885",
///   )
///   inspect(@correctly_rounded.sin(@double.not_a_number), content="NaN")
///   inspect(@correctly_rounded.sin(@double.infinity), content="NaN")
///   inspect(@correctly_rounded.sin(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn sin(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  // sin x = x - x^3/6 + ...: below 2^-26 the correction is under a third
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
/// The cosine of `x` in radians, correctly rounded: the double nearest the
/// exact value, on every backend.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the cosine.
///
/// Returns the cosine of the angle `x`, or NaN if `x` is NaN or infinite.
///
/// `@math.cos` is faster but takes its last bit from the platform (the C
/// library on native, the host's `Math.cos` on JavaScript), so its results
/// can differ by one ulp between platforms; these cannot.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.cos(0.0), content="1")
///   inspect(@correctly_rounded.cos(2.5), content="-0.8011436155469337")
///   inspect(@correctly_rounded.cos(-3.141592653589793), content="-1") // -pi
///   inspect(@correctly_rounded.cos(-5.0), content="0.28366218546322625")
///   inspect(
///     @correctly_rounded.cos(31415926535897.9323846),
///     content="0.9999992690101899",
///   )
///   inspect(@correctly_rounded.cos(@double.not_a_number), content="NaN")
///   inspect(@correctly_rounded.cos(@double.infinity), content="NaN")
///   inspect(@correctly_rounded.cos(@double.neg_infinity), content="NaN")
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
