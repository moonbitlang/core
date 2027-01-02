// Copyright 2027 International Digital Economy Academy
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
test "HAMT::size" {
  for i = 0, map = @hashmap.empty(); i < 20; i = i + 1, map = map.insert(i, i) {
    assert_eq(map.length(), i)
  } nobreak {
    assert_eq(map.insert(0, 0).length(), 20)
  }
}

///|
test "HAMT" {
  let map = for i = 0, map = @hashmap.empty() {
    match (i, map) {
      (100, map) => break map
      (i, map) => continue i + 1, map.insert(i, i)
    }
  }
  for i in 0..<100 {
    @test.assert_eq((i, map.get(i)), (i, Some(i)))
  }
  debug_inspect((100, map.get(100)), content="(100, None)")
  let map = map.insert(100, 100)
  debug_inspect((100, map.get(100)), content="(100, Some(100))")
  // test for replacement
  let map = for i = 0, map = map {
    match (i, map) {
      (100, map) => break map
      (i, map) => continue i + 2, map.insert(i, i + 1)
    }
  }
  for i = 0; i < 100; i = i + 2 {
    @test.assert_eq((i, map.get(i)), (i, Some(i + 1)))
    @test.assert_eq((i + 1, map.get(i + 1)), (i + 1, Some(i + 1)))
  }
}

///|
test "HAMT::get" {
  let map = for i = 0, map = @hashmap.empty() {
    match (i, map) {
      (100, map) => break map
      (i, map) => continue i + 1, map.insert(i, i)
    }
  }
  for i in 0..<100 {
    @debug.assert_eq((i, map[i]), (i, i))
  }
}

///|
#panic
test "HAMT::get (panic)" {
  let map = @hashmap.empty()
  map[0]
}

///|
test "HAMT::remove" {
  let map = for i = 0, map = @hashmap.empty() {
    match (i, map) {
      (100, map) => break map
      (i, map) => continue i + 1, map.insert(i, i)
    }
  }
  for i in 0..<100 {
    @test.assert_eq((i, map.get(i)), (i, Some(i)))
  }
  let map = for i = 0, map = map {
    match (i, map) {
      (100, map) => break map.remove(100) // test for removing non-existing element
      (i, map) => continue i + 2, map.remove(i)
    }
  }
  for i = 0; i < 100; i = i + 2 {
    @test.assert_eq(map.get(i), None)
    @test.assert_eq(map.get(i + 1), Some(i + 1))
  }
}

///|
test "keys" {
  let m = @hashmap.HashMap([(1, "one"), (2, "two")])
  let keys = () => m.keys()
  inspect(keys().contains(1), content="true")
  inspect(keys().contains(2), content="true")
  inspect(keys().contains(3), content="false")
}

///|
test "HAMT::values" {
  let m = @hashmap.HashMap([(1, "one"), (2, "two")])
  let values = () => m.values()
  inspect(values().contains("one"), content="true")
  inspect(values().contains("two"), content="true")
  inspect(values().contains("three"), content="false")
}

///|
test "HAMT::iter" {
  let data = @hashmap.HashMap([
    (0, "a"),
    (2, "b"),
    (3, "d"),
    (5, "e"),
    (11111, "f"),
  ])
  let array = data.iter().collect()
  array.sort()
  debug_inspect(
    array,
    content=(
      #|[(0, "a"), (2, "b"), (3, "d"), (5, "e"), (11111, "f")]
    ),
  )
}

///|
test "HAMT::iter2" {
  let data = @hashmap.HashMap([
    (0, "a"),
    (2, "b"),
    (3, "d"),
    (5, "e"),
    (11111, "f"),
  ])
  let array = data.iter2().to_array()
  array.sort()
  debug_inspect(
    array,
    content=(
      #|[(0, "a"), (2, "b"), (3, "d"), (5, "e"), (11111, "f")]
    ),
  )
}

///|
test "HAMT::iter2 with early break" {
  let data = @hashmap.HashMap([(1, "a"), (2, "b"), (3, "c")])
  let count = for _k, _v in data.iter2(); count = 0 {
    let count = count + 1
    if count == 2 {
      break count
    }
    continue count
  } nobreak {
    count
  }
  assert_eq(count, 2)
}

///|
test "HAMT::from_iter" {
  let iter = [|(1, "one"), (2, "two"), (3, "three")|]
  let map = @hashmap.from_iter(iter)
  @test.assert_eq(map.get(1), Some("one"))
  @test.assert_eq(map.get(2), Some("two"))
  @test.assert_eq(map.get(3), Some("three"))
}

///|
test "HAMT::from_iter empty" {
  let map : @hashmap.HashMap[Int32, Int32] = @hashmap.from_iter([||])
  assert_eq(map.length(), 0)
}

