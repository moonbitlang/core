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
test "remove on empty set" {
  let set : @sorted_set.SortedSet[Int32] = SortedSet([])
  set.remove(0)
  inspect(set.length(), content="0")
}

///|
test "default" {
  let set : @sorted_set.SortedSet[Int32] = Default::default()
  inspect(set.length(), content="0")
}

///|
test "SortedSet constructor" {
  let set = @sorted_set.SortedSet([3, 1, 2])
  @test.assert_eq(set.to_array(), [1, 2, 3])
}

///|
test "disjoint" {
  inspect(
    @sorted_set.from_array([1, 2, 3]).is_disjoint(
      @sorted_set.from_array([4, 5, 6]),
    ),
    content="true",
  )
  inspect(
    @sorted_set.from_array([1, 2, 3]).is_subset(
      @sorted_set.from_array([3, 4, 5]),
    ),
    content="false",
  )
}

///|
test "subset" {
  inspect(
    @sorted_set.from_array([1, 2, 3]).is_subset(
      @sorted_set.from_array([7, 2, 9, 4, 5, 6, 3, 8, 1]),
    ),
    content="true",
  )
  inspect(
    @sorted_set.from_array([1, 2, 3]).is_subset(
      @sorted_set.from_array([10, 11, 12, 13, 14]),
    ),
    content="false",
  )
}

///|
test "diff" {
  debug_inspect(
    @sorted_set.from_array([1, 2, 3]).difference(
      @sorted_set.from_array([4, 5, 1]),
    ),
    content=(
      #|<SortedSet: [2, 3]>
    ),
  )
}

///|
test "intersect" {
  debug_inspect(
    @sorted_set.from_array([3, 4, 5]).intersection(
      @sorted_set.from_array([4, 5, 6]),
    ),
    content=(
      #|<SortedSet: [4, 5]>
    ),
  )
}

///|
test "each" {
  let set = @sorted_set.from_array([7, 2, 9, 4, 5, 6, 3, 8, 1])
  let result = StringBuilder(capacity=10)
  set.each(x => result <+ "\{x}")
  inspect(result.to_string(), content="123456789")
  let set : @sorted_set.SortedSet[Int32] = SortedSet([])
  set.each(_x => abort("Impossible to reach"))
}

///|
test "eachi" {
  let set = @sorted_set.from_array([7, 2, 9, 4, 5, 6, 3, 8, 1])
  let result = StringBuilder(capacity=10)
  set.eachi((i, x) => result <+ "[\{i}-\{x}]")
  inspect(
    result.to_string(),
    content="[0-1][1-2][2-3][3-4][4-5][5-6][6-7][7-8][8-9]",
  )
}

///|
test "iter" {
  let set = @sorted_set.from_array([3, 2, 1])
  debug_inspect(set.iter().collect(), content="[1, 2, 3]")
  debug_inspect(set.iter().take(2).collect(), content="[1, 2]")
}

///|
test "iter early termination in left subtree" {
  // This test should trigger the uncovered line 381 in sorted_set/set.mbt
  // We need a tree structure where the iterator terminates while traversing the left subtree
  let set = @sorted_set.from_array([5, 3, 7, 1, 4, 6, 8])
  // Create an iterator that terminates when it finds value 3
  // Since the tree is sorted and 3 is in the left subtree of 5,
  // this should cause go(left) to return IterEnd, triggering line 381
  let (count, found_target) = for x in set.iter(); count = 0 {
    if x == 3 {
      break (count + 1, true) // This should propagate up and trigger the uncovered line
    }
    continue count + 1
  } nobreak {
    (count, false)
  }
  inspect(found_target, content="true")
  inspect(count, content="2") // Should visit 1, then 3 and terminate
}

///|
test "contains" {
  let set = @sorted_set.from_array([7, 2, 9, 4, 6, 3, 8, 1])
  inspect(set.contains(5), content="false")
  set.insert(5)
  inspect(set.contains(5), content="true")
  inspect(
    @sorted_set.from_array([7, 2, 9, 4, 6, 3, 8, 1]).contains(5),
    content="false",
  )
  inspect(@sorted_set.from_array([]).contains(1), content="false")
}

///|
test "to_array" {
  debug_inspect(
    @sorted_set.from_array([7, 2, 9, 4, 5, 6, 3, 8, 1]).to_array(),
    content="[1, 2, 3, 4, 5, 6, 7, 8, 9]",
  )
  debug_inspect(
    (@sorted_set.from_array([]) : @sorted_set.SortedSet[Int32]).to_array(),
    content="[]",
  )
}

