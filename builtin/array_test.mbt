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
test "array_new" {
  let arr : Array[Int32] = Array()
  @test.assert_eq(arr.length(), 0)
}

///|
test "array_from_fixed_array" {
  let fixed_arr : FixedArray[Int32] = [1, 2, 3]
  let arr = Array::from_fixed_array(fixed_arr)
  @test.assert_eq(arr.length(), 3)
  @test.assert_eq(arr[0], 1)
  @test.assert_eq(arr[1], 2)
  @test.assert_eq(arr[2], 3)
}

///|
test "array_make" {
  let arr = Array::make(5, 42)
  @test.assert_eq(arr.length(), 5)
  for i in 0..<5 {
    @test.assert_eq(arr[i], 42)
  }
}

///|
test "array_realloc" {
  let arr = Array(capacity=2)
  arr.push(1)
  arr.push(2)
  arr.push(3) // This should trigger a reallocation
  @test.assert_eq(arr.length(), 3)
  @test.assert_eq(arr[0], 1)
  @test.assert_eq(arr[1], 2)
  @test.assert_eq(arr[2], 3)
}

///|
test "array_get" {
  let arr = [1, 2, 3]
  @test.assert_eq(arr.get(0), Some(1))
  @test.assert_eq(arr.get(3), None)
}

///|
test "array_set" {
  let arr : FixedArray[Int32] = [1, 2, 3]
  arr[1] = 42
  @test.assert_eq(arr[1], 42)
}

///|
test "array_equal" {
  let arr1 = [1, 2, 3]
  let arr2 = [1, 2, 3]
  let arr3 = [1, 2, 4]
  @test.assert_eq(arr1, arr2)
  @test.assert_not_eq(arr1, arr3)
  @test.assert_not_eq([1, 2], [1, 2, 3])
}

///|
test "array_compare" {
  let arr1 = [1, 2, 3]
  let arr2 = [1, 2, 4]
  let arr3 = [1, 2]
  inspect(arr1.compare(arr2), content="-1")
  inspect(arr1.compare(arr3), content="1")
  inspect(arr3.compare(arr1), content="-1")
  inspect(arr1.compare(arr1), content="0")
}

///|
test "array_add" {
  debug_inspect(([] : Array[Int32]) + [], content="[]")
  debug_inspect([] + [1, 2, 3, 4, 5], content="[1, 2, 3, 4, 5]")
  debug_inspect([1, 2, 3, 4, 5] + [], content="[1, 2, 3, 4, 5]")
  debug_inspect(
    [1, 2, 3, 4, 5] + [6, 7, 8, 9, 10],
    content="[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]",
  )
}

///|
test "array_pop" {
  let arr = [1, 2, 3]
  @test.assert_eq(arr.pop(), Some(3))
  @test.assert_eq(arr.length(), 2)
}

///|
test "array_pop_empty" {
  let arr : Array[Int32] = []
  @test.assert_eq(arr.pop(), None)
}

///|
test "array_unsafe_pop" {
  let arr = [1, 2, 3]
  @test.assert_eq(arr.unsafe_pop(), 3)
  @test.assert_eq(arr.length(), 2)
}

///|
test "array_unsafe_pop reference" {
  let arr = ["a", "b"]
  inspect(arr.unsafe_pop(), content="b")
  debug_inspect(arr, content="[\"a\"]")
  arr.push("c")
  debug_inspect(arr, content="[\"a\", \"c\"]")
}

///|
test "array_push" {
  let arr = [1, 2, 3]
  arr.push(4)
  @test.assert_eq(arr.length(), 4)
  @test.assert_eq(arr[3], 4)
}

///|
test "array_drain" {
  let arr = [1, 2, 3, 4, 5]
  let drained = arr.drain(1, 3)
  debug_inspect(drained, content="[2, 3]")
  debug_inspect(arr, content="[1, 4, 5]")
}

///|
test "array_append" {
  let arr1 = [1, 2, 3]
  let arr2 : ReadOnlyArray[Int32] = [4, 5, 6]
  arr1.append(arr2)
  @test.assert_eq(arr1.length(), 6)
  // @test.assert_eq(arr1.capacity(), 6)
  @test.assert_eq(arr1[3], 4)
  let cap = 20
  let arr3 = Array(capacity=cap)
  arr3.resize(cap, 10)
  arr1.append(arr3)
  @test.assert_eq(arr1.length(), 6 + cap)
  // @test.assert_eq(arr1.capacity(), arr1.length())
  // Not testing capacity as it may be platform/algorithm
  // dependent and not guaranteed to be equal to length
}

///|
#warnings("-deprecated")
test "array_blit_to_grows_dst" {
  let src = [1, 2, 3, 4]
  let dst = [9]
  src.blit_to(dst, len=3, src_offset=1, dst_offset=1)
  debug_inspect(dst, content="[9, 2, 3, 4]")
}

///|
test "array_sort_with_duplicates" {
  let arr = Array::make(40, 7)
  arr.sort()
  @test.assert_eq(arr.length(), 40)
  @test.assert_eq(arr[0], 7)
  @test.assert_eq(arr[39], 7)
}

///|
test "array_sort_by_all_equal" {
  let arr = Array::make(32, 1)
  arr.sort_by((_, _) => 0)
  @test.assert_eq(arr.length(), 32)
  @test.assert_eq(arr[0], 1)
  @test.assert_eq(arr[31], 1)
}

///|
test "array_sort_pred_skip_duplicates" {
  let arr = Array::make(32, 5)
  arr[0] = 1
  arr[1] = 2
  arr[2] = 3
  arr[3] = 4
  arr[8] = 9
  arr[16] = 5
  arr[24] = 1
  arr.sort()
  assert_true(arr.is_sorted())
  @test.assert_eq(arr[0], 1)
  @test.assert_eq(arr[31], 9)
}

