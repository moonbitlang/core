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
test "List constructor" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(ls, content="<List: [1, 2, 3, 4, 5]>")
  debug_inspect(el, content="<List: []>")
}

///|
test "pipe" {
  debug_inspect(
    1 |> x => { @list.List::prepend(List([]), x) },
    content="<List: [1]>",
  )
}

///|
test "length" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.length(), content="5")
  debug_inspect(@list.singleton(11), content="<List: [11]>")
}

///|
test "iter" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let failed = for i, x in ls; failed = false {
    if x != i + 1 {
      continue true
    } else {
      continue failed
    }
  } nobreak {
    failed
  }
  debug_inspect(failed, content="false")
}

///|
test "iteri" {
  let mut v = 0
  let mut failed = false
  let ls = @list.List([1, 2, 3, 4, 5])
  for i, x in ls {
    if x != i + 1 || i != v {
      failed = true
    }
    v += 1
  }
  debug_inspect(failed, content="false")
}

///|
test "iter2" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let mut failed = false
  let it = ls.iter2()
  for i, x in it {
    if x != i + 1 {
      failed = true
    }
  }
  debug_inspect(failed, content="false")
}

///|
test "map" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs : @list.List[Int32] = List([])
  debug_inspect(ls.map(x => x * 2), content="<List: [2, 4, 6, 8, 10]>")
  debug_inspect(rs.map(x => x * 2), content="<List: []>")
}

///|
test "map and mapi preserve the order and multiplicity of visits" {
  let xs = @list.List([4, 8, 3])
  let seen = []
  let it = xs.map(x => {
    seen.push(x)
    x + 1
  })
  assert_eq(it.to_array(), [5, 9, 4])
  assert_eq(seen, [4, 8, 3])
  seen.clear()
  let indexed = xs.mapi((i, x) => {
    seen.push(x)
    i + x
  })
  assert_eq(indexed.to_array(), [4, 9, 5])
  assert_eq(seen, [4, 8, 3])
}

///|
test "mapi" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(ls.mapi((i, x) => i * x), content="<List: [0, 2, 6, 12, 20]>")
  debug_inspect(el.mapi((i, x) => i * x), content="<List: []>")
}

///|
test "map visits head to tail and rev_map reverses only the result" {
  let input = @list.List([4, 8, 3])
  let seen = []
  let log = x => {
    seen.push(x)
    x + 1
  }
  assert_eq(input.map(log).to_array(), [5, 9, 4])
  assert_eq(seen, [4, 8, 3])
  seen.clear()
  assert_eq(input.rev_map(log).to_array(), [4, 9, 5])
  assert_eq(seen, [4, 8, 3])
}

///|
test "rev_map" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs : @list.List[Int32] = List([])
  debug_inspect(ls.rev_map(x => x * 2), content="<List: [10, 8, 6, 4, 2]>")
  debug_inspect(rs.rev_map(x => x * 2), content="<List: []>")
}

///|
test "to_array" {
  let list = @list.List([1, 2, 3, 4, 5])
  let empty : @list.List[Int32] = List([])
  let array = list.to_array()
  let earray = empty.to_array()
  debug_inspect(array, content="[1, 2, 3, 4, 5]")
  debug_inspect(earray, content="[]")
}

///|
test "filter and filter_map visit each item including rejected items" {
  let xs = @list.List([4, 8, 3])
  let seen = []
  let ys = xs.filter(x => {
    seen.push(x)
    x < 6
  })
  assert_eq(ys.to_array(), [4, 3])
  assert_eq(seen, [4, 8, 3])
  seen.clear()
  let zs = xs.filter_map(x => {
    seen.push(x)
    if x < 6 {
      Some(x)
    } else {
      None
    }
  })
  assert_eq(zs.to_array(), [4, 3])
  assert_eq(seen, [4, 8, 3])
}

///|
test "filter" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs : @list.List[Int32] = List([])
  debug_inspect(ls.filter(x => x % 2 == 0), content="<List: [2, 4]>")
  debug_inspect(rs.filter(x => x % 2 == 0), content="<List: []>")
}

///|
test "all and any stop immediately at the decisive item" {
  let xs = @list.List([4, 8, 3])
  let seen = []
  assert_false(
    xs.all(x => {
      seen.push(x)
      x < 8
    }),
  )
  assert_eq(seen, [4, 8])
  seen.clear()
  assert_true(
    xs.any(x => {
      seen.push(x)
      x == 8
    }),
  )
  assert_eq(seen, [4, 8])
}

///|
test "all" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.all(x => x > 0), content="true")
  debug_inspect(ls.all(x => x > 1), content="false")
}

///|
test "any" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.any(x => x > 4), content="true")
  debug_inspect(ls.any(x => x > 5), content="false")
}

///|
test "unsafe_tail" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.unsafe_tail(), content="<List: [2, 3, 4, 5]>")
}

///|
#panic
test "unsafe_tail (panic)" {
  let ls : @list.List[Int32] = List([])
  debug_inspect(ls.unsafe_tail())
}

///|
test "head_exn" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.head(), content="Some(1)")
}

///|
test "head" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(ls.head(), content="Some(1)")
  debug_inspect(el.head(), content="None")
}

///|
test "last" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.last(), content="Some(5)")
}