///|
test "to_string" {
  debug_inspect(
    @sorted_set.from_array([1, 2, 3, 4, 5]),
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5]>
    ),
  )
  debug_inspect(
    (@sorted_set.from_array([]) : @sorted_set.SortedSet[Int32]),
    content=(
      #|<SortedSet: []>
    ),
  )
}

///|
test "from_array" {
  debug_inspect(
    @sorted_set.from_array([7, 2, 9, 4, 5, 6, 3, 8, 1]),
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5, 6, 7, 8, 9]>
    ),
  )
}

///|
test "is_empty" {
  inspect(
    (@sorted_set.from_array([]) : @sorted_set.SortedSet[Int32]).is_empty(),
    content="true",
  )
  inspect(@sorted_set.from_array([1]).is_empty(), content="false")
}

///|
test "size" {
  inspect(@sorted_set.from_array([1, 2, 3, 4, 5]).length(), content="5")
  inspect(@sorted_set.from_array([1]).length(), content="1")
  inspect(
    (@sorted_set.from_array([]) : @sorted_set.SortedSet[Int32]).length(),
    content="0",
  )
}

///|
test "singleton" {
  inspect(@sorted_set.singleton(1).length(), content="1")
  inspect(@sorted_set.singleton(1).contains(1), content="true")
  inspect(@sorted_set.singleton(1).contains(2), content="false")
}

///|
test "show" {
  let set = @sorted_set.from_array([1, 2, 3, 4, 5])
  debug_inspect(
    set,
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5]>
    ),
  )
  let set : @sorted_set.SortedSet[Int32] = @sorted_set.from_array([])
  debug_inspect(
    set,
    content=(
      #|<SortedSet: []>
    ),
  )
}

///|
test "mix_everything" {
  // test all functions together, including insert, remove, union, diff, inter, subset, disjoint, size, is_empty, contains
  let set1 = @sorted_set.from_array([1, 2, 3, 4, 5])
  let set2 = @sorted_set.from_array([4, 5, 6, 7, 8])
  set1.insert(6)
  debug_inspect(
    set1,
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5, 6]>
    ),
  )
  set1.remove(6)
  debug_inspect(
    set1,
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5]>
    ),
  )
  let set3 = set1.union(set2)
  debug_inspect(
    set3,
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5, 6, 7, 8]>
    ),
  )
  let set4 = set1.difference(set2)
  debug_inspect(
    set4,
    content=(
      #|<SortedSet: [1, 2, 3]>
    ),
  )
  let set5 = set1.intersection(set2)
  debug_inspect(
    set5,
    content=(
      #|<SortedSet: [4, 5]>
    ),
  )
  inspect(set1.is_subset(set3), content="true")
  set3.remove(3)
  debug_inspect(
    set3,
    content=(
      #|<SortedSet: [1, 2, 4, 5, 6, 7, 8]>
    ),
  )
  inspect(set3.length(), content="7")
  inspect(set3.is_empty(), content="false")
  inspect(set3.contains(1), content="true")
  inspect(set3.contains(3), content="false")
  inspect(set3.is_disjoint(set1), content="false")
  let set6 = set3.union(@sorted_set.from_array([]))
  debug_inspect(
    set6,
    content=(
      #|<SortedSet: [1, 2, 4, 5, 6, 7, 8]>
    ),
  )
  let set7 = set3.union(@sorted_set.from_array([12, 13, 14, 33, 22]))
  debug_inspect(
    set7,
    content=(
      #|<SortedSet: [1, 2, 4, 5, 6, 7, 8, 12, 13, 14, 22, 33]>
    ),
  )
  for i in 1..<=5 {
    set7.remove(i)
  }
  debug_inspect(
    set7,
    content=(
      #|<SortedSet: [6, 7, 8, 12, 13, 14, 22, 33]>
    ),
  )
  for i in 6..<=33 {
    set7.remove(i)
  }
  let set = @sorted_set.from_array([
    90, 70, 13, 44, 11, 49, 39, 35, 52, 8, 80, 40, 58, 67, 84, 38, 93, 97, 54, 95,
  ])
  set.remove(70)
  debug_inspect(
    set,
    content=(
      #|<SortedSet:
      #|  [
      #|    8,
      #|    11,
      #|    13,
      #|    35,
      #|    38,
      #|    39,
      #|    40,
      #|    44,
      #|    49,
      #|    52,
      #|    54,
      #|    58,
      #|    67,
      #|    80,
      #|    84,
      #|    90,
      #|    93,
      #|    95,
      #|    97,
      #|  ]>
    ),
  )
  set.remove(52)
  debug_inspect(
    set,
    content=(
      #|<SortedSet:
      #|  [
      #|    8,
      #|    11,
      #|    13,
      #|    35,
      #|    38,
      #|    39,
      #|    40,
      #|    44,
      #|    49,
      #|    54,
      #|    58,
      #|    67,
      #|    80,
      #|    84,
      #|    90,
      #|    93,
      #|    95,
      #|    97,
      #|  ]>
    ),
  )
}

