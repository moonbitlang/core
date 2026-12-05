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
test "remove2" {
  let map = @sorted_map.from_array([(1, "a"), (2, "b")])
  inspect(map.length(), content="2")
  map.remove(1)
  inspect(map.length(), content="1")
}

///|
test "remove3" {
  let map = @sorted_map.from_array([(1, "a"), (2, "b"), (3, "c")])
  map.remove(0)
  inspect(map.length(), content="3")
  map.remove(4)
  inspect(map.length(), content="3")
}

///|
test "remove on empty map" {
  let map : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  map.remove(1)
  inspect(map.length(), content="0")
}

///|
test "SortedMap constructor" {
  let map = @sorted_map.SortedMap([(3, "c"), (2, "b"), (1, "a")])
  assert_eq(map.length(), 3)
  debug_inspect(map.get(1), content="Some(\"a\")")
}

///|
test "get" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  debug_inspect(map.get(1), content="Some(\"a\")")
  debug_inspect(map.get(2), content="Some(\"b\")")
  debug_inspect(
    map.get(3),
    content=(
      #|Some("c")
    ),
  )
  debug_inspect(map.get(4), content="None")
}

///|
test "contains" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  inspect(map.contains(1), content="true")
  inspect(map.contains(2), content="true")
  inspect(map.contains(3), content="true")
  inspect(map.contains(4), content="false")
}

///|
test "at" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  inspect(map[1], content="a")
  inspect(map[2], content="b")
  inspect(map[3], content="c")
}

///|
test "panic at" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  map[4] |> ignore
}

///|
test "equal" {
  let a = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  let b = @sorted_map.from_array([(4, "d"), (5, "e"), (6, "f")])
  inspect(a == a, content="true")
  inspect(b == b, content="true")
  inspect(a == b, content="false")
  inspect(b == a, content="false")
}

///|
test "is_empty" {
  let map : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  inspect(map.is_empty(), content="true")
  map[1] = "a"
  inspect(map.is_empty(), content="false")
}

///|
test "size" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  inspect(map.length() == map.length(), content="true")
}

///|
test "each" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  let buf = StringBuilder()
  map.each((k, v) => buf <+ "\{k}\{v}")
  inspect(buf.to_string(), content="1a2b3c")
}

///|
test "eachi" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  let buf = StringBuilder()
  map.eachi((i, k, v) => buf <+ "[\{i}]\{k}\{v}")
  inspect(buf.to_string(), content="[0]1a[1]2b[2]3c")
}

///|
test "keys" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  debug_inspect(
    map.keys().to_array(),
    content=(
      #|[1, 2, 3]
    ),
  )
}

///|
test "values" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  debug_inspect(
    [..map.values()],
    content=(
      #|["a", "b", "c"]
    ),
  )
}

///|
test "to_array" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  debug_inspect(
    map.to_array(),
    content=(
      #|[(1, "a"), (2, "b"), (3, "c")]
    ),
  )
}

///|
test "iter_collect" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  debug_inspect(
    map.iter().collect(),
    content=(
      #|[(1, "a"), (2, "b"), (3, "c")]
    ),
  )
  debug_inspect(
    map.iter().take(2).collect(),
    content=(
      #|[(1, "a"), (2, "b")]
    ),
  )
}

///|
test "from_iter multiple elements iter" {
  debug_inspect(
    @sorted_map.from_iter([|(1, 1), (2, 2), (3, 3)|]),
    content=(
      #|<SortedMap: { 1: 1, 2: 2, 3: 3 }>
    ),
  )
}

///|
test "from_iter single element iter" {
  debug_inspect(
    @sorted_map.from_iter([|(1, 1)|]),
    content=(
      #|<SortedMap: { 1: 1 }>
    ),
  )
}

///|
test "from_iter empty iter" {
  let pq : @sorted_map.SortedMap[Int32, Int32] = @sorted_map.from_iter([||])
  debug_inspect(
    pq,
    content=(
      #|<SortedMap: {}>
    ),
  )
}

