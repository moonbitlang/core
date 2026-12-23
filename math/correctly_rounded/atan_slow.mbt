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

// The slow paths of asin, acos and atan2, in the big-integer fixed point of
// `slow.mbt`. Unlike that of sin and cos they have no last precision: they
// start at 256 bits and double until the rounding is decided, which it is
// in the end for every argument. The error bound below shrinks to zero as
// the precision grows, so the loop could only go on forever at an angle
// exactly on a rounding boundary, a dyadic rational. But the angles are
// atan2(n, d) for algebraic n and d (a double, or sqrt(1 - x^2)), and
// pi minus those, and no such angle except 0 is rational: if theta were,
// e^(2 i theta) would be transcendental (Hermite-Lindemann), yet it is
// (d + i n) / (d - i n), an algebraic number. (asin, acos and atan2 return
// 0 only for exact arguments they handle up front.) An effective form of
// this argument (Hermite-Pade approximants, worked out in the review of
// #5221) separates every such angle from every rounding boundary by more
// than 2^-4160010, so every argument is decided by 2^22 bits, well before
// the Int32 precision and `atan_error` would overflow. In practice every
// argument tried, including many built to be hard, is decided at the
// first precision.

///|
/// The error bound, in units of 2^-wp, of the angles below, for any
/// `wp >= 272`: under 2 units per term of the series in `big_atan` (fewer
/// than wp / 8 terms, since t^2 < 2^-8.6 there) and under 100 from its four
/// halvings, all doubled by each halving, so 16-fold; then a few from the
/// quotient, the square root and pi.
fn atan_error(wp : Int32) -> Int32 {
  16 * wp
}

///|
/// `floor(sqrt(n))` for `n >= 0`.
fn big_isqrt(n : @bigint.BigInt) -> @bigint.BigInt {
  if n.is_zero() {
    return n
  }
  let mut x = big(1) << ((n.bit_length() + 1) / 2)
  while true {
    let y = (x + n / x) >> 1
    if y >= x {
      break
    }
    x = y
  }
  x
}

///|
/// `atan(t)` in fixed point with `wp` fractional bits, `0 <= t <= 1`.
fn big_atan(t : @bigint.BigInt, wp : Int32) -> @bigint.BigInt {
  // Halve the angle four times, atan(t) = 2 atan(t / (1 + sqrt(1 + t^2))),
  // then sum the series at |t| <= tan(pi/64).
  let one = big(1) << wp
  let mut t = t
  for _ in 0..<4 {
    t = (t << wp) / (one + big_isqrt((one << wp) + t * t))
  }
  let t2 = (t * t) >> wp
  let mut power = t
  let mut sum = t
  let mut k = 1
  while !power.is_zero() {
    power = (power * t2) >> wp
    let term = power / big(2 * k + 1)
    sum = if k % 2 == 1 { sum - term } else { sum + term }
    k += 1
  }
  sum << 4
}

///|
/// `atan2(n, d)` in fixed point for `0 <= n` and `0 <= d`, not both zero,
/// given in fixed point, with the angle in `[0, pi/2]`. (Scaling can make
/// the smaller operand zero.)
fn big_atan2(
  n : @bigint.BigInt,
  d : @bigint.BigInt,
  wp : Int32,
) -> @bigint.BigInt {
  if n <= d {
    big_atan((n << wp) / d, wp)
  } else {
    (big_pi(wp) >> 1) - big_atan((d << wp) / n, wp)
  }
}

///|
/// The slow path of atan2 for finite nonzero `y` and `x`.
fn atan2_slow(y : Double, x : Double) -> Double {
  // The fixed point below keeps too few bits of a tiny ratio; atan2_tiny
  // rounds those angles exactly.
  if x > 0.0 && y.abs() < x * 0x1.0p-61 {
    return atan2_tiny(y, x)
  }
  atan2_slow_from(y, x, 256)
}

