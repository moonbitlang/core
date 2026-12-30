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
test "ReadOnlyArray constructors" {
  // Test from_array - keep this test as it specifically tests from_array
  let arr1 = ReadOnlyArray::from_array([1, 2, 3])
  inspect(arr1[0], content="1")
  inspect(arr1[2], content="3")

  // Test from_iter
  let arr2 = ReadOnlyArray::from_iter([|4, 5, 6|])
  inspect(arr2[1], content="5")

  // Test makei
  let arr3 = ReadOnlyArray::makei(3, fn(i) { i * 10 })
  inspect(arr3[0], content="0")
  inspect(arr3[2], content="20")
}

///|
test "ReadOnlyArray access methods" {
  let arr : ReadOnlyArray[Int32] = [10, 20, 30]

  // Test get
  debug_inspect(arr.get(1), content="Some(20)")
  debug_inspect(arr.get(5), content="None")

  // Test length
  inspect(arr.length(), content="3")

  // Test is_empty
  inspect(arr.is_empty(), content="false")
  let empty : ReadOnlyArray[Int32] = []
  inspect(empty.is_empty(), content="true")

  // Test last
  debug_inspect(arr.last(), content="Some(30)")
  debug_inspect(empty.last(), content="None")
}

///|
test "ReadOnlyArray functional methods" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3]

  // Test map
  let doubled = arr.map(x => x * 2)
  inspect(doubled[0], content="2")
  inspect(doubled[2], content="6")

  // Test fold
  let sum = arr.fold(init=0, fn(acc, x) { acc + x })
  inspect(sum, content="6")

  // Test rev
  let reversed = arr.rev()
  inspect(reversed[0], content="3")
  inspect(reversed[2], content="1")
}

///|
test "ReadOnlyArray filter and filter_map" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
  let evens = arr.filter(x => x % 2 == 0)
  inspect(evens.length(), content="2")
  inspect(evens[0], content="2")
  inspect(evens[1], content="4")

  // filter_map: keep evens, multiply by 10.
  let mapped = arr.filter_map(x => if x % 2 == 0 { Some(x * 10) } else { None })
  inspect(mapped.length(), content="2")
  inspect(mapped[0], content="20")
  inspect(mapped[1], content="40")

  // Empty input passes through.
  let empty : ReadOnlyArray[Int32] = []
  inspect(empty.filter(_ => true).length(), content="0")
  inspect(empty.filter_map(x => Some(x)).length(), content="0")

  // No element passes / all dropped.
  inspect(arr.filter(_ => false).length(), content="0")
  let none_out : ReadOnlyArray[Int32] = arr.filter_map(_ => None)
  inspect(none_out.length(), content="0")
}

///|
test "ReadOnlyArray search methods" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3, 2, 4]

  // Test search
  debug_inspect(arr.search(2), content="Some(1)")
  debug_inspect(arr.search(5), content="None")

  // Test search_by
  debug_inspect(arr.search_by(x => x > 2), content="Some(2)")
  debug_inspect(arr.search_by(x => x > 99), content="None")

  // Test contains
  inspect(arr.contains(3), content="true")
  inspect(arr.contains(5), content="false")

  // Test all/any
  let even_arr : ReadOnlyArray[Int32] = [2, 4, 6]
  inspect(even_arr.all(x => x % 2 == 0), content="true")
  inspect(arr.any(x => x % 2 == 0), content="true")
}

///|
test "ReadOnlyArray trait implementations" {
  // Test Default
  let empty : ReadOnlyArray[Int32] = (Default::default() : ReadOnlyArray[_])
  inspect(empty.length(), content="0")

  // Test Debug
  let arr : ReadOnlyArray[Int32] = [1, 2, 3]
  debug_inspect(
    arr,
    content=(
      #|<ReadOnlyArray: [1, 2, 3]>
    ),
  )

  // Test join for strings
  let str_arr : ReadOnlyArray[String] = ["a", "b", "c"]
  inspect(str_arr.join(","), content="a,b,c")

  // Test join for any ToStringView element (here: StringView).
  let view_arr : ReadOnlyArray[StringView] = ["a", "b", "c"]
  inspect(view_arr.join("-"), content="a-b-c")
}

