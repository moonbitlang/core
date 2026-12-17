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
let set_bench_n = 50000

///|
test "bench Set::insert n=50000" (it : @bench.T) {
  it.bench(fn() {
    let s = @set.Set(items=[])
    for i in 0..<set_bench_n {
      s.insert(i * 1103515245)
    }
    it.keep(s.length())
  })
}

///|
test "bench Set::contains n=50000" (it : @bench.T) {
  let s = @set.Set(items=[])
  for i in 0..<set_bench_n {
    s.insert(i * 1103515245)
  }
  it.bench(fn() {
    let mut hits = 0
    for i in 0..<set_bench_n {
      if s.contains(i * 1103515245) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}

///|
test "bench Set::contains miss n=50000" (it : @bench.T) {
  let s = @set.Set(items=[])
  for i in 0..<set_bench_n {
    s.insert(i * 1103515245)
  }
  it.bench(fn() {
    let mut misses = 0
    for i in 0..<set_bench_n {
      if !s.contains(i * 1103515245 + 1) {
        misses += 1
      }
    }
    it.keep(misses)
  })
}

///|
/// Named for what it measures: `@bench.T` has no per-iteration setup hook,
/// so the set has to be rebuilt inside the timed closure and the removal
/// cost cannot be isolated from the insertion cost.
test "bench Set::insert+remove n=50000" (it : @bench.T) {
  it.bench(fn() {
    let s = @set.Set(items=[])
    for i in 0..<set_bench_n {
      s.insert(i * 1103515245)
    }
    for i in 0..<set_bench_n {
      s.remove(i * 1103515245)
    }
    it.keep(s.length())
  })
}

///|
fn filter_bench_set() -> @set.Set[String] {
  Set(items=[ for i in 0..<set_bench_n => "key-number-\{i}-with-some-length" ])
}

///|
test "bench Set::filter n=50000" (it : @bench.T) {
  let s = filter_bench_set()
  it.bench(fn() { it.keep(s.filter(k => k.length() % 2 == 0).length()) })
}

///|
test "bench Set comprehension filter n=50000" (it : @bench.T) {
  let s = filter_bench_set()
  it.bench(fn() {
    it.keep(@set.Set(items=[ for k in s if k.length() % 2 == 0 => k ]).length())
  })
}
