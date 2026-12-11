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
fn make_equal_bench_inputs() -> Array[@bigint.BigInt] {
  let base : ReadOnlyArray[@bigint.BigInt] = [
    0N,
    1N,
    -1N,
    42N,
    -42N,
    2147483647N,
    -2147483648N,
    3000000000N,
    4294967295N,
    4294967296N,
    -4294967296N,
    5000000000N,
    -5000000000N,
    9223372036854775807N,
    -9223372036854775808N,
    10000000000000000000N,
    18446744073709551615N,
    18446744073709551616N,
    -18446744073709551616N,
    1234567890123456789012345678901234567890N,
  ]
  let inputs : Array[@bigint.BigInt] = Array(capacity=1024)
  for i in 0..<1024 {
    inputs.push(base[i % base.length()])
  }
  inputs
}

///|
test "bench BigInt::is_zero" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut hits = 0
    for x in inputs {
      if x.is_zero() {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_int const" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut hits = 0
    for x in inputs {
      if x.equal_int(42) || x.equal_int(-42) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_uint const" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut hits = 0
    for x in inputs {
      if x.equal_uint(3000000000U) || x.equal_uint(42U) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_int64 const" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut hits = 0
    for x in inputs {
      if x.equal_int64(5000000000L) || x.equal_int64(-5000000000L) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_uint64 const" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut hits = 0
    for x in inputs {
      if x.equal_uint64(10000000000000000000UL) || x.equal_uint64(42UL) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_int dynamic" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  let targets : ReadOnlyArray[Int32] = [
    0, 1, -1, 42, -42, 2147483647, -2147483648, 12345,
  ]
  it.bench(fn() {
    let mut hits = 0
    for i in 0..<inputs.length() {
      if inputs[i].equal_int(targets[i & 7]) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_uint dynamic" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  let targets : ReadOnlyArray[UInt32] = [
    0U, 1U, 42U, 3000000000U, 4294967295U, 100U, 200U, 300U,
  ]
  it.bench(fn() {
    let mut hits = 0
    for i in 0..<inputs.length() {
      if inputs[i].equal_uint(targets[i & 7]) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_int64 dynamic" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  let targets : ReadOnlyArray[Int64] = [
    0L, 42L, -42L, 5000000000L, -5000000000L, 9223372036854775807L, -9223372036854775808L,
    12345L,
  ]
  it.bench(fn() {
    let mut hits = 0
    for i in 0..<inputs.length() {
      if inputs[i].equal_int64(targets[i & 7]) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt::equal_uint64 dynamic" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  let targets : ReadOnlyArray[UInt64] = [
    0UL, 42UL, 3000000000UL, 4294967296UL, 5000000000UL, 10000000000000000000UL,
    18446744073709551615UL, 12345UL,
  ]
  it.bench(fn() {
    let mut hits = 0
    for i in 0..<inputs.length() {
      if inputs[i].equal_uint64(targets[i & 7]) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench BigInt pattern match dispatch" (it : @bench.T) {
  let inputs = make_equal_bench_inputs()
  it.bench(fn() {
    let mut acc = 0
    for x in inputs {
      let tag = if x.is_zero() {
        0
      } else if x.equal_int(1) {
        1
      } else if x.equal_int(-1) {
        2
      } else if x.equal_int(42) {
        3
      } else if x.equal_int(-42) {
        4
      } else if x.equal_uint(3000000000U) {
        5
      } else if x.equal_int64(5000000000L) {
        6
      } else if x.equal_int64(-5000000000L) {
        7
      } else if x.equal_uint64(10000000000000000000UL) {
        8
      } else {
        9
      }
      acc += tag
    }
    it.keep(acc)
  })
}
