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

// The fdlibm sin, cos, asin, acos and atan2 that the correctly rounded
// functions replaced on the backends other than JavaScript, kept as a
// baseline for the benchmarks in `trig_bench_wbtest.mbt`.

///|
test "bench fdlibm sin, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, fdlibm_sin, bench_inputs(-10.0, 10.0))
}

///|
test "bench fdlibm sin, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, fdlibm_sin, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench fdlibm cos, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, fdlibm_cos, bench_inputs(-10.0, 10.0))
}

///|
test "bench fdlibm asin, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, fdlibm_asin, bench_inputs(-1.0, 1.0))
}

///|
test "bench fdlibm acos, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, fdlibm_acos, bench_inputs(-1.0, 1.0))
}

///|
test "bench fdlibm atan2, 1024 argument pairs" (it : @bench.T) {
  bench_binary(it, fdlibm_atan2)
}

///|
test "fdlibm is within an ulp of the correctly rounded functions" {
  // The benchmark's baseline computes the same functions: fdlibm's error is
  // below one ulp, so it agrees with the correctly rounded result or is its
  // neighbour. Report the first few disagreements of each function.
  let report = StringBuilder()
  let counts = FixedArray::make(5, 0)
  let check = (
    f : Int32,
    name : String,
    arg : String,
    got : Double,
    baseline : Double,
  ) => {
    let distance = (got.reinterpret_as_int64() - baseline.reinterpret_as_int64()).abs()
    if distance > 1L {
      counts[f] += 1
      if counts[f] <= 3 {
        report.write_string(
          "\{name}(\{arg}) = \{got}, fdlibm gives \{baseline}\n",
        )
      }
    }
  }
  for x in bench_inputs(-10.0, 10.0) {
    let u = x / 10.0
    check(0, "sin", x.to_string(), sin(x), fdlibm_sin(x))
    check(1, "cos", x.to_string(), cos(x), fdlibm_cos(x))
    check(2, "asin", u.to_string(), asin(u), fdlibm_asin(u))
    check(3, "acos", u.to_string(), acos(u), fdlibm_acos(u))
    check(4, "atan2", "\{x}, \{u}", atan2(x, u), fdlibm_atan2(x, u))
  }
  inspect(report.to_string(), content="")
}

///|
fn fdlibm_sin(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  let y = Array::make(2, 0.0)
  let z = 0.0
  if x.abs() <= PI_OVER_4 {
    return fdlibm_kernel_sin(x, z, 0)
  } else {
    let n = rem_pio2(x, y)
    match n & 3 {
      0 => fdlibm_kernel_sin(y[0], y[1], 1)
      1 => fdlibm_kernel_cos(y[0], y[1])
      2 => -fdlibm_kernel_sin(y[0], y[1], 1)
      _ => -fdlibm_kernel_cos(y[0], y[1])
    }
  }
}

///|
fn fdlibm_cos(x : Double) -> Double {
  if !x.is_finite() {
    return @double.not_a_number
  }
  let y = Array::make(2, 0.0)
  let z = 0.0
  if x.abs() <= PI_OVER_4 {
    return fdlibm_kernel_cos(x, z)
  } else {
    let n = rem_pio2(x, y)
    match n & 3 {
      0 => fdlibm_kernel_cos(y[0], y[1])
      1 => -fdlibm_kernel_sin(y[0], y[1], 1)
      2 => -fdlibm_kernel_cos(y[0], y[1])
      _ => fdlibm_kernel_sin(y[0], y[1], 1)
    }
  }
}