///|
test "concat" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs = @list.List([6, 7, 8, 9, 10])
  debug_inspect(ls.concat(List([])), content="<List: [1, 2, 3, 4, 5]>")
  debug_inspect(
    (List([]) : @list.List[Int32]).concat(rs),
    content="<List: [6, 7, 8, 9, 10]>",
  )
  debug_inspect(
    ls.concat(rs),
    content="<List: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]>",
  )
}

///|
test "rev_concat" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs = @list.List([6, 7, 8, 9, 10])
  debug_inspect(
    @list.List([]).rev_concat(ls),
    content="<List: [1, 2, 3, 4, 5]>",
  )
  debug_inspect(rs.rev_concat(List([])), content="<List: [10, 9, 8, 7, 6]>")
  debug_inspect(
    ls.rev_concat(rs),
    content="<List: [5, 4, 3, 2, 1, 6, 7, 8, 9, 10]>",
  )
}

///|
test "rev" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs = @list.List([5, 4, 3, 2, 1])
  debug_inspect(rs.rev(), content="<List: [1, 2, 3, 4, 5]>")
  debug_inspect(ls.rev().rev(), content="<List: [1, 2, 3, 4, 5]>")
}

///|
test "fold" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(el.fold(init=0, (acc, x) => acc + x), content="0")
  debug_inspect(ls.fold(init=0, (acc, x) => acc + x), content="15")
}

///|
test "rev_fold" {
  let ls = @list.List(["1", "2", "3", "4", "5"])
  let el : @list.List[String] = List([])
  debug_inspect(
    ls.rev().fold(init="", (acc, x) => x + acc),
    content=(
      #|"12345"
    ),
  )
  debug_inspect(
    el.rev().fold(init="init", (acc, x) => x + acc),
    content=(
      #|"init"
    ),
  )
}

///|
test "fold and foldi visit the accumulator exactly once per step" {
  let xs = @list.List([4, 8, 3])
  let seen = []
  let sum = xs.fold(init=0, (acc, x) => {
    seen.push(acc)
    acc + x
  })
  assert_eq(sum, 15)
  assert_eq(seen, [0, 4, 12])
  seen.clear()
  let indexed = xs.foldi(init=0, (i, acc, x) => {
    seen.push(i)
    acc + x
  })
  assert_eq(indexed, 15)
  assert_eq(seen, [0, 1, 2])
}

///|
test "foldi" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(ls.foldi(init=0, (i, acc, x) => acc + i * x), content="40")
  debug_inspect(el.foldi(init=0, (i, acc, x) => acc + i * x), content="0")
}

///|
test "rev_foldi" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let el : @list.List[Int32] = List([])
  debug_inspect(
    ls.rev().foldi(init=0, (i, acc, x) => x * i + acc),
    content="20",
  )
  debug_inspect(el.rev().foldi(init=0, (i, acc, x) => x * i + acc), content="0")
}

///|
test "zip" {
  let ls = @list.List([1, 2, 3, 4, 5])
  let rs = @list.List([6, 7, 8, 9, 10])
  debug_inspect(
    ls.zip(rs),
    content="<List: [(1, 6), (2, 7), (3, 8), (4, 9), (5, 10)]>",
  )
}

///|
test "flat_map invokes the callback for the first, middle and last items once" {
  let seen = []
  let ys = @list.List([4, 8, 3]).flat_map(x => {
    seen.push(x)
    List([x, x])
  })
  assert_eq(ys.to_array(), [4, 4, 8, 8, 3, 3])
  assert_eq(seen, [4, 8, 3])
}

///|
test "flat_map" {
  let ls = @list.List([1, 2, 3])
  let rs : @list.List[Int32] = List([])
  debug_inspect(rs.flat_map(x => List([x, x * 2])), content="<List: []>")
  debug_inspect(
    ls.flat_map(x => List([x, x * 2])),
    content="<List: [1, 2, 2, 4, 3, 6]>",
  )
}

///|
test "flat_map single element" {
  let ls = @list.List([1])
  debug_inspect(ls.flat_map(x => List([x])), content="<List: [1]>")
}

///|
test "filter_map" {
  let ls = @list.List([4, 2, 2, 6, 3, 1])
  let rs : @list.List[Int32] = List([])
  debug_inspect(
    ls.filter_map(x => if x >= 3 { Some(x) } else { None }),
    content="<List: [4, 6, 3]>",
  )
  debug_inspect(
    rs.filter_map(x => if x >= 3 { Some(x) } else { None }),
    content="<List: []>",
  )
}

///|
test "nth" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.nth(0), content="Some(1)")
  debug_inspect(ls.nth(1), content="Some(2)")
  debug_inspect(ls.nth(20), content="None")
}

///|
test "repeat" {
  debug_inspect(@list.repeat(5, 1), content="<List: [1, 1, 1, 1, 1]>")
  debug_inspect(@list.repeat(0, 10), content="<List: []>")
}

///|
#panic
test "List::repeat negative" {
  let _ = @list.repeat(-1, 0)
}

///|
test "intersperse" {
  let ls = @list.List(["1", "2", "3", "4", "5"])
  let el : @list.List[String] = List([])
  debug_inspect(
    ls.intersperse("|"),
    content=(
      #|<List: ["1", "|", "2", "|", "3", "|", "4", "|", "5"]>
    ),
  )
  debug_inspect(el.intersperse("|"), content="<List: []>")
}