///|
fn rebuild_from_iter_by_add(
  data : Array[(Int32, Int32)],
) -> @hashmap.HashMap[Int32, Int32] {
  for kv in data; map = @hashmap.empty() {
    continue map.insert(kv.0, kv.1)
  } nobreak {
    map
  }
}

///|
test "HAMT::from_array matches forward insert with duplicates" {
  let data = Array::makei(256, i => ((i * 1103515245 + 12345) & 63, i))
  @test.assert_eq(@hashmap.HashMap(data), rebuild_from_iter_by_add(data))
}

///|
test "HAMT::from_iter matches forward insert with duplicates" {
  let data = Array::makei(256, i => ((i * 1103515245 + 12345) & 63, i))
  @test.assert_eq(
    @hashmap.from_iter(data.iter()),
    rebuild_from_iter_by_add(data),
  )
}

///|
test "HAMT::from_array duplicate keeps last value" {
  let map = @hashmap.HashMap([(1, "first"), (1, "second")])
  @test.assert_eq(map.get(1), Some("second"))
}

///|
test "HAMT bulk from_array and from_iter agree on last value" {
  // Large enough to take the bulk-build path rather than repeated `insert`.
  let data = Array::makei(100, i => (i % 50, i))
  let from_array = @hashmap.HashMap(data)
  let from_iter = @hashmap.from_iter(data.iter())
  @test.assert_eq(from_array.get(0), Some(50))
  @test.assert_eq(from_iter.get(0), Some(50))
  @test.assert_eq(from_array, from_iter)
}

///|
test "HAMT::from_iter duplicate keeps last value" {
  let map = @hashmap.from_iter([|(1, "first"), (1, "second")|])
  @test.assert_eq(map.get(1), Some("second"))
}

///|
#warnings("-deprecated")
test "HAMT::to_string" {
  let map = @hashmap.empty()
    .insert(1, 1)
    .insert(3, 3)
    .insert(0x0f_ff_ff_ff, 0x0f_ff_ff_ff)
    .insert(42, 42)
  let array = map.to_array()
  assert_eq(map.to_string(), "@immut/hashmap.from_array(\{array})")
}

///|
test "HAMT::from_array" {
  let map = @hashmap.HashMap([(1, "1"), (2, "2"), (42, "42")])
  debug_inspect((1, map.get(1)), content="(1, Some(\"1\"))")
  debug_inspect((2, map.get(2)), content="(2, Some(\"2\"))")
  debug_inspect((42, map.get(42)), content="(42, Some(\"42\"))")
  debug_inspect((43, map.get(43)), content="(43, None)")
}

///|
test "to_array" {
  let m = @hashmap.HashMap([(1, "one"), (2, "two")])
  let arr = m.to_array()
  inspect(arr.length(), content="2")
  assert_eq(arr.contains((1, "one")), true)
  assert_eq(arr.contains((2, "two")), true)
  assert_eq(arr.contains((3, "three")), false)
}

///|
test "HAMT::iter on empty map" {
  let map : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  let iter = map.iter()
  @test.assert_eq(iter.next(), None)
}

///|
test "HAMT::iter on collision map" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let iter = map.iter()
  let results = []
  while iter.next() is Some(pair) {
    results.push(pair)
  }
  assert_eq(results.length(), 2)
}

///|
test "HAMT::iter on branch map" {
  let map = @hashmap.HashMap([(1, 10), (2, 20), (3, 30), (4, 40)])
  let iter = map.iter()
  let mut count = 0
  while iter.next() is Some(_) {
    count += 1
  }
  assert_eq(count, 4)
}

///|
test "eq for boundary cases" {
  // Test with empty maps
  let empty_map1 : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  let empty_map2 : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  inspect(empty_map1 == empty_map2, content="true")

  // Test with one empty map and one non-empty map
  let non_empty_map : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1)])
  inspect(empty_map1 == non_empty_map, content="false")
  inspect(non_empty_map == empty_map1, content="false")

  // Test with maps of different sizes
  let larger_map : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (2, 2)])
  inspect(non_empty_map == larger_map, content="false")
}

///|
test "eq for random cases" {
  // Test with maps containing different keys
  let map1 : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (2, 2)])
  let map2 : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (3, 3)])
  inspect(map1 == map2, content="false")

  // Test with maps containing same keys but different values
  let map3 : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (2, 3)])
  inspect(map1 == map3, content="false")

  // Test with maps containing same keys and values but in different order
  let map4 : @hashmap.HashMap[Int32, Int32] = HashMap([(2, 2), (1, 1)])
  inspect(map1 == map4, content="true")

  // Test with maps containing same keys and values but with different hash collisions
  let map5 : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (11, 11)])
  let map6 : @hashmap.HashMap[Int32, Int32] = HashMap([(1, 1), (11, 11)])
  inspect(map5 == map6, content="true")

  // Test with maps containing same keys and values but with different hash collisions and different order
  let map7 : @hashmap.HashMap[Int32, Int32] = HashMap([(11, 11), (1, 1)])
  inspect(map5 == map7, content="true")
}