///|
fn fdlibm_asin(x : Double) -> Double {
  let huge = 1.0e+300
  let pio4_hi = 7.85398163397448278999e-01
  let pio2_hi = 1.57079632679489655800
  let pio2_lo = 6.12323399573676603587e-17
  let ps0 = 1.66666666666666657415e-01
  let ps1 = -3.25565818622400915405e-01
  let ps2 = 2.01212532134862925881e-01
  let ps3 = -4.00555345006794114027e-02
  let ps4 = 7.91534994289814532176e-04
  let ps5 = 3.47933107596021167570e-05
  let qs1 = -2.40339491173441421878e+00
  let qs2 = 2.02094576023350569471e+00
  let qs3 = -6.88283971605453293030e-01
  let qs4 = 7.70381505559019352791e-02
  let ix = get_high_word(x).reinterpret_as_int() & 0x7fffffff
  let absx = x.abs()
  if absx >= 1.0 {
    if absx == 1.0 {
      return x * pio2_hi + x * pio2_lo
    } else {
      return @double.not_a_number
    }
  } else if absx < 0.5 {
    if ix < 0x3e400000 {
      if huge + x > 1.0 {
        return x
      }
    } else {
      let t = x * x
      let p = t *
        (ps0 + t * (ps1 + t * (ps2 + t * (ps3 + t * (ps4 + t * ps5)))))
      let q = 1.0 + t * (qs1 + t * (qs2 + t * (qs3 + t * qs4)))
      let w = p / q
      return x + x * w
    }
  }
  let w = 1.0 - absx
  let t = w * 0.5
  let p = t * (ps0 + t * (ps1 + t * (ps2 + t * (ps3 + t * (ps4 + t * ps5)))))
  let q = 1.0 + t * (qs1 + t * (qs2 + t * (qs3 + t * qs4)))
  let s = t.sqrt()
  if ix >= 0x3FEF3333 {
    let w = p / q
    let t = pio2_hi - (2.0 * (s + s * w) - pio2_lo)
    return if x > 0.0 { t } else { -t }
  } else {
    let mut w = s
    w = set_low_word(w, 0)
    let c = (t - w * w) / (s + w)
    let r = p / q
    let p = 2.0 * s * r - (pio2_lo - 2.0 * c)
    let q = pio4_hi - 2.0 * w
    let t = pio4_hi - (p - q)
    return if x > 0.0 { t } else { -t }
  }
}

///|
fn fdlibm_acos(x : Double) -> Double {
  let one : Double = 1.0
  let pi : Double = 3.14159265358979311600
  let pio2_hi : Double = 1.57079632679489655800
  let pio2_lo : Double = 6.12323399573676603587e-17
  let ps0 : Double = 1.66666666666666657415e-01
  let ps1 : Double = -3.25565818622400915405e-01
  let ps2 : Double = 2.01212532134862925881e-01
  let ps3 : Double = -4.00555345006794114027e-02
  let ps4 : Double = 7.91534994289814532176e-04
  let ps5 : Double = 3.47933107596021167570e-05
  let qs1 : Double = -2.40339491173441421878e+00
  let qs2 : Double = 2.02094576023350569471e+00
  let qs3 : Double = -6.88283971605453293030e-01
  let qs4 : Double = 7.70381505559019352791e-02
  let ix = get_high_word(x).reinterpret_as_int() & 0x7fffffff
  let absx = x.abs()
  if absx >= 1.0 {
    if absx == 1.0 {
      if x > 0 {
        return 0.0
      } else {
        return pi + 2.0 * pio2_lo
      }
    }
    return @double.not_a_number
  }
  if absx < 0.5 {
    if ix <= 0x3c600000 {
      return pio2_hi + pio2_lo
    }
    let z = x * x
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let r = p / q
    pio2_hi - (x - (pio2_lo - x * r))
  } else if x < 0 {
    let z = (one + x) * 0.5
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let s = z.sqrt()
    let r = p / q
    let w = r * s - pio2_lo
    pi - 2.0 * (s + w)
  } else {
    let z = (one - x) * 0.5
    let s = z.sqrt()
    // Clear the low word so that df * df is exact
    let df = set_low_word(s, 0)
    let c = (z - df * df) / (s + df)
    let p = z * (ps0 + z * (ps1 + z * (ps2 + z * (ps3 + z * (ps4 + z * ps5)))))
    let q = one + z * (qs1 + z * (qs2 + z * (qs3 + z * qs4)))
    let r = p / q
    let w = r * s + c
    2.0 * (df + w)
  }
}

