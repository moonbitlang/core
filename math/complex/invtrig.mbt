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
/// Computes `(u, v)` in the first quadrant (`x >= 0`, `y >= 0`, finite) for
/// `asin(x + iy) = u + i*v` (when `compute_acos == false`) or
/// `acos(x + iy) = u - i*v` (when `compute_acos == true`), following the
/// cancellation-free Hull-Fairgrieve-Tang (1997) algorithm.
#hint_return_multi_value
fn asin_acos_q1(
  x : Double,
  y : Double,
  compute_acos : Bool,
) -> (Double, Double) {
  if y == 0.0 && x <= 1.0 {
    return (if compute_acos { @math.acos(x) } else { @math.asin(x) }, 0.0)
  }
  if x == 0.0 {
    return (if compute_acos { PI_OVER_2 } else { 0.0 }, @math.asinh(y))
  }
  if x > 0x1.0p28 || y > 0x1.0p28 {
    let v = @math.ln(@math.hypot(0.5 * x, 0.5 * y)) + 2.0 * LN2
    let u = if compute_acos { @math.atan2(y, x) } else { @math.atan2(x, y) }
    return (u, v)
  }
  if x < 0x1.0p-28 && y < 0x1.0p-28 {
    return (if compute_acos { PI_OVER_2 - x } else { x }, y)
  }
  let r = @math.hypot(x + 1.0, y)
  let s = @math.hypot(x - 1.0, y)
  let a = 0.5 * (r + s)
  let b = x / a
  let a_crossover = 1.5
  let b_crossover = 0.6417
  let u = if b <= b_crossover {
    if compute_acos {
      @math.acos(b)
    } else {
      @math.asin(b)
    }
  } else if x <= 1.0 {
    let y2 = y * y
    let d = 0.5 * (a + x) * (y2 / (r + (x + 1.0)) + (s + (1.0 - x)))
    let sd = d.sqrt()
    if compute_acos {
      @math.atan(sd / x)
    } else {
      @math.atan(x / sd)
    }
  } else if y == 0.0 {
    if compute_acos {
      0.0
    } else {
      PI_OVER_2
    }
  } else {
    let apx = a + x
    let d = 0.5 * (apx / (r + (x + 1.0)) + apx / (s + (x - 1.0)))
    let sd = d.sqrt()
    if compute_acos {
      if y < 0x1.0p-500 {
        y * 0x1.0p54 * (sd / x) * 0x1.0p-54
      } else {
        @math.atan(y * sd / x)
      }
    } else {
      @math.atan(x / (y * sd))
    }
  }
  let v = if a <= a_crossover {
    if x < 1.0 {
      if y < 0x1.0p-500 {
        y / ((1.0 - x) * (1.0 + x)).sqrt()
      } else {
        let y2 = y * y
        let am1 = 0.5 * (y2 / (r + (x + 1.0)) + y2 / (s + (1.0 - x)))
        @math.ln_1p(am1 + (am1 * (a + 1.0)).sqrt())
      }
    } else if x == 1.0 && y < 0x1.0p-500 {
      y.sqrt()
    } else {
      let y2 = y * y
      let am1 = 0.5 * (y2 / (r + (x + 1.0)) + (s + (x - 1.0)))
      @math.ln_1p(am1 + (am1 * (a + 1.0)).sqrt())
    }
  } else {
    @math.ln(a + (a * a - 1.0).sqrt())
  }
  (u, v)
}

///|
/// Returns the complex inverse sine of `self`.
pub fn Complex::asin(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im.is_nan() {
    if re == 0.0 {
      return { re, im: nan, }
    }
    if re.is_inf() {
      return { re: nan, im: re, }
    }
    return complex_nan()
  }
  if im.is_inf() {
    if re.is_nan() {
      return self
    }
    if re.is_inf() {
      return { re: copysign(PI_OVER_4, re), im, }
    }
    return { re: copysign(0.0, re), im, }
  }
  if re.is_inf() {
    return { re: copysign(PI_OVER_2, re), im: copysign(re, im), }
  }
  if re.is_nan() {
    return complex_nan()
  }
  let (u, v) = asin_acos_q1(re.abs(), im.abs(), false)
  { re: copysign(u, re), im: copysign(v, im), }
}

///|
/// Returns the complex inverse hyperbolic sine of `self`.
pub fn Complex::asinh(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re.is_inf() {
    if im.is_inf() {
      return { re, im: copysign(PI_OVER_4, im), }
    }
    if im.is_nan() {
      return self
    }
    return { re, im: copysign(0.0, im), }
  }
  if re.is_nan() {
    if im == 0.0 {
      return self
    }
    if im.is_inf() {
      return { re: im, im: re, }
    }
    return complex_nan()
  }
  if im.is_inf() {
    return { re: copysign(im, re), im: copysign(PI_OVER_2, im), }
  }
  if im.is_nan() {
    return complex_nan()
  }
  // asinh(z) = -i * asin(i * z)
  let (u, v) = asin_acos_q1(im.abs(), re.abs(), false)
  { re: copysign(v, re), im: copysign(u, im), }
}