///|
/// `atan2_slow`, trying precisions from `w` up.
fn atan2_slow_from(y : Double, x : Double, w : Int32) -> Double {
  let (my, ey) = decompose(y)
  let (mx, ex) = decompose(x)
  for w = w; ; w = w * 2 {
    let wp = w + 16
    // Scale both so that the larger is about 2^wp; the angle depends only
    // on their ratio.
    let shift = wp - (ey + my.bit_length()).max(ex + mx.bit_length())
    let scale = (m : @bigint.BigInt, e : Int32) => {
      if e + shift >= 0 {
        m << (e + shift)
      } else {
        m >> -(e + shift)
      }
    }
    let a = big_atan2(scale(my, ey), scale(mx, ex), wp)
    let a = if x < 0.0 { big_pi(wp) - a } else { a }
    let result = round_fixed(a, wp, atan_error(wp))
    if !result.is_nan() {
      return if y < 0.0 { -result } else { result }
    }
  }
}

///|
/// The slow path of asin (`cosine` false) or acos for `|x| < 1`, and
/// `|x| >= 2^-26` for asin.
fn asin_acos_slow(x : Double, cosine : Bool) -> Double {
  asin_acos_slow_from(x, cosine, 256)
}

///|
/// `asin_acos_slow`, trying precisions from `w` up.
fn asin_acos_slow_from(x : Double, cosine : Bool, w : Int32) -> Double {
  let (m, e) = decompose(x)
  for w = w; ; w = w * 2 {
    let wp = w + 16
    let ax = if wp + e >= 0 { m << (wp + e) } else { m >> -(wp + e) }
    // sqrt(1 - x^2) in fixed point.
    let c = big_isqrt((big(1) << (2 * wp)) - ax * ax)
    let result = if cosine {
      let a = big_atan2(c, ax, wp)
      round_fixed(if x < 0.0 { big_pi(wp) - a } else { a }, wp, atan_error(wp))
    } else {
      let r = round_fixed(big_atan2(ax, c, wp), wp, atan_error(wp))
      if x < 0.0 {
        -r
      } else {
        r
      }
    }
    if !result.is_nan() {
      return result
    }
  }
}

///|
/// atan2 for `x > 0` and `|y| < x * 2^-61`, where `atan(t) = t - t^3/3 + ...`
/// differs from `t = |y/x|` by less than its distance to any rounding
/// boundary, unless `t` is exactly halfway between two doubles: then the
/// result is the one toward zero.
///
/// Why: atan(t) is below t by less than t^3/3, under 2^-122 t. Write
/// `|y| = Y 2^i` and `x = X 2^j` with integers `Y`, `X` below 2^53, and a
/// rounding boundary near t (a double or a midpoint) as `b = B 2^k` with an
/// integer `B` below 2^54. Then `|t - b| = |Y 2^(i-j) - B X 2^k| / X` is a
/// multiple of `2^min(i-j, k) / X`, so unless `t = b` it is at least
/// `t / Y` or `2^k / X >= t / (2 B X)`: more than 2^-108 t either way. So
/// atan(t) rounds as t does, except that from exactly halfway it rounds
/// toward zero, and from exactly a double to that double.
fn atan2_tiny(y : Double, x : Double) -> Double {
  let q = y.abs() / x
  // A quotient of doubles is never halfway between two normal doubles.
  let r = if q > 0x1.0p-1022 {
    q
  } else {
    // Round |y/x| to a multiple of 2^-1074, ties toward zero.
    let (my, ey) = decompose(y)
    let (mx, ex) = decompose(x)
    let shift = ey - ex + 1074
    let (num, den) = if shift >= 0 {
      (my << shift, mx)
    } else {
      (my, mx << -shift)
    }
    let (n, rem) = num.div_rem(den)
    let n = if rem << 1 > den { n + big(1) } else { n }
    n.to_uint64().reinterpret_as_double()
  }
  if y < 0.0 {
    -r
  } else {
    r
  }
}
