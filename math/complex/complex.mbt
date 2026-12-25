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

// Special-case handling follows C99 Annex G (IEC 60559-compatible complex
// arithmetic) and Go's `math/cmplx` / `runtime/complex.go` packages.
// See NOTICE for third-party license details.

///|
let pos_inf : Double = 0x7ff0_0000_0000_0000UL.reinterpret_as_double()

///|
let nan : Double = 0x7ff8_0000_0000_0000UL.reinterpret_as_double()

///|
const PI_OVER_2 : Double = 1.57079632679489661923132169163975144

///|
const PI_OVER_4 : Double = 0.78539816339744830961566084581987572

///|
const LN2 : Double = 0.693147180559945309417232121458176568

///|
const LN2_HI : Double = 6.93147180369123816490e-01 // 0x3fe62e42fee00000

///|
const LN2_LO : Double = 1.90821492927058770002e-10 // 0x3dea39ef35793c76

///|
const SIGN_BIT : UInt64 = 0x8000_0000_0000_0000UL

///|
fn copysign(f : Double, sign : Double) -> Double {
  let f_bits = f.reinterpret_as_uint64() & 0x7fff_ffff_ffff_ffffUL
  let s_bits = sign.reinterpret_as_uint64() & SIGN_BIT
  (f_bits | s_bits).reinterpret_as_double()
}

///|
fn signbit(x : Double) -> Bool {
  (x.reinterpret_as_uint64() & SIGN_BIT) != 0UL
}

///|
fn inf2one(f : Double) -> Double {
  copysign(if f.is_inf() { 1.0 } else { 0.0 }, f)
}

///|
fn complex_nan() -> Complex {
  { re: nan, im: nan, }
}

///|
fn complex_inf() -> Complex {
  { re: pos_inf, im: pos_inf, }
}

///|
/// Splits a finite nonzero `Double` into `(mantissa, exp)` with
/// `1.0 <= |mantissa| < 2.0` and `x == mantissa * 2^exp`.
fn split_finite(x : Double) -> (Double, Int32) {
  let ax = x.abs()
  let (nx, extra) = if ax < 0x1.0p-1022 { (x * 0x1.0p54, -54) } else { (x, 0) }
  let bits = nx.reinterpret_as_uint64()
  let exp = ((bits >> 52) & 0x7ffUL).to_int() - 1023 + extra
  let mant = ((bits & 0x800f_ffff_ffff_ffffUL) | 0x3ff0_0000_0000_0000UL).reinterpret_as_double()
  (mant, exp)
}

///|
/// Computes `exp(x) * factor * 2^(-exp_offset)` via Cody-Waite reduction modulo
/// `ln(2)` and normalized `scalbn`, avoiding premature overflow or subnormal
/// underflow when `|x| > 708` and `factor` has extreme magnitude.
/// Precondition: `factor` is finite with `|factor| <= 1.0` (e.g. `sin`/`cos`).
fn exp_scaled_mul(x : Double, factor : Double, exp_offset : Int32) -> Double {
  if x.is_nan() || factor.is_nan() {
    return nan
  }
  if factor == 0.0 {
    return copysign(0.0, factor)
  }
  let k_est = x / LN2 - exp_offset.to_double()
  if k_est > 2100.0 {
    return copysign(pos_inf, factor)
  }
  if k_est < -2150.0 {
    return copysign(0.0, factor)
  }
  let k = if x >= 0.0 {
    (x / LN2 + 0.5).to_int()
  } else {
    (x / LN2 - 0.5).to_int()
  }
  let kd = k.to_double()
  let x_red = x - kd * LN2_HI - kd * LN2_LO
  let r = @math.exp(x_red)
  let (mf, ef) = split_finite(factor)
  @math.scalbn(r * mf, k - exp_offset + ef)
}

///|
/// Exact error-free transformation `a * b = p + err` (Veltkamp-Dekker) for
/// normal-range inputs `0.5 <= |a|, |b| <= 1.25`.
fn two_prod_unit(a : Double, b : Double) -> (Double, Double) {
  let c = 134217729.0 // 2^27 + 1
  let ta = c * a
  let ah = ta - (ta - a)
  let al = a - ah
  let tb = c * b
  let bh = tb - (tb - b)
  let bl = b - bh
  let p = a * b
  let err = ah * bh - p + ah * bl + al * bh + al * bl
  (p, err)
}

///|
/// Exact error-free transformation `a + b = s + err` (Knuth TwoSum).
fn two_sum(a : Double, b : Double) -> (Double, Double) {
  let s = a + b
  let v = s - a
  let err = a - (s - v) + (b - v)
  (s, err)
}