///|
test "eq for random cases with different types" {
  // Test with maps containing different types
  let map8 : @hashmap.HashMap[String, Int32] = HashMap([("one", 1), ("two", 2)])
  let map9 : @hashmap.HashMap[String, Int32] = HashMap([("one", 1), ("two", 2)])
  inspect(map8 == map9, content="true")

  // Test with maps containing same keys but different values of different types
  let map10 : @hashmap.HashMap[String, Int32] = HashMap([("one", 1), ("two", 3)])
  inspect(map8 == map10, content="false")

  // Test with maps containing different keys of different types
  let map11 : @hashmap.HashMap[String, Int32] = HashMap([
    ("one", 1),
    ("three", 3),
  ])
  inspect(map8 == map11, content="false")
}

///|
test "hash" {
  let map1 = @hashmap.HashMap([("one", 1), ("two", 2)])
  let map2 = @hashmap.HashMap([("one", 1), ("two", 2)])
  inspect(Hash::hash(map1) == Hash::hash(map2), content="true")
  let map3 = @hashmap.HashMap([("two", 2), ("one", 1)])
  inspect(Hash::hash(map1) == Hash::hash(map3), content="true")
  let map4 = @hashmap.HashMap([("one", 1), ("two", 2), ("three", 3)])
  inspect(Hash::hash(map1) == Hash::hash(map4), content="false")
}

///|
test "remove non-existent key with hash collision" {
  let map = @hashmap.HashMap([("a", 1)])
  let new_map = map.remove("b")
  inspect(new_map.length(), content="1")
}

///|
test "remove all keys from collision bucket" {
  let map = @hashmap.HashMap([("a", 1), ("b", 2)])
  let map1 = map.remove("a")
  let map2 = map1.remove("b")
  inspect(map2.length(), content="0")
}

///|
test "merge 2 hashmaps, choose the right hand side" {
  let map1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let map2 = @hashmap.HashMap([(1, 10), (2, 20), (4, 40)])
  let map3 = map1.merge(map2)
  let map4 = @hashmap.HashMap([(1, 10), (2, 20), (3, 3), (4, 40)])
  inspect(map3 == map4, content="true")
}

///|
test "merge 2 hashmaps, without conflict" {
  let map1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let map2 = @hashmap.HashMap([(4, 4), (5, 5), (6, 6)])
  let map3 = map1.merge(map2)
  let map4 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3), (4, 4), (5, 5), (6, 6)])
  inspect(map3 == map4, content="true")
}

///|
test "HAMT::contains" {
  let map = @hashmap.HashMap([(1, "one")])
  inspect(map.contains(1), content="true")
  inspect(map.contains(2), content="false")
  let map2 = map.insert(2, "two")
  inspect(map2.contains(2), content="true")
  let map3 = map.remove(2)
  inspect(map3.contains(2), content="false")
}

///|
test "filter with simple predicate" {
  let map = @hashmap.HashMap([(1, 1), (2, 2), (3, 3), (4, 4)])
  let only_even = map.filter((_, v) => v % 2 == 0)
  inspect(only_even.contains(1), content="false")
  inspect(only_even.contains(2), content="true")
  inspect(only_even.contains(3), content="false")
  inspect(only_even.contains(4), content="true")
}

///|
test "filter with all elements matching" {
  let map = @hashmap.HashMap([(1, 1), (2, 2)])
  let filtered = map.filter((_, v) => v > 0)
  inspect(filtered.contains(1), content="true")
  inspect(filtered.contains(2), content="true")
}

///|
test "filter with no elements matching" {
  let map = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let filtered = map.filter((_, v) => v > 10)
  @test.assert_eq(filtered.get(1), None)
  @test.assert_eq(filtered.get(2), None)
  @test.assert_eq(filtered.get(3), None)
  inspect(filtered.length(), content="0")
}

///|
test "filter with collision" {
  let map = @hashmap.HashMap([(1, 10), (2, 20)]).insert(1, 30)
  let filtered = map.filter((_, v) => v == 30)
  @test.assert_eq(filtered.get(1), Some(30))
  @test.assert_eq(filtered.get(2), None)
}

///|
test "filter with branch nodes" {
  let map = for i = 0, map = @hashmap.empty() {
    match (i, map) {
      (10, map) => break map
      (i, map) => continue i + 1, map.insert(i, i * 10)
    }
  }
  let filtered = map.filter((_, v) => v % 20 == 0)
  for i in 0..<10 {
    if i * 10 % 20 == 0 {
      @test.assert_eq(filtered.get(i), Some(i * 10))
    } else {
      @test.assert_eq(filtered.get(i), None)
    }
  }
}