///|
test "is_empty" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.is_empty(), content="false")
  debug_inspect((List([]) : @list.List[Unit]).is_empty(), content="true")
}

///|
test "unzip" {
  let ls = @list.List([(1, 2), (3, 4), (5, 6)])
  let (a, b) = ls.unzip()
  debug_inspect(a, content="<List: [1, 3, 5]>")
  debug_inspect(b, content="<List: [2, 4, 6]>")
}

///|
test "flatten" {
  let ls = @list.List([@list.List([1, 2, 3]), List([4, 5, 6]), List([7, 8, 9])])
  let el : @list.List[@list.List[Int32]] = List([])
  debug_inspect(ls.flatten(), content="<List: [1, 2, 3, 4, 5, 6, 7, 8, 9]>")
  debug_inspect(el.flatten(), content="<List: []>")
}

///|
test "flatten with empty head" {
  let ls = @list.List([(List([]) : @list.List[Int32]), List([1, 2])])
  debug_inspect(ls.flatten(), content="<List: [1, 2]>")
}

///|
test "flatten single list" {
  let ls = @list.List([@list.List([1, 2])])
  debug_inspect(ls.flatten(), content="<List: [1, 2]>")
}

///|
test "maximum" {
  let ls = @list.List([1, 123, 52, 3, 6, 0, -6, -76])
  debug_inspect(ls.maximum(), content="Some(123)")
}

///|
test "minimum" {
  let ls = @list.List([1, 123, 52, 3, 6, 0, -6, -76])
  debug_inspect(ls.minimum(), content="Some(-76)")
}

///|
test "sort" {
  let ls = @list.List([1, 123, 52, 3, 6, 0, -6, -76])
  let el : @list.List[Int32] = List([])
  debug_inspect(el.sort(), content="<List: []>")
  debug_inspect(ls.sort(), content="<List: [-76, -6, 0, 1, 3, 6, 52, 123]>")
}

///|
test "sort-stack-safety" {
  let arr = FixedArray::makei(100_000, x => x)
  arr.rev_in_place()
  let ls = @list.List(arr)
  ls.sort() |> ignore
}

///|
test "contain" {
  let ls = @list.List([1, 2, 3])
  debug_inspect(ls.contains(1), content="true")
  debug_inspect(ls.contains(2), content="true")
  debug_inspect(ls.contains(3), content="true")
  debug_inspect(ls.contains(0), content="false")
  debug_inspect(ls.contains(4), content="false")
}

///|
test "unfold" {
  let ls = @list.unfold(init=0, i => {
    if i == 3 {
      None
    } else {
      Some((i, i + 1))
    }
  })
  debug_inspect(ls, content="<List: [0, 1, 2]>")
}

///|
test "rev_unfold" {
  let ls = @list.rev_unfold(init=0, i => {
    if i == 3 {
      None
    } else {
      Some((i, i + 1))
    }
  })
  debug_inspect(ls, content="<List: [2, 1, 0]>")
}

///|
test "take" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.take(3), content="<List: [1, 2, 3]>")
  debug_inspect(ls.take(-1), content="<List: []>")
  debug_inspect(ls.take(7), content="<List: [1, 2, 3, 4, 5]>")
  debug_inspect(ls.take(0), content="<List: []>")
  debug_inspect(ls.take(5), content="<List: [1, 2, 3, 4, 5]>")
}

///|
test "drop" {
  let ls = @list.List([1, 2, 3, 4, 5]).drop(3)
  let el : @list.List[Int32] = List([])
  debug_inspect(ls, content="<List: [4, 5]>")
  debug_inspect(ls.drop(-10), content="<List: [4, 5]>")
  debug_inspect(ls.drop(10), content="<List: []>")
  debug_inspect(ls.drop(2), content="<List: []>")
  debug_inspect(ls.drop(0), content="<List: [4, 5]>")
  debug_inspect(el.drop(0), content="<List: []>")
}

///|
test "take_while" {
  let ls = @list.List([0, 1, 2, 3, 4]).take_while(x => x < 3)
  let el : @list.List[Int32] = @list.List([]).take_while(_e => true)
  debug_inspect(ls, content="<List: [0, 1, 2]>")
  debug_inspect(el, content="<List: []>")
}

///|
test "drop_while leaves the suffix after the first rejection untouched" {
  let visits = []
  let out = @list.List([4, 8, 3]).drop_while(x => {
    visits.push(x)
    x < 8
  })
  assert_eq(out.to_array(), [8, 3])
  assert_eq(visits, [4, 8])
}

///|
test "drop_while" {
  let ls = @list.List([0, 1, 2, 3, 4]).drop_while(x => x < 3)
  let el : @list.List[Int32] = @list.List([]).drop_while(_e => true)
  debug_inspect(ls, content="<List: [3, 4]>")
  debug_inspect(el, content="<List: []>")
}

///|
test "scan_left" {
  let el = @list.List([]).scan_left(init=0, (acc, x) => acc + x)
  let ls = @list.List([1, 2, 3, 4, 5]).scan_left(init=0, (acc, x) => acc + x)
  let ls2 = @list.List([1, 2, 3, 4]).scan_left(init=100, (acc, x) => acc - x)
  debug_inspect(el, content="<List: [0]>")
  debug_inspect(ls, content="<List: [0, 1, 3, 6, 10, 15]>")
  debug_inspect(ls2, content="<List: [100, 99, 97, 94, 90]>")
}