///|
test "ReadOnlyArray equal" {
  // Test equal arrays
  let arr1 : ReadOnlyArray[Int32] = [1, 2, 3]
  let arr2 : ReadOnlyArray[Int32] = [1, 2, 3]
  inspect(arr1 == arr2, content="true")

  // Test unequal arrays with different values
  let arr3 : ReadOnlyArray[Int32] = [1, 3, 3]
  inspect(arr1 == arr3, content="false")

  // Test arrays of different lengths
  let arr4 : ReadOnlyArray[Int32] = [1, 2]
  inspect(arr1 == arr4, content="false")

  // Test empty arrays
  let empty1 : ReadOnlyArray[Int32] = []
  let empty2 : ReadOnlyArray[Int32] = []
  inspect(empty1 == empty2, content="true")

  // Test empty vs non-empty
  inspect(empty1 == arr1, content="false")
}

///|
test "ReadOnlyArray compare" {
  let arr1 : ReadOnlyArray[Int32] = [1, 2, 3]
  let arr2 : ReadOnlyArray[Int32] = [1, 2, 4]
  let arr3 : ReadOnlyArray[Int32] = [1, 2]

  // Test lexicographic comparison
  inspect(arr1.compare(arr2), content="-1") // arr1 < arr2
  inspect(arr2.compare(arr1), content="1") // arr2 > arr1

  // Test length comparison when prefixes are equal
  inspect(arr1.compare(arr3), content="1") // arr1 > arr3 (longer)
  inspect(arr3.compare(arr1), content="-1") // arr3 < arr1 (shorter)

  // Test equal arrays
  inspect(arr1.compare(arr1), content="0") // arr1 = arr1

  // Test empty arrays
  let empty1 : ReadOnlyArray[Int32] = []
  let empty2 : ReadOnlyArray[Int32] = []
  inspect(empty1.compare(empty2), content="0") // empty = empty
  inspect(empty1.compare(arr1), content="-1") // empty < non-empty
  inspect(arr1.compare(empty1), content="1") // non-empty > empty
}

///|
test "ReadOnlyArray chunks and windows" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5, 6, 7]
  debug_inspect(
    arr.chunks(3),
    content=(
      #|[<ArrayView: [1, 2, 3]>, <ArrayView: [4, 5, 6]>, <ArrayView: [7]>]
    ),
  )
  // Exact multiple: no trailing short chunk.
  debug_inspect(
    arr.chunks(7),
    content=(
      #|[<ArrayView: [1, 2, 3, 4, 5, 6, 7]>]
    ),
  )
  // Empty input gives no chunks.
  let empty : ReadOnlyArray[Int32] = []
  debug_inspect(empty.chunks(3), content="[]")

  // Windows: length - size + 1 entries.
  let small : ReadOnlyArray[Int32] = [1, 2, 3, 4]
  debug_inspect(
    small.windows(2),
    content=(
      #|[<ArrayView: [1, 2]>, <ArrayView: [2, 3]>, <ArrayView: [3, 4]>]
    ),
  )
  debug_inspect(
    small.windows(4),
    content=(
      #|[<ArrayView: [1, 2, 3, 4]>]
    ),
  )
  // size > length yields empty.
  debug_inspect(small.windows(5), content="[]")
}

///|
test "ReadOnlyArray chunk_by and suffixes" {
  let arr : ReadOnlyArray[Int32] = [1, 1, 2, 2, 2, 3, 1]
  debug_inspect(
    arr.chunk_by((a, b) => a == b),
    content=(
      #|[
      #|  <ArrayView: [1, 1]>,
      #|  <ArrayView: [2, 2, 2]>,
      #|  <ArrayView: [3]>,
      #|  <ArrayView: [1]>,
      #|]
    ),
  )

  // Empty input.
  let empty : ReadOnlyArray[Int32] = []
  debug_inspect(empty.chunk_by((a, b) => a == b), content="[]")

  // Singleton: one chunk.
  let single : ReadOnlyArray[Int32] = [42]
  debug_inspect(
    single.chunk_by((a, b) => a == b),
    content=(
      #|[<ArrayView: [42]>]
    ),
  )

  // suffixes.
  let pair : ReadOnlyArray[Int32] = [1, 2]
  debug_inspect(
    pair.suffixes().collect(),
    content=(
      #|[<ArrayView: [1, 2]>, <ArrayView: [2]>]
    ),
  )
  debug_inspect(
    pair.suffixes(include_empty=true).collect(),
    content=(
      #|[<ArrayView: [1, 2]>, <ArrayView: [2]>, <ArrayView: []>]
    ),
  )

  // Suffixes on empty input: nothing unless include_empty.
  debug_inspect(empty.suffixes().collect(), content="[]")
  debug_inspect(
    empty.suffixes(include_empty=true).collect(),
    content=(
      #|[<ArrayView: []>]
    ),
  )
}