///|
/// A double-precision complex number with real (`re`) and imaginary (`im`)
/// parts.
///
/// Operations and elementary functions follow C99 Annex G (IEC 60559-compatible
/// complex arithmetic) for branch cuts, signed zeros, infinities, and NaNs.
#valtype
#derive(Eq, Hash, @debug.Debug)
pub(all) struct Complex {
  /// The real part of the complex number.
  re : Double
  /// The imaginary part of the complex number.
  im : Double
}

///|
/// Creates a complex number `re + im*i`.
pub fn Complex::Complex(re : Double, im : Double) -> Complex {
  { re, im, }
}

///|
pub impl Default for Complex with fn default() {
  { re: 0.0, im: 0.0, }
}

///|
pub impl Add for Complex with fn add(self, other) {
  { re: self.re + other.re, im: self.im + other.im, }
}

///|
pub impl Sub for Complex with fn sub(self, other) {
  { re: self.re - other.re, im: self.im - other.im, }
}

///|
pub impl Neg for Complex with fn neg(self) {
  { re: -self.re, im: -self.im, }
}

///|
fn mul_slow(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  ac : Double,
  bd : Double,
  ad : Double,
  bc : Double,
) -> Complex {
  // Recover infinities that computed as NaN+iNaN per C99 Annex G.5.1.
  let mut a = a
  let mut b = b
  let mut c = c
  let mut d = d
  let mut recalc = false
  if a.is_inf() || b.is_inf() {
    a = inf2one(a)
    b = inf2one(b)
    if c.is_nan() {
      c = copysign(0.0, c)
    }
    if d.is_nan() {
      d = copysign(0.0, d)
    }
    recalc = true
  }
  if c.is_inf() || d.is_inf() {
    c = inf2one(c)
    d = inf2one(d)
    if a.is_nan() {
      a = copysign(0.0, a)
    }
    if b.is_nan() {
      b = copysign(0.0, b)
    }
    recalc = true
  }
  if !recalc && (ac.is_inf() || bd.is_inf() || ad.is_inf() || bc.is_inf()) {
    if a.is_nan() {
      a = copysign(0.0, a)
    }
    if b.is_nan() {
      b = copysign(0.0, b)
    }
    if c.is_nan() {
      c = copysign(0.0, c)
    }
    if d.is_nan() {
      d = copysign(0.0, d)
    }
    recalc = true
  }
  if recalc {
    { re: pos_inf * (a * c - b * d), im: pos_inf * (a * d + b * c), }
  } else {
    { re: nan, im: nan, }
  }
}

///|
const MAX_DOUBLE : Double = 0x1.fffffffffffffp1023

///|
const MIN_NORMAL_DOUBLE : Double = 0x1.0p-1022

///|
fn sum_of_products_finite(
  a : Double,
  c : Double,
  b : Double,
  d : Double,
) -> Double {
  let ac_zero = a == 0.0 || c == 0.0
  let bd_zero = b == 0.0 || d == 0.0
  if ac_zero && bd_zero {
    return a * c + b * d
  }
  if ac_zero {
    let (mb, eb) = split_finite(b)
    let (md, ed) = split_finite(d)
    return a * c + @math.scalbn(mb * md, eb + ed)
  }
  if bd_zero {
    let (ma, ea) = split_finite(a)
    let (mc, ec) = split_finite(c)
    return @math.scalbn(ma * mc, ea + ec) + b * d
  }
  let (ma, ea) = split_finite(a)
  let (mc, ec) = split_finite(c)
  let (mb, eb) = split_finite(b)
  let (md, ed) = split_finite(d)
  let p1 = ma * mc
  let e1 = ea + ec
  let p2 = mb * md
  let e2 = eb + ed
  let (p_hi, e_hi, p_lo, e_lo) = if e1 >= e2 {
    (p1, e1, p2, e2)
  } else {
    (p2, e2, p1, e1)
  }
  let diff = e_hi - e_lo
  if diff > 60 {
    return @math.scalbn(p_hi, e_hi)
  }
  @math.scalbn(p_hi + @math.scalbn(p_lo, -diff), e_hi)
}

///|
fn mul_fallback(a : Double, b : Double, c : Double, d : Double) -> Complex {
  let ac = a * c
  let bd = b * d
  let ad = a * d
  let bc = b * c
  let x = ac - bd
  let y = ad + bc
  if !a.is_finite() || !b.is_finite() || !c.is_finite() || !d.is_finite() {
    if x.is_nan() && y.is_nan() {
      return mul_slow(a, b, c, d, ac, bd, ad, bc)
    }
    return { re: x, im: y, }
  }
  let ax = x.abs()
  let ay = y.abs()
  if ax <= MAX_DOUBLE &&
    ay <= MAX_DOUBLE &&
    (ac.abs() >= MIN_NORMAL_DOUBLE || a == 0.0 || c == 0.0) &&
    (bd.abs() >= MIN_NORMAL_DOUBLE || b == 0.0 || d == 0.0) &&
    (ad.abs() >= MIN_NORMAL_DOUBLE || a == 0.0 || d == 0.0) &&
    (bc.abs() >= MIN_NORMAL_DOUBLE || b == 0.0 || c == 0.0) {
    return { re: x, im: y, }
  }
  {
    re: sum_of_products_finite(a, c, -b, d),
    im: sum_of_products_finite(a, d, b, c),
  }
}

