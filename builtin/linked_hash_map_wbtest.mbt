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
priv struct MyString(String)

///|
impl Hash for MyString with fn hash(self) {
  let MyString(s) = self
  s.length()
}

///|
impl Hash for MyString with fn hash_combine(self, hasher) {
  let MyString(s) = self
  hasher.combine_string(s)
}

///|
test "empty constructor" {
  let m : Map[String, Int32] = Map([])
  assert_true(m.size == 0)
  assert_true(m.capacity == 8)
  assert_true(m.head is None)
  assert_true(m.tail == -1)
  for i in 0..<m.capacity {
    assert_true(m.entries[i] is None)
  }
}

///|
test "constructor capacity" {
  let empty : Map[String, Int32] = Map([], capacity=16)
  assert_true(empty.capacity == 32)
  assert_true(empty.is_empty())
  let below_length = Map([("a", 1), ("b", 2), ("c", 3)], capacity=2)
  assert_true(below_length.capacity == 4)
  assert_true(below_length.length() == 3)
  let above_length = Map([("a", 1), ("b", 2), ("c", 3)], capacity=16)
  assert_true(above_length.capacity == 32)
  assert_true(above_length.to_array() == [("a", 1), ("b", 2), ("c", 3)])
}

///|
test "entry capacity arithmetic at large table boundaries" {
  // Exercise the arithmetic without allocating the enormous tables.
  for buckets in [1, 2, 4, 8, 16, 0x8000000, 0x10000000, 0x20000000, 0x40000000] {
    let threshold = (buckets.to_int64() * 13L / 16L).to_int()
    assert_true(calc_grow_threshold(buckets) == threshold)
    assert_true(capacity_for_length(threshold) == buckets)
    if buckets < 0x40000000 {
      assert_true(capacity_for_length(threshold + 1) == buckets * 2)
    }
  }
}

///|
test "set" {
  let m : Map[MyString, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 1)
  m.set("bc", 2)
  m.set("abc", 3)
  m.set("cd", 2)
  m.set("c", 1)
  m.set("d", 1)
  assert_true(m.size == 7)
  // assert_eq(
  //   m._debug_entries(),
  //   "_,(0,a,1),(1,b,1),(2,c,1),(3,d,1),(3,bc,2),(4,cd,2),(4,abc,3),_,_,_,_,_,_,_,_",
  // )
}

///|
test "get" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  assert_true(m.get("a") == Some(1))
  assert_true(m.get("b") == Some(2))
  assert_true(m.get("c") == Some(3))
  assert_true(m.get("d") == None)

  // pattern
  guard! m is { "a": 1, "b": 2, "c": 3, "d"? : None, .. }
}

///|
test "at" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  assert_true(m["a"] == 1)
  assert_true(m["b"] == 2)
}

///|
test "get_or_default" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  assert_true(m.get_or_default("a", 42) == 1)
  assert_true(m.get_or_default("b", 42) == 2)
  assert_true(m.get_or_default("c", 42) == 3)
  assert_true(m.get_or_default("d", 42) == 42)
}

///|
test "get_or_init" {
  let m : Map[String, Array[Int32]] = Map([])
  m.get_or_init("a", () => Array()).push(1)
  m.get_or_init("b", () => Array()).push(2)
  m.get_or_init("a", () => Array()).push(3)
  assert_true(m.get("a") == Some([1, 3]))
  assert_true(m.get("b") == Some([2]))
  assert_true(m.length() == 2)
}

///|
test "get_or_init on push_back" {
  let m : Map[MyString, Array[Int32]] = new_map(4)
  inspect(m.grow_at, content="3")
  m.set("x", Array())
  m.set("xx", Array())
  // inspect(m._debug_entries(), content="_,(0,x,[]),(0,xx,[]),_")
  m.get_or_init("a", () => Array()).push(1)
  // inspect(m._debug_entries(), content="_,(0,x,[]),(1,a,[1]),(1,xx,[])")
}

///|
test "get_or_init full" {
  let m = new_map(2)
  m.get_or_init("a", () => 0) |> ignore
  m.get_or_init("b", () => 0) |> ignore
  m.get_or_init("c", () => 0) |> ignore
  assert_true(m.length() == 3)
}

///|
test "update_or_default inserts default when absent" {
  let m : Map[String, String] = Map([])
  m.update_or_default("k", "v", x => x + "!")
  // f is NOT applied to default on first insert
  assert_true(m.get("k") == Some("v"))
  assert_true(m.length() == 1)
}