///|
test "HAMT::fold_with_key" {
  let map = @hashmap.HashMap([(1, "a"), (2, "b")])
  let result = map.fold(init="", (acc, k, v) => acc + "\{k}:\{v}, ")
  // order of elements is not guaranteed, so we check for substrings
  inspect(result.contains("1:a"), content="true")
  inspect(result.contains("2:b"), content="true")
}

///|
test "HAMT::fold" {
  let map = @hashmap.HashMap([(1, 10), (2, 20), (3, 30)])
  let result = map.fold(init=0, (acc, _, v) => acc + v)
  inspect(result, content="60")
}

///|
test "HAMT::map" {
  let map = @hashmap.HashMap([(1, 10), (2, 20)])
  let mapped = map.map((_, v) => v * 2)
  @test.assert_eq(mapped.get(1), Some(20))
  @test.assert_eq(mapped.get(2), Some(40))
  @test.assert_eq(mapped.get(3), None)
}

///|
test "HAMT::map with overflow" {
  let max = 2147483647 // Int.max_value
  let map = @hashmap.HashMap([(1, max)])
  let mapped = map.map((_, v) => v + 1)
  @test.assert_eq(mapped.get(1), Some(-2147483648))
}

///|
test "HAMT::map_with_key empty" {
  let map : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  let mapped = map.map((_k, v) => v)
  inspect(mapped.length(), content="0")
}

///|
test "HAMT::map_with_key leaf" {
  let map = @hashmap.singleton(42, 100) // Leaf
  let mapped = map.map((k, v) => k + v)
  @test.assert_eq(mapped.get(42), Some(142))
  inspect(mapped.length(), content="1")
}

///|
test "HAMT::map_with_key collision" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)]) // Collision
  let mapped = map.map((k, v) => k.0 + ":" + v.to_string())
  @test.assert_eq(mapped.get(MyString("a")), Some("a:1"))
  @test.assert_eq(mapped.get(MyString("b")), Some("b:2"))
  @test.assert_eq(mapped.get(MyString("c")), None)
}

///|
test "HAMT::map_with_key branch" {
  let map = for i = 0, map = @hashmap.empty() {
    match (i, map) {
      (10, map) => break map
      (i, map) => continue i + 1, map.insert(i, i * 10)
    }
  } // Branch
  let mapped = map.map((k, v) => k * 100 + v)
  for i in 0..<10 {
    @test.assert_eq(mapped.get(i), Some(i * 100 + i * 10))
  }
  @test.assert_eq(mapped.get(100), None)
}

///|
test "HAMT::singleton" {
  let map = @hashmap.singleton(1, "one")
  inspect(map.length(), content="1")
  @test.assert_eq(map.get(1), Some("one"))
  @test.assert_eq(map.get(2), None)
}

///|
struct MyString(String)

///|
impl Hash for MyString with fn hash_combine(_self, hasher) {
  hasher.combine(1)
}

///|
impl Eq for MyString with fn equal(self, other) {
  self.0 == other.0
}

///|
struct SegKey(Int32, Int32)

///|
impl Hash for SegKey with fn hash(self) {
  let SegKey(_, hash) = self
  hash
}

///|
impl Hash for SegKey with fn hash_combine(self, hasher) {
  let SegKey(_, hash) = self
  hasher.combine_int(hash)
}

///|
impl Eq for SegKey with fn equal(self, other) {
  self.0 == other.0
}

///|
test "add_with_hash collision" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  @test.assert_eq(map.get(MyString("a")), Some(1))
  @test.assert_eq(map.get(MyString("b")), Some(2))
  @test.assert_eq(map.get(MyString("c")), None)
  let map = map.insert(MyString("c"), 3)
  @test.assert_eq(map.get(MyString("c")), Some(3))
}

///|
test "HAMT join_2 last segment split" {
  let k1 = SegKey(1, 0)
  let k2 = SegKey(2, 1 << 25)
  let map = @hashmap.empty().insert(k1, "a").insert(k2, "b")
  debug_inspect(map.get(k1), content="Some(\"a\")")
  debug_inspect(map.get(k2), content="Some(\"b\")")
}

///|
test "HAMT leaf bucket updates" {
  let map = @hashmap.empty()
    .insert(MyString("a"), 1)
    .insert(MyString("b"), 2)
    .insert(MyString("c"), 3)
  let map = map.insert(MyString("c"), 30)
  debug_inspect(map.get(MyString("c")), content="Some(30)")
  let map = map.insert(MyString("a"), 10)
  debug_inspect(map.get(MyString("a")), content="Some(10)")
}

///|
test "empty filtering" {
  let map : @hashmap.HashMap[Int32, Int32] = HashMap([])
  let _filtered = map.filter((_, v) => v > 2)
  inspect(map.length(), content="0")
}

