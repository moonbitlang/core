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
let sorted_set_bench_n = 50000

///|
/// `to_array` materializes the in-order traversal. The Int and Ref variants
/// are both kept because the element type decides whether the per-element
/// store carries reference-counting traffic.
test "bench SortedSet::to_array Int n=50000" (it : @bench.T) {
  let s = @sorted_set.from_array(
    Array::makei(sorted_set_bench_n, i => i * 1103515245),
  )
  it.bench(fn() { it.keep(s.to_array()) })
}

///|
test "bench SortedSet::to_array Ref n=50000" (it : @bench.T) {
  let s = @sorted_set.from_array(
    Array::makei(sorted_set_bench_n, i => "value\{i}"),
  )
  it.bench(fn() { it.keep(s.to_array()) })
}

///|
test "bench SortedSet::is_subset dense n=1000" (it : @bench.T) {
  let sub = @sorted_set.from_array(Array::makei(1000, i => i * 2))
  let sup = @sorted_set.from_array(Array::makei(2001, i => i))
  it.bench(fn() { it.keep(sub.is_subset(sup)) })
}

///|
test "bench SortedSet::is_subset dense n=10000" (it : @bench.T) {
  let sub = @sorted_set.from_array(Array::makei(10000, i => i * 2))
  let sup = @sorted_set.from_array(Array::makei(20001, i => i))
  it.bench(fn() { it.keep(sub.is_subset(sup)) })
}

///|
test "bench SortedSet::is_subset dense n=100000" (it : @bench.T) {
  let sub = @sorted_set.from_array(Array::makei(100000, i => i * 2))
  let sup = @sorted_set.from_array(Array::makei(200001, i => i))
  it.bench(fn() { it.keep(sub.is_subset(sup)) })
}

///|
test "bench SortedSet::is_subset larger-self n=100000" (it : @bench.T) {
  let big = @sorted_set.from_array(Array::makei(100000, i => i))
  let small = @sorted_set.from_array(Array::makei(99999, i => i))
  it.bench(fn() { it.keep(big.is_subset(small)) })
}

///|
test "bench SortedSet::is_disjoint interleaved n=1000" (it : @bench.T) {
  let evens = @sorted_set.from_array(Array::makei(1000, i => i * 2))
  let odds = @sorted_set.from_array(Array::makei(1000, i => i * 2 + 1))
  it.bench(fn() { it.keep(evens.is_disjoint(odds)) })
}

///|
test "bench SortedSet::is_disjoint interleaved n=10000" (it : @bench.T) {
  let evens = @sorted_set.from_array(Array::makei(10000, i => i * 2))
  let odds = @sorted_set.from_array(Array::makei(10000, i => i * 2 + 1))
  it.bench(fn() { it.keep(evens.is_disjoint(odds)) })
}

///|
test "bench SortedSet::is_disjoint interleaved n=100000" (it : @bench.T) {
  let evens = @sorted_set.from_array(Array::makei(100000, i => i * 2))
  let odds = @sorted_set.from_array(Array::makei(100000, i => i * 2 + 1))
  it.bench(fn() { it.keep(evens.is_disjoint(odds)) })
}

///|
test "bench SortedSet::is_disjoint non-overlapping n=100000" (it : @bench.T) {
  let lo = @sorted_set.from_array(Array::makei(100000, i => i))
  let hi = @sorted_set.from_array(Array::makei(100000, i => i + 100000))
  it.bench(fn() { it.keep(lo.is_disjoint(hi)) })
}

///|
test "bench SortedSet::is_disjoint asymmetric 100000 vs 8" (it : @bench.T) {
  let big = @sorted_set.from_array(Array::makei(100000, i => i * 2))
  let tiny = @sorted_set.from_array(Array::makei(8, i => i * 25000 + 1))
  it.bench(fn() { it.keep(big.is_disjoint(tiny)) })
}