///|
pub impl Mul for Complex with fn mul(self, other) {
  let a = self.re
  let b = self.im
  let c = other.re
  let d = other.im
  let x = a * c - b * d
  let y = a * d + b * c
  let ax = x.abs()
  let ay = y.abs()
  if ax >= 0x1.0p-960 &&
    ax <= MAX_DOUBLE &&
    ay >= 0x1.0p-960 &&
    ay <= MAX_DOUBLE {
    return { re: x, im: y, }
  }
  mul_fallback(a, b, c, d)
}

///|
/// Evaluates `(a + b*r) / denom` without losing precision when `b*r` or
/// `r = d/c` becomes subnormal or underflows to zero (Baudin-Smith 2012).
fn div_sum_term(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  r : Double,
  denom : Double,
) -> Double {
  let br = b * r
  if !denom.is_finite() ||
    (r.abs() >= 0x1.0p-1022 && br.abs() >= 0x1.0p-1022) ||
    b == 0.0 ||
    d == 0.0 {
    (a + br) / denom
  } else if r.abs() >= 0x1.0p-1022 {
    a / denom + b / denom * r
  } else if c.abs() >= 1.0 {
    a / denom + d * (b / c) / denom
  } else {
    let r_scaled = d * 0x1.0p500 / c
    if b.abs() > 0x1.0p500 {
      a / denom + b * 0x1.0p-500 / denom * r_scaled
    } else {
      a / denom + b / denom * r_scaled * 0x1.0p-500
    }
  }
}

///|
fn div_slow(lhs : Complex, rhs : Complex) -> Complex {
  // Smith's algorithm with Baudin-Smith underflow compensation, power-of-two
  // exponent scaling, and C99 Annex G.5.1 special-case handling.
  let mut a = lhs.re
  let mut b = lhs.im
  let mut c = rhs.re
  let mut d = rhs.im
  if a.is_finite() && b.is_finite() {
    if d == 0.0 && c != 0.0 && c.is_finite() {
      let r = d / c
      return { re: (a + b * r) / c, im: (b - a * r) / c, }
    }
    if c == 0.0 && d != 0.0 && d.is_finite() {
      let r = c / d
      return { re: (b + a * r) / d, im: (b * r - a) / d, }
    }
  }
  let mut ac = c.abs()
  let mut ad = d.abs()
  let cd = if ac >= ad { ac } else { ad }
  let aa = a.abs()
  let ba = b.abs()
  let ab = if aa >= ba { aa } else { ba }
  let mut scale = 1.0
  if ab.is_finite() &&
    cd.is_finite() &&
    cd > 0.0 &&
    (
      cd > 0x1.0p1020 ||
      ab > 0x1.0p1020 ||
      cd < 0x1.0p-969 ||
      (ab > 0.0 && ab < 0x1.0p-969)
    ) {
    if cd > 0x1.0p1020 {
      c *= 0.25
      d *= 0.25
      ac *= 0.25
      ad *= 0.25
      scale *= 0.25
    } else if cd < 0x1.0p-969 {
      c *= 0x1.0p100
      d *= 0x1.0p100
      ac *= 0x1.0p100
      ad *= 0x1.0p100
      scale *= 0x1.0p100
    }
    if ab > 0x1.0p1020 {
      a *= 0.25
      b *= 0.25
      scale *= 4.0
    } else if ab > 0.0 && ab < 0x1.0p-969 {
      a *= 0x1.0p100
      b *= 0x1.0p100
      scale *= 0x1.0p-100
    }
  }
  let (e0, f0) = if ac >= ad {
    let r = d / c
    let denom = c + d * r
    (div_sum_term(a, b, c, d, r, denom), div_sum_term(b, -a, c, d, r, denom))
  } else {
    let r = c / d
    let denom = d + c * r
    (div_sum_term(b, a, d, c, r, denom), div_sum_term(-a, b, d, c, r, denom))
  }
  let mut e = e0
  let mut f = f0
  if e.is_nan() && f.is_nan() {
    let mut a = lhs.re
    let mut b = lhs.im
    let c = rhs.re
    let d = rhs.im
    if c == 0.0 && d == 0.0 && (!a.is_nan() || !b.is_nan()) {
      let s = copysign(pos_inf, c)
      e = s * a
      f = s * b
    } else if (a.is_inf() || b.is_inf()) && c.is_finite() && d.is_finite() {
      let a = inf2one(a)
      let b = inf2one(b)
      e = pos_inf * (a * c + b * d)
      f = pos_inf * (b * c - a * d)
    } else if (c.is_inf() || d.is_inf()) && a.is_finite() && b.is_finite() {
      let c = inf2one(c)
      let d = inf2one(d)
      if a.abs() > 0x1.0p960 && b.abs() > 0x1.0p960 {
        a *= 0.5
        b *= 0.5
      }
      e = 0.0 * (a * c + b * d)
      f = 0.0 * (b * c - a * d)
    }
  } else if scale != 1.0 {
    e *= scale
    f *= scale
  }
  { re: e, im: f, }
}