///|
test "filter with collision - all removed" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let filtered = map.filter((_, v) => v > 2)
  inspect(filtered.length(), content="0")
}

///|
test "filter with collision - one left" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let filtered = map.filter((_, v) => v == 1)
  inspect(filtered.length(), content="1")
}

///|
test "filter with collision - more than one left" {
  let map = @hashmap.HashMap([
    (MyString("a"), 1),
    (MyString("b"), 2),
    (MyString("c"), 3),
  ])
  let filtered = map.filter((_, v) => v > 1)
  inspect(filtered.length(), content="2")
}

///|
test "HAMT::fold_with_key on empty" {
  let map : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  let result = map.fold(init=0, (acc, _k, _v) => acc + 1)
  inspect(result, content="0")
}

///|
test "HAMT::fold_with_key on collision" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let result = map.fold(init=0, (acc, _k, v) => acc + v)
  inspect(result, content="3")
}

///|
test "HAMT::remove_with_hash collision" {
  let map = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let map1 = map.remove(MyString("c"))
  inspect(map1.length(), content="2")
  let map2 = map.remove(MyString("a"))
  @test.assert_eq(map2.get(MyString("a")), None)
  @test.assert_eq(map2.get(MyString("b")), Some(2))
  inspect(map2.length(), content="1")
  let map3 = map2.remove(MyString("b"))
  inspect(map3.length(), content="0")
}

///|
test "HAMT::remove from empty map" {
  let map : @hashmap.HashMap[Int32, Int32] = @hashmap.empty()
  let map2 = map.remove(42)
  assert_eq(map2.length(), 0)
}

///|
test "HAMT::remove from collision bucket non-primary key" {
  let map = @hashmap.HashMap([
    (MyString("a"), 1),
    (MyString("b"), 2),
    (MyString("c"), 3),
  ])
  let map2 = map.remove(MyString("b"))
  @test.assert_eq(map2.get(MyString("a")), Some(1))
  @test.assert_eq(map2.get(MyString("b")), None)
  @test.assert_eq(map2.get(MyString("c")), Some(3))
  assert_eq(map2.length(), 2)
}

///|
test "HAMT::merge with empty" {
  let m1 = @hashmap.HashMap([(1, 1)])
  let m2 = @hashmap.empty()
  @debug.assert_eq(m1.merge(m2), m1)
  @debug.assert_eq(m2.merge(m1), m1)
}

///|
test "HAMT::merge with leaf" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.singleton(3, 3)
  let m3 = @hashmap.singleton(2, 20)
  @test.assert_eq(m1.merge(m2).get(3), Some(3))
  @test.assert_eq(m1.merge(m3).get(2), Some(20))
  @test.assert_eq(m3.merge(m1).get(2), Some(2))
}

///|
test "HAMT::merge with branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(4, 4), (5, 5), (6, 6)])
  let u = m1.merge(m2)
  for i in 1..<=6 {
    inspect(u.contains(i), content="true")
  }
}

///|
test "HAMT::merge with collision" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("b"), 20), (MyString("c"), 3)])
  let u = m1.merge(m2)
  @test.assert_eq(u.get(MyString("a")), Some(1))
  @test.assert_eq(u.get(MyString("b")), Some(20))
  @test.assert_eq(u.get(MyString("c")), Some(3))
}

///|
test "HAMT::merge collision all keys in second" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([
    (MyString("a"), 10),
    (MyString("b"), 20),
    (MyString("c"), 3),
  ])
  let u = m1.merge(m2)
  @test.assert_eq(u.get(MyString("a")), Some(10))
  @test.assert_eq(u.get(MyString("b")), Some(20))
  @test.assert_eq(u.get(MyString("c")), Some(3))
  assert_eq(u.length(), 3)
}

///|
test "HAMT::merge all cases" {
  let empty = @hashmap.empty()
  let leaf = @hashmap.singleton(1, 1)
  let branch = @hashmap.HashMap([(1, 1), (2, 2)])
  let collision = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  @test.assert_eq(empty.merge(leaf).get(1), Some(1))
  @test.assert_eq(leaf.merge(branch).get(2), Some(2))
  let u1 = branch.merge(branch)
  @test.assert_eq(u1.get(1), Some(1))
  @test.assert_eq(u1.get(2), Some(2))
  let collision2 = @hashmap.HashMap([(MyString("b"), 20), (MyString("c"), 3)])
  let u2 = collision.merge(collision2)
  @test.assert_eq(u2.get(MyString("a")), Some(1))
  @test.assert_eq(u2.get(MyString("b")), Some(20))
  @test.assert_eq(u2.get(MyString("c")), Some(3))
}