///|
/// Returns the complex inverse cosine of `self`.
pub fn Complex::acos(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im.is_nan() {
    if re == 0.0 {
      return { re: PI_OVER_2, im: nan, }
    }
    if re.is_inf() {
      return { re: nan, im: -re, }
    }
    return complex_nan()
  }
  if im.is_inf() {
    if re.is_nan() {
      return { re: nan, im: -im, }
    }
    if re.is_inf() {
      let angle = if re < 0.0 { 3.0 * PI_OVER_4 } else { PI_OVER_4 }
      return { re: angle, im: -im, }
    }
    return { re: PI_OVER_2, im: -im, }
  }
  if re.is_inf() {
    let angle = if re < 0.0 { @math.PI } else { 0.0 }
    return { re: angle, im: copysign(pos_inf, -im), }
  }
  if re.is_nan() {
    return complex_nan()
  }
  let (u, v) = asin_acos_q1(re.abs(), im.abs(), true)
  let re_out = if re < 0.0 { @math.PI - u } else { u }
  { re: re_out, im: copysign(v, -im), }
}

///|
/// Returns the complex inverse hyperbolic cosine of `self`.
pub fn Complex::acosh(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if re == 0.0 && im == 0.0 {
    return { re: 0.0, im: copysign(PI_OVER_2, im), }
  }
  if im.is_nan() {
    if re.is_inf() {
      return { re: pos_inf, im: nan, }
    }
    return complex_nan()
  }
  if im.is_inf() {
    if re.is_nan() {
      return { re: pos_inf, im: nan, }
    }
    if re.is_inf() {
      let angle = if re < 0.0 { 3.0 * PI_OVER_4 } else { PI_OVER_4 }
      return { re: pos_inf, im: copysign(angle, im), }
    }
    return { re: pos_inf, im: copysign(PI_OVER_2, im), }
  }
  if re.is_inf() {
    let angle = if re < 0.0 { @math.PI } else { 0.0 }
    return { re: pos_inf, im: copysign(angle, im), }
  }
  if re.is_nan() {
    return complex_nan()
  }
  let (u, v) = asin_acos_q1(re.abs(), im.abs(), true)
  let angle = if re < 0.0 { @math.PI - u } else { u }
  { re: v, im: copysign(angle, im), }
}

///|
/// Returns the complex inverse tangent of `self`.
pub fn Complex::atan(self : Complex) -> Complex {
  let re = self.re
  let im = self.im
  if im == 0.0 {
    return { re: @math.atan(re), im, }
  }
  if re == 0.0 && im.abs() <= 1.0 {
    return { re, im: @math.atanh(im), }
  }
  if im.is_inf() || re.is_inf() {
    if re.is_nan() {
      return { re: nan, im: copysign(0.0, im), }
    }
    return { re: copysign(PI_OVER_2, re), im: copysign(0.0, im), }
  }
  if re.is_nan() || im.is_nan() {
    return complex_nan()
  }
  let ax = re.abs()
  let ay = im.abs()
  if ax > 0x1.0p500 || ay > 0x1.0p500 {
    let inv = Complex::{ re: 1.0, im: 0.0, } / self
    return { re: copysign(PI_OVER_2, re), im: copysign(-inv.im, im), }
  }
  let a = if ay >= ax {
    (1.0 - ay) * (1.0 + ay) - ax * ax
  } else {
    (1.0 - ax) * (1.0 + ax) - ay * ay
  }
  let w = if ax < 0x1.0p-500 && a > 0.0 {
    re / a
  } else {
    0.5 * @math.atan2(2.0 * re, a)
  }
  let im_mag = if ay < 0x1.0p-500 {
    ay / (1.0 + re * re)
  } else {
    let x2 = re * re
    let t = ay - 1.0
    let b = x2 + t * t
    if b == 0.0 {
      0.5 * (@math.ln(@math.hypot(re, ay + 1.0)) - @math.ln(@math.hypot(re, t)))
    } else {
      let u = 4.0 * ay / b
      if u.is_finite() {
        0.25 * @math.ln_1p(u)
      } else {
        0.5 *
        (@math.ln(@math.hypot(re, ay + 1.0)) - @math.ln(@math.hypot(re, t)))
      }
    }
  }
  { re: w, im: copysign(im_mag, im), }
}

///|
/// Returns the complex inverse hyperbolic tangent of `self`.
pub fn Complex::atanh(self : Complex) -> Complex {
  let z = Complex::{ re: -self.im, im: self.re, }.atan() // atan(i * self)
  { re: z.im, im: -z.re, } // -i * z
}