///|
fn fdlibm_atan2(y : Double, x : Double) -> Double {
  if x.is_nan() || y.is_nan() {
    return @double.not_a_number
  }
  let tiny = 1.0e-300
  let zero = 0.0
  let pi_o_4 = 7.8539816339744827900E-01
  let pi_o_2 = 1.5707963267948965580E+00
  let pi = 3.1415926535897931160E+00
  let pi_lo = 1.2246467991473531772E-16
  let hx = get_high_word(x).reinterpret_as_int()
  let hy = get_high_word(y).reinterpret_as_int()
  let ix = hx & 0x7fffffff
  let iy = hy & 0x7fffffff
  if x == 1.0 {
    return atan(y)
  }
  let m = ((hy >> 31) & 1) | ((hx >> 30) & 2)
  if y == 0 {
    match m {
      0 | 1 => return y
      2 => return pi + tiny
      _ => return -pi - tiny
    }
  }
  if x == 0 {
    return if hy < 0 { -pi_o_2 - tiny } else { pi_o_2 + tiny }
  }
  if x.is_inf() {
    if y.is_inf() {
      match m {
        0 => return pi_o_4 + tiny
        1 => return -pi_o_4 - tiny
        2 => return 3.0 * pi_o_4 + tiny
        _ => return -3.0 * pi_o_4 - tiny
      }
    } else {
      match m {
        0 => return zero
        1 => return -zero
        2 => return pi + tiny
        _ => return -pi - tiny
      }
    }
  }
  if y.is_inf() {
    return if hy < 0 { -pi_o_2 - tiny } else { pi_o_2 + tiny }
  }
  let k = (iy - ix) >> 20
  let (z, m) = if k > 60 {
    // |y/x| > 2^60: the result is +-pi/2 whatever the sign of x
    (pi_o_2 + 0.5 * pi_lo, m & 1)
  } else if hx < 0 && k < -60 {
    (0.0, m)
  } else {
    (atan(abs(y / x)), m)
  }
  match m {
    0 => z
    1 => -z
    2 => pi - (z - pi_lo)
    _ => z - pi_lo - pi
  }
}

///|
fn fdlibm_kernel_sin(x : Double, y : Double, iy : Int32) -> Double {
  let s1 = -1.66666666666666324348e-01
  let s2 = 8.33333333332248946124e-03
  let s3 = -1.98412698298579493134e-04
  let s4 = 2.75573137070700676789e-06
  let s5 = -2.50507602534068634195e-08
  let s6 = 1.58969099521155010221e-10
  let mut z = 0.0
  let mut r = 0.0
  let mut v = 0.0
  let ix = get_high_word(x) & 0x7fffffff
  if ix < 0x3e400000 {
    if x.to_int() == 0 {
      return x
    }
  }
  z = x * x
  v = z * x
  r = s2 + z * (s3 + z * (s4 + z * (s5 + z * s6)))
  if iy == 0 {
    x + v * (s1 + z * r)
  } else {
    x - (z * (0.5 * y - v * r) - y - v * s1)
  }
}

///|
fn fdlibm_kernel_cos(x : Double, y : Double) -> Double {
  let one = 1.00000000000000000000e+00
  let c1 = 4.16666666666666019037e-02
  let c2 = -1.38888888888741095749e-03
  let c3 = 2.48015872894767294178e-05
  let c4 = -2.75573143513906633035e-07
  let c5 = 2.08757232129817482790e-09
  let c6 = -1.13596475577881948265e-11
  let mut a = 0.0
  let mut hz = 0.0
  let mut z = 0.0
  let mut r = 0.0
  let mut qx = 0.0
  let ix = get_high_word(x) & 0x7fffffff
  if ix < 0x3e400000 {
    if x.to_int() == 0 {
      return one
    }
  }
  z = x * x
  r = z * (c1 + z * (c2 + z * (c3 + z * (c4 + z * (c5 + z * c6)))))
  if ix < 0x3fd33333 {
    return one - (0.5 * z - (z * r - x * y))
  } else {
    if ix > 0x3fe90000 {
      qx = 0.28125
    } else {
      qx = ((ix - 0x00200000).to_uint64() << 32).reinterpret_as_double()
    }
    hz = 0.5 * z - qx
    a = one - qx
    return a - (hz - (z * r - x * y))
  }
}