///|
test "HAMT::merge leaf to non-overlapping map" {
  let leaf = @hashmap.singleton(42, 100)
  let other = @hashmap.HashMap([(1, 1), (2, 2)])
  let u = leaf.merge(other)
  @test.assert_eq(u.get(42), Some(100))
  @test.assert_eq(u.get(1), Some(1))
  @test.assert_eq(u.get(2), Some(2))
}

///|
test "HAMT::intersection with empty" {
  let m1 = @hashmap.HashMap([(1, 1)])
  let m2 = @hashmap.empty()
  assert_eq(m1.intersection(m2).length(), 0)
  assert_eq(m2.intersection(m1).length(), 0)
}

///|
test "HAMT::intersection with leaf" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.singleton(2, 2)
  let m3 = @hashmap.singleton(3, 3)
  @test.assert_eq(m1.intersection(m2).get(2), Some(2))
  @test.assert_eq(m1.intersection(m3).get(3), None)
  @test.assert_eq(m2.intersection(m1).get(2), Some(2))
}

///|
test "HAMT::intersection with branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(2, 2), (3, 30), (4, 4)])
  let inter = m1.intersection(m2)
  @test.assert_eq(inter.get(1), None)
  @test.assert_eq(inter.get(2), Some(2))
  @test.assert_eq(inter.get(3), Some(30))
  @test.assert_eq(inter.get(4), None)
}

///|
test "HAMT::intersection singleton with non-overlapping branch" {
  let m1 = @hashmap.singleton(10, 100)
  let m2 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let inter = m1.intersection(m2)
  assert_eq(inter.length(), 0)
  @test.assert_eq(inter.get(10), None)
}

///|
test "HAMT::intersection branch with non-overlapping branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.HashMap([(3, 3), (4, 4)])
  let inter = m1.intersection(m2)
  assert_eq(inter.length(), 0)
}

///|
test "HAMT::intersection branch to single flat" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (100, 100)])
  let m2 = @hashmap.HashMap([(1, 10), (3, 3), (200, 200)])
  let inter = m1.intersection(m2)
  assert_eq(inter.length(), 1)
  @test.assert_eq(inter.get(1), Some(10))
  @test.assert_eq(inter.get(2), None)
  @test.assert_eq(inter.get(3), None)
}

///|
test "HAMT::intersection with collision" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("b"), 20), (MyString("c"), 3)])
  let inter = m1.intersection(m2)
  @test.assert_eq(inter.get(MyString("a")), None)
  @test.assert_eq(inter.get(MyString("b")), Some(20))
  @test.assert_eq(inter.get(MyString("c")), None)
}

///|
test "HAMT::intersection with collision no overlap" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("c"), 3), (MyString("d"), 4)])
  let inter = m1.intersection(m2)
  assert_eq(inter.length(), 0)
}

///|
test "HAMT::intersection_with with empty" {
  let m1 = @hashmap.HashMap([(1, 1)])
  let m2 = @hashmap.empty()
  assert_eq(m1.intersection_with(m2, (_k, v1, v2) => v1 + v2).length(), 0)
  assert_eq(m2.intersection_with(m1, (_k, v1, v2) => v1 + v2).length(), 0)
}

///|
test "HAMT::intersection_with with leaf" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.singleton(2, 20)
  let m3 = @hashmap.singleton(3, 30)
  @test.assert_eq(
    m1.intersection_with(m2, (_k, v1, v2) => v1 + v2).get(2),
    Some(22),
  )
  @test.assert_eq(
    m1.intersection_with(m3, (_k, v1, v2) => v1 + v2).get(3),
    None,
  )
  @test.assert_eq(
    m2.intersection_with(m1, (_k, v1, v2) => v1 + v2).get(2),
    Some(22),
  )
}

///|
test "HAMT::intersection_with with branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(2, 20), (3, 30), (4, 4)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 * v2)
  @test.assert_eq(inter.get(1), None)
  @test.assert_eq(inter.get(2), Some(40))
  @test.assert_eq(inter.get(3), Some(90))
  @test.assert_eq(inter.get(4), None)
}

///|
test "HAMT::intersection_with singleton with non-overlapping branch" {
  let m1 = @hashmap.singleton(10, 100)
  let m2 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 + v2)
  assert_eq(inter.length(), 0)
}

///|
test "HAMT::intersection_with branch returns single element" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(2, 20), (4, 4)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(inter.get(1), None)
  @test.assert_eq(inter.get(2), Some(22))
  @test.assert_eq(inter.get(3), None)
  @test.assert_eq(inter.get(4), None)
}

///|
test "HAMT::intersection_with branch to single flat" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (100, 100)])
  let m2 = @hashmap.HashMap([(1, 10), (3, 3), (200, 200)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 * v2)
  assert_eq(inter.length(), 1)
  @test.assert_eq(inter.get(1), Some(10))
}

