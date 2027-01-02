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

///|
#hint_return_multi_value
fn sinhcosh(x : Double) -> (Double, Double) {
  let ax = x.abs()
  if ax <= 0.5 || ax > 708.0 {
    return (@math.sinh(x), @math.cosh(x))
  }
  let mut e = @math.exp(x)
  let ei = 0.5 / e
  e *= 0.5
  (e - ei, e + ei)
}

///|
/// Returns the complex sine of `self`.
pub fn Complex::sin(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im == 0.0 && (re.is_inf() || re.is_nan()) {
    return { re: nan, im, }
  }
  if im.is_inf() {
    if re == 0.0 {
      return self
    }
    if re.is_inf() || re.is_nan() {
      return { re: nan, im, }
    }
  }
  if re == 0.0 {
    if im.is_nan() {
      return self
    }
    return { re, im: @math.sinh(im), }
  }
  let s = @math.sin(re)
  let c = @math.cos(re)
  if im.is_finite() && im.abs() > 708.0 && re.is_finite() {
    let aim = im.abs()
    return {
      re: exp_scaled_mul(aim, s, 1),
      im: exp_scaled_mul(aim, c, 1) * copysign(1.0, im),
    }
  }
  let (sh, ch) = sinhcosh(im)
  { re: s * ch, im: c * sh, }
}

///|
/// Returns the complex hyperbolic sine of `self`.
pub fn Complex::sinh(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re == 0.0 && (im.is_inf() || im.is_nan()) {
    return { re, im: nan, }
  }
  if re.is_inf() {
    if im == 0.0 {
      return self
    }
    if im.is_inf() || im.is_nan() {
      return { re, im: nan, }
    }
  }
  if im == 0.0 {
    if re.is_nan() {
      return { re: nan, im, }
    }
    return { re: @math.sinh(re), im, }
  }
  let s = @math.sin(im)
  let c = @math.cos(im)
  if re.is_finite() && re.abs() > 708.0 && im.is_finite() {
    let are = re.abs()
    return {
      re: exp_scaled_mul(are, c, 1) * copysign(1.0, re),
      im: exp_scaled_mul(are, s, 1),
    }
  }
  let (sh, ch) = sinhcosh(re)
  { re: c * sh, im: s * ch, }
}

///|
/// Returns the complex cosine of `self`.
pub fn Complex::cos(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im == 0.0 && (re.is_inf() || re.is_nan()) {
    return { re: nan, im: -im * copysign(0.0, re), }
  }
  if im.is_inf() {
    if re == 0.0 {
      return { re: pos_inf, im: -re * copysign(0.0, im), }
    }
    if re.is_inf() || re.is_nan() {
      return { re: pos_inf, im: nan, }
    }
  }
  if re == 0.0 {
    if im.is_nan() {
      return { re: nan, im: 0.0, }
    }
    return { re: @math.cosh(im), im: -re * copysign(0.0, im), }
  }
  let s = @math.sin(re)
  let c = @math.cos(re)
  if im.is_finite() && im.abs() > 708.0 && re.is_finite() {
    let aim = im.abs()
    return {
      re: exp_scaled_mul(aim, c, 1),
      im: -exp_scaled_mul(aim, s, 1) * copysign(1.0, im),
    }
  }
  let (sh, ch) = sinhcosh(im)
  { re: c * ch, im: -s * sh, }
}

///|
/// Returns the complex hyperbolic cosine of `self`.
pub fn Complex::cosh(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re == 0.0 && (im.is_inf() || im.is_nan()) {
    return { re: nan, im: re * copysign(0.0, im), }
  }
  if re.is_inf() {
    if im == 0.0 {
      return { re: pos_inf, im: im * copysign(0.0, re), }
    }
    if im.is_inf() || im.is_nan() {
      return { re: pos_inf, im: nan, }
    }
  }
  if im == 0.0 {
    if re.is_nan() {
      return { re: nan, im, }
    }
    return { re: @math.cosh(re), im: im * copysign(0.0, re), }
  }
  let s = @math.sin(im)
  let c = @math.cos(im)
  if re.is_finite() && re.abs() > 708.0 && im.is_finite() {
    let are = re.abs()
    return {
      re: exp_scaled_mul(are, c, 1),
      im: exp_scaled_mul(are, s, 1) * copysign(1.0, re),
    }
  }
  let (sh, ch) = sinhcosh(re)
  { re: c * ch, im: s * sh, }
}

