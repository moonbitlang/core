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

// The correctly rounded functions against `@math`'s, which on each backend
// are what programs get by default: fdlibm, except the C library's sin and
// cos on native and the host's `Math` on JavaScript. Within an ulp is what
// those are measured to give here, not a guarantee (ECMAScript, for one,
// leaves the accuracy of `Math` to the engine).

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
      report.write_string("\{name}(\{arg}) = \{got}, @math gives \{baseline}\n")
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
      #|f(x) = 1, @math gives -1
      #|f(x) = 5e-324, @math gives -5e-324
      #|
    ),
  )
}

///|
test "@math.sin and @math.cos are within an ulp of the correctly rounded functions" {
  // Their error is below one ulp, so they agree with the correctly rounded
  // result or give its neighbour.
  let report = StringBuilder()
  let counts = FixedArray::make(2, 0)
  for x in bench_inputs(-10.0, 10.0) {
    report_far(report, counts, 0, "sin", x.to_string(), sin(x), @math.sin(x))
    report_far(report, counts, 1, "cos", x.to_string(), cos(x), @math.cos(x))
  }
  inspect(report.to_string(), content="")
}

///|
test "@math.tan and @math.atan are within an ulp of the correctly rounded functions" {
  let report = StringBuilder()
  let counts = FixedArray::make(2, 0)
  for x in bench_inputs(-10.0, 10.0) {
    report_far(report, counts, 0, "tan", x.to_string(), tan(x), @math.tan(x))
    report_far(report, counts, 1, "atan", x.to_string(), atan(x), @math.atan(x))
  }
  inspect(report.to_string(), content="")
}
