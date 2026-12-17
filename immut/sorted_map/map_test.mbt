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
priv struct SameRankKey {
  rank : Int32
  label : String
}

///|
/// `Compare` orders on `rank` alone, so `Eq` has to agree with it: `compare`
/// returning zero must mean equal, or the `Compare : Eq` contract is broken.
/// Tests read `label` directly rather than through `==`, so it stays
/// observable.
impl Eq for SameRankKey with fn equal(self, other) {
  self.rank == other.rank
}

///|
impl Compare for SameRankKey with fn compare(self, other) {
  self.rank.compare(other.rank)
}

///|
test "lookup" {
  let m = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  @test.assert_eq(m.get(8), Some("eight"))
  @test.assert_eq(m.get(2), Some("two"))
  @test.assert_eq(m.get(4), None)
}

///|
test "size" {
  let m = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  inspect(m.length(), content="5")
  let m = m.remove(1).remove(3)
  inspect(m.length(), content="3")
}

///|
test "is_empty" {
  let m : @sorted_map.SortedMap[Int32, Int32] = @sorted_map.empty()
  inspect(m.is_empty(), content="true")
  let m = m.insert(1, 1)
  inspect(m.is_empty(), content="false")
}

///|
test "SortedMap ordered inputs" {
  let ascending = @sorted_map.SortedMap([(1, "a"), (2, "b"), (3, "c")])
  let descending = @sorted_map.SortedMap([(3, "c"), (2, "b"), (1, "a")])
  @test.assert_eq(ascending.to_array(), [(1, "a"), (2, "b"), (3, "c")])
  @test.assert_eq(descending.to_array(), [(1, "a"), (2, "b"), (3, "c")])
}

///|
test "SortedMap ordered duplicate keeps last value" {
  let m = @sorted_map.SortedMap([(1, "a"), (1, "b"), (2, "c")])
  @test.assert_eq(m.to_array(), [(1, "b"), (2, "c")])
}

///|
test "SortedMap ordered duplicate keeps first key and last value" {
  let m = @sorted_map.SortedMap([
    ({ rank: 1, label: "first", }, "a"),
    ({ rank: 1, label: "second", }, "b"),
    ({ rank: 2, label: "third", }, "c"),
  ])
  @test.assert_eq(m.to_array().map(kv => (kv.0.label, kv.1)), [
    ("first", "b"),
    ("third", "c"),
  ])
}

///|
test "descending bulk input keeps the first equal key and the last value" {
  let entries : Array[(SameRankKey, String)] = [
    ({ rank: 2, label: "top", }, "a"),
    ({ rank: 1, label: "first", }, "b"),
    ({ rank: 1, label: "second", }, "c"),
  ]
  let bulk = @sorted_map.SortedMap(entries)
  let single = @sorted_map.from_iter(entries.iter())
  let observe = (kv : (SameRankKey, String)) => (kv.0.label, kv.1)
  let expected = [("first", "c"), ("top", "a")]
  assert_eq(bulk.to_array().map(observe), expected)
  assert_eq(single.to_array().map(observe), expected)
}

///|
test "SortedMap large unordered duplicate keeps first key and last value" {
  let items = Array::makei(70, i => {
    if i == 5 {
      ({ rank: 10, label: "first", }, "a")
    } else if i == 50 {
      ({ rank: 10, label: "second", }, "b")
    } else {
      ({ rank: 1000 - i, label: "other-\{i}", }, "other")
    }
  })
  let m = @sorted_map.SortedMap(items)
  let matched = [ for k, v in m if k.rank == 10 => (k.label, v) ]
  @test.assert_eq(matched, [("first", "b")])
}

///|
test "iter" {
  let m = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let mut s = ""
  m.each((k, v) => s += "(\{k},\{v})")
  inspect(s, content="(0,zero)(1,one)(2,two)(3,three)(8,eight)")
}

///|
test "iteri" {
  let m = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let mut s = ""
  m.eachi((i, k, v) => s += "(\{i},\{k},\{v})")
  inspect(s, content="(0,0,zero)(1,1,one)(2,2,two)(3,3,three)(4,8,eight)")
}