///|
test "update_or_default applies f when present" {
  let m : Map[String, String] = Map([])
  m.set("k", "v")
  // default is ignored when key is present; f is applied to the existing value
  m.update_or_default("k", "z", x => x + "!")
  assert_true(m.get("k") == Some("v!"))
  assert_true(m.length() == 1)
}

///|
test "update_or_default counter pattern" {
  let counts : Map[String, Int32] = Map([])
  for label in ["a", "b", "a", "c", "a", "b"] {
    counts.update_or_default(label, 1, x => x + 1)
  }
  assert_true(counts.get("a") == Some(3))
  assert_true(counts.get("b") == Some(2))
  assert_true(counts.get("c") == Some(1))
}

///|
test "update_or_default preserves insertion order" {
  let m : Map[String, Int32] = Map([])
  m.update_or_default("b", 1, x => x + 1)
  m.update_or_default("a", 1, x => x + 1)
  m.update_or_default("c", 1, x => x + 1)
  m.update_or_default("a", 1, x => x + 1)
  let keys = []
  m.each((k, _v) => keys.push(k))
  assert_true(keys == ["b", "a", "c"])
}

///|
test "update_or_default triggers grow" {
  let m : Map[Int32, Int32] = new_map(2)
  for i in 0..<5 {
    m.update_or_default(i, 1, x => x + 1)
  }
  assert_true(m.length() == 5)
  for i in 0..<5 {
    assert_true(m.get(i) == Some(1))
  }
}

///|
test "Map::set" {
  let m : Map[String, Int32] = Map([])
  m["a"] = 1
  m["b"] = 2
  assert_true(m.get("a") == Some(1))
  assert_true(m.get("b") == Some(2))
}

///|
#panic
test "get (panic)" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m["c"] |> ignore
}

///|
test "set_update" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  assert_true(m.get("a") == Some(1))
  m.set("a", 2)
  assert_true(m.get("a") == Some(2))
}

///|
test "contains" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  assert_true(m.contains("a"))
  assert_false(m.contains("b"))
}

///|
test "from_array" {
  let m = { "a": 1, "b": 2, "c": 3 }
  assert_true(m.get("a") == Some(1))
  assert_true(m.get("b") == Some(2))
  assert_true(m.get("c") == Some(3))
}

///|
test "length" {
  let m : Map[String, Int32] = Map([])
  assert_true(m.is_empty())
  m.set("a", 1)
  assert_true(m.length() == 1)
}

///|
test "size" {
  let m : Map[String, Int32] = Map([])
  assert_true(m.size == 0)
  m.set("a", 1)
  assert_true(m.size == 1)
}

///|
test "is_empty" {
  let m : Map[String, Int32] = Map([])
  assert_true(m.is_empty())
  m.set("a", 1)
  assert_false(m.is_empty())
  m.remove("a")
  assert_true(m.is_empty())
  m.remove("a")
  assert_true(m.is_empty())
}

///|
test "each" {
  let m = { "a": 1, "b": 2, "c": 3 }
  let mut sum = 0
  m.each((_k, v) => sum += v)
  assert_true(sum == 6)
}

///|
test "eachi" {
  let m = { "a": 1, "b": 2, "c": 3 }
  let mut sum = 0
  let mut s = ""
  m.eachi((i, _k, v) => {
    s += i.to_string()
    sum += v
  })
  assert_true(s == "012")
  assert_true(sum == 6)
}

///|
test "clear" {
  let m = { "a": 1, "b": 2, "c": 3 }
  m.clear()
  assert_true(m.size == 0)
  inspect(m.capacity, content="4")
  assert_true(m.head is None)
  assert_true(m.tail == -1)
  for i in 0..<m.capacity {
    assert_true(m.entries[i] is None)
  }
}

///|
test "grow" {
  let m : Map[MyString, Int32] = Map([])
  m.set("C", 1)
  m.set("Go", 2)
  m.set("C++", 3)
  m.set("Java", 4)
  m.set("Scala", 5)
  m.set("Julia", 5)
  assert_true(m.length() == 6)
  assert_true(m.capacity == 8)
  m.set("Cobol", 5)
  assert_true(m.length() == 7)
  assert_true(m.capacity == 16)
  m.set("Python", 6)
  m.set("Haskell", 7)
  m.set("Rescript", 8)
  assert_true(m.length() == 10)
  assert_true(m.capacity == 16)
  // assert_eq(
  //   m._debug_entries(),
  //   "_,(0,C,1),(0,Go,2),(0,C++,3),(0,Java,4),(0,Scala,5),(1,Julia,5),(2,Cobol,5),(2,Python,6),(2,Haskell,7),(2,Rescript,8),_,_,_,_,_",
  // )
}