///|
pub impl Div for Complex with fn div(self, other) {
  let a = self.re
  let b = self.im
  let c = other.re
  let d = other.im
  let ac = c.abs()
  let ad = d.abs()
  let aa = a.abs()
  let ba = b.abs()
  // Fast Smith path when all components lie in [2^-250, 2^250] (or 0):
  // guaranteed finite, normal intermediates with no scaling or Baudin-Smith.
  if aa <= 0x1.0p250 &&
    ba <= 0x1.0p250 &&
    (aa >= 0x1.0p-250 || aa == 0.0) &&
    (ba >= 0x1.0p-250 || ba == 0.0) {
    if ac >= ad {
      if ac <= 0x1.0p250 && ac >= 0x1.0p-250 && (ad >= 0x1.0p-250 || ad == 0.0) {
        let r = d / c
        let denom = c + d * r
        return { re: (a + b * r) / denom, im: (b - a * r) / denom, }
      }
    } else if ad <= 0x1.0p250 &&
      ad >= 0x1.0p-250 &&
      (ac >= 0x1.0p-250 || ac == 0.0) {
      let r = c / d
      let denom = d + c * r
      return { re: (b + a * r) / denom, im: (b * r - a) / denom, }
    }
  }
  div_slow(self, other)
}

///|
/// Formats `self` as `(re+imi)` or `(re-imi)` using `Double::to_string`.
/// Consistent with `Double::to_string`, `-0.0` formats without a leading minus.
pub impl Show for Complex with fn output(self, logger) {
  logger.write_char('(')
  Show::output(self.re, logger)
  if self.im < 0.0 {
    Show::output(self.im, logger)
  } else {
    logger.write_char('+')
    Show::output(self.im, logger)
  }
  logger.write_char('i')
  logger.write_char(')')
}

///|
/// Returns the absolute value (modulus) of `self`, computed without undue
/// intermediate overflow or underflow.
pub fn Complex::abs(self : Complex) -> Double {
  @math.hypot(self.re, self.im)
}

///|
/// Returns the complex conjugate of `self` (`re - im*i`).
pub fn Complex::conj(self : Complex) -> Complex {
  { re: self.re, im: -self.im, }
}

///|
/// Returns the phase (argument) of `self` in radians, in the range `[-PI, PI]`.
pub fn Complex::phase(self : Complex) -> Double {
  @math.atan2(self.im, self.re)
}

///|
/// Returns the polar coordinates `(r, theta)` of `self` such that
/// `self = r * e^(theta * i)`, with `theta` in `[-PI, PI]`.
pub fn Complex::to_polar(self : Complex) -> (Double, Double) {
  (self.abs(), self.phase())
}

///|
/// Constructs a complex number from polar coordinates `(r, theta)`,
/// computing `r * cos(theta) + (r * sin(theta)) * i`.
pub fn Complex::from_polar(r~ : Double, theta~ : Double) -> Complex {
  { re: r * @math.cos(theta), im: r * @math.sin(theta), }
}

///|
/// Reports whether both the real and imaginary parts of `self` are finite.
pub fn Complex::is_finite(self : Complex) -> Bool {
  self.re.is_finite() && self.im.is_finite()
}

///|
/// Reports whether either the real or imaginary part of `self` is infinite.
pub fn Complex::is_inf(self : Complex) -> Bool {
  self.re.is_inf() || self.im.is_inf()
}

///|
/// Reports whether either the real or imaginary part of `self` is `NaN` and
/// neither part is infinite (matching C99 Annex G and Go's `math/cmplx.IsNaN`).
pub fn Complex::is_nan(self : Complex) -> Bool {
  if self.re.is_inf() || self.im.is_inf() {
    false
  } else {
    self.re.is_nan() || self.im.is_nan()
  }
}