///|
test "array_sort_by_pred_skip_duplicates" {
  let arr = Array::make(32, 5)
  arr[0] = 4
  arr[1] = 3
  arr[2] = 2
  arr[3] = 1
  arr[8] = 9
  arr[16] = 5
  arr[24] = 1
  arr.sort_by((a, b) => a.compare(b))
  assert_true(arr.is_sorted())
  @test.assert_eq(arr[0], 1)
  @test.assert_eq(arr[31], 9)
}

///|
test "array_each" {
  let arr = [1, 2, 3]
  let mut sum = 0
  arr.each(x => sum += x)
  @test.assert_eq(sum, 6)
}

///|
test "array_rev_each" {
  let arr = [1, 2, 3]
  let mut sum = 0
  arr.rev_each(x => sum += x)
  inspect(sum, content="6")
}

///|
test "array_eachi" {
  let arr = [1, 2, 3]
  let mut sum = 0
  arr.eachi((i, x) => sum += i + x)
  @test.assert_eq(sum, 9)
}

///|
test "array_rev_eachi" {
  let arr = ['a', 'b', 'c']
  let buf = StringBuilder()
  arr.rev_eachi((i, x) => buf <+ "\{i}: \{x}\n")
  inspect(
    buf,
    content=(
      #|0: c
      #|1: b
      #|2: a
      #|
    ),
  )
}

///|
test "array_clear" {
  let arr = [1, 2, 3]
  arr.clear()
  @test.assert_eq(arr.length(), 0)
}

///|
test "Array::map visits elements in order" {
  let input = [4, 8, 3]
  let seen = []
  assert_eq(
    input.map(x => {
      seen.push(x)
      x + 1
    }),
    [5, 9, 4],
  )
  assert_eq(seen, [4, 8, 3])
}

///|
test "array_map" {
  let arr = [1, 2, 3]
  let mapped = arr.map(x => x * 2)
  debug_inspect(mapped, content="[2, 4, 6]")
  debug_inspect(([] : Array[Int32]).map(x => x), content="[]")
}

///|
test "Array::map_in_place visits elements in order" {
  let input = [4, 8, 3]
  let seen = []
  input.map_in_place(x => {
    seen.push(x)
    x + 1
  })
  assert_eq(input, [5, 9, 4])
  assert_eq(seen, [4, 8, 3])
}

///|
test "array_map_inplace" {
  let arr = [1, 2, 3]
  arr.map_in_place(x => x * 2)
  debug_inspect(arr, content="[2, 4, 6]")
}

///|
test "Array::mapi visits elements in order" {
  let input = [4, 8, 3]
  let seen = []
  assert_eq(
    input.mapi((i, x) => {
      seen.push(x)
      i + x + 1
    }),
    [5, 10, 6],
  )
  assert_eq(seen, [4, 8, 3])
}

///|
test "array_mapi" {
  let arr = [1, 2, 3]
  let mapped = arr.mapi((i, x) => i + x)
  debug_inspect(mapped, content="[1, 3, 5]")
  debug_inspect(([] : Array[Int32]).mapi((_idx, x) => x), content="[]")
}

///|
test "Array::mapi_in_place visits elements in order" {
  let input = [5, 9, 4]
  let seen = []
  input.mapi_in_place((i, x) => {
    seen.push(x)
    i + x + 1
  })
  assert_eq(input, [6, 11, 7])
  assert_eq(seen, [5, 9, 4])
}

///|
test "array_mapi_inplace" {
  let arr = [1, 2, 3]
  arr.mapi_in_place((i, x) => i + x)
  debug_inspect(arr, content="[1, 3, 5]")
}

///|
test "array_filter" {
  let arr = [1, 2, 3, 4, 5]
  let filtered = arr.filter(x => x % 2 == 0)
  debug_inspect(filtered, content="[2, 4]")
}

///|
test "array_is_empty" {
  let arr : Array[Int32] = Array()
  assert_true(arr.is_empty())
}

///|
test "array_is_sorted" {
  assert_true(([] : Array[Int32]).is_sorted())
  assert_true([1, 2, 3].is_sorted())
  assert_false([1, 3, 2].is_sorted())
}

///|
test "array_rev" {
  debug_inspect([1, 2, 3].rev(), content="[3, 2, 1]")
  debug_inspect(([] : Array[Int32]).rev(), content="[]")
}

///|
test "array_rev_inplace" {
  let arr = [1, 2, 3]
  arr.rev_in_place()
  debug_inspect(arr, content="[3, 2, 1]")
  let arr : Array[Int32] = []
  arr.rev_in_place()
  debug_inspect(arr, content="[]")
}

///|
test "array_split_at" {
  let arr = [1, 2, 3, 4, 5]
  debug_inspect(
    (arr[:2], arr[2:]),
    content=(
      #|(<ArrayView: [1, 2]>, <ArrayView: [3, 4, 5]>)
    ),
  )
  debug_inspect(
    (arr[:0], arr[0:]),
    content=(
      #|(<ArrayView: []>, <ArrayView: [1, 2, 3, 4, 5]>)
    ),
  )
  debug_inspect(
    (arr[:5], arr[5:]),
    content=(
      #|(<ArrayView: [1, 2, 3, 4, 5]>, <ArrayView: []>)
    ),
  )
}

///|
test "array_contains" {
  let arr = [1, 2, 3]
  assert_true(arr.contains(2))
  assert_false(arr.contains(4))
}

///|
test "array_has_prefix" {
  let arr = [1, 2, 3]
  assert_true(arr.has_prefix([1, 2]))
  assert_false(arr.has_prefix([2, 3]))
  assert_false(arr.has_prefix([1, 2, 3, 4]))
}

///|
test "array_has_suffix" {
  let arr = [1, 2, 3]
  assert_true(arr.has_suffix([2, 3]))
  assert_false(arr.has_suffix([1, 2]))
  assert_false(arr.has_suffix([1, 2, 3, 4]))
}