///|
test "ReadOnlyArray strip_prefix and strip_suffix" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
  debug_inspect(
    arr.strip_prefix([1, 2]),
    content=(
      #|Some(<ArrayView: [3, 4, 5]>)
    ),
  )
  debug_inspect(arr.strip_prefix([2, 3]), content="None")
  debug_inspect(
    arr.strip_suffix([4, 5]),
    content=(
      #|Some(<ArrayView: [1, 2, 3]>)
    ),
  )
  debug_inspect(arr.strip_suffix([3, 4]), content="None")

  // Empty prefix / suffix returns the full / empty trailing view.
  debug_inspect(
    arr.strip_prefix([]),
    content=(
      #|Some(<ArrayView: [1, 2, 3, 4, 5]>)
    ),
  )
}

///|
test "ReadOnlyArray iter and sub" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3]
  debug_inspect(arr.iter().to_array(), content="[1, 2, 3]")
  debug_inspect(arr.rev_iter().to_array(), content="[3, 2, 1]")
  let empty : ReadOnlyArray[Int32] = []
  debug_inspect(empty.rev_iter().to_array(), content="[]")
  debug_inspect(
    arr[1:],
    content=(
      #|<ArrayView: [2, 3]>
    ),
  )
}

///|
test "ReadOnlyArray json and hash" {
  let arr : ReadOnlyArray[Int32] = [1, 2, 3]
  @json.json_inspect(arr, content=[1, 2, 3])
  let hasher = Hasher(seed=0)
  hasher.combine(arr)
  inspect(hasher.finalize() != 0, content="true")
}

///|
test "ReadOnlyArray direct access and views" {
  let arr : ReadOnlyArray[String] = ["a", "b", "c", "d"]
  inspect(arr.length(), content="4")
  inspect(arr[0], content="a")
  inspect(arr.at(3), content="d")
  inspect(arr.unsafe_get(2), content="c")
  debug_inspect(arr.get(-1), content="None")
  debug_inspect(arr.get(0), content="Some(\"a\")")
  debug_inspect(arr.get(4), content="None")
  debug_inspect(
    arr.exact_view(start=1, end=3),
    content="<ArrayView: [\"b\", \"c\"]>",
  )
  debug_inspect(arr.exact_view(start=2), content="<ArrayView: [\"c\", \"d\"]>")
  debug_inspect(
    arr.get_view(start=1, end=3),
    content="Some(<ArrayView: [\"b\", \"c\"]>)",
  )
  debug_inspect(arr.get_view(start=3, end=2), content="None")
  debug_inspect(arr.get_view(start=-1, end=2), content="None")
  debug_inspect(arr.get_view(start=0, end=5), content="None")
  debug_inspect(
    arr.clamped_view(start=2, end=10),
    content="<ArrayView: [\"c\", \"d\"]>",
  )
  debug_inspect(arr.clamped_view(start=3, end=1), content="<ArrayView: []>")
  debug_inspect(
    arr.clamped_view(start=-2),
    content="<ArrayView: [\"a\", \"b\", \"c\", \"d\"]>",
  )
  debug_inspect(
    arr.clamped_view(start=-5, end=2),
    content="<ArrayView: [\"a\", \"b\"]>",
  )
}