///|
test "iter_take_each" {
  let buf = StringBuilder(capacity=20)
  let map = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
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
test "fold" {
  let m = @sorted_map.SortedMap([
    ("a", 1),
    ("b", 2),
    ("c", 3),
    ("d", 4),
    ("e", 5),
  ])
  @test.assert_eq(m.fold((acc, _, v) => acc + v, init=0), 15)
}

///|
test "foldl_with_key" {
  let m = @sorted_map.SortedMap([
    ("a", 1),
    ("b", 2),
    ("c", 3),
    ("d", 4),
    ("e", 5),
  ])
  @test.assert_eq(
    m.fold((acc, k, v) => acc + k + v.to_string(), init=""),
    "a1b2c3d4e5",
  )
}

///|
test "rev_fold" {
  let m = @sorted_map.SortedMap([
    ("a", 1),
    ("b", 2),
    ("c", 3),
    ("d", 4),
    ("e", 5),
  ])
  @test.assert_eq(
    m.rev_fold((acc, k, v) => acc + k + v.to_string(), init=""),
    "e5d4c3b2a1",
  )
}

///|
test "collect" {
  let m = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  @test.assert_eq(m.iter().collect(), [(1, "one"), (2, "two"), (3, "three")])
}

///|
test "to_array" {
  let m = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  @test.assert_eq(m.to_array(), [(1, "one"), (2, "two"), (3, "three")])
}

///|
test "keys" {
  let m = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  @test.assert_eq(m.keys().collect(), [1, 2, 3])
}

///|
test "values" {
  let m = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  @test.assert_eq(m.values().collect(), ["one", "two", "three"])
}

///|
test "equal" {
  let m1 = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let m2 = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let m3 = @sorted_map.SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
  ])
  inspect(m1 == m2, content="true")
  inspect(m1 == m3, content="false")
}

///|
test "compare" {
  let xss : Array[@sorted_map.SortedMap[Int32, Int32]] = @quickcheck.samples(5)
  for xs in xss {
    for ys in xss {
      @test.assert_eq(
        xs.compare(ys).compare(0),
        xs.to_array().compare(ys.to_array()).compare(0),
      )
    }
  }
}