///|
test "lexical_compare" {
  // Test equal arrays
  inspect([1, 2, 3].lexical_compare([1, 2, 3]), content="0")
  inspect(([] : Array[Int32]).lexical_compare([]), content="0")

  // Test shorter is less when prefix matches
  inspect([1, 2].lexical_compare([1, 2, 3]), content="-1")
  inspect([1, 2, 3].lexical_compare([1, 2]), content="1")
  inspect(([] : Array[Int32]).lexical_compare([1]), content="-1")
  inspect([1].lexical_compare([]), content="1")

  // Test element-wise comparison
  inspect([1, 2, 3].lexical_compare([1, 2, 4]), content="-1")
  inspect([1, 2, 4].lexical_compare([1, 2, 3]), content="1")

  // Elements are compared before considering length
  // [1, 3] > [1, 2, 9] because 3 > 2 at position 1
  inspect([1, 3].lexical_compare([1, 2, 9]), content="1")
  inspect([1, 2, 9].lexical_compare([1, 3]), content="-1")
}

///|
test "array_strip_prefix" {
  let arr = [1, 2, 3]
  debug_inspect(arr.strip_prefix([1, 2]), content="Some(<ArrayView: [3]>)")
  debug_inspect(arr.strip_prefix([1, 2, 3]), content="Some(<ArrayView: []>)")
  debug_inspect(arr.strip_prefix([2, 3]), content="None")
}

///|
test "array_strip_suffix" {
  let arr = [1, 2, 3]
  debug_inspect(arr.strip_suffix([2, 3]), content="Some(<ArrayView: [1]>)")
  debug_inspect(arr.strip_suffix([1, 2, 3]), content="Some(<ArrayView: []>)")
  debug_inspect(arr.strip_suffix([1, 2]), content="None")
}

///|
test "array_search" {
  let arr = [1, 2, 3]
  @test.assert_eq(arr.search(2), Some(1))
  @test.assert_eq(arr.search(4), None)
}

///|
test "array_swap" {
  let arr = [1, 2, 3]
  arr.swap(0, 2)
  debug_inspect(arr, content="[3, 2, 1]")
}

///|
test "array_retain" {
  let arr = [1, 2, 3]
  arr.retain(x => x > 1)
  debug_inspect(arr, content="[2, 3]")
}

///|
test "array_remove" {
  let arr = [1, 2, 3]
  let removed = arr.remove(1)
  @test.assert_eq(removed, 2)
  debug_inspect(arr, content="[1, 3]")
}

///|
test "array_resize" {
  let arr = [1, 2, 3]
  arr.resize(5, 42)
  debug_inspect(arr, content="[1, 2, 3, 42, 42]")
  arr.resize(3, 0)
  debug_inspect(arr, content="[1, 2, 3]")
}

///|
test "array_insert" {
  let arr = [1, 2, 3]
  arr.insert(1, 42)
  debug_inspect(arr, content="[1, 42, 2, 3]")
}

///|
test "array_flatten" {
  let arr = [[1, 2], [3, 4]]
  let flattened = arr.flatten()
  debug_inspect(flattened, content="[1, 2, 3, 4]")
}

///|
test "array_repeat" {
  let arr = [1, 2]
  let repeated = arr.repeat(3)
  debug_inspect(repeated, content="[1, 2, 1, 2, 1, 2]")
  debug_inspect(arr.repeat(0), content="[]")
}

///|
#panic
test "array_repeat negative" {
  let _ = [1, 2].repeat(-1)
}

///|
test "array_fold" {
  let arr = [1, 2, 3]
  let sum = arr.fold(init=0, (acc, x) => acc + x)
  @test.assert_eq(sum, 6)
}

///|
test "array_rev_fold" {
  let arr = [1, 2, 3]
  let sum = arr.rev_fold(init=0, (acc, x) => acc + x)
  @test.assert_eq(sum, 6)
}

///|
test "array_foldi" {
  let arr = [1, 2, 3]
  let sum = arr.foldi(init=0, (i, acc, x) => acc + i + x)
  @test.assert_eq(sum, 9)
}

///|
test "array_rev_foldi" {
  let arr = [1, 2, 3]
  let sum = arr.rev_foldi(init=0, (i, acc, x) => acc + i + x)
  @test.assert_eq(sum, 9)
}

///|
test "array_dedup" {
  let arr = [1, 1, 2, 2, 3, 3]
  arr.dedup()
  debug_inspect(arr, content="[1, 2, 3]")
  let arr = [3, 4, 5, 6, 6, 4]
  arr.dedup()
  debug_inspect(arr, content="[3, 4, 5, 6, 4]")
}

///|
test "array_dedup - long" {
  let arr = [1, 2, 2, 3, 3, 3, 4, 4, 4, 4, 5, 5, 6, 6, 4, 3, 2, 1, 1, 1]
  arr.dedup()
  debug_inspect(arr, content="[1, 2, 3, 4, 5, 6, 4, 3, 2, 1]")
}

///|
test "array_dedup - edge cases" {
  let arr = [1, 1, 1, 1, 1]
  arr.dedup()
  debug_inspect(arr, content="[1]")
  let arr : Array[Int32] = []
  arr.dedup()
  debug_inspect(arr, content="[]")
  let arr = [1, 2, 3, 4, 5]
  arr.dedup()
  debug_inspect(arr, content="[1, 2, 3, 4, 5]")
}

///|
test "array_extract_if" {
  let arr1 = [1, 2, 3, 4, 5]
  let extracted1 = arr1.extract_if(x => x % 2 == 0)
  debug_inspect(extracted1, content="[2, 4]")
  debug_inspect(arr1, content="[1, 3, 5]")
  let arr2 = [2, 4, 6, 8]
  let extracted2 = arr2.extract_if(x => x % 2 == 0)
  debug_inspect(extracted2, content="[2, 4, 6, 8]")
  debug_inspect(arr2, content="[]")
  let arr3 = [1, 3, 5, 7]
  let extracted3 = arr3.extract_if(x => x % 2 == 0)
  debug_inspect(extracted3, content="[]")
  debug_inspect(arr3, content="[1, 3, 5, 7]")
}