///|
/// Binary digits of `1 / PI` as 64-bit limbs for Payne-Hanek range reduction.
/// For any finite `Double` with `exp_add in {0, 1}`, `total <= 1036`, so
/// `digit = total / 64 <= 16` and the highest accessed index is `digit + 3 <= 19`.
let m_pi : ReadOnlyArray[UInt64] = [
  0x0000000000000000UL, 0x517cc1b727220a94UL, 0xfe13abe8fa9a6ee0UL, 0x6db14acc9e21c820UL,
  0xff28b1d5ef5de2b0UL, 0xdb92371d2126e970UL, 0x0324977504e8c90eUL, 0x7f0ef58e5894d39fUL,
  0x74411afa975da242UL, 0x74ce38135a2fbf20UL, 0x9cc8eb1cc1a99cfaUL, 0x4e422fc5defc941dUL,
  0x8ffc4bffef02cc07UL, 0xf79788c5ad05368fUL, 0xb69b3f6793e584dbUL, 0xa7a31fb34f2ff516UL,
  0xba93dd63f5f2f8bdUL, 0x9e839cfbc5294975UL, 0x35fdafd88fc6ae84UL, 0x2b0198237e3db5d5UL,
]

///|
/// Reduces `x * 2^exp_add` (non-negative finite `x`, `exp_add` in `{0, 1}`) to
/// `(-PI/2, PI/2]` using 128-bit Payne-Hanek reduction against `1/PI` for all
/// `x * 2^exp_add >= 1.5`, preserving full 53-bit precision near poles of
/// `tan` and `tanh`.
fn reduce_pi_scaled(x : Double, exp_add : Int32) -> Double {
  if exp_add == 0 && x < 1.5 {
    return x
  }
  if exp_add == 1 && x < 0.75 {
    return 2.0 * x
  }
  let shift = 52
  let bias = 1023
  let frac_mask : UInt64 = (1UL << shift) - 1UL
  let bits = x.reinterpret_as_uint64()
  let exp = ((bits >> shift) & 0x7ffUL).to_int() - bias - shift + exp_add
  let ix = (bits & frac_mask) | (1UL << shift)
  let total = exp + 64
  let digit = total / 64
  let bitshift = total % 64
  let (z0, z1, z2) = if bitshift == 0 {
    (m_pi[digit], m_pi[digit + 1], m_pi[digit + 2])
  } else {
    let rshift = 64 - bitshift
    (
      (m_pi[digit] << bitshift) | (m_pi[digit + 1] >> rshift),
      (m_pi[digit + 1] << bitshift) | (m_pi[digit + 2] >> rshift),
      (m_pi[digit + 2] << bitshift) | (m_pi[digit + 3] >> rshift),
    )
  }
  let z2hi = z2.mul_hi(ix)
  let z1hi = z1.mul_hi(ix)
  let z1lo = z1 * ix
  let z0lo = z0 * ix
  let lo = z1lo + z2hi
  let c = if lo < z1lo { 1UL } else { 0UL }
  let hi = z0lo + z1hi + c
  let neg = (hi & SIGN_BIT) != 0UL
  let (hi, lo) = if neg {
    let nlo = lo.lnot() + 1UL
    let carry = if nlo == 0UL { 1UL } else { 0UL }
    (hi.lnot() + carry, nlo)
  } else {
    (hi, lo)
  }
  if hi == 0UL && lo == 0UL {
    return 0.0
  }
  let (lz, norm) = if hi == 0UL {
    let lz_lo = lo.clz()
    let sl = lz_lo + 1
    let n = if sl >= 64 { 0UL } else { lo << sl }
    (64 + lz_lo, n)
  } else {
    let lz_hi = hi.clz()
    let sl = lz_hi + 1
    let n = if sl >= 64 { lo } else { (hi << sl) | (lo >> (64 - sl)) }
    (lz_hi, n)
  }
  let e = (bias - (lz + 1)).to_uint64()
  let frac = ((norm >> (64 - shift)) | (e << shift)).reinterpret_as_double()
  @math.PI * (if neg { -frac } else { frac })
}