///|
test "iter" {
  let buf = StringBuilder(capacity=20)
  let map = { 1: "one", 2: "two", 3: "three" }
  map
  .iter()
  .each(e => {
    let (k, v) = e
    buf <+ "[\{k}-\{v}]"
  })
  inspect(buf, content="[1-one][2-two][3-three]")
  buf.reset()
  map
  .iter()
  .take(2)
  .each(e => {
    let (k, v) = e
    buf <+ "[\{k}-\{v}]"
  })
  inspect(buf, content="[1-one][2-two]")
}

///|
test "iter order" {
  let m = { "one": 1 }
  m["three"] = 3
  m["two"] = 2
  let buf = StringBuilder(capacity=0)
  m.each((k, v) => buf <+ "[\{k}-\{v}]")
  inspect(buf.to_string(), content="[one-1][three-3][two-2]")
}

///|
test "linked list" {
  let m = Map([])
  assert_true(m.is_empty())
  m["one"] = 1
  m["two"] = 2
  m["three"] = 3
  m["four"] = 4
  m["five"] = 5
  assert_true(
    m.to_array() ==
    [("one", 1), ("two", 2), ("three", 3), ("four", 4), ("five", 5)],
  )
  m.remove("three")
  assert_true(
    m.to_array() == [("one", 1), ("two", 2), ("four", 4), ("five", 5)],
  )
  m.set("two", 20)
  assert_true(
    m.to_array() == [("one", 1), ("two", 20), ("four", 4), ("five", 5)],
  )
  m.remove("one")
  assert_true(m.to_array() == [("two", 20), ("four", 4), ("five", 5)])
  m.remove("five")
  assert_true(m.to_array() == [("two", 20), ("four", 4)])
  m.remove("two")
  assert_true(m.to_array() == [("four", 4)])
  m.remove("four")
  assert_true(m.is_empty())
}

///|
test "to_array" {
  let map = { 1: "one", 2: "two", 3: "three" }
  assert_true(map.to_array() == [(1, "one"), (2, "two"), (3, "three")])
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  assert_true(m.to_array() == [("a", 1), ("b", 2), ("c", 3)])
}

///|
test "to_array tolerates a size that disagrees with the list" {
  let map = { 1: "one", 2: "two", 3: "three" }
  // A mutating callback can leave stale metadata. Array construction must
  // neither write past its allocation nor expose uninitialized elements.
  for size in [0, 1, 3, 5] {
    map.size = size
    assert_true(map.to_array() == [(1, "one"), (2, "two"), (3, "three")])
  }
  let empty : Map[Int32, String] = Map([])
  empty.size = 3
  inspect(empty.to_array().length(), content="0")
}

///|
test "set_existing_key" {
  let m = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  m.set("a", 4)
  assert_true(m.size == 3)
  assert_true(m.get("a") == Some(4))
}

///|
test "remove_existing_key" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  m.remove("b")
  assert_true(m.length() == 2)
  assert_true(m.get("b") == None)
}

///|
test "remove_nonexistent_key" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  m.remove("d")
  assert_true(m.length() == 3)
}

///|
test "contains_existing_key" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  assert_true(m.contains("b"))
}

///|
test "contains_nonexistent_key" {
  let m : Map[String, Int32] = Map([])
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  assert_false(m.contains("d"))
}

///|
test "equal_1" {
  let m1 : Map[String, Int32] = Map([])
  m1.set("a", 1)
  m1.set("b", 2)
  m1.set("c", 3)
  let m2 = { "a": 1, "b": 2, "c": 3 }
  inspect(m1 == m2, content="true")
  inspect({ "a": 1 } == Map([]), content="false")
  inspect({ 1: 2, 2: 3 } == { 1: 3, 2: 4 }, content="false")
}

///|
test "equal_2" {
  let map1 = { "a": 1, "b": 2 }
  let map2 = { "b": 2, "a": 1 }
  let map3 = { "a": 1, "b": 2 }
  inspect(map1 == map2, content="true")
  inspect(map1 == map3, content="true")
}