///|
test "scan_left calls f once per element" {
  // Verify that scan_left evaluates f exactly once per element,
  // not twice (which was the previous bug)
  let mut call_count = 0
  let result = @list.List([1, 2, 3]).scan_left(init=0) <| fn(acc, x) {
    call_count += 1
    acc + x
  }
  debug_inspect(result, content="<List: [0, 1, 3, 6]>")
  // Should be called exactly 3 times (once per element), not 6
  assert_eq(call_count, 3)
}

///|
test "scan_right" {
  let el = @list.List([]).scan_right(init=0, (acc, x) => x + acc)
  let ls = @list.List([1, 2, 3, 4]).scan_right(init=0, (acc, x) => x + acc)
  let ls2 = @list.List([1, 2, 3, 4]).scan_right(init=100, (acc, x) => x - acc)
  debug_inspect(el, content="<List: [0]>")
  debug_inspect(ls, content="<List: [10, 9, 7, 4, 0]>")
  debug_inspect(ls2, content="<List: [98, -97, 99, -96, 100]>")
}

///|
test "lookup" {
  let ls = @list.List([(1, "a"), (2, "b"), (3, "c")])
  let el : @list.List[(Int32, Int32)] = List([])
  debug_inspect(el.lookup(1), content="None")
  debug_inspect(
    ls.lookup(3),
    content=(
      #|Some("c")
    ),
  )
  debug_inspect(ls.lookup(4), content="None")
}

///|
test "find and find_index stop at the first match" {
  let xs = @list.List([4, 8, 3])
  let seen = []
  assert_eq(
    xs.find(x => {
      seen.push(x)
      x == 8
    }),
    Some(8),
  )
  assert_eq(seen, [4, 8])
  seen.clear()
  assert_eq(
    xs.find_index(x => {
      seen.push(x)
      x == 8
    }),
    Some(1),
  )
  assert_eq(seen, [4, 8])
}

///|
test "find" {
  debug_inspect(
    @list.List([1, 3, 5, 8]).find(element => element % 2 == 0),
    content="Some(8)",
  )
  debug_inspect(
    @list.List([1, 3, 5, 7]).find(element => element % 2 == 0),
    content="None",
  )
  debug_inspect(
    (List([]) : @list.List[Int32]).find(element => element % 2 == 0),
    content="None",
  )
}

///|
test "find_with_index" {
  debug_inspect(
    @list.List([1, 3, 5, 8]).find_with_index((i, element) => {
      element % 2 == 0 && i == 3
    }),
    content="Some(8)",
  )
  debug_inspect(
    @list.List([1, 3, 8, 5]).find_with_index((i, element) => {
      element % 2 == 0 && i == 3
    }),
    content="None",
  )
  debug_inspect(
    (List([]) : @list.List[Int32]).find_with_index((i, element) => {
      element % 2 == 0 && i == 3
    }),
    content="None",
  )
}

///|
#warnings("-deprecated")
test "findi keeps element-first callback order" {
  let xs = @list.List(["a", "b"])
  assert_true(
    xs.findi((element, index) => element == "b" && index == 1) == Some("b"),
  )
}

///|
test "remove_at" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.remove_at(2), content="<List: [1, 2, 4, 5]>")
  debug_inspect(ls.remove_at(0), content="<List: [2, 3, 4, 5]>")
  debug_inspect(
    @list.List(["a", "b", "c", "d", "e"]).remove_at(2),
    content=(
      #|<List: ["a", "b", "d", "e"]>
    ),
  )
  debug_inspect(
    @list.List(["a", "b", "c", "d", "e"]).remove_at(5),
    content=(
      #|<List: ["a", "b", "c", "d", "e"]>
    ),
  )
}

///|
test "remove" {
  debug_inspect(
    @list.List([1, 2, 3, 4, 5]).remove(3),
    content="<List: [1, 2, 4, 5]>",
  )
  debug_inspect(
    @list.List(["a", "b", "c", "d", "e"]).remove("c"),
    content=(
      #|<List: ["a", "b", "d", "e"]>
    ),
  )
  debug_inspect(
    @list.List(["a", "b", "c", "d", "e"]).remove("f"),
    content=(
      #|<List: ["a", "b", "c", "d", "e"]>
    ),
  )
}

///|
test "has_prefix" {
  debug_inspect(
    @list.List([1, 2, 3, 4, 5]).has_prefix(List([1, 2, 3])),
    content="true",
  )
  debug_inspect(
    @list.List([1, 2, 3, 4, 5]).has_prefix(List([3, 2, 3])),
    content="false",
  )
  debug_inspect(@list.List([]).has_prefix(List([1, 2, 3])), content="false")
}

///|
test "equal" {
  debug_inspect(@list.List([1, 2, 3]) == List([1, 2, 3]), content="true")
  debug_inspect(@list.List([1, 2, 3]) == List([1, 3, 3]), content="false")
  debug_inspect(@list.List([]) == List([1]), content="false")
}

///|
test "has_suffix" {
  debug_inspect(
    @list.List([1, 2, 3, 4, 5]).has_suffix(List([3, 4, 5])),
    content="true",
  )
  debug_inspect(
    @list.List([1, 2, 3, 4, 5]).has_suffix(List([3, 4, 6])),
    content="false",
  )
}