///|
test "equal" {
  let a = @sorted_set.from_array([1, 2, 3])
  let b = @sorted_set.from_array([4, 5, 6])
  inspect(a == a, content="true")
  inspect(b == b, content="true")
  inspect(a == b, content="false")
  inspect(b == a, content="false")
}

///|
test "from_iter multiple elements iter" {
  debug_inspect(
    @sorted_set.from_iter([|1, 2, 3|]),
    content=(
      #|<SortedSet: [1, 2, 3]>
    ),
  )
  debug_inspect(
    @sorted_set.from_iter([|1, 1, 1|]),
    content=(
      #|<SortedSet: [1]>
    ),
  )
}

///|
test "from_iter single element iter" {
  debug_inspect(
    @sorted_set.from_iter([|1|]),
    content=(
      #|<SortedSet: [1]>
    ),
  )
}

///|
test "from_iter empty iter" {
  let pq : @sorted_set.SortedSet[Int32] = @sorted_set.from_iter([||])
  debug_inspect(
    pq,
    content=(
      #|<SortedSet: []>
    ),
  )
}

///|
test "range" {
  let set = @sorted_set.from_array([1, 2, 3, 4, 5])
  debug_inspect(
    set.range(low=2, high=4).to_array(),
    content=(
      #|[2, 3, 4]
    ),
  )
  debug_inspect(
    set.range(low=1, high=1).to_array(),
    content=(
      #|[1]
    ),
  )
  debug_inspect(
    set.range(low=5, high=5).to_array(),
    content=(
      #|[5]
    ),
  )
}

///|
test "@sorted_set.symmetric_difference/basic" {
  // Test basic functionality with disjoint sets
  let set1 = @sorted_set.from_array([1, 2, 3])
  let set2 = @sorted_set.from_array([4, 5, 6])
  let result = set1.symmetric_difference(set2)
  debug_inspect(
    result,
    content=(
      #|<SortedSet: [1, 2, 3, 4, 5, 6]>
    ),
  )

  // Test with overlapping sets
  let set3 = @sorted_set.from_array([1, 2, 3, 4])
  let set4 = @sorted_set.from_array([3, 4, 5, 6])
  let result2 = set3.symmetric_difference(set4)
  debug_inspect(
    result2,
    content=(
      #|<SortedSet: [1, 2, 5, 6]>
    ),
  )
}

///|
test "@sorted_set.symmetric_difference/empty" {
  // Test with empty sets
  let empty1 = @sorted_set.SortedSet([])
  let empty2 = @sorted_set.SortedSet([])
  let result1 = empty1.symmetric_difference(empty2)
  debug_inspect(
    result1,
    content=(
      #|<SortedSet: []>
    ),
  )

  // Test with one empty set
  let set1 = @sorted_set.from_array([1, 2, 3])
  let result2 = set1.symmetric_difference(empty1)
  debug_inspect(
    result2,
    content=(
      #|<SortedSet: [1, 2, 3]>
    ),
  )
  let result3 = empty1.symmetric_difference(set1)
  debug_inspect(
    result3,
    content=(
      #|<SortedSet: [1, 2, 3]>
    ),
  )
}

///|
test "@sorted_set.symmetric_difference/identical" {
  // Test with identical sets
  let set1 = @sorted_set.from_array([1, 2, 3, 4, 5])
  let set2 = @sorted_set.from_array([1, 2, 3, 4, 5])
  let result = set1.symmetric_difference(set2)
  debug_inspect(
    result,
    content=(
      #|<SortedSet: []>
    ),
  )
}

///|
/// Compare/Eq on `Keyed` look only at `key`; `payload` records which set a
/// stored representative came from.
priv struct Keyed {
  key : Int32
  payload : Int32
}