///|
test "array_chunks" {
  let arr = [1, 2, 3, 4, 5, 6, 7, 8, 9]
  debug_inspect(
    arr.chunks(2),
    content=(
      #|[
      #|  <ArrayView: [1, 2]>,
      #|  <ArrayView: [3, 4]>,
      #|  <ArrayView: [5, 6]>,
      #|  <ArrayView: [7, 8]>,
      #|  <ArrayView: [9]>,
      #|]
    ),
  )
  debug_inspect(
    arr.chunks(3),
    content=(
      #|[
      #|  <ArrayView: [1, 2, 3]>,
      #|  <ArrayView: [4, 5, 6]>,
      #|  <ArrayView: [7, 8, 9]>,
      #|]
    ),
  )
}

///|
#panic
test "array_chunks_by_zero" {
  let arr = [1, 2, 3, 4, 5]
  let _ = arr.chunks(0)
}

///|
test "array_chunks_by" {
  let v = [1, 1, 2, 3, 2, 3, 2, 3, 4]
  debug_inspect(
    v.chunk_by((x, y) => x <= y),
    content=(
      #|[
      #|  <ArrayView: [1, 1, 2, 3]>,
      #|  <ArrayView: [2, 3]>,
      #|  <ArrayView: [2, 3, 4]>,
      #|]
    ),
  )
}

///|
test "array_windows" {
  let arr = [1, 2, 3, 4, 5, 6]
  let windows = arr.windows(11)
  debug_inspect(windows, content="[]")
  let windows = arr.windows(5)
  debug_inspect(
    windows,
    content=(
      #|[<ArrayView: [1, 2, 3, 4, 5]>, <ArrayView: [2, 3, 4, 5, 6]>]
    ),
  )
  let windows = arr.windows(1)
  debug_inspect(
    windows,
    content=(
      #|[
      #|  <ArrayView: [1]>,
      #|  <ArrayView: [2]>,
      #|  <ArrayView: [3]>,
      #|  <ArrayView: [4]>,
      #|  <ArrayView: [5]>,
      #|  <ArrayView: [6]>,
      #|]
    ),
  )
}

///|
test "array_suffixes" {
  let suffixes = [1, 2, 3].suffixes().collect()
  @json.json_inspect(suffixes, content=[[1, 2, 3], [2, 3], [3]])
  let suffixes_with_empty = [1, 2, 3].suffixes(include_empty=true).collect()
  @json.json_inspect(suffixes_with_empty, content=[[1, 2, 3], [2, 3], [3], []])
  let suffixes_no_empty = [1, 2, 3].suffixes(include_empty=false).collect()
  @json.json_inspect(suffixes_no_empty, content=[[1, 2, 3], [2, 3], [3]])
  let empty_suffixes = ([] : Array[Int32]).suffixes().collect()
  @json.json_inspect(empty_suffixes, content=[])
  let empty_suffixes_with_empty = ([] : Array[Int32])
    .suffixes(include_empty=true)
    .collect()
  @json.json_inspect(empty_suffixes_with_empty, content=[[]])
}

///|
#panic
test "array_windows_by_zero" {
  let arr = [1, 2, 3, 4, 5]
  let _ = arr.windows(0)
}

///|
test "array_reserve_capacity" {
  let a = [1, 2, 3]
  a.reserve_capacity(2)
  debug_inspect(a, content="[1, 2, 3]")
  a.reserve_capacity(4)
  debug_inspect(a, content="[1, 2, 3]")
}

///|
test "array_shrink_to_fit" {
  let arr = Array(capacity=10)
  arr.push(1)
  arr.push(2)
  arr.push(3)
  // Only test that it doesn't panic
  arr.shrink_to_fit()
}

///|
test "array_shrink_to_fit_2" {
  let arr = [1, 2, 3]
  // Only test that it doesn't panic
  arr.shrink_to_fit()
}

///|
#warnings("-deprecated")
test "array_split preserves legacy empty field behavior" {
  debug_inspect(
    [1, 2, 3, 4, 5, 6, 7].split(x => x % 2 == 1),
    content="[[], [2], [4], [6]]",
  )
  let empty : Array[Int32] = []
  debug_inspect(
    empty.split(_ => fail("predicate called on empty array")),
    content="[]",
  )
  debug_inspect([0, 0].split(x => x == 0), content="[[], []]")
  debug_inspect([0, 1, 0].split(x => x == 0), content="[[], [1]]")
}

///|
test "array_iter" {
  let arr = [1, 2, 3]
  debug_inspect(arr.iter().to_array(), content="[1, 2, 3]")
  debug_inspect(arr.iter().take(1).to_array(), content="[1]")
}

///|
test "array_iter2" {
  let arr = [1, 2, 3]
  debug_inspect(arr.iter2().to_array(), content="[(0, 1), (1, 2), (2, 3)]")
  debug_inspect(arr.iter2().iter().take(1).to_array(), content="[(0, 1)]")
}

///|
test "array_unsafe_pop_back" {
  let arr = [1]
  arr.unsafe_pop_back()
  debug_inspect(arr, content="[]")
}

///|
test "array predicates stop at the decisive value" {
  let visits = []
  let xs = [4, 8, 3]
  let hit = x => {
    visits.push(x)
    x == 8
  }
  assert_true(xs.any(hit))
  assert_eq(visits, [4, 8])
  visits.clear()
  assert_false(xs.all(x => !hit(x)))
  assert_eq(visits, [4, 8])
  visits.clear()
  assert_eq(xs.search_by(hit), Some(1))
  assert_eq(visits, [4, 8])
}