///|
test "HAMT::intersection_with with collision" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("a"), 10), (MyString("c"), 3)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(inter.get(MyString("a")), Some(11))
  @test.assert_eq(inter.get(MyString("b")), None)
  @test.assert_eq(inter.get(MyString("c")), None)
}

///|
test "HAMT::intersection_with collision no overlap" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("c"), 3), (MyString("d"), 4)])
  let inter = m1.intersection_with(m2, (_k, v1, v2) => v1 + v2)
  assert_eq(inter.length(), 0)
}

///|
test "HAMT::difference with empty" {
  let m1 = @hashmap.HashMap([(1, 1)])
  let m2 = @hashmap.empty()
  @debug.assert_eq(m1.difference(m2), m1)
  assert_eq(m2.difference(m1).length(), 0)
}

///|
test "HAMT::difference with leaf" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.singleton(2, 2)
  let m3 = @hashmap.singleton(3, 3)
  @test.assert_eq(m1.difference(m2).get(2), None)
  @test.assert_eq(m1.difference(m3).get(1), Some(1))
  assert_eq(m2.difference(m1).length(), 0)
}

///|
test "HAMT::difference with branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(2, 2), (3, 30), (4, 4)])
  let diff = m1.difference(m2)
  @test.assert_eq(diff.get(1), Some(1))
  @test.assert_eq(diff.get(2), None)
  @test.assert_eq(diff.get(3), None)
  @test.assert_eq(diff.get(4), None)
}

///|
test "HAMT::difference singleton with non-overlapping branch" {
  let m1 = @hashmap.singleton(10, 100)
  let m2 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let diff = m1.difference(m2)
  @test.assert_eq(diff.get(10), Some(100))
  assert_eq(diff.length(), 1)
}

///|
test "HAMT::difference branch becomes empty" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.HashMap([(1, 10), (2, 20), (3, 30)])
  let diff = m1.difference(m2)
  assert_eq(diff.length(), 0)
}

///|
test "HAMT::difference branch to single flat" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (100, 100)])
  let m2 = @hashmap.HashMap([(1, 10), (3, 3), (200, 200)])
  let diff = m1.difference(m2)
  assert_eq(diff.length(), 2)
  @test.assert_eq(diff.get(1), None)
  @test.assert_eq(diff.get(2), Some(2))
  @test.assert_eq(diff.get(100), Some(100))
}

///|
test "HAMT::difference with collision" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("b"), 20), (MyString("c"), 3)])
  let diff = m1.difference(m2)
  @test.assert_eq(diff.get(MyString("a")), Some(1))
  @test.assert_eq(diff.get(MyString("b")), None)
  @test.assert_eq(diff.get(MyString("c")), None)
}

///|
test "HAMT::difference collision becomes empty" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("a"), 10), (MyString("b"), 20)])
  let diff = m1.difference(m2)
  assert_eq(diff.length(), 0)
}

///|
test "HAMT::each" {
  let empty = @hashmap.empty()
  let mut sum = 0
  empty.each((k : Int32, v : Int32) => sum += k + v)
  inspect(sum, content="0")
  let leaf = @hashmap.singleton(1, 10)
  let mut sum_leaf = 0
  leaf.each((k, v) => sum_leaf += k + v)
  inspect(sum_leaf, content="11")
  let collision = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let mut sum_collision = 0
  collision.each((_k : MyString, v : Int32) => sum_collision += v)
  inspect(sum_collision, content="3")
  let branch = @hashmap.HashMap([(1, 1), (2, 2), (3, 3), (4, 4)])
  let mut sum_branch = 0
  branch.each((_k, v) => sum_branch += v)
  inspect(sum_branch, content="10")
}

///|
test "equal imply hash equal when collision" {
  let s1 = MyString("1")
  let s2 = MyString("2")
  inspect(Hash::hash(s1) == Hash::hash(s2), content="true") // collisions
  let ma = @hashmap.empty().insert(s1, 1).insert(s2, 2)
  let mb = @hashmap.empty().insert(s2, 2).insert(s1, 1)
  inspect(ma == mb, content="true")
  inspect(Hash::hash(ma) == Hash::hash(mb), content="true")
}

///|
test "HAMT::merge_with with empty" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.empty()
  let u1 = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u1.get(1), Some(1))
  @test.assert_eq(u1.get(2), Some(2))
  let u2 = m2.merge_with(m1, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u2.get(1), Some(1))
  @test.assert_eq(u2.get(2), Some(2))
}

///|
test "HAMT::merge_with with leaf" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2)])
  let m2 = @hashmap.singleton(2, 20)
  let m3 = @hashmap.singleton(3, 30)
  let u1 = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u1.get(1), Some(1))
  @test.assert_eq(u1.get(2), Some(22))
  let u2 = m1.merge_with(m3, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u2.get(1), Some(1))
  @test.assert_eq(u2.get(2), Some(2))
  @test.assert_eq(u2.get(3), Some(30))
}