///|
test "show" {
  let m = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  debug_inspect(
    m,
    content=(
      #|<SortedMap: { 1: "one", 2: "two", 3: "three" }>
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
test "from_iter duplicate keeps first key and last value" {
  let m = @sorted_map.from_iter(
    [
      ({ rank: 1, label: "first", }, "a"),
      ({ rank: 1, label: "second", }, "b"),
      ({ rank: 2, label: "third", }, "c"),
    ].iter(),
  )
  @test.assert_eq(m.to_array().map(kv => (kv.0.label, kv.1)), [
    ("first", "b"),
    ("third", "c"),
  ])
}

///|
test "from_iter large unordered duplicate keeps first key and last value" {
  let items = Array::makei(70, i => {
    if i == 5 {
      ({ rank: 10, label: "first", }, "a")
    } else if i == 50 {
      ({ rank: 10, label: "second", }, "b")
    } else {
      ({ rank: 1000 - i, label: "other-\{i}", }, "other")
    }
  })
  let m = @sorted_map.from_iter(items.iter())
  let matched = [ for k, v in m if k.rank == 10 => (k.label, v) ]
  @test.assert_eq(matched, [("first", "b")])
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
test "from_iter descending keys build ascending" {
  debug_inspect(
    @sorted_map.from_iter([(3, 3), (2, 2), (1, 1)].iter()),
    content=(
      #|<SortedMap: { 1: 1, 2: 2, 3: 3 }>
    ),
  )
}

///|
test "from_iter descending duplicate keeps first key and last value" {
  let m = @sorted_map.from_iter(
    [
      ({ rank: 2, label: "top", }, "a"),
      ({ rank: 1, label: "first", }, "b"),
      ({ rank: 1, label: "second", }, "c"),
    ].iter(),
  )
  @test.assert_eq(m.to_array().map(kv => (kv.0.label, kv.1)), [
    ("first", "c"),
    ("top", "a"),
  ])
}

///|
test "from_iter small unsorted duplicate keeps last value" {
  let m = @sorted_map.from_iter([(3, "a"), (1, "b"), (3, "c"), (2, "d")].iter())
  @test.assert_eq(m.to_array(), [(1, "b"), (2, "d"), (3, "c")])
}

///|
test "hash" {
  let map1 = @sorted_map.SortedMap([("one", 1), ("two", 2)])
  let map2 = @sorted_map.SortedMap([("one", 1), ("two", 2)])
  inspect(Hash::hash(map1) == Hash::hash(map2), content="true")
  let map3 = @sorted_map.SortedMap([("two", 2), ("one", 1)])
  inspect(Hash::hash(map1) == Hash::hash(map3), content="true")
  let map4 = @sorted_map.SortedMap([("one", 1), ("two", 2), ("three", 3)])
  inspect(Hash::hash(map1) == Hash::hash(map4), content="false")
}

///|
test "@immut/sorted_map.merge" {
  let map1 = @sorted_map.SortedMap([(1, "a"), (2, "b")])
  let map2 = @sorted_map.SortedMap([(2, "c"), (3, "d")])
  let merged = map1.merge(map2)
  debug_inspect(merged.get(1), content="Some(\"a\")")
  debug_inspect(merged.get(2), content="Some(\"c\")")
  debug_inspect(merged.get(3), content="Some(\"d\")")
  inspect(merged.length(), content="3")
  // Verify original maps are unchanged (immutable)
  debug_inspect(map1.get(2), content="Some(\"b\")")
  inspect(map1.length(), content="2")
}

///|
test "@immut/sorted_map.merge empty maps" {
  let map1 : @sorted_map.SortedMap[Int32, String] = @sorted_map.empty()
  let map2 = @sorted_map.SortedMap([(1, "a"), (2, "b")])
  let merged1 = map1.merge(map2)
  debug_inspect(merged1.to_array(), content="[(1, \"a\"), (2, \"b\")]")
  let merged2 = map2.merge(map1)
  debug_inspect(merged2.to_array(), content="[(1, \"a\"), (2, \"b\")]")
  let merged3 = map1.merge(map1)
  inspect(merged3.length(), content="0")
}

///|
test "@immut/sorted_map.merge with overlapping keys" {
  let map1 = @sorted_map.SortedMap([(1, "one"), (2, "two"), (3, "three")])
  let map2 = @sorted_map.SortedMap([(2, "TWO"), (3, "THREE"), (4, "FOUR")])
  let merged = map1.merge(map2)
  debug_inspect(merged.get(1), content="Some(\"one\")")
  debug_inspect(merged.get(2), content="Some(\"TWO\")")
  debug_inspect(merged.get(3), content="Some(\"THREE\")")
  debug_inspect(merged.get(4), content="Some(\"FOUR\")")
  inspect(merged.length(), content="4")
}

///|
fn raises(f : () -> Unit raise) -> Bool {
  try f() catch {
    _ => true
  } noraise {
    _ => false
  }
}

///|
test "higher-order functions propagate callback errors" {
  let m = @sorted_map.SortedMap([(1, "a"), (2, "b"), (3, "c")])
  let seen = []
  let r1 = raises(() => {
    m.each((k, _) => {
      seen.push(k)
      if k == 2 {
        fail("stop at 2")
      }
    })
  })
  inspect(r1, content="true")
  debug_inspect(seen, content="[1, 2]")
  inspect(
    raises(() => m.eachi((i, _, _) => if i == 1 { fail("stop at index 1") })),
    content="true",
  )
  inspect(
    raises(() => {
      ignore(
        m.fold(init=0, (acc, k, _) => {
          if k == 3 {
            fail("stop at 3")
          }
          acc + k
        }),
      )
    }),
    content="true",
  )
  inspect(
    raises(() => {
      ignore(
        m.rev_fold(init="", (acc, k, v) => {
          if k == 1 {
            fail("stop at 1")
          }
          acc + v
        }),
      )
    }),
    content="true",
  )
  inspect(
    raises(() => {
      ignore(
        m.map((k, _) => {
          if k == 2 {
            fail("stop at 2")
          }
          k
        }),
      )
    }),
    content="true",
  )
  // Non-raising callbacks keep working without `try`.
  inspect(m.fold(init=0, (acc, k, _) => acc + k), content="6")
  inspect(m.rev_fold(init="", (acc, _, v) => acc + v), content="cba")
}

///|
test "remove of an absent key returns the original map" {
  let empty : @sorted_map.SortedMap[Int32, Int32] = @sorted_map.empty()
  inspect(physical_equal(empty.remove(1), empty), content="true")
  let m = @sorted_map.SortedMap(Array::makei(100, i => (i * 2, i)))
  // absent keys below, between, and above the present ones
  for key in [-1, 1, 51, 99, 199, 1000] {
    @test.assert_eq(physical_equal(m.remove(key), m), true)
  }
  // removing a present key still builds a new map
  let removed = m.remove(50)
  inspect(physical_equal(removed, m), content="false")
  inspect(removed.length(), content="99")
  inspect(removed.contains(50), content="false")
}

///|
test "SortedMap from empty array" {
  let m : @sorted_map.SortedMap[Int32, String] = SortedMap([])
  inspect(m.is_empty(), content="true")
  inspect(m.insert(1, "a").length(), content="1")
}