///|
test "array_search_by" {
  debug_inspect([1, 2, 3, 4, 5].search_by(x => x % 2 == 0), content="Some(1)")
  debug_inspect([1, 2, 3, 4, 5].search_by(x => x > 5), content="None")
}

///|
test "array_binary_search_int_test" {
  let arr = [1, 2, 3, 4]
  @test.assert_eq(arr.binary_search(-100), Err(0))
  @test.assert_eq(arr.binary_search(-1), Err(0))
  @test.assert_eq(arr.binary_search(1), Ok(0))
  @test.assert_eq(arr.binary_search(3), Ok(2))
  @test.assert_eq(arr.binary_search(4), Ok(3))
  @test.assert_eq(arr.binary_search(5), Err(4))
  @test.assert_eq(arr.binary_search(60), Err(4))
}

///|
test "array_binary_search_duplicate_int_test" {
  let arr = [1, 2, 3, 3, 4, 4, 4, 5]
  @test.assert_eq(arr.binary_search(3), Ok(2))
  @test.assert_eq(arr.binary_search(4), Ok(4))
  @test.assert_eq(arr.binary_search(5), Ok(7))
  let arr = [0, 1, 1, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55]
  @test.assert_eq(arr.binary_search(1), Ok(1))
}

///|
struct TestStruct {
  num : Int32
}

///|
test "array_binary_search_by_test" {
  let arr = [{ num: 10, }, { num: 22, }, { num: 35, }, { num: 48, }]
  let mut target = { num: 22, }
  let cmp = (val : TestStruct) => val.num - target.num
  @test.assert_eq(arr.binary_search_by(cmp), Ok(1))
  target = { num: 48, }
  @test.assert_eq(arr.binary_search_by(cmp), Ok(3))
  target = { num: -8, }
  @test.assert_eq(arr.binary_search_by(cmp), Err(0))
  target = { num: 49, }
  @test.assert_eq(arr.binary_search_by(cmp), Err(4))
}

///|
test "array of bytes, new & push" {
  let bytes : Array[Byte] = Array(capacity=10)
  bytes.push(b'a')
  debug_inspect(
    bytes,
    content=(
      #|[0x61]
    ),
  )
}

///|
#derive(Default, @json.ToJson)
priv struct MX {
  mm_num : Array[Int32]
}

///|
test {
  @json.json_inspect((Default::default() : MX), content={ "mm_num": [] })
}

///|
test "array view implicit conversion" {
  fn f(x : ArrayView[Int32]) {
    x.length()
  }

  let arr : ReadOnlyArray[Int32] = [1, 2, 3]
  inspect(f(arr), content="3")
}

///|
test "each with error callback" {
  let arr = [1, 2, 3]
  let mut sum = 0
  try
    arr.each(x => {
      if x == 2 {
        fail("Error at 2")
      }
      sum += x
    })
  catch {
    _ => ()
  } noraise {
    _ => fail("expected error")
  }
  inspect(sum, content="1")
}

