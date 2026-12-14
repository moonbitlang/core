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

// The slow paths of the correctly rounded trigonometric functions: the
// function is evaluated in fixed point with `@bigint.BigInt`, with `wp`
// fractional bits, and rounded if the result is far enough from a midpoint
// between two doubles; otherwise the precision is doubled. Known worst
// cases for these functions need about 120 bits, so the first precision,
// 256 bits, always suffices in practice.

///|
fn big(n : Int32) -> @bigint.BigInt {
  @bigint.BigInt::from_int(n)
}

///|
fn big_from_limbs(limbs : FixedArray[UInt64]) -> @bigint.BigInt {
  let mut acc = big(0)
  for limb in limbs {
    acc = (acc << 64) + @bigint.BigInt::from_uint64(limb)
  }
  acc
}

///|
/// `floor(pi * 2^wp)` for `wp <= 1150`.
fn big_pi(wp : Int32) -> @bigint.BigInt {
  big_from_limbs(pi_limbs) >> (pi_limbs.length() * 64 - 2 - wp)
}

///|
/// A finite nonzero `|x|` as `(m, e)` with `|x| = m * 2^e`.
fn decompose(x : Double) -> (@bigint.BigInt, Int32) {
  let bits = x.reinterpret_as_uint64() & 0x7FFFFFFFFFFFFFFFUL
  let biased = (bits >> 52).to_int()
  if biased == 0 {
    (@bigint.BigInt::from_uint64(bits), -1074)
  } else {
    (
      @bigint.BigInt::from_uint64(
        (bits & 0xFFFFFFFFFFFFFUL) | 0x10000000000000UL,
      ),
      biased - 1075,
    )
  }
}

///|
/// The precisions the slow paths try in turn.
let slow_precisions : FixedArray[Int32] = [256, 512, 1024]

///|
/// The error bound to test against at precision `w`: at the last precision
/// none, so that the slow path always ends. (No argument comes near: the
/// values are transcendental, so they are never exactly halfway between
/// two doubles, and none is known to need more than about 130 bits.)
fn slow_error(w : Int32, err : Int32) -> Int32 {
  if w == slow_precisions[slow_precisions.length() - 1] {
    0
  } else {
    err
  }
}

///|
/// `v * 2^-wp`, `v > 0`, rounded to the nearest double, if every value within
/// `err * 2^-wp` of it rounds the same way; NaN otherwise.
fn round_fixed(v : @bigint.BigInt, wp : Int32, err : Int32) -> Double {
  let l = v.bit_length()
  let ulp = if l - 1 - wp - 52 > -1074 { l - 1 - wp - 52 } else { -1074 }
  let s = wp + ulp
  if s <= 1 {
    return @double.not_a_number
  }
  let n = v >> s
  let rem = v - (n << s)
  let half = big(1) << (s - 1)
  if (rem - half).abs() <= big(err) {
    return @double.not_a_number
  }
  let n = if rem > half { n + big(1) } else { n }
  n.to_uint64().to_double() * pow2(ulp)
}

///|
/// `sin(r)` in fixed point with `wp` fractional bits, `0 <= r <= pi/4`.
fn big_sin(r : @bigint.BigInt, wp : Int32) -> @bigint.BigInt {
  let r2 = (r * r) >> wp
  let mut term = r
  let mut sum = r
  let mut k = 1
  while !term.is_zero() {
    term = ((term * r2) >> wp) / big(2 * k * (2 * k + 1))
    sum = if k % 2 == 1 { sum - term } else { sum + term }
    k += 1
  }
  sum
}

///|
/// `cos(r)` in fixed point with `wp` fractional bits, `0 <= r <= pi/4`.
fn big_cos(r : @bigint.BigInt, wp : Int32) -> @bigint.BigInt {
  let r2 = (r * r) >> wp
  let mut term = big(1) << wp
  let mut sum = term
  let mut k = 1
  while !term.is_zero() {
    term = ((term * r2) >> wp) / big((2 * k - 1) * (2 * k))
    sum = if k % 2 == 1 { sum - term } else { sum + term }
    k += 1
  }
  sum
}

///|
/// The slow path of sin (`cosine` false) or cos, for finite `x` with
/// `|x| >= 2^-27`.
fn sin_cos_slow(x : Double, cosine : Bool) -> Double {
  let (m, e) = decompose(x)
  let two_over_pi_bits = two_over_pi_limbs.length() * 64
  let product = m * big_from_limbs(two_over_pi_limbs)
  for w in slow_precisions {
    let wp = w + 16
    // |x| * 2/pi * 2^wp, then |x| = k * pi/2 + r with |r| <= pi/4.
    let z = product >> (two_over_pi_bits - e - wp)
    let k = (z + (big(1) << (wp - 1))) >> wp
    let frac = z - (k << wp)
    let r = (frac.abs() * (big_pi(wp) >> 1)) >> wp
    let r_negative = frac < big(0)
    let q = (k & big(3)).to_int() + (if cosine { 1 } else { 0 })
    // As in the fast path, with the sign of sin(r) taken out.
    let v = if (q & 1) == 0 { big_sin(r, wp) } else { big_cos(r, wp) }
    let mut negative = (q & 2) != 0
    if (q & 1) == 0 && r_negative {
      negative = !negative
    }
    if x < 0.0 && !cosine {
      negative = !negative
    }
    let result = round_fixed(v, wp, slow_error(w, 256))
    if !result.is_nan() {
      return if negative { -result } else { result }
    }
  }
  abort("sin_cos_slow: rounding undecided")
}
