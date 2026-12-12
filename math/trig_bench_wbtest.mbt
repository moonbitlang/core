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

// Benchmarks of sin, cos, asin, acos and atan2. On the backends other than
// JavaScript they are correctly rounded; `trig_bench_fdlibm_wbtest.mbt`
// benchmarks the fdlibm code they replaced, and on the native backend
// `trig_bench_native_wbtest.mbt` the C library's sin and cos, which it
// called before. Run with `moon bench -p moonbitlang/core/math --target <t>`.

///|
fn bench_inputs(lo : Double, hi : Double) -> FixedArray[Double] {
  let rand = @random.Rand::chacha8(seed=b"trigonometry benchmark inputs!!!")
  FixedArray::makei(1024, _ => lo + (hi - lo) * rand.double())
}

///|
fn bench_unary(
  it : @bench.T,
  f : (Double) -> Double,
  inputs : FixedArray[Double],
) -> Unit {
  it.bench(fn() {
    let mut sum = 0.0
    for x in inputs {
      sum += f(x)
    }
    it.keep(sum)
  })
}

///|
fn bench_binary(it : @bench.T, f : (Double, Double) -> Double) -> Unit {
  let ys = bench_inputs(-10.0, 10.0)
  let xs = bench_inputs(-10.0, 10.0).map(x => x * 0.75 + 0.1)
  it.bench(fn() {
    let mut sum = 0.0
    for i in 0..<ys.length() {
      sum += f(ys[i], xs[i])
    }
    it.keep(sum)
  })
}

///|
test "bench sin, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, sin, bench_inputs(-10.0, 10.0))
}

///|
test "bench sin, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, sin, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench cos, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, cos, bench_inputs(-10.0, 10.0))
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