///|
test "HAMT::merge_with with branch" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(2, 20), (3, 30), (4, 40)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 * v2)
  @test.assert_eq(u.get(1), Some(1))
  @test.assert_eq(u.get(2), Some(40))
  @test.assert_eq(u.get(3), Some(90))
  @test.assert_eq(u.get(4), Some(40))
}

///|
test "HAMT::merge_with with collision" {
  let m1 = @hashmap.HashMap([(MyString("a"), 1), (MyString("b"), 2)])
  let m2 = @hashmap.HashMap([(MyString("b"), 20), (MyString("c"), 3)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(MyString("a")), Some(1))
  @test.assert_eq(u.get(MyString("b")), Some(22))
  @test.assert_eq(u.get(MyString("c")), Some(3))
}

///|
test "HAMT::merge_with all non-overlapping" {
  let m1 = @hashmap.HashMap([(1, 10), (2, 20)])
  let m2 = @hashmap.HashMap([(3, 30), (4, 40)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(1), Some(10))
  @test.assert_eq(u.get(2), Some(20))
  @test.assert_eq(u.get(3), Some(30))
  @test.assert_eq(u.get(4), Some(40))
}

///|
test "HAMT::merge_with all overlapping" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.HashMap([(1, 10), (2, 20), (3, 30)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(1), Some(11))
  @test.assert_eq(u.get(2), Some(22))
  @test.assert_eq(u.get(3), Some(33))
}

///|
test "HAMT::merge_with with custom merge function" {
  let m1 = @hashmap.HashMap([(1, "a"), (2, "b")])
  let m2 = @hashmap.HashMap([(2, "c"), (3, "d")])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(1), Some("a"))
  @test.assert_eq(u.get(2), Some("bc"))
  @test.assert_eq(u.get(3), Some("d"))
}

///|
test "HAMT::merge_with singleton with branch" {
  let m1 = @hashmap.singleton(1, 10)
  let m2 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(1), Some(11))
  @test.assert_eq(u.get(2), Some(2))
  @test.assert_eq(u.get(3), Some(3))
}

///|
test "HAMT::merge_with branch with singleton" {
  let m1 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let m2 = @hashmap.singleton(1, 10)
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 * v2)
  @test.assert_eq(u.get(1), Some(10))
  @test.assert_eq(u.get(2), Some(2))
  @test.assert_eq(u.get(3), Some(3))
}

///|
test "HAMT::merge_with singleton with non-overlapping branch" {
  let m1 = @hashmap.singleton(10, 100)
  let m2 = @hashmap.HashMap([(1, 1), (2, 2), (3, 3)])
  let u = m1.merge_with(m2, (_k, v1, v2) => v1 + v2)
  @test.assert_eq(u.get(1), Some(1))
  @test.assert_eq(u.get(2), Some(2))
  @test.assert_eq(u.get(3), Some(3))
  @test.assert_eq(u.get(10), Some(100))
}

///|
test "HAMT::merge is alias for union" {
  let map1 = @hashmap.HashMap([("a", 1), ("b", 2)])
  let map2 = @hashmap.HashMap([("b", 3), ("c", 4)])
  let merged = map1.merge(map2)
  debug_inspect(merged.get("a"), content="Some(1)")
  debug_inspect(merged.get("b"), content="Some(3)")
  debug_inspect(merged.get("c"), content="Some(4)")
}

///|
/// Equal by `id` only, and every key hashes alike, so all keys share one
/// collision bucket; `label` shows which key was stored.
priv struct LabeledCollidingKey {
  id : Int32
  label : String
}

///|
impl Eq for LabeledCollidingKey with fn equal(self, other) {
  self.id == other.id
}

///|
impl Hash for LabeledCollidingKey with fn hash_combine(_, hasher) {
  hasher.combine_int(0)
}

///|
test "HAMT duplicate key in a collision bucket keeps the first key, last value" {
  let a_first = { id: 1, label: "first", }
  let b = { id: 2, label: "b", }
  let a_last = { id: 1, label: "last", }
  let c = { id: 3, label: "c", }
  let stored = (map : @hashmap.HashMap[LabeledCollidingKey, Int32]) => {
    let out = []
    for k, v in map {
      if k.id == 1 {
        out.push((k.label, v))
      }
    }
    out
  }
  // `a` as the bucket's head entry, and as an entry in its tail.
  for
    pairs in [
      [(a_first, 1), (b, 2), (a_last, 3)],
      [(a_first, 1), (b, 2), (c, 4), (a_last, 3)],
      [(b, 2), (a_first, 1), (c, 4), (a_last, 3)],
    ] {
    @test.assert_eq(stored(HashMap(pairs)), [("first", 3)])
    @test.assert_eq(stored(@hashmap.from_iter(pairs.iter())), [("first", 3)])
  }
}
