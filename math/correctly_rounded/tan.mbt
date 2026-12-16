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

// Correctly rounded tan, as the quotient of the sine and cosine that sin
// and cos compute.

///|
/// tan of finite `x`, `|x| >= 2^-27`, in double-double, and a bound on its
/// absolute error; or `None` when the cosine or sine it divides by is too
/// close to zero to bound the quotient.
///
/// With |x| = (64 q + j) pi/128 + y and theta = j pi/128 + y, tan |x| is
/// tan(theta) = S / C for even q and -cot(theta) = -C / S for odd q, where
/// S = sin(theta) and C = cos(theta) are computed as `sin_cos_dd` computes
/// them. By its derivation (`FAST_PATH_ERROR`), each of the numerator N and
/// the denominator D is within 2^-78.4 of itself plus the error `e` of y,
/// as sin and cos have slopes at most 1; so, in terms of the computed values,
/// within `bn = 1.0001 (2^-78 |N~| + e)` and `bd = 1.0001 (2^-78 |D~| + e)`.
/// Then the quotient is within
///
///   |N~/D~ - N/D| = |(N~ - N) D~ + N~ (D - D~)| / (|D~| |D|)
///                 <= (bn + |T~| bd) / (|D~| - bd)
///
/// of tan |x|, with T~ = N~/D~, and `DD::div` adds under 13u^2 < 2^-100 of
/// it. `|D~| >= (1 - 2^-53) |D~.hi|`, and the doubles computing the bound
/// round it by a few u, which the factor 1.001 covers. Near a pole or a zero
/// of tan the bound grows with e / |D|, and the slow path decides.
fn tan_dd(x : Double) -> (DD, Double)? {
  let { k, y, err, } = reduce_pio128(x.abs())
  let j = k & 63
  let { sin: sin_y, cos: cos_y, } = sin_cos_poly(y)
  let sin_j : DD = { hi: sin_table[2 * j], lo: sin_table[2 * j + 1], }
  let cos_j : DD = { hi: sin_table[128 - 2 * j], lo: sin_table[129 - 2 * j], }
  let s = sin_j.mul(cos_y).add(cos_j.mul(sin_y))
  let c = cos_j.mul(cos_y).sub(sin_j.mul(sin_y))
  let odd = ((k >> 6) & 1) != 0
  let (n, d) = if odd { (c, s) } else { (s, c) }
  let bn = 1.0001 * (n.hi.abs() * 0x1.0p-78 + err)
  let bd = 1.0001 * (d.hi.abs() * 0x1.0p-78 + err)
  let d_min = d.hi.abs() * (1.0 - 0x1.0p-52) - bd
  if !(d_min > 0.0) {
    return None
  }
  let t = n.div(d)
  let t_abs = 1.0001 * t.hi.abs()
  let bound = 1.001 * ((bn + t_abs * bd) / d_min + t_abs * 0x1.0p-100)
  let t = if odd != (x < 0.0) { t.neg() } else { t }
  Some((t, bound))
}

///|
/// The tangent of `x` in radians, correctly rounded: the double nearest the
/// exact value, on every backend.
///
/// Parameters:
///
/// * `x` : The angle in radians for which to calculate the tangent.
///
/// Returns the tangent of the angle `x`, or NaN if `x` is NaN or infinite.
///
/// `@math.tan` is faster but can differ from it by one ulp, differently on
/// different platforms.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@correctly_rounded.tan(0.0), content="0")
///   inspect(@correctly_rounded.tan(1.0), content="1.5574077246549023")
///   inspect(@correctly_rounded.tan(-2.0), content="2.185039863261519")
///   inspect(
///     @correctly_rounded.tan(1.5707963267948966),
///     content="16331239353195370",
///   ) // pi/2
///   inspect(@correctly_rounded.tan(1.0e22), content="-1.6287782256068988")
///   inspect(@correctly_rounded.tan(@double.infinity), content="NaN")
/// }
/// ```
pub fn tan(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  // tan x = x + x^3/3 + ...: below 2^-27 the correction is under a third of
  // the distance to the midpoint above x (2^-54 |x| at least), and x is a
  // double, so it is the nearest one.
  if x.abs() < 0x1.0p-27 {
    return x
  }
  if tan_dd(x) is Some((t, bound)) {
    let r = t.round_within(bound)
    if !r.is_nan() {
      return r
    }
  }
  tan_slow(x)
}

///|
/// The precisions the slow path of tan tries in turn, each with 16 guard
/// bits, and 136 more for the sine and cosine it divides: the table of 2/pi
/// has enough bits for 1040 in all.
let tan_precisions : FixedArray[Int32] = [256, 512, 768]

///|
/// The slow path of tan, for finite `x` with `|x| >= 2^-27`.
///
/// As in `sin_cos_slow`, |x| = k pi/2 + r with |r| <= pi/4, and tan |x| is
/// tan r for even k and -cot r for odd k: sin |r| and cos r, at `wi`
/// fractional bits with errors under `wi` units each (`sin_cos_slow`), give
/// the numerator N and denominator D. As in `tan_dd`, the quotient is off
/// by at most `E (N + D + 2E) / (D (D - E))` for E = wi, and by one unit
/// more from its truncation to `wp` bits. The 136 extra bits of `wi` keep
/// that small even beside a pole, where D is at least about 2^-61 (the
/// cosine of a double is never smaller, so |tan x| = |cot r| is below about
/// 2^61): at the first precision the bound is 2 units of 2^-272, a relative
/// error below 2^-210 even for the smallest result, tan(2^-27). The
/// exhaustive search of Lefevre, Ly and Zimmermann (`slow.mbt`) finds no
/// double whose tangent has more than 62 identical bits after the rounding
/// bit, so the first precision decides every argument and the last is
/// never reached.
fn tan_slow(x : Double) -> Double {
  let (m, e) = decompose(x)
  let two_over_pi_bits = two_over_pi_limbs.length() * 64
  let product = m * big_from_limbs(two_over_pi_limbs)
  for w in tan_precisions {
    let wp = w + 16
    let wi = wp + 136
    let z = product >> (two_over_pi_bits - e - wi)
    let k = (z + (big(1) << (wi - 1))) >> wi
    let frac = z - (k << wi)
    let r = (frac.abs() * (big_pi(wi) >> 1)) >> wi
    let odd = (k & big(1)) == big(1)
    let sin_r = big_sin(r, wi)
    let cos_r = big_cos(r, wi)
    let (n, d) = if odd { (cos_r, sin_r) } else { (sin_r, cos_r) }
    let err = big(wi)
    if d <= err * big(2) {
      continue
    }
    let t = (n << wp) / d
    let bound = ((err * (n + d + err * big(2))) << wp) / (d * (d - err)) +
      big(2)
    if bound.bit_length() > 30 {
      continue
    }
    let result = round_fixed(t, wp, bound.to_int())
    if !result.is_nan() {
      // tan r has the sign of r, and -cot r the opposite one.
      let negative = ((frac < big(0)) != odd) != (x < 0.0)
      return if negative { -result } else { result }
    }
  }
  abort("tan_slow: rounding undecided")
}
