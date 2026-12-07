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
let parse_digits_bench_repeats = 512

///|
// One to seven digits measure the overhead below a complete eight-digit batch.
let parse_digits_short_bench_inputs : FixedArray[String] = [
  "1", "12", "123", "1234", "12345", "123456", "1234567", "7654321",
]

///|
// Each input fills exactly one batch, with distinct digit patterns.
let parse_digits_eight_bench_inputs : FixedArray[String] = [
  "12345678", "87654321", "99999999", "10000000", "31415926", "27182818", "11111111",
  "80808080",
]

///|
// Separators interrupt the batched prefix and exercise the scalar fallback.
let parse_digits_underscore_bench_inputs : FixedArray[String] = [
  "1_234_567", "12_345_678", "123_456_789", "1234_5678", "12345_6789", "123456_7890",
  "1234567_8901", "12345678_9012",
]

///|
// Four complete batches isolate digit scanning from floating-point conversion
// and its Decimal fallback. UInt64 accumulation deliberately wraps.
let parse_digits_thirty_two_bench_inputs : FixedArray[String] = [
  "12345678901234567890123456789012", "87654321098765432109876543210987", "99999999999999999999999999999999",
  "10000000000000000000000000000000", "31415926535897932384626433832795", "27182818284590452353602874713526",
  "11111111111111111111111111111111", "80808080808080808080808080808080",
]

///|
fn parse_digits_bench_sum(inputs : FixedArray[String]) -> UInt64 {
  let mut sum = 0UL
  for _ in 0..<parse_digits_bench_repeats {
    for input in inputs {
      let result = parse_digits(input, 0UL)
      sum += result.mantissa + result.digits.to_uint64()
    }
  }
  sum
}

///|
test "bench parse_digits short n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_digits_bench_sum(parse_digits_short_bench_inputs))
  })
}

///|
test "bench parse_digits eight n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_digits_bench_sum(parse_digits_eight_bench_inputs))
  })
}

///|
test "bench parse_digits underscores n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_digits_bench_sum(parse_digits_underscore_bench_inputs))
  })
}

///|
test "bench parse_digits thirty-two n=4096" (it : @bench.T) {
  it.bench(fn() {
    it.keep(parse_digits_bench_sum(parse_digits_thirty_two_bench_inputs))
  })
}
