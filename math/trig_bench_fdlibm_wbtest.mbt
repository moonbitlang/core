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

// The fdlibm sin and cos that the correctly rounded functions replaced on
// the backends other than JavaScript (native called the C library's),
// kept as a baseline for the benchmarks in `trig_bench_wbtest.mbt`.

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
test "bench fdlibm cos, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, fdlibm_cos, bench_inputs(-1.0e9, 1.0e9))
}

///|
/// The bits of `x` as an integer that orders like `x`, with both zeros 0.
fn ordered_bits(x : Double) -> Int64 {
  let b = x.reinterpret_as_int64()
  if b < 0L {
    -(b & 0x7FFFFFFFFFFFFFFFL)
  } else {
    b
  }
}

///|
/// Reports `name(arg) = got` in `report` when `got` and `baseline` are more
/// than an ulp apart, for the first three such arguments counted in
/// `counts[f]`.
fn report_far(
  report : StringBuilder,
  counts : FixedArray[Int32],
  f : Int32,
  name : String,
  arg : String,
  got : Double,
  baseline : Double,
) -> Unit {
  let g = ordered_bits(got)
  let b = ordered_bits(baseline)
  // Of opposite signs, they are within an ulp only next to zero; testing
  // the magnitudes first keeps the sum from overflowing.
  let far = if (g < 0L) != (b < 0L) {
    g.abs() > 1L || b.abs() > 1L || g.abs() + b.abs() > 1L
  } else {
    (g - b).abs() > 1L
  }
  if far {
    counts[f] += 1
    if counts[f] <= 3 {
      report.write_string(
        "\{name}(\{arg}) = \{got}, fdlibm gives \{baseline}\n",
      )
    }
  }
}

///|
test "report_far catches a change of sign" {
  let report = StringBuilder()
  let counts = FixedArray::make(1, 0)
  report_far(report, counts, 0, "f", "x", 1.0, -1.0)
  report_far(report, counts, 0, "f", "x", 0.0, -0.0)
  report_far(report, counts, 0, "f", "x", 5.0e-324, -5.0e-324)
  report_far(report, counts, 0, "f", "x", 1.0, 1.0000000000000002)
  // The smallest subnormals of opposite signs are two steps apart, through
  // zero; the zeros themselves are equal.
  inspect(
    report.to_string(),
    content=(
      #|f(x) = 1, fdlibm gives -1
      #|f(x) = 5e-324, fdlibm gives -5e-324
      #|
    ),
  )
}

///|
test "fdlibm sin and cos are within an ulp of the correctly rounded functions" {
  // The benchmark's baseline computes the same functions: fdlibm's error is
  // below one ulp, so it agrees with the correctly rounded result or is its
  // neighbour.
  let report = StringBuilder()
  let counts = FixedArray::make(2, 0)
  for x in bench_inputs(-10.0, 10.0) {
    report_far(report, counts, 0, "sin", x.to_string(), sin(x), fdlibm_sin(x))
    report_far(report, counts, 1, "cos", x.to_string(), cos(x), fdlibm_cos(x))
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