///|
test "intercalate" {
  let ls = @list.List([@list.List([1, 2, 3]), List([4, 5, 6]), List([7, 8, 9])])
  let el : @list.List[@list.List[Int32]] = List([])
  debug_inspect(
    ls.intercalate(List([0])),
    content="<List: [1, 2, 3, 0, 4, 5, 6, 0, 7, 8, 9]>",
  )
  debug_inspect(el.intersperse(List([1])), content="<List: []>")
}

///|
test "default" {
  let ls : @list.List[Int32] = Default::default()
  debug_inspect(ls, content="<List: []>")
}

///|
test "iter_map_fold" {
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(
    ls.iter().map(x => x + 1).fold(init=0, (a, b) => a + b),
    content="20",
  )
}

///|
#warnings("-deprecated")
test "Show::output for a non-empty list" {
  let buf = StringBuilder(capacity=100)
  let list = @list.List([1, 2, 3, 4, 5])
  Show::output(list, buf)
  debug_inspect(
    buf,
    content=(
      #|"@list.from_array([1, 2, 3, 4, 5])"
    ),
  )
}

///|
#warnings("-deprecated")
test "Show::output for an empty list" {
  let buf = StringBuilder(capacity=100)
  let list : @list.List[Int32] = List([])
  Show::output(list, buf)
  debug_inspect(
    buf,
    content=(
      #|"@list.from_array([])"
    ),
  )
}

///|
test "List::to_json with non-empty list" {
  let list = @list.List([1, 2, 3, 4, 5])
  @json.json_inspect(ToJson::to_json(list), content=[1, 2, 3, 4, 5])
}

///|
test "List::to_json with empty list" {
  let list : @list.List[Int32] = List([])
  @json.json_inspect(ToJson::to_json(list), content=[])
}

///|
test "List from_json round-trip" {
  for xs in (@quickcheck.samples(20) : Array[@list.List[Int32]]) {
    @debug.assert_eq(xs, @json.from_json(Json(xs)))
  }
}

///|
test "to_json/from_json" {
  let list = @list.List([1, 2, 3, 4, 5])
  let json_expected : Json = [1, 2, 3, 4, 5]
  @json.json_inspect(list, content=json_expected)
  let list2 : @list.List[Int32] = @json.from_json(json_expected)
  @json.json_inspect(list2, content=json_expected)
  let v : Result[@list.List[Int32], @json.JsonDecodeError] = Ok(
    @json.from_json({ "a": 1 }),
  ) catch {
    e => Err(e)
  }
  @json.json_inspect(v, content={
    "Err": ["JsonDecodeError", ["", "@list.from_json: expected array"]],
  })
  let v2 : @list.List[Int32] = @json.from_json([1, 2, 3, 4])
  @json.json_inspect(v2, content=[1, 2, 3, 4])
}

///|
test "eachi" {
  let list = @list.List([1, 2, 3, 4, 5])
  let mut acc = 0
  list.eachi((i, x) => acc += x * i)
  debug_inspect(acc, content="40")
}

///|
test "List::head_exn with non-empty list" {
  let list = @list.List([1, 2, 3, 4, 5])
  let head = list.head()
  assert_true(head == Some(1))
}

///|
test "List::last with non-empty list" {
  let list = @list.List([1, 2, 3, 4, 5])
  let last = list.last()
  assert_true(last == Some(5))
}

///|
test "List::zip with lists of equal length" {
  let list1 = @list.List([1, 2, 3])
  let list2 = @list.List(["a", "b", "c"])
  let zipped = list1.zip(list2)
  let expected = @list.List([(1, "a"), (2, "b"), (3, "c")])
  @debug.assert_eq(zipped, expected)
}

///|
test "@list.zip with empty list" {
  debug_inspect(
    @list.List([1]).zip((List([]) : @list.List[Int32])),
    content="<List: []>",
  )
}

///|
test "List::nth_exn with valid index" {
  let list = @list.List([1, 2, 3, 4, 5])
  let nth = list.nth(2)
  assert_true(nth == Some(3))
}

///|
test "List::maximum with non-empty list" {
  let list = @list.List([1, 3, 5, 2, 4])
  let max = list.maximum()
  assert_true(max == Some(5))
}

///|
test "@list.maximum with empty list" {
  debug_inspect((List([]) : @list.List[Int32]).maximum(), content="None")
}

///|
test "List::minimum with non-empty list" {
  let list = @list.List([1, 3, 5, 2, 4])
  let min = list.minimum()
  assert_true(min == Some(1))
}

///|
test "@list.minimum with empty list" {
  debug_inspect((List([]) : @list.List[Int32]).minimum(), content="None")
}

///|
test "add" {
  debug_inspect(@list.List([1]) + List([]), content="<List: [1]>")
  debug_inspect(@list.List([]) + List([1]), content="<List: [1]>")
  debug_inspect(@list.List([1]) + List([1]), content="<List: [1, 1]>")
  debug_inspect(
    (List([]) : @list.List[Int32]) + (List([]) : @list.List[Int32]),
    content="<List: []>",
  )
}

///|
test "from_iter multiple elements iter" {
  debug_inspect(@list.from_iter([|1, 2, 3|]), content="<List: [1, 2, 3]>")
}

