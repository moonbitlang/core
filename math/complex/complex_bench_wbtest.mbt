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
fn make_bench_inputs(n : Int32) -> FixedArray[Complex] {
  FixedArray::makei(n, fn(i) {
    let x = 0.5 + (i % 64).to_double() * 0.125
    let y = -3.25 + (i % 48).to_double() * 0.15
    { re: x, im: y, }
  })
}

///|
test "bench mul (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  let b : Complex = { re: 1.5, im: -2.25, }
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i] * b
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}

///|
test "bench div (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  let b : Complex = { re: 1.5, im: -2.25, }
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i] / b
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}

///|
test "bench abs (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      acc += xs[i].abs()
    }
    it.keep(acc)
  })
}

///|
test "bench exp (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i].exp()
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}

///|
test "bench ln (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i].ln()
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}

///|
test "bench sin (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i].sin()
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}

///|
test "bench sqrt (1000 ops)" (it : @bench.T) {
  let xs = make_bench_inputs(1000)
  it.bench(fn() {
    let mut acc = 0.0
    for i in 0..<1000 {
      let r = xs[i].sqrt()
      acc += r.re + r.im
    }
    it.keep(acc)
  })
}
