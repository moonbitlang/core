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
#derive(Eq)
priv struct Key {
  id : Int32
  hash_value : Int32
}

///|
impl Hash for Key with fn hash_combine(self, hasher) {
  hasher.combine_int(self.hash_value)
}

///|
impl Hash for Key with fn hash(self) {
  self.hash_value
}

///|
test "default" {
  let m : @set.Set[Int32] = Default::default()
  inspect(m.length(), content="0")
}

///|
test "from_array keeps positional items" {
  let expected = @set.Set(items=[3, 1, 3], capacity=8)
  assert_eq(@set.Set::from_array([3, 1, 3], capacity=8), expected)
  assert_eq(@set.from_array([3, 1, 3]), expected)
}

///|
test "copy empty" {
  let m : @set.Set[Int32] = Set(items=[])
  let copied = m.copy()
  inspect(copied.length(), content="0")
}

///|
test "insert" {
  let m = @set.Set(items=[])
  m.insert("a")
  m.insert("b")
  m.insert("c")
  assert_true(m.contains("a"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_false(m.contains("d"))
}

///|
test "insert remove" {
  let m = @set.Set(items=[])
  m.insert("a")
  m.insert("b")
  m.insert("c")
  if m.remove_and_check("a") {
    m.insert("d")
  }
  assert_true(m.insert_and_check("test"))
  assert_false(m.insert_and_check("test"))
  assert_true(!m.contains("a") && m.contains("d"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_true(m.contains("d"))
}

///|
test "of" {
  let m = @set.Set(items=["a", "b", "c"])
  assert_true(m.contains("a"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_false(m.contains("d"))
}

///|
test "from_array" {
  let arr : ReadOnlyArray[String] = ["a", "b", "c"]
  let m = @set.Set(items=arr)
  assert_true(m.contains("a"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_false(m.contains("d"))
}

///|
test "size" {
  let m = @set.Set(items=[])
  assert_eq(m.length(), 0)
  m.insert("a")
  assert_eq(m.length(), 1)
}

///|
test "is_empty" {
  let m = @set.Set(items=[])
  assert_eq(m.is_empty(), true)
  m.insert("a")
  assert_eq(m.is_empty(), false)
  m.remove("a")
  assert_eq(m.is_empty(), true)
}

///|
test "is_disjoint prefers shorter iteration" {
  let m1 = @set.Set(items=[1, 2, 3, 4])
  let m2 = @set.Set(items=[5])
  inspect(m1.is_disjoint(m2), content="true")
}

///|
test "is_disjoint detects overlap in else branch" {
  let m1 = @set.Set(items=[1, 2, 3, 4])
  let m2 = @set.Set(items=[4])
  inspect(m1.is_disjoint(m2), content="false")
}

///|
test "remove stops on shorter probe" {
  let set : @set.Set[Key] = Set(items=[])
  set.insert({ id: 1, hash_value: 0, })
  set.insert({ id: 2, hash_value: 1, })
  set.remove({ id: 3, hash_value: 0, })
  inspect(set.length(), content="2")
}

///|
test "each" {
  let m = @set.Set(items=["a", "b", "c"])
  let mut sum = ""
  m.each(k => sum += k)
  inspect(sum, content="abc")
}

///|
test "iter" {
  let buf = StringBuilder(capacity=20)
  let map = @set.Set(items=["a", "b", "c"])
  map.iter().each(e => buf <+ "[\{e}]")
  inspect(buf, content="[a][b][c]")
  buf.reset()
  map.iter().take(2).each(e => buf <+ "[\{e}]")
  inspect(buf, content="[a][b]")
}

///|
test "iteri" {
  let m = @set.Set(items=["1", "2", "3"])
  let mut s = ""
  let mut sum = 0
  m.eachi((i, k) => {
    s += k
    sum += i
  })
  inspect(s, content="123")
  inspect(sum, content="3")
}

///|
test "union" {
  let m1 = @set.Set(items=["a", "b", "c"])
  let m2 = @set.Set(items=["b", "c", "d"])
  let m = m1.union(m2)
  assert_eq(m.length(), 4)
  assert_true(m.contains("a"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_true(m.contains("d"))
}

///|
test "intersection" {
  let m1 = @set.Set(items=["a", "b", "c"])
  let m2 = @set.Set(items=["b", "c", "d"])
  let m = m1.intersection(m2)
  assert_eq(m.length(), 2)
  assert_false(m.contains("a"))
  assert_true(m.contains("b"))
  assert_true(m.contains("c"))
  assert_false(m.contains("d"))
}

///|
test "difference" {
  let m1 = @set.Set(items=["a", "b", "c"])
  let m2 = @set.Set(items=["b", "c", "d"])
  let m = m1.difference(m2)
  assert_eq(m.length(), 1)
  assert_true(m.contains("a"))
  assert_false(m.contains("b"))
  assert_false(m.contains("c"))
  assert_false(m.contains("d"))
}

///|
test "symmetric_difference" {
  let m1 = @set.Set(items=["a", "b", "c"])
  let m2 = @set.Set(items=["b", "c", "d"])
  let m = m1.symmetric_difference(m2)
  assert_eq(m.length(), 2)
  assert_true(m.contains("a"))
  assert_false(m.contains("b"))
  assert_false(m.contains("c"))
  assert_true(m.contains("d"))
}

///|
test "array unique via Set" {
  let v = [1, 2, 3, 4, 5, 3, 2, 4, 5]
  let h = @set.Set::from_iter(v.iter())
  let v = [..h]
  @json.json_inspect([..h], content=[1, 2, 3, 4, 5])
  @json.json_inspect(v, content=[1, 2, 3, 4, 5])
}

///|
test "remove_and_shift_back" {
  let m = @set.Set(items=[])
  m.insert("a")
  m.insert("b")
  m.insert("c")
  m.insert("d")
  m.remove("b")
  assert_false(m.contains("b"))
  assert_true(m.contains("a"))
  assert_true(m.contains("c"))
  assert_true(m.contains("d"))
}

///|
test "clear_and_reinsert" {
  let m = @set.Set(items=[])
  m.insert("a")
  m.insert("b")
  m.clear()
  assert_eq(m.length(), 0)
  m.insert("c")
  assert_eq(m.length(), 1)
  assert_true(m.contains("c"))
}

///|
test "from_iter multiple elements iter" {
  debug_inspect(
    @set.Set::from_iter([|1, 2, 3|]),
    content=(
      #|<Set: [1, 2, 3]>
    ),
  )
}

///|
test "from_iter single element iter" {
  debug_inspect(
    @set.Set::from_iter([|1|]),
    content=(
      #|<Set: [1]>
    ),
  )
}

///|
test "from_iter empty iter" {
  let map : @set.Set[Int32] = @set.Set::from_iter([||])
  debug_inspect(
    map,
    content=(
      #|<Set: []>
    ),
  )
}

///|
test "remove item causes break when psl < i" {
  let set = @set.Set(items=[])
  set.insert(1)
  set.insert(11) // This goes to a different bucket due to hash collision
  set.remove(21) // Key doesn't exist, will cause psl < i and break
  assert_eq(set.length(), 2)
}

///|
test "to_array_empty" {
  debug_inspect((Set(items=[]) : @set.Set[Int32]).to_array(), content="[]")
}

///|
test "to_array_non_empty" {
  let set = @set.Set(items=[])
  set.insert(1)
  set.insert(2)
  set.insert(3)
  debug_inspect(set.to_array(), content="[1, 2, 3]")
}

///|
test "equal: different size" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  let set2 = @set.Set(items=[])
  inspect(set1 == set2, content="false")
}

///|
test "equal: different keys" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  let set2 = @set.Set(items=[])
  set2.insert(2)
  inspect(set1 == set2, content="false")
}

///|
test "equal: same sets" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  let set2 = @set.Set(items=[])
  set2.insert(1)
  inspect(set1 == set2, content="true")
}

///|
test "equal: empty sets" {
  let set1 : @set.Set[Int32] = Set(items=[])
  let set2 : @set.Set[Int32] = Set(items=[])
  inspect(set1 == set2, content="true")
}

///|
test "equal: same elements different order" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  set1.insert(2)
  set1.insert(3)
  let set2 = @set.Set(items=[])
  set2.insert(3)
  set2.insert(2)
  set2.insert(1)
  inspect(set1 == set2, content="true")
}

///|
test "equal: subset" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  set1.insert(2)
  set1.insert(3)
  let set2 = @set.Set(items=[])
  set2.insert(1)
  set2.insert(2)
  inspect(set1 == set2, content="false")
  inspect(set2 == set1, content="false")
}

///|
test "equal: large sets" {
  let set1 = @set.Set(items=[])
  let set2 = @set.Set(items=[])
  for i in 0..<100 {
    set1.insert(i)
    set2.insert(i)
  }
  inspect(set1 == set2, content="true")
}

///|
test "equal: large sets with one difference" {
  let set1 = @set.Set(items=[])
  let set2 = @set.Set(items=[])
  for i in 0..<100 {
    set1.insert(i)
    if i != 50 {
      set2.insert(i)
    } else {
      set2.insert(100) // Different element
    }
  }
  inspect(set1 == set2, content="false")
}

///|
test "equal: after removal" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  set1.insert(2)
  set1.insert(3)
  let set2 = @set.Set(items=[])
  set2.insert(1)
  set2.insert(2)
  set2.insert(3)
  set1.remove(2)
  inspect(set1 == set2, content="false")
  set2.remove(2)
  inspect(set1 == set2, content="true")
}

///|
test "equal: after clear" {
  let set1 = @set.Set(items=[])
  set1.insert(1)
  set1.insert(2)
  set1.insert(3)
  let set2 = @set.Set(items=[])
  inspect(set1 == set2, content="false")
  set1.clear()
  inspect(set1 == set2, content="true")
}

///|
test "equal: with string elements" {
  let set1 = @set.Set(items=[])
  set1.insert("apple")
  set1.insert("banana")
  set1.insert("cherry")
  let set2 = @set.Set(items=[])
  set2.insert("apple")
  set2.insert("banana")
  set2.insert("cherry")
  inspect(set1 == set2, content="true")
  set1.remove("banana")
  inspect(set1 == set2, content="false")
}

///|
test "equal: reflexivity" {
  let set = @set.Set(items=[])
  set.insert(1)
  set.insert(2)
  set.insert(3)
  inspect(set == set, content="true")
}

///|
test "remove_and_check when key not found in empty slot" {
  // Try to remove from empty set
  inspect(@set.Set(items=[]).remove_and_check(1), content="false")
}

///|
test "trigger grow" {
  let set = @set.Set(items=[], capacity=2)
  for i in 0..<10 {
    assert_true(set.insert_and_check(i))
  }
  debug_inspect(
    set,
    content=(
      #|<Set: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]>
    ),
  )
}

///|
test "grow rehashes collision cluster in insertion order" {
  let set : @set.Set[Key] = Set(items=[], capacity=2)
  for i in 0..<12 {
    set.insert({ id: i, hash_value: i % 4, })
  }
  inspect(set.length(), content="12")
  for i in 0..<12 {
    assert_true(set.contains({ id: i, hash_value: i % 4, }))
  }
  set.remove({ id: 5, hash_value: 1, })
  assert_false(set.contains({ id: 5, hash_value: 1, }))
  set.insert({ id: 12, hash_value: 0, })
  let mut ids = ""
  set.each(key => ids += "\{key.id},")
  inspect(ids, content="0,1,2,3,4,6,7,8,9,10,11,12,")
}

///|
test "is_disjoint" {
  let set1 = @set.Set(items=["a", "b"])
  let set2 = @set.Set(items=["c", "d"])
  let set3 = @set.Set(items=["b", "c"])
  inspect(set1.is_disjoint(set2), content="true")
  inspect(set1.is_disjoint(set3), content="false")
}

///|
test "is_subset" {
  let set1 = @set.Set(items=["a", "b"])
  let set2 = @set.Set(items=["a", "b", "c"])
  let set3 = @set.Set(items=["a", "d"])
  inspect(set1.is_subset(set2), content="true")
  inspect(set1.is_subset(set3), content="false")
  inspect(set2.is_subset(set1), content="false")
}

///|
test "is_superset" {
  let set1 = @set.Set(items=["a", "b", "c"])
  let set2 = @set.Set(items=["a", "b"])
  let set3 = @set.Set(items=["a", "d"])
  inspect(set1.is_superset(set2), content="true")
  inspect(set1.is_superset(set3), content="false")
  inspect(set2.is_superset(set1), content="false")
}

///|
test "bitwise_operations" {
  let set1 = @set.Set(items=["a", "b", "c"])
  let set2 = @set.Set(items=["b", "c", "d"])

  // Intersection (&)
  let intersection = set1 & set2
  inspect(intersection.length(), content="2")
  inspect(intersection.contains("b"), content="true")
  inspect(intersection.contains("c"), content="true")

  // Union (|)
  let union = set1 | set2
  inspect(union.length(), content="4")
  inspect(union.contains("a"), content="true")
  inspect(union.contains("d"), content="true")

  // Difference (-)
  let diff = set1 - set2
  inspect(diff.length(), content="1")
  inspect(diff.contains("a"), content="true")

  // Symmetric difference (^)
  let sym_diff = set1 ^ set2
  inspect(sym_diff.length(), content="2")
  inspect(sym_diff.contains("a"), content="true")
  inspect(sym_diff.contains("d"), content="true")
}

///|
/// A set with colliding hashes and some elements already removed.
fn filter_fixture() -> @set.Set[Int32] {
  let s : @set.Set[Int32] = Set(items=[], capacity=2)
  for i in 0..<200 {
    s.insert(i * 64)
  }
  for i in 0..<200 {
    if i % 7 == 0 {
      s.remove(i * 64)
    }
  }
  s
}

///|
test "filter keeps order and lookups after removals and collisions" {
  let s = filter_fixture()
  let kept = s.filter(k => k % 3 == 0)
  for i in 0..<200 {
    assert_eq(kept.contains(i * 64), i % 7 != 0 && i * 64 % 3 == 0)
  }
  assert_eq(kept.to_array(), [ for k in s if k % 3 == 0 => k ])
  // The result is an independent, growable set.
  kept.insert(-1)
  assert_true(kept.contains(-1))
  assert_false(s.contains(-1))
  assert_eq(kept.to_array().last(), Some(-1))
}

///|
test "filter propagates errors" {
  let s = @set.Set(items=["a", "b"])
  let raised = try {
    ignore(s.filter(k => if k == "b" { raise Failure("no") } else { true }))
    false
  } catch {
    _ => true
  }
  assert_true(raised)
}

///|
test "retain matches filter, keeps order, and leaves a usable set" {
  let predicates : Array[(Int32) -> Bool] = [
    k => k % 3 == 0,
    _ => true,
    _ => false,
    k => k != 64, // the first element
    k => k != 199 * 64, // the last element
    k => k % 128 != 64, // every other element
    k => k > 100 * 64, // a leading run
    k => k < 100 * 64, // a trailing run
  ]
  for keep in predicates {
    let s = filter_fixture()
    let expected = s.filter(keep).to_array()
    s.retain(keep)
    assert_eq(s.to_array(), expected)
    assert_eq(s.length(), expected.length())
    for i in 0..<200 {
      assert_eq(s.contains(i * 64), expected.contains(i * 64))
    }
    // The linked list stays consistent for later edits.
    s.insert(-1)
    s.remove(-1)
    s.insert(-2)
    assert_eq(s.to_array(), [..expected, -2])
  }
}

///|
test "from_json round-trips whatever to_json produced, in order" {
  for set in (@quickcheck.samples(50) : Array[@set.Set[Int32]]) {
    let restored : @set.Set[Int32] = @json.from_json(@json.to_json(set))
    assert_eq(restored.to_array(), set.to_array())
  }
}

///|
test "from_json rejects a non-array" {
  let bad : Json = { "a": 1 }
  try (@json.from_json(bad) : @set.Set[Int32]) catch {
    err =>
      inspect(
        err,
        content="JsonDecodeError((, @set.from_json: expected array))",
      )
  } noraise {
    _ => fail("expected JsonDecodeError")
  }
}

///|
test "from_json reports the index of the element that failed" {
  let bad : Json = [1, "two", 3]
  try (@json.from_json(bad) : @set.Set[Int32]) catch {
    err =>
      inspect(
        err,
        content="JsonDecodeError((/1, Int::from_json: expected number))",
      )
  } noraise {
    _ => fail("expected JsonDecodeError")
  }
}

///|
test "union_in_place matches union, in order, and leaves other unchanged" {
  // `self` starts small, so absorbing `other` forces several grows.
  let cases : Array[(Array[Int32], Array[Int32])] = [
    ([3, 1], [2, 3, 4]),
    ([], [1, 2]),
    ([1, 2], []),
    ([], []),
    ([ for i in 0..<10 => i * 64 ], [ for i in 5..<300 => i * 64 ]),
  ]
  for case in cases {
    let (a, b) = case
    let expected = @set.Set(items=a).union(Set(items=b)).to_array()
    let s = @set.Set(items=a)
    let other = @set.Set(items=b)
    s.union_in_place(other)
    assert_eq(s.to_array(), expected)
    assert_eq(s.length(), expected.length())
    for x in expected {
      assert_true(s.contains(x))
    }
    assert_eq(other.to_array(), b)
    // Still usable afterwards.
    s.insert(-1)
    s.remove(-1)
    assert_eq(s.to_array(), expected)
  }
}

///|
test "each: callback adds and removes elements" {
  // Which elements `each` visits is unspecified, but the set stays consistent.
  let s = @set.Set(items=[1, 2, 3, 4])
  let mut done = false
  s.each(k => {
    if k == 2 && !done {
      done = true
      s.remove(2)
      s.remove(3)
      for i in 100..<164 {
        s.insert(i)
      }
    }
  })
  inspect(s.length(), content="66")
  inspect(s.iter().count(), content="66")
  inspect(s.contains(3), content="false")
}

///|
test "iter: set cleared mid-iteration" {
  let s = @set.Set(items=[1, 2, 3])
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
test "retain: callback removes another element" {
  let s = @set.Set(items=[1, 2, 3, 4])
  s.retain(k => {
    if k == 1 {
      s.remove(3)
    }
    k != 2
  })
  inspect(s.iter().count() == s.length(), content="true")
  inspect(s.contains(2), content="false")
  inspect(s.contains(3), content="false")
}

///|
test "panic Set constructor negative capacity" {
  let _ : @set.Set[Int32] = Set(items=[], capacity=-1)
}
