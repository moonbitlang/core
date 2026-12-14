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
extern "C" fn libc_sin(x : Double) -> Double = "sin"

///|
extern "C" fn libc_cos(x : Double) -> Double = "cos"

///|
test "bench C library sin, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, libc_sin, bench_inputs(-10.0, 10.0))
}

///|
test "bench C library sin, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, libc_sin, bench_inputs(-1.0e9, 1.0e9))
}

///|
test "bench C library cos, 1024 arguments in [-10, 10]" (it : @bench.T) {
  bench_unary(it, libc_cos, bench_inputs(-10.0, 10.0))
}

///|
test "bench C library cos, 1024 arguments in [-1e9, 1e9]" (it : @bench.T) {
  bench_unary(it, libc_cos, bench_inputs(-1.0e9, 1.0e9))
}
