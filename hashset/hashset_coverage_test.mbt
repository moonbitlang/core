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
test "is_disjoint with different sizes" {
  let set1 = @hashset.HashSet([])
  let set2 = @hashset.HashSet([])

  // Add fewer elements to set1
  set1.insert(1)
  set1.insert(2)

  // Add more elements to set2, no overlap
  set2.insert(3)
  set2.insert(4)
  set2.insert(5)
  set2.insert(6)
  inspect(set1.is_disjoint(set2), content="true")
  inspect(set2.is_disjoint(set1), content="true")
}

///|
test "is_disjoint with overlap" {
  let set1 = @hashset.HashSet([])
  let set2 = @hashset.HashSet([])
  set1.insert(1)
  set1.insert(2)
  set2.insert(2)
  set2.insert(3)
  set2.insert(4)
  inspect(set1.is_disjoint(set2), content="false")
  inspect(set2.is_disjoint(set1), content="false")
}

///|
test "is_disjoint with a sparse reserved table" {
  let sparse = @hashset.HashSet([1], capacity=128)
  let compact = @hashset.HashSet([2, 3])
  inspect(sparse.is_disjoint(compact), content="true")
  inspect(compact.is_disjoint(sparse), content="true")
  sparse.insert(3)
  inspect(sparse.is_disjoint(compact), content="false")
  inspect(compact.is_disjoint(sparse), content="false")
  let empty = @hashset.HashSet([], capacity=128)
  inspect(empty.is_disjoint(compact), content="true")
  inspect(compact.is_disjoint(empty), content="true")
}

///|
test "is_subset with different sizes" {
  let subset = @hashset.HashSet([])
  let superset = @hashset.HashSet([])
  subset.insert(1)
  subset.insert(2)
  superset.insert(1)
  superset.insert(2)
  superset.insert(3)
  superset.insert(4)
  inspect(subset.is_subset(superset), content="true")
  // This should trigger the else branch where self.length() > other.length()
  inspect(superset.is_subset(subset), content="false")
}

///|
test "contains with probe sequence length comparison" {
  let set = @hashset.HashSet([])

  // Create a scenario that might trigger PSL comparison
  // Add multiple elements to create collisions and probe sequences
  for i in 0..<50 {
    set.insert(i)
  }

  // Test containment
  inspect(set.contains(25), content="true")
  inspect(set.contains(100), content="false") // Not in set
}

///|
test "large set operations" {
  // Create a large enough set to test growth scenarios
  let set = @hashset.HashSet([])

  // Add many elements to trigger multiple grows
  for i in 0..<1000 {
    set.insert(i)
  }
  inspect(set.length(), content="1000")
  inspect(set.contains(500), content="true")
  inspect(set.contains(1500), content="false")
}