///|
test "iter2" {
  let map = @sorted_map.from_array([(3, "c"), (2, "b"), (1, "a")])
  let buf = StringBuilder()
  for k, v in map {
    buf <+ "[\{k}\{v}]"
  }
  inspect(buf, content="[1a][2b][3c]")
}

///|
test "range" {
  let map = @sorted_map.from_array([
    (1, "a"),
    (2, "b"),
    (3, "c"),
    (4, "d"),
    (5, "e"),
  ])
  debug_inspect(
    map.range(low=2, high=4).to_array(),
    content=(
      #|[(2, "b"), (3, "c"), (4, "d")]
    ),
  )
  debug_inspect(
    map.range(low=1, high=1).to_array(),
    content=(
      #|[(1, "a")]
    ),
  )
  debug_inspect(
    map.range(low=5, high=5).to_array(),
    content=(
      #|[(5, "e")]
    ),
  )
}

///|
test "to_json with non-empty map" {
  let map = @sorted_map.from_array([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  @json.json_inspect(@json.to_json(map), content={
    "0": "zero",
    "1": "one",
    "2": "two",
    "3": "three",
    "8": "eight",
  })
}

///|
test "to_json with empty map" {
  let map : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  @json.json_inspect(@json.to_json(map), content=Json::empty_object())
}

///|
test "default" {
  let map : @sorted_map.SortedMap[Int32, Int32] = Default::default()
  inspect(map.length(), content="0")
}

///|
test "from_json" {
  for
    xs in (@quickcheck.samples(20) : Array[@sorted_map.SortedMap[String, Int32]]) {
    @debug.assert_eq(xs, @json.from_json(@json.to_json(xs)))
  }
}

///|
test "from_json rejects non-object" {
  let bad_json : Json = 1
  try (@json.from_json(bad_json) : @sorted_map.SortedMap[String, Int32]) catch {
    _ => ()
  } noraise {
    _ => fail("expected JsonDecodeError")
  }
}

///|
test "json roundtrip verification" {
  let original : Json = { "key1": 42, "key2": 100, "key3": -5 }
  let restored : @sorted_map.SortedMap[String, Int32] = @json.from_json(
    original,
  )
  @json.json_inspect(restored, content={ "key1": 42, "key2": 100, "key3": -5 })
}

///|
test "@sorted_map.merge" {
  let map1 = @sorted_map.from_array([(1, "a"), (2, "b")])
  let map2 = @sorted_map.from_array([(2, "c"), (3, "d")])
  let merged = map1.merge(map2)
  debug_inspect(merged.get(1), content="Some(\"a\")")
  debug_inspect(merged.get(2), content="Some(\"c\")")
  debug_inspect(merged.get(3), content="Some(\"d\")")
  inspect(merged.length(), content="3")
  // Verify original maps are unchanged
  debug_inspect(map1.get(2), content="Some(\"b\")")
  inspect(map1.length(), content="2")
}

///|
test "@sorted_map.merge empty maps" {
  let map1 : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  let map2 = @sorted_map.from_array([(1, "a"), (2, "b")])
  let merged1 = map1.merge(map2)
  debug_inspect(merged1.to_array(), content="[(1, \"a\"), (2, \"b\")]")
  let merged2 = map2.merge(map1)
  debug_inspect(merged2.to_array(), content="[(1, \"a\"), (2, \"b\")]")
  let merged3 = map1.merge(map1)
  inspect(merged3.length(), content="0")
}

///|
test "@sorted_map.merge_in_place" {
  let map1 = @sorted_map.from_array([(1, "a"), (2, "b")])
  let map2 = @sorted_map.from_array([(2, "c"), (3, "d")])
  map1.merge_in_place(map2)
  debug_inspect(map1.get(1), content="Some(\"a\")")
  debug_inspect(map1.get(2), content="Some(\"c\")")
  debug_inspect(map1.get(3), content="Some(\"d\")")
  inspect(map1.length(), content="3")
  // Verify second map is unchanged
  inspect(map2.length(), content="2")
}

///|
test "@sorted_map.merge_in_place empty maps" {
  let map1 : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  let map2 = @sorted_map.from_array([(1, "a"), (2, "b")])
  map1.merge_in_place(map2)
  debug_inspect(map1.to_array(), content="[(1, \"a\"), (2, \"b\")]")
  map1.merge_in_place(map1)
  debug_inspect(map1.to_array(), content="[(1, \"a\"), (2, \"b\")]")
}

///|
test "get_or_init inserts when absent" {
  let map = @sorted_map.from_array([(1, "a"), (3, "c")])
  let v = map.get_or_init(2, fn() { "b" })
  inspect(v, content="b")
  debug_inspect(map.get(2), content="Some(\"b\")")
  inspect(map.length(), content="3")
}

///|
test "get_or_init returns existing value" {
  let map = @sorted_map.from_array([(1, "a"), (2, "b")])
  let mut called = false
  let v = map.get_or_init(2, fn() {
    called = true
    "c"
  })
  inspect(v, content="b")
  // init function should not be called when key exists
  inspect(called, content="false")
  debug_inspect(map.get(2), content="Some(\"b\")")
}

///|
test "get_or_default returns default when absent" {
  let map = @sorted_map.from_array([(1, "a"), (3, "c")])
  inspect(map.get_or_default(2, "x"), content="x")
  // map should not be modified
  inspect(map.contains(2), content="false")
  inspect(map.length(), content="2")
}

///|
test "get_or_default returns existing value" {
  let map = @sorted_map.from_array([(1, "a"), (2, "b")])
  inspect(map.get_or_default(2, "x"), content="b")
}

///|
test "update_or_default inserts default when absent" {
  let map = @sorted_map.from_array([(1, "a"), (3, "c")])
  map.update_or_default(2, "b", x => x + "!")
  // f is NOT applied to default on first insert
  debug_inspect(map.get(2), content="Some(\"b\")")
  inspect(map.length(), content="3")
}

///|
test "update_or_default applies f when present" {
  let map = @sorted_map.from_array([(1, "a"), (2, "b")])
  // default is ignored when key is present; f is applied to the existing value
  map.update_or_default(2, "z", x => x + "!")
  debug_inspect(map.get(2), content="Some(\"b!\")")
  inspect(map.length(), content="2")
}

///|
test "update_or_default counter pattern" {
  let counts : @sorted_map.SortedMap[String, Int32] = SortedMap([])
  for label in ["a", "b", "a", "c", "a", "b"] {
    counts.update_or_default(label, 1, x => x + 1)
  }
  debug_inspect(
    counts.to_array(),
    content=(
      #|[("a", 3), ("b", 2), ("c", 1)]
    ),
  )
}

///|
test "range with inverted bounds returns empty" {
  let map = @sorted_map.from_array([
    (1, "a"),
    (2, "b"),
    (3, "c"),
    (4, "d"),
    (5, "e"),
  ])
  debug_inspect(
    map.range(low=5, high=1).to_array(),
    content=(
      #|[]
    ),
  )
}

///|
test "range with out-of-bounds keys" {
  let map = @sorted_map.from_array([
    (1, "a"),
    (2, "b"),
    (3, "c"),
    (4, "d"),
    (5, "e"),
  ])
  debug_inspect(
    map.range(low=0, high=10).to_array(),
    content=(
      #|[(1, "a"), (2, "b"), (3, "c"), (4, "d"), (5, "e")]
    ),
  )
}

///|
test "range on empty map" {
  let map : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  debug_inspect(
    map.range(low=1, high=5).to_array(),
    content=(
      #|[]
    ),
  )
}

///|
test "copy independence" {
  let map1 = @sorted_map.from_array([(1, "a"), (2, "b"), (3, "c")])
  let map2 = map1.copy()
  // Modify the copy
  map2.set(4, "d")
  map2.remove(1)
  map2.set(2, "x")
  // Original should be unchanged
  inspect(map1.length(), content="3")
  debug_inspect(map1.get(1), content="Some(\"a\")")
  debug_inspect(map1.get(2), content="Some(\"b\")")
  inspect(map1.contains(4), content="false")
  // Copy should reflect modifications
  inspect(map2.length(), content="3")
  inspect(map2.contains(1), content="false")
  debug_inspect(map2.get(2), content="Some(\"x\")")
  debug_inspect(map2.get(4), content="Some(\"d\")")
}

///|
test "each: callback removes the current key" {
  // Which entries `each` visits is unspecified (here 3 may be skipped), but
  // the removal takes effect and the map stays consistent.
  let m = @sorted_map.SortedMap([(1, 1), (2, 2), (3, 3), (4, 4)])
  m.each((k, _) => if k == 2 { m.remove(2) })
  debug_inspect(m.to_array(), content="[(1, 1), (3, 3), (4, 4)]")
  inspect(m.length(), content="3")
}

///|
test "each: callback inserts many keys" {
  let m = @sorted_map.SortedMap([(1, 1), (2, 2), (3, 3)])
  let mut done = false
  m.each((k, _) => {
    if k == 2 && !done {
      done = true
      for i in 100..<164 {
        m.set(i, i)
      }
    }
  })
  inspect(m.length(), content="67")
  inspect(m.iter().count(), content="67")
}

///|
test "iter: map cleared mid-iteration" {
  let m = @sorted_map.SortedMap([(1, 1), (2, 2), (3, 3)])
  let mut n = 0
  for _ in m.iter() {
    n += 1
    m.clear()
  }
  inspect(n >= 1, content="true")
  inspect(m.length(), content="0")
  inspect(m.iter().count(), content="0")
}

///|
test "contains_kv" {
  let empty : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  inspect(empty.contains_kv(1, "a"), content="false")
  let map = @sorted_map.SortedMap([(1, "a"), (2, "b")])
  inspect(map.contains_kv(1, "a"), content="true")
  inspect(map.contains_kv(1, "x"), content="false")
  inspect(map.contains_kv(3, "a"), content="false")
}

///|
test "remove_and_get" {
  let empty : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  debug_inspect(empty.remove_and_get(1), content="None")
  // 2 is the root with two children (1 and 3); removing 2 exercises
  // `replace_root_with_min` and must still return "b", not "c".
  let map = @sorted_map.SortedMap([(1, "a"), (2, "b"), (3, "c"), (4, "d")])
  debug_inspect(map.remove_and_get(99), content="None")
  debug_inspect(map.remove_and_get(2), content="Some(\"b\")")
  debug_inspect(map.remove_and_get(2), content="None")
  debug_inspect(map.to_array(), content="[(1, \"a\"), (3, \"c\"), (4, \"d\")]")
  debug_inspect(map.remove_and_get(3), content="Some(\"c\")")
  debug_inspect(map.remove_and_get(1), content="Some(\"a\")")
  debug_inspect(map.remove_and_get(4), content="Some(\"d\")")
  inspect(map.is_empty(), content="true")
}

///|
test "map transforms values in ascending order and propagates errors" {
  let empty : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  debug_inspect(empty.map((k, v) => "\{k}:\{v}").to_array(), content="[]")
  let m = @sorted_map.SortedMap([(3, "c"), (1, "a"), (2, "b")])
  let order = []
  let mapped = m.map((k, v) => {
    order.push(k)
    "\{k}:\{v}"
  })
  debug_inspect(order, content="[1, 2, 3]")
  debug_inspect(
    mapped.to_array(),
    content="[(1, \"1:a\"), (2, \"2:b\"), (3, \"3:c\")]",
  )
  debug_inspect(m.to_array(), content="[(1, \"a\"), (2, \"b\"), (3, \"c\")]")
  let seen = []
  debug_inspect(
    @test.expect_error(() => {
      m.map((k, _) => {
        seen.push(k)
        if k == 2 {
          raise Failure::Failure("stop")
        }
        k
      })
    }),
    content="Failure(\"stop\")",
  )
  debug_inspect(seen, content="[1, 2]")
  debug_inspect(m.to_array(), content="[(1, \"a\"), (2, \"b\"), (3, \"c\")]")
}

///|
test "filter and retain" {
  let empty : @sorted_map.SortedMap[Int32, Int32] = SortedMap([])
  debug_inspect(empty.filter((_, _) => true).to_array(), content="[]")
  empty.retain((_, _) => true)
  inspect(empty.length(), content="0")
  let m = @sorted_map.SortedMap([(1, 10), (2, 21), (3, 30), (4, 41), (5, 50)])
  let even = m.filter((_, v) => v % 2 == 0)
  debug_inspect(even.to_array(), content="[(1, 10), (3, 30), (5, 50)]")
  inspect(m.length(), content="5")
  debug_inspect(
    @test.expect_error(() => {
      m.filter((k, _) => {
        if k == 3 {
          raise Failure::Failure("boom")
        }
        true
      })
    }),
    content="Failure(\"boom\")",
  )
  inspect(m.length(), content="5")
  m.retain((k, v) => k != 3 && v % 2 == 0)
  debug_inspect(m.to_array(), content="[(1, 10), (5, 50)]")
  m.retain((_, _) => false)
  debug_inspect(m.to_array(), content="[]")
  inspect(m.is_empty(), content="true")
}

///|
test "get_or_init supports re-entrant reads and writes" {
  let memo : @sorted_map.SortedMap[Int32, Int32] = SortedMap([(0, 0), (1, 1)])
  fn fib(n : Int32) -> Int32 {
    memo.get_or_init(n, () => fib(n - 1) + fib(n - 2))
  }

  inspect(fib(10), content="55")
  inspect(memo.length(), content="11")
  // Returned value wins even if `init` wrote under the same key or cleared.
  let m = @sorted_map.SortedMap([(1, 10)])
  let v = m.get_or_init(2, () => {
    m.clear()
    m.set(2, 99)
    20
  })
  inspect(v, content="20")
  debug_inspect(m.to_array(), content="[(2, 20)]")
}

///|
test "update_or_default supports re-entrant mutations" {
  // Re-entrant `clear()` must not be undone by a stale root.
  let m1 = @sorted_map.SortedMap([(1, 10), (2, 20), (3, 30)])
  m1.update_or_default(2, 0, old => {
    m1.clear()
    old + 5
  })
  debug_inspect(m1.to_array(), content="[(2, 25)]")
  // Re-entrant removal of a 2-child node (`replace_root_with_min` overwrites
  // the original node's key/value with its successor 3 -> 30): must not clobber
  // key 3 and must re-insert key 2.
  let m2 = @sorted_map.SortedMap([(1, 10), (2, 20), (3, 30)])
  m2.update_or_default(2, 0, old => {
    m2.remove(2)
    old + 5
  })
  debug_inspect(m2.to_array(), content="[(1, 10), (2, 25), (3, 30)]")
  // Re-entrant removal of the parent (successor `3` gets copied into parent and
  // its original leaf node is unlinked): must update the live node for `3`.
  let m3 = @sorted_map.SortedMap([(1, 10), (2, 20), (3, 30), (4, 40)])
  m3.update_or_default(3, 0, old => {
    m3.remove(2)
    old + 5
  })
  debug_inspect(m3.to_array(), content="[(1, 10), (3, 35), (4, 40)]")
}
