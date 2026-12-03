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
test "bench is_disjoint with sparse and dense tables" (it : @bench.T) {
  let sparse = @hashset.HashSet([], capacity=131072)
  for i in 0..<8 {
    sparse.insert(i)
  }
  let empty = @hashset.HashSet([], capacity=131072)
  let dense = @hashset.HashSet(Array::makei(128, i => i + 8))
  let other_dense = @hashset.HashSet(Array::makei(128, i => i + 136))
  fn run(
    name : String,
    left : @hashset.HashSet[Int32],
    right : @hashset.HashSet[Int32],
  ) -> Unit {
    let mut result = false
    it.bench(name~, () => result = left.is_disjoint(right))
    it.keep(result)
  }
  run("8 sparse / 128 dense", sparse, dense)
  run("128 dense / 8 sparse", dense, sparse)
  run("empty / 128 dense", empty, dense)
  run("128 dense / 128 dense", dense, other_dense)
  let reserved = @hashset.HashSet(Array::makei(8, i => i), capacity=65536)
  let large = @hashset.HashSet(Array::makei(49152, i => i + 8))
  run("8 sparse / 49152 dense", reserved, large)
  run("49152 dense / 8 sparse", large, reserved)
}