///|
test "each with error callback 2" {
  let arr = [1, 2, 3]
  let mut sum = 0
  try
    arr.each(x => {
      if x == 2 {
        fail("Error at 2")
      }
      sum += x
    })
  catch {
    Failure(_) => inspect(sum, content="1")
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "eachi with error callback" {
  let arr = [1, 2, 3]
  let mut sum = 0
  try
    arr.eachi((i, x) => {
      if x == 2 {
        fail("Error at 2")
      }
      sum += x + i
    })
  catch {
    _ => ()
  } noraise {
    _ => fail("expected error")
  }
  inspect(sum, content="1")
}

///|
test "eachi with error callback 2" {
  let arr = [1, 2, 3]
  let mut sum = 0
  try
    arr.eachi((i, x) => {
      if x == 2 {
        fail("Error at 2")
      }
      sum += x + i
    })
  catch {
    Failure(_) => inspect(sum, content="1")
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "map with error callback" {
  let arr = [1, 2, 3]
  try
    arr.map(x => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + 1
    })
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("Error at 2")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "map with error callback 2" {
  let arr = [1, 2, 3]
  try
    arr.map(x => {
      if x == 2 {
        fail("Error at 2")
      }
      x + 1
    })
  catch {
    Failure(_) => ()
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "mapi with error callback" {
  let arr = [1, 2, 3]
  try
    arr.mapi((i, x) => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + i
    })
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("Error at 2")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "mapi with error callback 2" {
  let arr = [1, 2, 3]
  try
    arr.mapi((i, x) => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + i
    })
  catch {
    Failure(_) => ()
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "filter with error callback" {
  let arr = [1, 2, 3]
  try
    arr.filter(x => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x % 2 == 0
    })
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("Error at 2")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "filter with error callback 2" {
  let arr = [1, 2, 3]
  try
    arr.filter(x => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x % 2 == 0
    })
  catch {
    Failure(_) => ()
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "Array::count basic" {
  let arr = [1, 2, 1, 3, 1]
  inspect(arr.count(1), content="3")
  inspect(arr.count(4), content="0")
}

///|
test "Array::count empty" {
  let arr : Array[Int32] = []
  inspect(arr.count(1), content="0")
}

///|
test "Array::count_if basic" {
  let arr = [1, 2, 3, 4, 5]
  inspect(arr.count_if(x => x % 2 == 0), content="2")
  inspect(arr.count_if(x => x > 99), content="0")
}

///|
test "Array::count_if propagates error" {
  let arr = [1, 2, 3]
  try
    ignore(
      arr.count_if(x => {
        if x == 2 {
          raise Failure::Failure("count_if failed")
        }
        true
      }),
    )
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("count_if failed")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "map_inplace with error callback" {
  let arr = [1, 2, 3]
  try
    arr.map_in_place(x => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + 1
    })
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("Error at 2")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "map_inplace with error callback 2" {
  let arr = [1, 2, 3]
  try
    arr.map_in_place(x => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + 1
    })
  catch {
    Failure(_) => ()
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "mapi_inplace with error callback" {
  let arr = [1, 2, 3]
  try
    arr.mapi_in_place((i, x) => {
      if x == 2 {
        raise Failure::Failure("Error at 2")
      }
      x + i
    })
  catch {
    e =>
      debug_inspect(
        e,
        content=(
          #|Failure("Error at 2")
        ),
      )
  } noraise {
    _ => fail("expected error")
  }
}

///|
test "retain_map" {
  let arr = [2, 3, 4]
  arr.retain_map(x => if x < 4 { Some(x + 1) } else { None })
  debug_inspect(arr, content="[3, 4]")
}

///|
test "retain_map empty" {
  let arr : Array[Int32] = []
  arr.retain_map(x => Some(x))
  debug_inspect(arr, content="[]")
}

///|
test "Array::blit_to grows destination" {
  let src = [1, 2, 3]
  let dst = [0]
  src[1:3].blit_to(dst)
  debug_inspect(dst, content="[2, 3]")
}

///|
test "array_fill - basic functionality" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(42)
  debug_inspect(arr, content="[42, 42, 42, 42, 42]")
}

///|
test "array_fill - with start parameter only" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(99, start=2)
  debug_inspect(arr, content="[1, 2, 99, 99, 99]")
}

///|
test "array_fill - with start and end parameters" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(77, start=1, end=3)
  debug_inspect(arr, content="[1, 77, 77, 4, 5]")
}

///|
test "array_fill - start equals end" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(88, start=2, end=2)
  debug_inspect(arr, content="[1, 2, 3, 4, 5]") // No change expected
}

///|
test "array_fill - start at beginning" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(10, start=0, end=2)
  debug_inspect(arr, content="[10, 10, 3, 4, 5]")
}

///|
test "array_fill - end at array length" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(20, start=3, end=5)
  debug_inspect(arr, content="[1, 2, 3, 20, 20]")
}

///|
test "array_fill - single element" {
  let arr = [100]
  arr.fill(50)
  debug_inspect(arr, content="[50]")
}

///|
test "array_fill - empty array" {
  let arr : Array[Int32] = []
  arr.fill(123)
  debug_inspect(arr, content="[]") // Should remain empty
}

///|
test "array_fill - with different types" {
  let str_arr = ["a", "b", "c", "d"]
  str_arr.fill("x", start=1, end=3)
  debug_inspect(
    str_arr,
    content=(
      #|["a", "x", "x", "d"]
    ),
  )
  let bool_arr = [true, false, true, false]
  bool_arr.fill(true, start=0, end=2)
  debug_inspect(bool_arr, content="[true, true, true, false]")
}

///|
test "array_fill - boundary conditions start" {
  let arr = [1, 2, 3, 4, 5]
  // Test with start at last valid index
  arr.fill(555, start=4, end=5)
  debug_inspect(arr, content="[1, 2, 3, 4, 555]")
}

///|
test "array_fill - boundary conditions end" {
  let arr = [1, 2, 3, 4, 5]
  // Test with end at array length
  arr.fill(666, start=2, end=5)
  debug_inspect(arr, content="[1, 2, 666, 666, 666]")
}

///|
test "array_fill - full range explicit" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(777, start=0, end=5)
  debug_inspect(arr, content="[777, 777, 777, 777, 777]")
}

///|
test "to_string" {
  let empty : Array[Int32] = []
  debug_inspect(empty, content="[]")
  let a0 = [0]
  debug_inspect(a0, content="[0]")
  a0.push(1)
  debug_inspect(a0, content="[0, 1]")
  a0.push(2)
  debug_inspect(a0, content="[0, 1, 2]")
}

///|
test "push_iter" {
  let u = [1, 2, 3]
  let v = [4, 5, 6]
  u.push_iter(v.iter())
  debug_inspect(u, content="[1, 2, 3, 4, 5, 6]")
}

///|
test "shuffle_in_place" {
  let arr : Array[Int32] = [1, 2, 3, 4, 5, 6, 7]
  fn rand1(upper : Int32) -> Int32 {
    let rng = @random.Rand::chacha8(seed=b"ABCDEFGHIJKLMNOPQRSTUVWXYZ123456")
    rng.int() % upper
  }
  fn rand2(upper : Int32) -> Int32 {
    let rng = @random.Rand::chacha8(seed=b"ABCDEFGHIJKLMNOPQRSTUVWXYZ123456")
    rng.int() % upper
  }

  let shuffled = Array::shuffle(arr, rand=rand1)
  Array::shuffle_in_place(arr, rand=rand2)
  @test.assert_eq(shuffled, arr)
  debug_inspect(arr, content="[3, 2, 1, 5, 6, 7, 4]")
}

///|
test "copy" {
  let arr = [1, 2, 3, 4, 5]
  let copied = arr.copy()
  @test.assert_eq(copied, [1, 2, 3, 4, 5])
  @test.assert_not_same_object(arr, copied)
  debug_inspect(([] : Array[Int32]).copy(), content="[]")
}

///|
test "Array::makei with positive length" {
  let arr = Array::makei(5, i => i * 2)
  @test.assert_eq(arr, [0, 2, 4, 6, 8])
}

///|
test "Array::makei with zero length" {
  let arr = Array::makei(0, i => i * 2)
  @test.assert_eq(arr, [])
}

///|
test "Array::makei with negative length" {
  let arr = Array::makei(-1, i => i * 2)
  @test.assert_eq(arr, [])
}

///|
test "filter_map" {
  let arr = [1, 2, 3, 4, 5]
  let mapped = arr.filter_map(x => if x % 2 == 0 { Some(x) } else { None })
  debug_inspect(mapped, content="[2, 4]")
}

///|
test "from_iter" {
  let arr : Array[Int32] = []
  debug_inspect(Array::from_iter(arr.iter()), content="[]")
  let arr = [1, 2, 3, 4, 5]
  debug_inspect(Array::from_iter(arr.iter()), content="[1, 2, 3, 4, 5]")
}

///|
test "Array::last" {
  // Test with a random array of integers
  debug_inspect([1, 2, 3, 4, 5].last(), content="Some(5)")

  // Test with a random array of strings
  debug_inspect(["a", "b", "c"].last(), content="Some(\"c\")")

  // Test with a large array
  let large_array = Array::make(10, 0)
  debug_inspect(large_array.last(), content="Some(0)")

  // Test with an empty array
  debug_inspect(([] : Array[Unit]).last(), content="None")

  // Test with a single-element array
  debug_inspect([1].last(), content="Some(1)")
}

///|
test "zip" {
  // Test with two non-empty arrays
  let arr1 = [1, 2, 3]
  let arr2 = ['a', 'b', 'c']
  debug_inspect(arr1.zip(arr2), content="[(1, 'a'), (2, 'b'), (3, 'c')]")

  // Test with arrays of different lengths
  let arr3 = [1, 2]
  let arr4 = ["a", "b", "c"]
  debug_inspect(
    arr3.zip(arr4),
    content=(
      #|[(1, "a"), (2, "b")]
    ),
  )

  // Test with an empty array
  let arr5 : Array[Int32] = []
  let arr6 = ["a", "b", "c"]
  debug_inspect(arr5.zip(arr6), content="[]")
}

///|
test "unzip" {
  // Test with a non-empty array of tuples
  let arr = [(1, "a"), (2, "b"), (3, "c")]
  let (nums, strs) = arr.unzip()
  @test.assert_eq(nums, [1, 2, 3])
  @test.assert_eq(strs, ["a", "b", "c"])

  // Test with an empty array
  let empty : Array[(Int32, String)] = []
  let (e1, e2) = empty.unzip()
  @test.assert_eq(e1, [])
  @test.assert_eq(e2, [])
}

///|
test "@array.zip_with" {
  // Test with two non-empty arrays and a function
  let arr1 = [1, 2, 3]
  let arr2 = [4, 5, 6]
  let add = (a, b) => a + b
  debug_inspect(@array.zip_with(arr1, arr2, add), content="[5, 7, 9]")

  // Test with arrays of different lengths and a function
  let arr3 = [1, 2]
  let arr4 = [4, 5, 6]
  debug_inspect(@array.zip_with(arr3, arr4, add), content="[5, 7]")

  // Test with an empty array and a function
  let arr5 : Array[Int32] = []
  let arr6 = [4, 5, 6]
  debug_inspect(@array.zip_with(arr5, arr6, add), content="[]")
}

///|
test "zip_iter2" {
  // Test with two non-empty arrays
  let arr1 = [1, 2, 3]
  let arr2 = ['a', 'b', 'c']
  debug_inspect(
    arr1.zip_iter2(arr2).to_array(),
    content="[(1, 'a'), (2, 'b'), (3, 'c')]",
  )

  // Test with arrays of different lengths
  let arr3 = [1, 2]
  let arr4 = ["a", "b", "c"]
  debug_inspect(
    arr3.zip_iter2(arr4).to_array(),
    content=(
      #|[(1, "a"), (2, "b")]
    ),
  )

  // Test with an empty array
  let arr5 : Array[Int32] = []
  let arr6 = ["a", "b", "c"]
  debug_inspect(
    arr5.zip_iter2(arr6).to_array(),
    content=(
      #|[]
    ),
  )
}

///|
#warnings("-deprecated")
test "zip_to_iter2 remains available as a deprecated alias" {
  let left = [1, 2, 3]
  let right = ['a', 'b']
  let iter = left.zip_to_iter2(right)
  debug_inspect(iter.next(), content="Some((1, 'a'))")
  debug_inspect(iter.to_array(), content="[(2, 'b')]")
}

///|
test "zip_iter2 early termination" {
  // This test should trigger the uncovered line 301: break IterEnd
  // We create an iterator that terminates early when it encounters a specific value
  let arr1 = [1, 2, 3, 4, 5]
  let arr2 = ['a', 'b', 'c', 'd', 'e']
  let mut count = 0
  let mut found_target = false

  // Use run to iterate with early termination
  let xx = arr1.zip_iter2(arr2)
  for x, _y in xx {
    count += 1
    if x == 3 {
      found_target = true
      break
    }
  }
  inspect(found_target, content="true")
  inspect(count, content="3") // Should visit (1,'a'), (2,'b'), (3,'c') and terminate
}

///|
test "arbitrary" {
  let arr : Array[Array[Int32]] = @quickcheck.samples(20)
  debug_inspect(
    arr[5:9],
    content=(
      #|<ArrayView:
      #|  [
      #|    [2147483646, 534197635, -1073741824],
      #|    [-1009767549, -1510023416],
      #|    [90462686],
      #|    [33554432, 2147483646, 63, 71960070, -1045010830, 2],
      #|  ]>
    ),
  )
  debug_inspect(
    arr[10:15],
    content=(
      #|<ArrayView:
      #|  [
      #|    [-245180965, 1, -1073741823, 310279802, 2147483647, -2147483647],
      #|    [4095, 8388608, 2, 1, -1902283067, -1023, 906256478],
      #|    [-1, 1727828472, 2147483646, -180216139, 2, -99, -2147483647],
      #|    [
      #|      -2147483648,
      #|      -16385,
      #|      413164747,
      #|      -9,
      #|      -33,
      #|      555115237,
      #|      0,
      #|      -2040872899,
      #|      114680314,
      #|      -1,
      #|    ],
      #|    [-2147483647, 895571608],
      #|  ]>
    ),
  )
}

///|
test "Array[String]::join" {
  let arr = ["a", "b", "c"]
  inspect(arr.join(","), content="a,b,c")
  inspect(["a", "b", "c"].join(","), content="a,b,c")
  inspect(["a", "b", "c"].join(""), content="abc")
  inspect(["a", "b", "c"].join(" "), content="a b c")
  inspect(["123", "456"].join(""), content="123456")
  inspect(["aaa", "bbb", "ccc"].join(" "), content="aaa bbb ccc")
  inspect(([] : Array[StringView]).join(" "))
}

///|
test "Array[View]::join" {
  let arr = ["a", "b", "c"][:]
  inspect(arr.join(","), content="a,b,c")
  inspect(["a", "b", "c"][:].join(","), content="a,b,c")
  inspect(["a", "b", "c"][:].join(""), content="abc")
  inspect(["a", "b", "c"][:].join(" "), content="a b c")
  inspect(["123", "456"][:].join(""), content="123456")
  inspect(["aaa", "bbb", "ccc"][:].join(" "), content="aaa bbb ccc")
  inspect(([] : Array[String])[:].join(" "))
}

///|
test "fill" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(0)
  debug_inspect(arr, content="[0, 0, 0, 0, 0]")
  let arr2 = [1, 2, 3, 4, 5]
  arr2.fill(99, start=1, end=3)
  debug_inspect(arr2, content="[1, 99, 99, 4, 5]")
  let arr3 = ["a", "b", "c", "d"]
  arr3.fill("x", start=2)
  debug_inspect(
    arr3,
    content=(
      #|["a", "b", "x", "x"]
    ),
  )
}

///|
#panic
test "fill with invalid start" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(0, start=-1)
}

///|
#panic
test "fill with invalid end" {
  let arr = [1, 2, 3, 4, 5]
  arr.fill(0, start=2, end=10)
}

///|
test "Array::rev_iter" {
  let arr = [1, 2, 3, 4, 5]
  let iter = arr.rev_iter()
  debug_inspect(iter.to_array(), content="[5, 4, 3, 2, 1]")
}

///|
test "Array::rev_iter empty" {
  let arr : Array[Int32] = []
  let iter = arr.rev_iter()
  @test.assert_eq(iter.next(), None)
}

///|
test "Array::iter2" {
  let arr = [10, 20, 30, 40]
  let results = arr.iter2().to_array()
  debug_inspect(results, content="[(0, 10), (1, 20), (2, 30), (3, 40)]")
}

///|
test "Array::iter2 empty" {
  let arr : Array[Int32] = []
  let iter = arr.iter2()
  @test.assert_eq(iter.next(), None)
}

///|
test "Array::unsafe_pop" {
  let arr = [1, 2, 3]
  let value = arr.unsafe_pop()
  inspect(value, content="3")
  debug_inspect(arr, content="[1, 2]")
}

///|
test "Array::append/self_alias" {
  // Test appending array to itself - this should double the array
  // Using small capacity to force reallocation during append
  let arr = Array(capacity=3)
  arr.push(1)
  arr.push(2)
  arr.push(3)
  arr.append(arr)
  debug_inspect(arr, content="[1, 2, 3, 1, 2, 3]")
}

///|
test "Array::append/self_alias_partial" {
  // Test appending a partial view of array to itself
  let arr = Array(capacity=4)
  arr.push(1)
  arr.push(2)
  arr.push(3)
  arr.push(4)
  arr.append(arr[1:3]) // Append [2, 3]
  debug_inspect(arr, content="[1, 2, 3, 4, 2, 3]")
}

///|
/// A wrapper type that counts comparisons for testing purposes
priv struct CompareCounter {
  value : Int32
  counter : Ref[Int32]
}

///|
impl Eq for CompareCounter with fn equal(self, other) {
  self.value == other.value
}

///|
impl Compare for CompareCounter with fn compare(self, other) {
  self.counter.val += 1
  self.value.compare(other.value)
}

///|
/// Test that timsort returns early for small arrays without doing extra work.
/// The bug (missing return statement after insertion_sort for small arrays)
/// would cause timsort to continue processing, resulting in extra comparisons.
test "timsort_early_return_for_small_arrays" {
  let count : Ref[Int32] = Ref(0)
  let arr : FixedArray[CompareCounter] = FixedArray::make(10, {
    value: 0,
    counter: count,
  })
  for i in 0..<10 {
    arr[i] = { value: 10 - i, counter: count, }
  }
  arr.mut_view().stable_sort()
  // With insertion sort only: O(n^2/2) comparisons, roughly 45 for n=10
  // With the bug (timsort continues after insertion_sort), find_streak adds
  // approximately n-1 more comparisons (9 for n=10), plus overhead.
  // We set a threshold of 55 to catch the bug while allowing for insertion sort variance.
  // Insertion sort worst case is n*(n-1)/2 = 45 comparisons for n=10.
  // With the bug, we get at least 45 + 9 = 54 comparisons.
  inspect(count.val, content="45")
}

///|
test "chunks accepts large positive sizes" {
  let arr = [1, 2]
  inspect(arr.chunks(2147483647).length(), content="1")
  inspect(arr[:].chunks(2147483647).length(), content="1")
}

///|
#panic
test "Array constructor negative capacity" {
  let _ : Array[Int32] = Array(capacity=-1)
}

///|
test "array_flatten empty and sparse" {
  let empty : Array[Array[Int32]] = []
  debug_inspect(empty.flatten(), content="[]")
  let empty_inner : Array[Array[Int32]] = [[], []]
  debug_inspect(empty_inner.flatten(), content="[]")
  let mixed = [[1], [], [2, 3], []]
  debug_inspect(mixed.flatten(), content="[1, 2, 3]")
}

///|
#panic
test "array_flatten length overflow to negative" {
  let big = Array::make(1 << 16, b'\x00')
  ignore(Array::make(32768, big).flatten())
}

///|
#panic
test "array_flatten length wrap to zero" {
  let big = Array::make(1 << 16, b'\x00')
  ignore(Array::make(65536, big).flatten())
}