///|
/// Computes `(sin(2*x), cos(2*x))` for finite `x` without overflowing `2*x`
/// when `|x| > 2^1023`.
#hint_return_multi_value
fn sincos2(x : Double) -> (Double, Double) {
  let x2 = 2.0 * x
  if x2.is_finite() {
    (@math.sin(x2), @math.cos(x2))
  } else {
    let s = @math.sin(x)
    let c = @math.cos(x)
    (2.0 * s * c, (c - s) * (c + s))
  }
}

///|
/// Taylor series expansion for `cosh(2y) + cos(2x)` near odd multiples of PI/2.
fn tan_series(z : Complex) -> Double {
  let machep = 0x1.0p-53
  let x_abs = (2.0 * z.re).abs()
  let x0 = if x_abs.is_finite() {
    reduce_pi_scaled(x_abs, 0)
  } else {
    reduce_pi_scaled(z.re.abs(), 1)
  }
  let y0 = (2.0 * z.im).abs()
  let x = x0 * x0
  let y = y0 * y0
  let mut x2 = 1.0
  let mut y2 = 1.0
  let mut f = 1.0
  let mut rn = 0.0
  let mut d = 0.0
  for ;; {
    rn += 1.0
    f *= rn
    rn += 1.0
    f *= rn
    x2 *= x
    y2 *= y
    let t1 = (y2 + x2) / f
    d += t1

    rn += 1.0
    f *= rn
    rn += 1.0
    f *= rn
    x2 *= x
    y2 *= y
    let t2 = (y2 - x2) / f
    d += t2
    let bound = (y2 + x2) / f
    if !(bound / d.abs() > machep) {
      break
    }
  }
  d
}

///|
/// Returns the complex tangent of `self`.
pub fn Complex::tan(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im.is_inf() {
    if re.is_inf() || re.is_nan() {
      return { re: copysign(0.0, re), im: copysign(1.0, im), }
    }
    return {
      re: copysign(0.0, @math.sin(re) * @math.cos(re)),
      im: copysign(1.0, im),
    }
  }
  if re == 0.0 && im.is_nan() {
    return self
  }
  if im == 0.0 && re.is_finite() {
    return { re: @math.tan(re), im, }
  }
  if re.is_finite() && im.is_finite() && im.abs() > 355.0 {
    let (s2, _) = sincos2(re)
    let e = @math.exp(-im.abs())
    return { re: 2.0 * s2 * e * e, im: copysign(1.0, im), }
  }
  let (s2, c2) = if re.is_finite() {
    sincos2(re)
  } else {
    (@math.sin(2.0 * re), @math.cos(2.0 * re))
  }
  let mut d = c2 + @math.cosh(2.0 * im)
  if d.abs() < 0.25 {
    d = tan_series(self)
  }
  if d == 0.0 {
    return complex_inf()
  }
  { re: s2 / d, im: @math.sinh(2.0 * im) / d, }
}

///|
/// Returns the complex hyperbolic tangent of `self`.
pub fn Complex::tanh(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re.is_inf() {
    if im.is_inf() || im.is_nan() {
      return { re: copysign(1.0, re), im: copysign(0.0, im), }
    }
    return {
      re: copysign(1.0, re),
      im: copysign(0.0, @math.sin(im) * @math.cos(im)),
    }
  }
  if im == 0.0 && re.is_nan() {
    return self
  }
  if re == 0.0 && im.is_finite() {
    return { re, im: @math.tan(im), }
  }
  if re.is_finite() && im.is_finite() && re.abs() > 355.0 {
    let (s2, _) = sincos2(im)
    let e = @math.exp(-re.abs())
    return { re: copysign(1.0, re), im: 2.0 * s2 * e * e, }
  }
  let (s2, c2) = if im.is_finite() {
    sincos2(im)
  } else {
    (@math.sin(2.0 * im), @math.cos(2.0 * im))
  }
  let mut d = @math.cosh(2.0 * re) + c2
  if d.abs() < 0.25 {
    d = tan_series({ re: im, im: re, })
  }
  if d == 0.0 {
    return complex_inf()
  }
  { re: @math.sinh(2.0 * re) / d, im: s2 / d, }
}