///|
test "ReadOnlyArray iteration, map, fold, and rev" {
  let arr : ReadOnlyArray[String] = ["a", "b", "c"]
  let empty : ReadOnlyArray[String] = []
  let single : ReadOnlyArray[String] = ["only"]

  let each_out = []
  arr.each(x => each_out.push(x))
  debug_inspect(each_out, content="[\"a\", \"b\", \"c\"]")

  let eachi_out = []
  arr.eachi((i, x) => eachi_out.push((i, x)))
  debug_inspect(eachi_out, content="[(0, \"a\"), (1, \"b\"), (2, \"c\")]")

  let rev_each_out = []
  arr.rev_each(x => rev_each_out.push(x))
  debug_inspect(rev_each_out, content="[\"c\", \"b\", \"a\"]")
  empty.rev_each(x => rev_each_out.push(x))
  debug_inspect(rev_each_out, content="[\"c\", \"b\", \"a\"]")

  let rev_eachi_out = []
  arr.rev_eachi((i, x) => rev_eachi_out.push((i, x)))
  debug_inspect(rev_eachi_out, content="[(0, \"c\"), (1, \"b\"), (2, \"a\")]")

  debug_inspect(
    arr.iter2().to_array(),
    content="[(0, \"a\"), (1, \"b\"), (2, \"c\")]",
  )

  debug_inspect(
    arr.map(x => x + "!"),
    content="<ReadOnlyArray: [\"a!\", \"b!\", \"c!\"]>",
  )
  debug_inspect(empty.map(x => x + "!"), content="<ReadOnlyArray: []>")
  debug_inspect(
    arr.mapi((i, x) => "\{i}:\{x}"),
    content="<ReadOnlyArray: [\"0:a\", \"1:b\", \"2:c\"]>",
  )
  debug_inspect(
    empty.mapi((i, x) => "\{i}:\{x}"),
    content="<ReadOnlyArray: []>",
  )

  inspect(arr.fold(init="", (acc, x) => acc + x), content="abc")
  inspect(arr.rev_fold(init="", (acc, x) => acc + x), content="cba")
  inspect(empty.rev_fold(init="x", (acc, x) => acc + x), content="x")
  inspect(arr.foldi(init="", (i, acc, x) => "\{acc}\{i}\{x}"), content="0a1b2c")
  inspect(
    arr.rev_foldi(init="", (i, acc, x) => "\{acc}\{i}\{x}"),
    content="0c1b2a",
  )

  debug_inspect(empty.rev(), content="<ReadOnlyArray: []>")
  debug_inspect(single.rev(), content="<ReadOnlyArray: [\"only\"]>")
  debug_inspect(arr.rev(), content="<ReadOnlyArray: [\"c\", \"b\", \"a\"]>")

  let makei_empty = ReadOnlyArray::makei(0, i => i)
  inspect(makei_empty.length(), content="0")
  let makei_neg = ReadOnlyArray::makei(-3, i => i)
  inspect(makei_neg.length(), content="0")
}

///|
test "ReadOnlyArray search, order, prefix/suffix, and predicates" {
  let empty : ReadOnlyArray[String] = []
  let sorted : ReadOnlyArray[String] = ["a", "b", "b", "d"]
  let unsorted : ReadOnlyArray[String] = ["b", "a", "c"]

  inspect(empty.is_sorted(), content="true")
  inspect((["a"] : ReadOnlyArray[String]).is_sorted(), content="true")
  inspect(sorted.is_sorted(), content="true")
  inspect(unsorted.is_sorted(), content="false")

  debug_inspect(empty.binary_search("a"), content="Err(0)")
  debug_inspect(sorted.binary_search("b"), content="Ok(1)")
  debug_inspect(sorted.binary_search("c"), content="Err(3)")
  debug_inspect(sorted.binary_search("z"), content="Err(4)")
  debug_inspect(sorted.binary_search_by(x => x.compare("b")), content="Ok(1)")
  debug_inspect(sorted.binary_search_by(x => x.compare("c")), content="Err(3)")

  inspect(sorted.has_prefix(["a", "b"]), content="true")
  inspect(sorted.has_prefix(["a", "c"]), content="false")
  inspect(sorted.has_prefix(["a", "b", "b", "d", "e"]), content="false")
  inspect(sorted.has_suffix(["b", "d"]), content="true")
  inspect(sorted.has_suffix(["a", "d"]), content="false")
  inspect(sorted.has_suffix(["x", "a", "b", "b", "d"]), content="false")

  inspect(sorted.contains("d"), content="true")
  inspect(sorted.contains("z"), content="false")
  inspect(empty.all(_ => false), content="true")
  inspect(sorted.all(x => x != "z"), content="true")
  inspect(sorted.all(x => x == "a"), content="false")
  inspect(empty.any(_ => true), content="false")
  inspect(sorted.any(x => x == "d"), content="true")
  inspect(sorted.any(x => x == "z"), content="false")

  let p1 : ReadOnlyArray[String] = ["a", "b"]
  let p2 : ReadOnlyArray[String] = ["a", "b", "c"]
  let p3 : ReadOnlyArray[String] = ["a", "c"]
  inspect(p1.lexical_compare(p2), content="-1")
  inspect(p2.lexical_compare(p1), content="1")
  inspect(p2.lexical_compare(p3), content="-1")
  inspect(p1.lexical_compare(p1), content="0")
  inspect(p1 == (["a", "b"] : ReadOnlyArray[String]), content="true")
  inspect(p1 == p3, content="false")
  inspect(p1.compare(p2), content="-1")
  inspect(p2.compare(p3), content="1")
}
