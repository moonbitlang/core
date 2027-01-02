// Copyright 2027 International Digital Economy Academy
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
// fractional bits and a bound on the error in units of 2^-wp, and rounded
// if every value within the bound rounds the same way; otherwise the
// precision is doubled. The error is absolute, but the results are never
// small: sin and cos of a double at least 2^-27 are at least about 2^-61 in
// magnitude, the minimum being cos(6381956970095103 * 2^797) =~ -4.7e-19,
// so the first precision decides every result more than about 2^-200 from a
// midpoint, relative to the result. The exhaustive search of Lefevre, Ly
// and Zimmermann ("Computing hard-to-round cases of sin, cos, tan in double
// precision", ARITH 33) finds no double whose sine or cosine comes nearly
// that close. If even the last precision cannot decide, the slow path of
// sin and cos aborts rather than return a result it cannot vouch for. Those
// of asin, acos and atan2 (`atan_slow.mbt`) instead go on doubling the
// precision, which provably ends.

///|
fn big(n : Int32) -> @bigint.BigInt {
  @bigint.BigInt::from_int32(n)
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
/// `pi * 2^wp`, truncated: exactly `floor(pi * 2^wp)` from the table for
/// `wp <= 1150`, and beyond it within 2 of it, by Machin's formula.
fn big_pi(wp : Int32) -> @bigint.BigInt {
  let table_bits = pi_limbs.length() * 64 - 2
  if wp <= table_bits {
    return big_from_limbs(pi_limbs) >> (table_bits - wp)
  }
  // pi = 16 atan(1/5) - 4 atan(1/239) with 32 guard bits. Each truncated
  // power is within 2 units of 2^-(wp + 32), and each term within 2, so
  // the error is under 32 (wp / 4 + 10) + 8 (wp / 15 + 10) units, below
  // 2^32 for wp up to about 2^27, beyond any the slow paths reach; after the shift the result is within
  // 2 of floor(pi * 2^wp).
  let bits = wp + 32
  let atan_inv = (n : Int32) => {
    let n2 = big(n * n)
    let mut power = (big(1) << bits) / big(n)
    let mut sum = power
    let mut k = 1
    while !power.is_zero() {
      power = power / n2
      let term = power / big(2 * k + 1)
      sum = if k % 2 == 1 { sum - term } else { sum + term }
      k += 1
    }
    sum
  }
  ((atan_inv(5) << 4) - (atan_inv(239) << 2)) >> 32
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
/// The precisions the slow path of sin and cos tries in turn. Each runs with
/// 16 guard bits; the table of 2/pi has enough bits for the last.
let slow_precisions : FixedArray[Int32] = [256, 512, 1024]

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
  // At a power of two the double below is half as far, and so is the
  // midpoint below.
  if ulp > -1074 && n == big(1) << 52 && rem + (half >> 1) <= big(err) {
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
    // Errors in units of 2^-wp: under 2 from z (the table of 2/pi is exact
    // to 2^(wp - 1150) units, and k is exact), under 3 more from r (pi/2 is
    // truncated, and so is the product), and under 2 per term of the series,
    // of which there are fewer than wp / 4.
    let result = round_fixed(v, wp, wp)
    if !result.is_nan() {
      return if negative { -result } else { result }
    }
  }
  abort("sin_cos_slow: rounding undecided")
}