///|
test "from_iter_rev multiple elements iter" {
  debug_inspect(@list.from_iter_rev([|1, 2, 3|]), content="<List: [3, 2, 1]>")
}

///|
test "from_iter single element iter" {
  debug_inspect(@list.from_iter([|1|]), content="<List: [1]>")
}

///|
test "from_iter empty iter" {
  let pq : @list.List[Int32] = @list.from_iter([||])
  debug_inspect(pq, content="<List: []>")
}

///|
test "hash" {
  let l1 = @list.List([1, 2, 3, 4, 5])
  let l2 = @list.List([1, 2, 3, 4, 5])
  debug_inspect(Hash::hash(l1) == Hash::hash(l2), content="true")
  let l3 = @list.List([5, 4, 3, 2, 1])
  debug_inspect(Hash::hash(l1) == Hash::hash(l3), content="false")
  let l4 : @list.List[Int32] = List([])
  debug_inspect(Hash::hash(l1) == Hash::hash(l4), content="false")
  debug_inspect(Hash::hash(l4) == Hash::hash(l4), content="true")
}

///|
test "immutability" {
  let l1 = @list.List([1, 2])
  let l2 = @list.List([l1, l1, l1, l1]).flatten()
  debug_inspect(l2, content="<List: [1, 2, 1, 2, 1, 2, 1, 2]>")
  debug_inspect(l1, content="<List: [1, 2]>")
  let l3 = l1.flat_map(_ => l1)
  debug_inspect(l3, content="<List: [1, 2, 1, 2]>")
  debug_inspect(l1, content="<List: [1, 2]>")
}

///|
test "advanced list manipulations" {
  // Test multiple operations chained together
  let l = @list.List([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])

  // Filter even numbers, double them, and take first 3
  let result = l.filter(x => x % 2 == 0).map(x => x * 2).take(3)
  debug_inspect(result, content="<List: [4, 8, 12]>")

  // Perform multiple transformations and ensure original list stays unchanged
  let orig = @list.List([3, 1, 4, 1, 5, 9, 2, 6])
  let sorted = orig.sort()
  let filtered = orig.filter(x => x > 3)
  let mapped = orig.map(x => x * x)
  debug_inspect(orig, content="<List: [3, 1, 4, 1, 5, 9, 2, 6]>")
  debug_inspect(sorted, content="<List: [1, 1, 2, 3, 4, 5, 6, 9]>")
  debug_inspect(filtered, content="<List: [4, 5, 9, 6]>")
  debug_inspect(mapped, content="<List: [9, 1, 16, 1, 25, 81, 4, 36]>")
}

///|
test "scan_right complex operations" {
  // Test scan_right with more complex operations
  let l1 = @list.List([1, 2, 3, 4])

  // Calculate running product from right to left
  let products = l1.scan_right(init=1, (acc, x) => x * acc)
  debug_inspect(products, content="<List: [24, 24, 12, 4, 1]>")

  // Test with string concatenation
  let l2 = @list.List(["a", "b", "c"])
  let concat = l2.scan_right(init="", (acc, x) => x + acc)
  debug_inspect(
    concat,
    content=(
      #|<List: ["abc", "bc", "c", ""]>
    ),
  )

  // Test with more complex function
  let l3 = @list.List([10, 5, 8, 2])
  let result = l3.scan_right(init=0, (acc, x) => if x > acc { x } else { acc })
  debug_inspect(result, content="<List: [10, 8, 8, 2, 0]>")
}

///|
test "drop advanced cases" {
  // Test drop with various edge cases
  let l = @list.List([1, 2, 3, 4, 5])

  // Drop negative number (should be treated as 0)
  debug_inspect(l.drop(-3), content="<List: [1, 2, 3, 4, 5]>")

  // Drop exact length
  debug_inspect(l.drop(5), content="<List: []>")

  // Drop more than length
  debug_inspect(l.drop(10), content="<List: []>")

  // Drop from empty list
  let empty : @list.List[Int32] = List([])
  debug_inspect(empty.drop(3), content="<List: []>")

  // Drop 0
  debug_inspect(l.drop(0), content="<List: [1, 2, 3, 4, 5]>")
}

///|
test "list manual grouping implementation" {
  // Test manual grouping implementation
  let mixed = @list.List([1, 2, 3, 4, 5, 6, 7, 8, 9])

  // Manually implement partition for even/odd
  let evens = mixed.filter(x => x % 2 == 0)
  let odds = mixed.filter(x => x % 2 != 0)

  // Check our manual implementation
  debug_inspect(evens, content="<List: [2, 4, 6, 8]>")
  debug_inspect(odds, content="<List: [1, 3, 5, 7, 9]>")
  debug_inspect(evens.length(), content="4")
  debug_inspect(odds.length(), content="5")
}

///|
test "equality" {
  // Test equality operators
  let l1 = @list.List([1, 2, 3])
  let l2 = @list.List([1, 2, 3])
  let l3 = @list.List([1, 2, 4])
  let l4 = @list.List([1, 2])
  let l5 = @list.List([1, 2, 3, 4])

  // Test equality
  assert_true(l1 == l2)
  assert_true(l1 != l3)
  assert_true(l1 != l4)
  assert_true(l1 != l5)
}

