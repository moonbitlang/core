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

// Benchmarks of sin and cos, beside `@math.sin` and `@math.cos` (the C
// library on native, fdlibm on Wasm and LLVM, the host's `Math` on
// JavaScript). Run with
// `moon bench -p moonbitlang/core/math/correctly_rounded --target <t>`.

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
test "bench cos, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, cos, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench @math.sin, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, @math.sin, bench_inputs(-10.0, 10.0))
}

///|
test "bench @math.sin, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, @math.sin, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench @math.cos, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, @math.cos, bench_inputs(-10.0, 10.0))
}

///|
test "bench @math.cos, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, @math.cos, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench tan, 1024 arguments in [-pi, pi]" (it : @bench.T) {
  bench_unary(it, tan, bench_inputs(-3.14, 3.14))
}

///|
test "bench tan, 1024 arguments in [0, 1e9]" (it : @bench.T) {
  bench_unary(it, tan, bench_inputs(0.0, 1.0e9))
}

///|
test "bench @math.tan, 1024 arguments in [-pi, pi]" (it : @bench.T) {
  bench_unary(it, @math.tan, bench_inputs(-3.14, 3.14))
}

///|
test "bench @math.tan, 1024 arguments in [0, 1e9]" (it : @bench.T) {
  bench_unary(it, @math.tan, bench_inputs(0.0, 1.0e9))
}
