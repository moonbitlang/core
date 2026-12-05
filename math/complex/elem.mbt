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

///|
/// Returns the base-e exponential `e^self`.
pub fn Complex::exp(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re.is_inf() {
    if re > 0.0 && im == 0.0 {
      return self
    }
    if im.is_inf() || im.is_nan() {
      if re < 0.0 {
        return { re: 0.0, im: copysign(0.0, im), }
      } else {
        return { re: pos_inf, im: nan, }
      }
    }
  } else if re.is_nan() && im == 0.0 {
    return { re: nan, im, }
  }
  if im == 0.0 && re.is_finite() {
    return { re: @math.exp(re), im, }
  }
  let c = @math.cos(im)
  let s = @math.sin(im)
  if (re > 708.0 || re < -708.0) && re.is_finite() && im.is_finite() {
    return { re: exp_scaled_mul(re, c, 0), im: exp_scaled_mul(re, s, 0), }
  }
  let r = @math.exp(re)
  { re: r * c, im: r * s, }
}

///|
/// Computes `ln(|re + im*i|)` accurately without premature overflow near
/// `Double::max_value`, subnormal quantization loss, or cancellation near
/// the unit circle.
fn log_abs(re : Double, im : Double) -> Double {
  let ax = re.abs()
  let ay = im.abs()
  if ax.is_inf() || ay.is_inf() {
    return pos_inf
  }
  if ax.is_nan() || ay.is_nan() {
    return nan
  }
  let (hi, lo) = if ax >= ay { (ax, ay) } else { (ay, ax) }
  if hi == 0.0 {
    return -pos_inf
  }
  if hi > 0x1.0p500 {
    let r = @math.hypot(hi * 0x1.0p-600, lo * 0x1.0p-600)
    return 600.0 * LN2_HI + (@math.ln(r) + 600.0 * LN2_LO)
  }
  if hi < 0x1.0p-500 {
    let r = @math.hypot(hi * 0x1.0p600, lo * 0x1.0p600)
    return @math.ln(r) - 600.0 * LN2_LO - 600.0 * LN2_HI
  }
  if hi >= 0.5 && hi <= 1.25 {
    // Near the unit circle, evaluate `hi^2 + lo^2 - 1` with 106-bit squaring
    // so `sq - 1.0` is exact by Sterbenz's lemma.
    let (h2, h2_err) = two_prod_unit(hi, hi)
    let (l2, l2_err) = if lo >= 0x1.0p-500 {
      two_prod_unit(lo, lo)
    } else {
      (lo * lo, 0.0)
    }
    let (sq, sq_err) = two_sum(h2, l2)
    if sq >= 0.5 && sq <= 1.5 {
      let diff = sq - 1.0 + (sq_err + h2_err + l2_err)
      if diff > -0.5 {
        return 0.5 * @math.ln_1p(diff)
      }
    }
  }
  @math.ln(@math.hypot(hi, lo))
}

///|
/// Returns the natural logarithm of `self`, with branch cut along the negative
/// real axis and imaginary part in `[-PI, PI]`.
pub fn Complex::ln(self : Complex) -> Complex {
  { re: log_abs(self.re, self.im), im: self.phase(), }
}

