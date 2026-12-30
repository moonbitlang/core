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
let parse_double_bench_repeats = 512

///|
let parse_double_short_bench_inputs : FixedArray[String] = [
  "1", "12", "0.5", "1.25", "-0", "12.5", "1e3", "-1.25e-2",
]

///|
// Short mantissas can span eight or more code units with punctuation/exponents.
let parse_double_short_fraction_bench_inputs : FixedArray[String] = [
  "0.1234567", "0.123456", "12.3456", "123.4567", "1.25e-10", "-1.25e+10", "1.234e-20",
  "0.000001",
]

///|
let parse_double_mixed_bench_inputs : FixedArray[String] = [
  "1", "12.5", "0.125", "1e3", "12345678.90123456", "876543210987654e-3", "1_234_567_890.125",
  "-65.613616999999977",
]

///|
let parse_double_plain_bench_inputs : FixedArray[String] = [
  "123456789012345.0", "876543210987654.0", "1234567890123.45", "7654321098765.25",
  "123456789012345e-2", "876543210987654e-3", "1234567890123e+2", "7654321098765e-1",
]

///|
let parse_double_underscore_bench_inputs : FixedArray[String] = [
  "123_456_789_012_345.0", "876_543_210_987_654.0", "1_234_567_890_123.45", "7_654_321_098_765.25",
  "123_456_789_012_345e-2", "876_543_210_987_654e-3", "1_234_567_890_123e+2", "7_654_321_098_765e-1",
]

///|
let parse_double_long_mantissa_bench_inputs : FixedArray[String] = [
  "-65.613616999999977", "43.420273000000009", "-65.619720000000029", "43.418052999999986",
  "-65.625000000000000", "43.412101000000000", "-65.630279999999994", "43.406101000000010",
]

///|
let parse_double_many_digits_bench_inputs : FixedArray[String] = [
  "1234567890123456789012345678901234567890123456789012345678901234e-48", "8765432109876543210987654321098765432109876543210987654321098765e-48",
  "0.1234567890123456789012345678901234567890123456789012345678901234", "0.8765432109876543210987654321098765432109876543210987654321098765",
  "0000000000000000000000000000000000000000000000001234567890123456e-2", "0000000000000000000000000000000000000000000000008765432109876543e-3",
  "0.0000000000000000000000000000000000000000000000001234567890123456e48", "0.0000000000000000000000000000000000000000000000008765432109876543e48",
]

///|
fn parse_double_bench_sum(inputs : FixedArray[String]) -> Double {
  let mut sum = 0.0
  for _ in 0..<parse_double_bench_repeats {
    for input in inputs {
      sum += try! @strconv.parse_double(input)
    }
  }
  sum
}

///|
test "bench parse_double short n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_short_bench_inputs))
  })
}

///|
test "bench parse_double mixed n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_mixed_bench_inputs))
  })
}

///|
test "bench parse_double fast digits n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_plain_bench_inputs))
  })
}

///|
test "bench parse_double underscores n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_underscore_bench_inputs))
  })
}

///|
test "bench parse_double long mantissa n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_long_mantissa_bench_inputs))
  })
}

///|
test "bench parse_double many digits n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_many_digits_bench_inputs))
  })
}

///|
test "bench parse_double short fractions n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_short_fraction_bench_inputs))
  })
}

///|
let parse_double_eight_bench_inputs : FixedArray[String] = [
  "12345678", "87654321", "12345678.0", "87654321.0", "1234.5678", "8765.4321", "12345678e-4",
  "87654321e-4",
]

///|
test "bench parse_double eight digits n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_double_bench_sum(parse_double_eight_bench_inputs))
  })
}