///|
#warnings("-deprecated")
test "to_string" {
  let m = Map([])
  inspect(m.to_string(), content="{}")
  m.set("a", 1)
  m.set("b", 2)
  m.set("c", 3)
  inspect(
    m.to_string(),
    content=(
      #|{a: 1, b: 2, c: 3}
    ),
  )
  let nested_m = { "a": { "b": 2 }, "B": { "C": 3 } }
  inspect(
    nested_m.to_string(),
    content=(
      #|{a: {b: 2}, B: {C: 3}}
    ),
  )
}

///|
test "hash collision" {
  let m : Map[MyString, Int32] = Map([])
  m.set("a", 1)
  m.set("ab", 2)
  m.set("abc", 3)
  assert_true(m.get("d") == None)
}

///|
test "remove" {
  let m : Map[MyString, Int32] = Map([])
  m.set("a", 1)
  m.set("ab", 2)
  m.set("bc", 2)
  m.set("cd", 2)
  m.set("abc", 3)
  m.set("abcdef", 6)
  m.remove("ab")
  assert_true(m.length() == 5)
  // assert_eq(
  //   m._debug_entries(),
  //   "_,(0,a,1),(0,bc,2),(1,cd,2),(1,abc,3),_,(0,abcdef,6),_",
  // )
  m.remove("abc")
  // assert_eq(
  //   m._debug_entries(),
  //   "_,(0,a,1),(0,bc,2),(1,cd,2),_,_,(0,abcdef,6),_",
  // )
}

///|
test "remove_unexist_key" {
  let m : Map[MyString, Int32] = Map([])
  m.set("a", 1)
  m.set("ab", 2)
  m.set("abc", 3)
  m.remove("d")
  assert_true(m.length() == 3)
  // assert_eq(m._debug_entries(), "_,(0,a,1),(0,ab,2),(0,abc,3),_,_,_,_")
}

///|
test "insert_entry_panic" {
  let map = Map([], capacity=1)
  map.set(1, 1)
  // This should trigger the panic in insert_entry
  map.set(2, 2)
}

///|
test "get_entry_none" {
  let map = Map([], capacity=1)
  map.set(1, 1)
  // This should return None as the key 2 is not in the map
  let result = map.get(2)
  assert_true(result == None)
}

///|
test "remove_entry_head" {
  let map = Map([], capacity=2)
  map.set(1, 1)
  map.set(2, 2)
  map.remove(1)
  // This should ensure the head is updated correctly
  assert_false(map.head is None)
  guard! map.head is Some(head)
  assert_true(head.prev == -1)
  assert_true(head.next is None)
  assert_true(head.psl == 0)
  assert_true(head.hash == (2).hash())
  assert_true(head.key == 2)
  assert_true(head.value == 2)
}

///|
test "remove_entry_tail" {
  let map = Map([], capacity=2)
  map.set(1, 1)
  map.set(2, 2)
  map.remove(2)
  // This should ensure the tail is updated correctly
  assert_false(map.tail is -1)
  assert_false(map.entries[map.tail] is None)
  guard! map.entries[map.tail] is Some(tail)
  assert_true(tail.prev == -1)
  assert_true(tail.next is None)
  assert_true(tail.psl == 0)
  assert_true(tail.hash == (1).hash())
  assert_true(tail.key == 1)
  assert_true(tail.value == 1)
}

///|
test "equal_size_mismatch" {
  let map1 = Map([], capacity=1)
  let map2 = Map([], capacity=2)
  map1.set(1, 1)
  map2.set(1, 1)
  map2.set(2, 2)
  // This should return false as the sizes are different
  assert_false(map1 == map2)
}

///|
test "equal_key_value_mismatch" {
  let map1 = Map([], capacity=2)
  let map2 = Map([], capacity=2)
  map1.set(1, 1)
  map1.set(2, 2)
  map2.set(1, 1)
  map2.set(2, 3)
  // This should return false as the values are different
  assert_false(map1 == map2)
}

///|
fn[K : Show, V : Show] Map::_debug_entries(self : Map[K, V]) -> String {
  let buf = StringBuilder()
  for i, entry in self.entries {
    if i > 0 {
      buf.write_char(',')
    }
    match entry {
      None => buf.write_char('_')
      Some({ psl, key, value, .. }) => buf <+ "(\{psl},\{key},\{value})"
    }
  }
  buf.to_string()
}