///|
/// Returns `self` raised to the power `y` (`self^y`), following Go's
/// `math/cmplx.Pow` polar semantics on `0^y` and non-finite inputs.
///
/// For `self == 0`:
/// - Returns `NaN + NaNi` if `y` is `NaN`.
/// - Returns `1 + 0i` if `y.re == 0`.
/// - Returns `+Inf + 0i` if `y.re < 0` and `y.im == 0`, or `+Inf + Infi` if
///   `y.re < 0` and `y.im != 0`.
/// - Returns `0 + 0i` if `y.re > 0`.
pub fn Complex::pow(self : Complex, y : Complex) -> Complex {
  if self.re == 0.0 && self.im == 0.0 {
    if y.is_nan() {
      return complex_nan()
    }
    if y.re == 0.0 {
      return { re: 1.0, im: 0.0, }
    } else if y.re < 0.0 {
      if y.im == 0.0 {
        return { re: pos_inf, im: 0.0, }
      }
      return complex_inf()
    } else if y.re > 0.0 {
      return { re: 0.0, im: 0.0, }
    } else {
      return complex_nan()
    }
  }
  if y.re == 0.0 && y.im == 0.0 {
    let arg = self.phase()
    if arg.is_nan() {
      return complex_nan()
    }
    return { re: 1.0, im: y.re * arg, }
  }
  if !self.is_finite() || !y.is_finite() {
    let modulus = self.abs()
    let mut r = @math.pow(modulus, y.re)
    let arg = self.phase()
    let mut theta = y.re * arg
    if y.im != 0.0 {
      r *= @math.exp(-y.im * arg)
      theta += y.im * @math.ln(modulus)
    }
    return { re: r * @math.cos(theta), im: r * @math.sin(theta), }
  }
  if y.im == 0.0 {
    if y.re == 0.5 {
      return self.sqrt()
    }
    if y.re == 1.0 {
      return self
    }
    if y.re == -1.0 {
      return { re: 1.0, im: 0.0, } / self
    }
    if y.re == 2.0 {
      return self * self
    }
    let modulus = self.abs()
    let arg = self.phase()
    let theta = y.re * arg
    let near_unit = self.im != 0.0 &&
      (modulus - 1.0).abs() < 0.25 &&
      y.re.abs() > 1.0
    if !near_unit && modulus.is_finite() {
      let r = @math.pow(modulus, y.re)
      if r.is_finite() && r > 0.0 {
        return { re: r * @math.cos(theta), im: r * @math.sin(theta), }
      }
    }
    let log_mag = y.re * log_abs(self.re, self.im)
    let c = @math.cos(theta)
    let s = @math.sin(theta)
    if log_mag.is_finite() && log_mag.abs() <= 708.0 {
      let r = @math.exp(log_mag)
      return { re: r * c, im: r * s, }
    }
    return {
      re: exp_scaled_mul(log_mag, c, 0),
      im: exp_scaled_mul(log_mag, s, 0),
    }
  }
  let ln_r = log_abs(self.re, self.im)
  let arg = self.phase()
  let log_mag = y.re * ln_r - y.im * arg
  let theta = y.re * arg + y.im * ln_r
  let c = @math.cos(theta)
  let s = @math.sin(theta)
  if log_mag.is_finite() && log_mag.abs() <= 708.0 {
    let r = @math.exp(log_mag)
    return { re: r * c, im: r * s, }
  }
  { re: exp_scaled_mul(log_mag, c, 0), im: exp_scaled_mul(log_mag, s, 0), }
}

///|
/// Returns the principal square root of `self`, chosen so that `re >= 0` and
/// `im` has the same sign as `self.im`.
pub fn Complex::sqrt(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im == 0.0 {
    if re.is_nan() {
      return complex_nan()
    }
    if re == 0.0 {
      return { re: 0.0, im, }
    }
    if re < 0.0 {
      return { re: 0.0, im: copysign((-re).sqrt(), im), }
    }
    return { re: re.sqrt(), im, }
  } else if im.is_inf() {
    return { re: pos_inf, im, }
  }
  if re == 0.0 {
    let aim = im.abs()
    let r = if aim < 0x1.0p-500 {
      (0.5 * (aim * 0x1.0p54)).sqrt() * 0x1.0p-27
    } else {
      (0.5 * aim).sqrt()
    }
    if signbit(im) {
      return { re: r, im: -r, }
    }
    return { re: r, im: r, }
  }
  let mut a = re
  let mut b = im
  let scale = if a.abs() > 4.0 || b.abs() > 4.0 {
    a *= 0.25
    b *= 0.25
    2.0
  } else {
    a *= 0x1.0p54
    b *= 0x1.0p54
    0x1.0p-27
  }
  let mut r = @math.hypot(a, b)
  let mut t = 0.0
  if a > 0.0 {
    t = (0.5 * r + 0.5 * a).sqrt()
    r = 0.5 * scale * (b / t).abs()
    t *= scale
  } else {
    r = (0.5 * r - 0.5 * a).sqrt()
    t = 0.5 * scale * (b / r).abs()
    r *= scale
  }
  if signbit(im) {
    { re: t, im: -r, }
  } else {
    { re: t, im: r, }
  }
}