///|
test "advanced folding operations" {
  let l = @list.List([1, 2, 3, 4, 5])

  // Test fold for sum of squares
  let result = l.fold(init=0, (acc, x) => acc + x * x)
  debug_inspect(result, content="55")

  // Test fold with more complex operations
  let texts = @list.List(["hello", "world", "moonbit"])
  let counts = texts.fold(init=0, (acc, s) => acc + s.length())
  debug_inspect(counts, content="17")

  // Test with multiple fold operations
  let list = @list.List([10, 20, 30, 40, 50])
  let sum = list.fold(init=0, (acc, x) => acc + x)
  let max = list.fold(init=list.head().unwrap(), (acc, x) => {
    if x > acc {
      x
    } else {
      acc
    }
  })
  let product = list.fold(init=1, (acc, x) => acc * x)
  debug_inspect(sum, content="150")
  debug_inspect(max, content="50")
  debug_inspect(product, content="12000000")
}

///|
test "remove_at edge cases" {
  let l = @list.List([1, 2, 3, 4, 5])

  // Remove at negative index (should not change list)
  debug_inspect(l.remove_at(-1), content="<List: [1, 2, 3, 4, 5]>")

  // Remove at exact last position
  debug_inspect(l.remove_at(4), content="<List: [1, 2, 3, 4]>")

  // Remove at middle
  debug_inspect(l.remove_at(2), content="<List: [1, 2, 4, 5]>")

  // Remove from empty list
  let empty : @list.List[Int32] = List([])
  debug_inspect(empty.remove_at(0), content="<List: []>")

  // Remove multiple elements
  let result = l.remove_at(0).remove_at(0).remove_at(0)
  debug_inspect(result, content="<List: [4, 5]>")
}

///|
test "nested lists operations" {
  // Test operations on nested lists
  let nested = @list.List([@list.List([1, 2]), List([3, 4]), List([5, 6])])

  // Map each inner list
  let mapped = nested.map(inner => inner.map(x => x * 2))
  debug_inspect(
    mapped,
    content="<List: [<List: [2, 4]>, <List: [6, 8]>, <List: [10, 12]>]>",
  )

  // Flatten and then map
  let flat_mapped = nested.flatten().map(x => x * 2)
  debug_inspect(flat_mapped, content="<List: [2, 4, 6, 8, 10, 12]>")

  // Map and then flatten (should be equivalent to flat_map)
  let map_flatten = nested.map(inner => inner.map(x => x * 2)).flatten()
  debug_inspect(map_flatten, content="<List: [2, 4, 6, 8, 10, 12]>")

  // Use flat_map directly
  let direct_flat_map = nested.flat_map(inner => inner.map(x => x * 2))
  debug_inspect(direct_flat_map, content="<List: [2, 4, 6, 8, 10, 12]>")
}

///|
test "find and filter combination" {
  let l = @list.List([1, 2, 3, 4, 5])

  // Find first even number
  let first_even = l.find(x => x % 2 == 0)
  debug_inspect(first_even, content="Some(2)")

  // Find when nothing matches
  let find_none = l.find(x => x > 10)
  debug_inspect(find_none, content="None")

  // Manual implementation to find and transform
  let first_even_val = first_even.unwrap()
  let first_even_times_10 = first_even_val * 10

  // Check our manual transformation
  debug_inspect(Some(first_even_times_10), content="Some(20)")

  // Filter and map combination to get squares of even numbers
  let filtered = l.filter(x => x % 2 == 0)
  let mapped = filtered.map(x => x * x)
  debug_inspect(mapped, content="<List: [4, 16]>")
}

///|
test "intersperse with complex values" {
  // Test intersperse with different types of elements

  // String elements
  let words = @list.List(["hello", "moonbit", "world"])
  debug_inspect(
    words.intersperse(", "),
    content=(
      #|<List: ["hello", ", ", "moonbit", ", ", "world"]>
    ),
  )

  // List elements
  let lists = @list.List([@list.List([1, 2]), List([3, 4]), List([5, 6])])
  let separator = @list.List([0, 0])
  let result = lists.intersperse(separator)
  debug_inspect(result.length(), content="5")

  // Empty list with intersperse
  let empty : @list.List[Int32] = List([])
  debug_inspect(empty.intersperse(0), content="<List: []>")

  // Single element list with intersperse
  let single = @list.List(["a"])
  debug_inspect(
    single.intersperse(","),
    content=(
      #|<List: ["a"]>
    ),
  )
}

///|
test "complex list recursion safety" {
  // Create very large lists and ensure operations are stack safe

  // Create a large list using unfold
  let large = @list.unfold(init=0, i => {
    if i < 10000 {
      Some((i, i + 1))
    } else {
      None
    }
  })

  // Verify operations on large list work correctly without stack overflow
  debug_inspect(large.length(), content="10000")
  assert_true(large.nth(9999) == Some(9999))
  assert_true(large.last() == Some(9999))

  // Test operations that traverse the entire list
  let sum = large.fold(init=0, (acc, x) => acc + x)
  debug_inspect(sum, content="49995000") // Sum of numbers 0 to 9999

  // Test filter on large list
  let filtered = large.filter(x => x % 1000 == 0)
  debug_inspect(filtered.length(), content="10")
}

