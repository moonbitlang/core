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

// Benchmarks of asin, acos and atan2 beside `@math`'s, as for sin and cos
// in `bench_wbtest.mbt`.

///|
/// 1024 argument pairs `(y, x)`, drawn independently: half with `y` and `x`
/// in [-10, 10], half with exponents spread over [-30, 30].
fn bench_pairs() -> (FixedArray[Double], FixedArray[Double]) {
  let rand = @random.Rand::chacha8(seed=b"atan2 benchmark argument pairs!!")
  let coordinate = (i : Int32) => {
    let s = if rand.int(limit=2) == 0 { 1.0 } else { -1.0 }
    if i % 2 == 0 {
      s * 10.0 * rand.double()
    } else {
      s * (1.0 + rand.double()) * pow2(rand.int(limit=61) - 30)
    }
  }
  let ys = FixedArray::makei(1024, i => coordinate(i))
  let xs = FixedArray::makei(1024, i => coordinate(i))
  (ys, xs)
}

///|
fn bench_binary(it : @bench.T, f : (Double, Double) -> Double) -> Unit {
  let (ys, xs) = bench_pairs()
  it.bench(fn() {
    let mut sum = 0.0
    for i in 0..<ys.length() {
      sum += f(ys[i], xs[i])
    }
    it.keep(sum)
  })
}

///|
test "bench asin, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, asin, bench_inputs(-1.0, 1.0))
}

///|
test "bench acos, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, acos, bench_inputs(-1.0, 1.0))
}

///|
test "bench atan2, 1024 argument pairs" (it : @bench.T) {
  bench_binary(it, atan2)
}

///|
test "bench @math.asin, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, @math.asin, bench_inputs(-1.0, 1.0))
}

///|
test "bench @math.acos, 1024 arguments in [-1, 1]" (it : @bench.T) {
  bench_unary(it, @math.acos, bench_inputs(-1.0, 1.0))
}

///|
test "bench @math.atan2, 1024 argument pairs" (it : @bench.T) {
  bench_binary(it, @math.atan2)
}

///|
test "bench atan, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, atan, bench_inputs(-10.0, 10.0))
}

///|
test "bench @math.atan, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, @math.atan, bench_inputs(-10.0, 10.0))
}