///|
impl Eq for Keyed with fn equal(self, other) {
  self.key == other.key
}

///|
impl Compare for Keyed with fn compare(self, other) {
  self.key.compare(other.key)
}

///|
fn keyed_set(
  keys : Array[Int32],
  payload : Int32,
) -> @sorted_set.SortedSet[Keyed] {
  let s : @sorted_set.SortedSet[Keyed] = SortedSet([])
  for k in keys {
    s.insert({ key: k, payload, })
  }
  s
}

///|
test "intersection and difference preserve self's stored representatives" {
  // src far smaller (probe fallback runs over src): the result must still
  // carry self's stored values
  let big_self = keyed_set(Array::makei(40, i => i), 1)
  let small_src = keyed_set([5], 2)
  let out = big_self.intersection(small_src).to_array()
  assert_true(out.length() == 1 && out[0].key == 5 && out[0].payload == 1)

  // self far smaller (probe fallback runs over self)
  let small_self = keyed_set([5], 1)
  let big_src = keyed_set(Array::makei(40, i => i), 2)
  let out2 = small_self.intersection(big_src).to_array()
  assert_true(out2.length() == 1 && out2[0].payload == 1)

  // comparable sizes (split-based merge)
  let a = keyed_set(Array::makei(20, i => i), 1)
  let b = keyed_set(Array::makei(20, i => i + 10), 2)
  let shared = a.intersection(b).to_array()
  assert_true(shared.length() == 10)
  for v in shared {
    assert_true(v.payload == 1)
  }

  // difference probe fallback keeps self's values
  let lone = keyed_set([5], 1)
  let far = keyed_set(Array::makei(40, i => i + 100), 2)
  let out3 = lone.difference(far).to_array()
  assert_true(out3.length() == 1 && out3[0].payload == 1)
}

///|
test "union size is exact for overlapping, disjoint and identical sets" {
  let a = @sorted_set.from_array([1, 2, 3, 4, 5])
  let b = @sorted_set.from_array([4, 5, 6, 7])
  inspect(a.union(b).length(), content="7")
  inspect(b.union(a).length(), content="7")
  inspect(a.union(@sorted_set.from_array([10, 11])).length(), content="7")
  inspect(a.union(a).length(), content="5")
  // size must agree with an actual element count
  let u = a.union(b)
  let mut n = 0
  u.each(_x => n = n + 1)
  inspect(u.length() == n, content="true")
}

///|
test "is_superset" {
  let set = @sorted_set.from_array([1, 2, 3, 4])
  inspect(set.is_superset(@sorted_set.from_array([2, 4])), content="true")
  inspect(set.is_superset(@sorted_set.from_array([2, 5])), content="false")
  inspect(set.is_superset(@sorted_set.from_array([])), content="true")
  inspect(@sorted_set.from_array([]).is_superset(set), content="false")
}

///|
test "clear" {
  let set = @sorted_set.from_array([3, 1, 2])
  set.clear()
  inspect(set.is_empty(), content="true")
  inspect(set.length(), content="0")
  inspect(set.contains(1), content="false")
  set.insert(5)
  @debug.debug_inspect(set.to_array(), content="[5]")
}

///|
test "JSON round-trip" {
  let set = @sorted_set.from_array([3, 1, 2, 3])
  @json.json_inspect(set, content=[1, 2, 3])
  let back : @sorted_set.SortedSet[Int32] = @json.from_json([2, 3, 1, 3])
  inspect(back == set, content="true")
  let empty : @sorted_set.SortedSet[Int32] = @json.from_json([])
  inspect(empty.is_empty(), content="true")
  let bad : Json = { "a": 1 }
  try (@json.from_json(bad) : @sorted_set.SortedSet[Int32]) |> ignore catch {
    e =>
      inspect(
        e,
        content=(
          #|JsonDecodeError((, @sorted_set.from_json: expected array))
        ),
      )
  } noraise {
    _ => fail("expected JsonDecodeError")
  }
}

///|
test "insert keeps the existing equal element" {
  let s : @sorted_set.SortedSet[Keyed] = SortedSet([{ key: 1, payload: 10, }])
  s.insert({ key: 1, payload: 20, })
  @test.assert_eq(s.length(), 1)
  @test.assert_eq(s.iter().map(v => v.payload).to_array(), [10])
  let s2 : @sorted_set.SortedSet[Keyed] = SortedSet([
    { key: 2, payload: 1, },
    { key: 1, payload: 2, },
    { key: 2, payload: 3, },
  ])
  @test.assert_eq(s2.iter().map(v => v.payload).to_array(), [2, 1])
}