///|
test "has_prefix and has_suffix complex cases" {
  let l = @list.List([1, 2, 3, 4, 5])

  // Test has_prefix with various scenarios
  assert_true(l.has_prefix(List([1])))
  assert_true(l.has_prefix(List([1, 2])))
  assert_true(l.has_prefix(List([1, 2, 3])))
  assert_false(l.has_prefix(List([2, 3])))
  assert_false(l.has_prefix(List([0, 1, 2])))

  // Test has_suffix with various scenarios
  assert_true(l.has_suffix(List([5])))
  assert_true(l.has_suffix(List([4, 5])))
  assert_true(l.has_suffix(List([3, 4, 5])))
  assert_false(l.has_suffix(List([2, 5])))
  assert_false(l.has_suffix(List([3, 4, 6])))

  // Test with empty list
  let empty : @list.List[Int32] = List([])
  assert_true(empty.has_prefix(List([])))
  assert_true(empty.has_suffix(List([])))
  assert_true(l.has_prefix(List([])))
  assert_true(l.has_suffix(List([])))
}

///|
test "find_index" {
  // empty
  let empty = @list.List([])
  debug_inspect(empty.find_index(x => x > 0), content="None")
  // basic
  let ls = @list.List([1, 2, 3, 4, 5])
  debug_inspect(ls.find_index(x => x > 3), content="Some(3)")
  debug_inspect(ls.find_index(x => x < 0), content="None")
  debug_inspect(ls.find_index(x => x == 1), content="Some(0)")
  // all-match
  let ls = @list.List([2, 4, 6, 8, 10])
  debug_inspect(ls.find_index(x => x % 2 == 0), content="Some(0)")
}

///|
test "compare" {
  let list1 = @list.List([1, 2, 3])
  let list2 = @list.List([1, 2, 4])
  let list3 = @list.List([1, 2])
  let empty : @list.List[Int32] = List([])

  // Test lexicographic comparison
  debug_inspect(list1.compare(list2), content="-1") // list1 < list2
  debug_inspect(list2.compare(list1), content="1") // list2 > list1

  // Test length comparison when prefixes are equal
  debug_inspect(list1.compare(list3), content="1") // list1 > list3 (longer)
  debug_inspect(list3.compare(list1), content="-1") // list3 < list1 (shorter)

  // Test equal lists
  debug_inspect(list1.compare(list1), content="0") // list1 = list1

  // Test empty lists
  debug_inspect(empty.compare(empty), content="0") // empty = empty
  debug_inspect(empty.compare(list1), content="-1") // empty < non-empty
  debug_inspect(list1.compare(empty), content="1") // non-empty > empty
}

///|
test "flat_map and filter_map skip empties" {
  let ls = @list.List([0, 1, 2])
  debug_inspect(
    ls.flat_map(x => if x == 0 { List([]) } else { List([x, x]) }),
    content="<List: [1, 1, 2, 2]>",
  )
  debug_inspect(
    ls.filter_map(x => if x == 0 { None } else { Some(x * 2) }),
    content="<List: [2, 4]>",
  )
}

///|
test "unzip empty" {
  let (xs, ys) : (@list.List[Int32], @list.List[String]) = @list.List([]).unzip()
  debug_inspect(xs, content="<List: []>")
  debug_inspect(ys, content="<List: []>")
}

///|
test "unfold none" {
  let r : @list.List[Int32] = @list.unfold(init=0, _ => None)
  debug_inspect(r, content="<List: []>")
}

///|
test "take and take_while edge cases" {
  let empty : @list.List[Int32] = List([])
  debug_inspect(empty.take(3), content="<List: []>")
  debug_inspect(
    @list.List([1, 2]).take_while(_ => true),
    content="<List: [1, 2]>",
  )
  debug_inspect(@list.List([1, 2]).take_while(_ => false), content="<List: []>")
}

///|
test "remove empty and head" {
  let ls = @list.List([1, 2, 3])
  debug_inspect(ls.remove(1), content="<List: [2, 3]>")
  let empty : @list.List[Int32] = List([])
  debug_inspect(empty.remove(1), content="<List: []>")
}

///|
test "has_suffix boundaries" {
  let l = @list.List([1, 2, 3, 4, 5])
  let empty : @list.List[Int32] = List([])
  // empty suffixes
  assert_true(l.has_suffix(empty))
  assert_true(empty.has_suffix(empty))
  // empty list, non-empty suffix
  assert_false(empty.has_suffix(l))
  // the whole list, and a physically shared tail
  assert_true(l.has_suffix(l))
  assert_true(l.has_suffix(l.drop(2)))
  // longer than the list
  assert_false(l.has_suffix(List([0, 1, 2, 3, 4, 5])))
  // same length, different content
  assert_false(l.has_suffix(List([1, 2, 3, 4, 6])))
  assert_false(l.has_suffix(List([0, 2, 3, 4, 5])))
  // mismatch only at the window's first element
  assert_false(l.has_suffix(List([0, 4, 5])))
  // single element
  assert_true(l.has_suffix(List([5])))
  assert_false(l.has_suffix(List([1])))
}

///|
test "has_suffix window comparison is element-wise" {
  // List `==` short-circuits on physical equality, but the suffix window
  // comparison is element-wise, so a NaN-carrying list is not even its own
  // suffix — matching the previous rev-based implementation and
  // has_prefix's behavior.
  let nan = 0.0 / 0.0
  let xs = @list.List([nan])
  assert_true(xs == xs)
  assert_false(xs.has_suffix(xs))
  assert_false(xs.has_prefix(xs))
}