///|
test "each: callback removes the current element" {
  // Which elements `each` visits is unspecified (here 3 may be skipped), but
  // the removal takes effect and the set stays consistent.
  let s = @sorted_set.SortedSet([1, 2, 3, 4])
  s.each(k => if k == 2 { s.remove(2) })
  debug_inspect(s.to_array(), content="[1, 3, 4]")
  inspect(s.length(), content="3")
}

///|
test "iter: set cleared mid-iteration" {
  let s = @sorted_set.SortedSet([1, 2, 3])
  let mut n = 0
  for _ in s.iter() {
    n += 1
    s.clear()
  }
  inspect(n >= 1, content="true")
  inspect(s.length(), content="0")
  inspect(s.iter().count(), content="0")
}

///|
priv struct CountedInt {
  value : Int32
  counter : Ref[Int32]
}

///|
impl Eq for CountedInt with fn equal(self, other) {
  self.value == other.value
}

///|
impl Compare for CountedInt with fn compare(self, other) {
  self.counter.val += 1
  self.value.compare(other.value)
}

///|
test "is_subset and is_disjoint edge cases and algebraic laws" {
  let empty : @sorted_set.SortedSet[Int32] = SortedSet([])
  let s1 = @sorted_set.SortedSet([2, 4, 6, 8, 10])
  let s1_dup = @sorted_set.SortedSet([10, 2, 8, 4, 6])
  let sup = @sorted_set.SortedSet([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
  let odds = @sorted_set.SortedSet([1, 3, 5, 7, 9, 11])
  let hi = @sorted_set.SortedSet([20, 21, 22, 23, 24])
  let lo = @sorted_set.SortedSet([-10, -8, -6, -4])

  // Empty & self-alias identities
  inspect(empty.is_subset(empty), content="true")
  inspect(empty.is_subset(s1), content="true")
  inspect(s1.is_subset(empty), content="false")
  inspect(s1.is_subset(s1), content="true")
  inspect(s1.is_subset(s1_dup), content="true")
  inspect(s1_dup.is_subset(s1), content="true")
  inspect(empty.is_disjoint(empty), content="true")
  inspect(empty.is_disjoint(s1), content="true")
  inspect(s1.is_disjoint(empty), content="true")
  inspect(s1.is_disjoint(s1), content="false")
  inspect(s1.is_disjoint(s1_dup), content="false")

  // Subset & superset across left/right/straddling tree pivots
  inspect(s1.is_subset(sup), content="true")
  inspect(sup.is_subset(s1), content="false")
  inspect(lo.is_subset(sup), content="false")
  inspect(hi.is_subset(sup), content="false")
  let miss_left = @sorted_set.SortedSet([0, 2, 4, 6, 8])
  let miss_mid_l = @sorted_set.SortedSet([2, 4, 5, 8, 10])
  let miss_mid_r = @sorted_set.SortedSet([2, 4, 7, 8, 10])
  let miss_right = @sorted_set.SortedSet([2, 4, 6, 8, 12])
  inspect(miss_left.is_subset(s1), content="false")
  inspect(miss_mid_l.is_subset(s1), content="false")
  inspect(miss_mid_r.is_subset(s1), content="false")
  inspect(miss_right.is_subset(s1), content="false")

  // Disjoint across interleaved, non-overlapping, and single-overlap positions
  inspect(s1.is_disjoint(odds), content="true")
  inspect(odds.is_disjoint(s1), content="true")
  inspect(s1.is_disjoint(hi), content="true")
  inspect(hi.is_disjoint(s1), content="true")
  inspect(s1.is_disjoint(lo), content="true")
  inspect(lo.is_disjoint(s1), content="true")
  for hit in [2, 4, 6, 8, 10] {
    let hit_hi = @sorted_set.SortedSet([hit, 13, 15, 17, 19])
    let hit_lo = @sorted_set.SortedSet([-9, -7, -5, -3, hit])
    let hit_mid = @sorted_set.SortedSet([-5, -1, hit, 15, 19])
    inspect(s1.is_disjoint(hit_hi), content="false")
    inspect(hit_hi.is_disjoint(s1), content="false")
    inspect(s1.is_disjoint(hit_lo), content="false")
    inspect(hit_lo.is_disjoint(s1), content="false")
    inspect(s1.is_disjoint(hit_mid), content="false")
    inspect(hit_mid.is_disjoint(s1), content="false")
  }
}

///|
test "is_subset and is_disjoint match reference model across shapes" {
  // Deterministic LCG sweep across varied sizes, densities, and offsets to
  // exercise every left/right/equal branch of subset_{tree,left,right} and
  // disjoint_{tree,left,right}.
  let mut state = 0x12345678U
  let next_int = fn(modulus : Int32) -> Int32 {
    state = state * 1664525U + 1013904223U
    ((state >> 16).reinterpret_as_int() & 0x7FFF) % modulus
  }
  for trial in 0..<80 {
    let len_a = trial % 25
    let len_b = (trial * 7 + 3) % 29
    let mod_v = (trial % 5 + 1) * 8
    let shift_b = (trial % 3 - 1) * 6
    let a : @sorted_set.SortedSet[Int32] = SortedSet([])
    let b : @sorted_set.SortedSet[Int32] = SortedSet([])
    for _ in 0..<len_a {
      a.insert(next_int(mod_v))
    }
    for _ in 0..<len_b {
      b.insert(next_int(mod_v) + shift_b)
    }
    let expect_sub_ab = a.iter().all(x => b.contains(x))
    let expect_sub_ba = b.iter().all(x => a.contains(x))
    let expect_dis = a.iter().all(x => !b.contains(x))
    @test.assert_eq(a.is_subset(b), expect_sub_ab)
    @test.assert_eq(b.is_subset(a), expect_sub_ba)
    @test.assert_eq(a.is_disjoint(b), expect_dis)
    @test.assert_eq(b.is_disjoint(a), expect_dis)
    // Construct genuine subsets by dropping random elements from b.
    let sub_of_b = b.copy()
    for _ in 0..<4 {
      sub_of_b.remove(next_int(mod_v) + shift_b)
    }
    @test.assert_eq(sub_of_b.is_subset(b), true)
    if sub_of_b.length() < b.length() {
      @test.assert_eq(b.is_subset(sub_of_b), false)
    }
  }
}

///|
test "is_subset and is_disjoint fast paths and comparison bounds" {
  let counter : Ref[Int32] = { val: 0, }
  let mk = fn(v : Int32) -> CountedInt { { value: v, counter, } }
  let big = @sorted_set.from_array(Array::makei(512, i => mk(i * 2)))
  let smaller = @sorted_set.from_array(Array::makei(511, i => mk(i * 2)))
  let singleton_miss = @sorted_set.from_array([mk(513)])
  let singleton_hit = @sorted_set.from_array([mk(510)])
  let far_hi = @sorted_set.from_array(Array::makei(512, i => mk(2000 + i * 2)))

  // Self-alias must short-circuit in 0 element comparisons.
  counter.val = 0
  inspect(big.is_subset(big), content="true")
  inspect(counter.val, content="0")
  counter.val = 0
  inspect(big.is_disjoint(big), content="false")
  inspect(counter.val, content="0")

  // Larger self cannot be a subset of smaller src: 0 comparisons.
  counter.val = 0
  inspect(big.is_subset(smaller), content="false")
  inspect(counter.val, content="0")

  // Asymmetric disjoint (2048 vs 15) must orient the smaller tree first in
  // O(|small| log |big|) comparisons regardless of argument order.
  let big2 = @sorted_set.from_array(Array::makei(2048, i => mk(i * 2)))
  let small15 = @sorted_set.from_array(Array::makei(15, i => mk(i * 256 + 1)))
  counter.val = 0
  inspect(big2.is_disjoint(small15), content="true")
  assert_true(counter.val <= 220)
  counter.val = 0
  inspect(small15.is_disjoint(big2), content="true")
  assert_true(counter.val <= 220)
  counter.val = 0
  inspect(big.is_disjoint(singleton_miss), content="true")
  assert_true(counter.val <= 15)
  counter.val = 0
  inspect(singleton_miss.is_disjoint(big), content="true")
  assert_true(counter.val <= 15)
  counter.val = 0
  inspect(big.is_disjoint(singleton_hit), content="false")
  assert_true(counter.val <= 15)

  // Non-overlapping ranges (512 vs 512) prune whole subtrees in O((log N)^2).
  counter.val = 0
  inspect(big.is_disjoint(far_hi), content="true")
  assert_true(counter.val <= 120)
}
