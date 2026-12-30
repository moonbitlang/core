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
fn[T] ReadOnlyArray::unsafe_reinterpret_to_fixed_array(
  self : ReadOnlyArray[T],
) -> FixedArray[T] = "%identity"

///|
fn[T] unsafe_reinterpret_from_fixed_array(
  arr : FixedArray[T],
) -> ReadOnlyArray[T] = "%identity"

///|
/// Access element at `index` in a read-only array.
///
/// Panics if index is out of bounds.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a : ReadOnlyArray[Int32] = [10, 20, 30]
///   inspect(a.at(1), content="20")
/// }
/// ```
#alias("_[_]")
pub fn[T] ReadOnlyArray::at(self : ReadOnlyArray[T], index : Int32) -> T = "%fixedarray.get"

///|
/// Creates an ReadOnlyArray from a dynamic Array.
///
/// # Example
/// ```mbt check
/// test {
///   let dynamic_array : Array[Int32] = [1, 2, 3, 4, 5]
///   let immut_array = ReadOnlyArray::from_array(dynamic_array)
///   inspect(immut_array[0], content="1")
/// }
/// ```
#owned(array)
pub fn[T] ReadOnlyArray::from_array(array : ArrayView[T]) -> ReadOnlyArray[T] {
  unsafe_reinterpret_from_fixed_array(FixedArray::from_array(array))
}

///|
/// Creates an ReadOnlyArray from an iterator.
///
/// # Example
/// ```mbt check
/// test {
///   let iter = [|1, 2, 3|]
///   let immut_array = ReadOnlyArray::from_iter(iter)
///   inspect(immut_array[0], content="1")
/// }
/// ```
#alias(from_iterator, deprecated)
pub fn[T] ReadOnlyArray::from_iter(iter : Iter[T]) -> ReadOnlyArray[T] {
  unsafe_reinterpret_from_fixed_array(FixedArray::from_iter(iter))
}

///|
/// Creates an ReadOnlyArray by applying a function to each index.
///
/// # Example
/// ```mbt check
/// test {
///   let immut_array = ReadOnlyArray::makei(3, fn(i) { i * 2 })
///   inspect(immut_array[1], content="2")
/// }
/// ```
#locals(value)
pub fn[T] ReadOnlyArray::makei(
  length : Int32,
  value : (Int32) -> T raise?,
) -> ReadOnlyArray[T] raise? {
  if length <= 0 {
    []
  } else {
    let array = FixedArray::make(length, value(0))
    for i in 1..<length {
      array.unsafe_set(i, value(i))
    }
    unsafe_reinterpret_from_fixed_array(array)
  }
}

///|
/// Safely retrieves an element at the specified index.
/// Returns Some(element) if the index is valid, None otherwise.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   debug_inspect(arr.get(1), content="Some(2)")
///   debug_inspect(arr.get(5), content="None")
/// }
/// ```
#intrinsic("%readonlyarray.get_opt")
pub fn[T] ReadOnlyArray::get(self : ReadOnlyArray[T], index : Int32) -> T? {
  let len = self.length()
  guard index >= 0 && index < len else { None }
  Some(self.unsafe_get(index))
}

///|
/// Retrieves an element from a read-only array at the specified index.
/// This is an unsafe operation: it is undefined behavior if the index is out of bounds.
///
/// Parameters:
///
/// * `array` : The read-only array to retrieve the element from.
/// * `index` : The position in the array from which to retrieve the element.
///
/// Returns the element at the specified index in the array.
///
/// It is undefined behavior if the index is out of bounds (negative or greater than or
/// equal to the array's length).
///
/// Example:
///
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [42, 42, 42]
///   inspect(arr.unsafe_get(1), content="42")
/// }
/// ```
///
#doc(hidden)
#unsafe
pub fn[T] ReadOnlyArray::unsafe_get(
  self : ReadOnlyArray[T],
  index : Int32,
) -> T = "%fixedarray.unsafe_get"

///|
/// Returns the length of the ReadOnlyArray.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr.length(), content="3")
/// }
/// ```
pub fn[T] ReadOnlyArray::length(self : ReadOnlyArray[T]) -> Int32 = "%fixedarray.length"

///|
/// Checks if the ReadOnlyArray is empty.
///
/// # Example
/// ```mbt check
/// test {
///   let empty_arr : ReadOnlyArray[Int32] = []
///   inspect(empty_arr.is_empty(), content="true")
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr.is_empty(), content="false")
/// }
/// ```
pub fn[T] ReadOnlyArray::is_empty(self : ReadOnlyArray[T]) -> Bool {
  self.length() == 0
}

///|
/// Returns the last element of the ReadOnlyArray, if any.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   debug_inspect(arr.last(), content="Some(3)")
///   let empty_arr : ReadOnlyArray[Int32] = []
///   debug_inspect(empty_arr.last(), content="None")
/// }
/// ```
pub fn[T] ReadOnlyArray::last(self : ReadOnlyArray[T]) -> T? {
  match self {
    [] => None
    [.., last] => Some(last)
  }
}

///|
/// Creates an iterator over the elements of the ReadOnlyArray.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let mut sum = 0
///   arr.iter().each(fn(x) { sum += x })
///   inspect(sum, content="6")
/// }
/// ```
#alias(iterator, deprecated)
pub fn[T] ReadOnlyArray::iter(self : ReadOnlyArray[T]) -> Iter[T] {
  self[:].iter()
}

///|
/// Creates an iterator that yields both indices and values.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [10, 20, 30]
///   let mut sum = 0
///   arr.iter2().each(fn(i, x) { sum += i + x })
///   inspect(sum, content="63") // (0+10) + (1+20) + (2+30) = 63
/// }
/// ```
pub fn[T] ReadOnlyArray::iter2(self : ReadOnlyArray[T]) -> Iter2[Int32, T] {
  self[:].iter2()
}

///|
/// Returns an iterator that yields each element from the last to the first.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let result = []
///   arr.rev_iter().each(x => result.push(x))
///   debug_inspect(result, content="[3, 2, 1]")
/// }
/// ```
pub fn[T] ReadOnlyArray::rev_iter(self : ReadOnlyArray[T]) -> Iter[T] {
  self[:].rev_iter()
}

///|
/// Iterates over each element in the ReadOnlyArray.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let result = []
///   arr.each(fn(x) { result.push(x * 2) })
///   debug_inspect(result, content="[2, 4, 6]")
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::each(
  self : ReadOnlyArray[T],
  f : (T) -> Unit raise?,
) -> Unit raise? {
  for v in self {
    f(v)
  }
}

///|
/// Iterates over each element with its index.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [10, 20, 30]
///   let result = []
///   arr.eachi(fn(i, x) { result.push((i, x)) })
///   debug_inspect(result, content="[(0, 10), (1, 20), (2, 30)]")
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::eachi(
  self : ReadOnlyArray[T],
  f : (Int32, T) -> Unit raise?,
) -> Unit raise? {
  for i, v in self {
    f(i, v)
  }
}

///|
/// Iterates over each element in reverse order.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let result = []
///   arr.rev_each(fn(x) { result.push(x) })
///   debug_inspect(result, content="[3, 2, 1]")
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::rev_each(
  self : ReadOnlyArray[T],
  f : (T) -> Unit raise?,
) -> Unit raise? {
  for i in self.length()>..0 {
    f(self.unsafe_get(i))
  }
}

///|
/// Iterates over each element in reverse order with its index.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [10, 20, 30]
///   let result = []
///   arr.rev_eachi(fn(i, x) { result.push((i, x)) })
///   debug_inspect(result, content="[(0, 30), (1, 20), (2, 10)]")
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::rev_eachi(
  self : ReadOnlyArray[T],
  f : (Int32, T) -> Unit raise?,
) -> Unit raise? {
  let len = self.length()
  for i in 0..<len {
    f(i, self.unsafe_get(len - i - 1))
  }
}

///|
/// Creates a new ReadOnlyArray by applying a function to each element.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let doubled = arr.map(fn(x) { x * 2 })
///   inspect(doubled[0], content="2")
///   inspect(doubled[2], content="6")
/// }
/// ```
#locals(f)
pub fn[T, U] ReadOnlyArray::map(
  self : ReadOnlyArray[T],
  f : (T) -> U raise?,
) -> ReadOnlyArray[U] raise? {
  if self.is_empty() {
    return []
  }
  let len = self.length()
  let res = FixedArray::make(len, f(self.unsafe_get(0)))
  for i in 1..<len {
    res.unsafe_set(i, f(self.unsafe_get(i)))
  }
  unsafe_reinterpret_from_fixed_array(res)
}

///|
/// Creates a new ReadOnlyArray by applying a function to each element with its index.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [10, 20, 30]
///   let result = arr.mapi(fn(i, x) { i + x })
///   inspect(result[1], content="21") // index 1 + value 20 = 21
/// }
/// ```
#locals(f)
pub fn[T, U] ReadOnlyArray::mapi(
  self : ReadOnlyArray[T],
  f : (Int32, T) -> U raise?,
) -> ReadOnlyArray[U] raise? {
  if self.is_empty() {
    return []
  }
  let len = self.length()
  let res = FixedArray::make(len, f(0, self.unsafe_get(0)))
  for i in 1..<len {
    res.unsafe_set(i, f(i, self.unsafe_get(i)))
  }
  unsafe_reinterpret_from_fixed_array(res)
}

///|
/// Returns a new ReadOnlyArray containing the elements for which `f` returns
/// `true`, in original order.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   debug_inspect(
///     arr.filter(x => x % 2 == 0),
///     content=(
///       #|<ReadOnlyArray: [2, 4]>
///     ),
///   )
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::filter(
  self : ReadOnlyArray[T],
  f : (T) -> Bool raise?,
) -> ReadOnlyArray[T] raise? {
  let arr = [ for v in self if f(v) => v ]
  ReadOnlyArray::from_array(arr)
}

///|
/// Returns a new ReadOnlyArray that maps and filters in one pass: for each
/// element, `Some(new_value)` includes the mapped value and `None` drops it.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   let out = arr.filter_map(x => if x % 2 == 0 { Some(x * 10) } else { None })
///   debug_inspect(
///     out,
///     content=(
///       #|<ReadOnlyArray: [20, 40]>
///     ),
///   )
/// }
/// ```
#locals(f)
pub fn[A, B] ReadOnlyArray::filter_map(
  self : ReadOnlyArray[A],
  f : (A) -> B? raise?,
) -> ReadOnlyArray[B] raise? {
  let arr = [ for x in self if f(x) is Some(y) => y ]
  ReadOnlyArray::from_array(arr)
}

///|
/// Folds the ReadOnlyArray from left to right.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   let sum = arr.fold(init=0, fn(acc, x) { acc + x })
///   inspect(sum, content="15")
/// }
/// ```
#locals(f)
pub fn[A, B] ReadOnlyArray::fold(
  self : ReadOnlyArray[A],
  init~ : B,
  f : (B, A) -> B raise?,
) -> B raise? {
  for x in self; acc = init {
    continue f(acc, x)
  } nobreak {
    acc
  }
}

///|
/// Folds the ReadOnlyArray from right to left.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   let result = arr.rev_fold(init="", fn(acc, x) { acc + x.to_string() })
///   inspect(result, content="321") // Processed in reverse order
/// }
/// ```
#locals(f)
pub fn[A, B] ReadOnlyArray::rev_fold(
  self : ReadOnlyArray[A],
  init~ : B,
  f : (B, A) -> B raise?,
) -> B raise? {
  for i = self.length() - 1, acc = init; i >= 0; {
    continue i - 1, f(acc, self.unsafe_get(i))
  } nobreak {
    acc
  }
}

///|
/// Folds the ReadOnlyArray from left to right with index.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [2, 3]
///   let sum = arr.foldi(init=0, fn(i, acc, x) { acc + i * x })
///   inspect(sum, content="3") // 0 + (0*2) + (1*3) = 3
/// }
/// ```
#locals(f)
pub fn[A, B] ReadOnlyArray::foldi(
  self : ReadOnlyArray[A],
  init~ : B,
  f : (Int32, B, A) -> B raise?,
) -> B raise? {
  for i, x in self; acc = init {
    continue f(i, acc, x)
  } nobreak {
    acc
  }
}

///|
/// Folds the ReadOnlyArray from right to left with index.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [2, 3]
///   let sum = arr.rev_foldi(init=0, fn(i, acc, x) { acc + i * x })
///   inspect(sum, content="2") // 0 + (0*3) + (1*2) = 2
/// }
/// ```
#locals(f)
pub fn[A, B] ReadOnlyArray::rev_foldi(
  self : ReadOnlyArray[A],
  init~ : B,
  f : (Int32, B, A) -> B raise?,
) -> B raise? {
  for i in self.length()>..0; index = 0, acc = init {
    continue index + 1, f(index, acc, self.unsafe_get(i))
  } nobreak {
    acc
  }
}

///|
/// Returns a new ReadOnlyArray with elements in reverse order.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   let reversed = arr.rev()
///   inspect(reversed[0], content="5")
///   inspect(reversed[4], content="1")
/// }
/// ```
pub fn[T] ReadOnlyArray::rev(self : ReadOnlyArray[T]) -> ReadOnlyArray[T] {
  match self {
    [] => []
    [.., first] => {
      let len = self.length()
      let res = FixedArray::make(len, first)
      for i in 1..<len {
        res.unsafe_set(i, self.unsafe_get(len - 1 - i))
      }
      unsafe_reinterpret_from_fixed_array(res)
    }
  }
}

///|
/// Searches for an element and returns its index if found.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 2, 4]
///   debug_inspect(arr.search(2), content="Some(1)") // Returns first occurrence
///   debug_inspect(arr.search(5), content="None")
/// }
/// ```
pub fn[T : Eq] ReadOnlyArray::search(
  self : ReadOnlyArray[T],
  value : T,
) -> Int32? {
  for i, x in self {
    if x == value {
      break Some(i)
    }
  } nobreak {
    None
  }
}

///|
/// Returns the index of the first element satisfying `f`, or `None`.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   debug_inspect(arr.search_by(x => x > 3), content="Some(3)")
///   debug_inspect(arr.search_by(x => x > 99), content="None")
/// }
/// ```
#locals(f)
pub fn[T] ReadOnlyArray::search_by(
  self : ReadOnlyArray[T],
  f : (T) -> Bool raise?,
) -> Int32? raise? {
  for i, v in self {
    if f(v) {
      break Some(i)
    }
  } nobreak {
    None
  }
}

///|
/// Checks if the ReadOnlyArray contains a specific value.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr.contains(2), content="true")
///   inspect(arr.contains(4), content="false")
/// }
/// ```
pub fn[T : Eq] ReadOnlyArray::contains(
  self : ReadOnlyArray[T],
  value : T,
) -> Bool {
  for x in self {
    if x == value {
      return true
    }
  }
  false
}

///|
/// Checks if the ReadOnlyArray is sorted in non-decreasing order.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr.is_sorted(), content="true")
///   let arr2 : ReadOnlyArray[Int32] = [2, 1]
///   inspect(arr2.is_sorted(), content="false")
/// }
/// ```
pub fn[T : Compare] ReadOnlyArray::is_sorted(self : ReadOnlyArray[T]) -> Bool {
  for i in 1..<self.length() {
    if self.unsafe_get(i - 1) > self.unsafe_get(i) {
      break false
    }
  } nobreak {
    true
  }
}

///|
/// Checks if the ReadOnlyArray starts with the given prefix.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   inspect(arr.has_prefix([1, 2]), content="true")
/// }
/// ```
#alias(starts_with, deprecated="Use `has_prefix` instead")
pub fn[T : Eq] ReadOnlyArray::has_prefix(
  self : ReadOnlyArray[T],
  prefix : ArrayView[T],
) -> Bool {
  if prefix.length() > self.length() {
    return false
  }
  for i in 0..<prefix.length() {
    if self.unsafe_get(i) != prefix.unsafe_get(i) {
      break false
    }
  } nobreak {
    true
  }
}

///|
/// Checks if the ReadOnlyArray ends with the given suffix.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   inspect(arr.has_suffix([4, 5]), content="true")
/// }
/// ```
#alias(ends_with, deprecated="Use `has_suffix` instead")
pub fn[T : Eq] ReadOnlyArray::has_suffix(
  self : ReadOnlyArray[T],
  suffix : ArrayView[T],
) -> Bool {
  let suffix_len = suffix.length()
  let self_len = self.length()
  if suffix_len > self_len {
    return false
  }
  for i in 0..<suffix_len {
    if self.unsafe_get(self_len - suffix_len + i) != suffix.unsafe_get(i) {
      break false
    }
  } nobreak {
    true
  }
}

///|
/// If the array starts with `prefix`, returns a view of the remainder.
/// Otherwise returns `None`. The returned view shares the backing storage —
/// no allocation.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   debug_inspect(
///     arr.strip_prefix([1, 2]),
///     content=(
///       #|Some(<ArrayView: [3, 4, 5]>)
///     ),
///   )
///   debug_inspect(arr.strip_prefix([2, 3]), content="None")
/// }
/// ```
pub fn[T : Eq] ReadOnlyArray::strip_prefix(
  self : ReadOnlyArray[T],
  prefix : ArrayView[T],
) -> ArrayView[T]? {
  self[:].strip_prefix(prefix)
}

///|
/// If the array ends with `suffix`, returns a view of the leading portion.
/// Otherwise returns `None`. The returned view shares the backing storage —
/// no allocation.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   debug_inspect(
///     arr.strip_suffix([4, 5]),
///     content=(
///       #|Some(<ArrayView: [1, 2, 3]>)
///     ),
///   )
///   debug_inspect(arr.strip_suffix([3, 4]), content="None")
/// }
/// ```
pub fn[T : Eq] ReadOnlyArray::strip_suffix(
  self : ReadOnlyArray[T],
  suffix : ArrayView[T],
) -> ArrayView[T]? {
  self[:].strip_suffix(suffix)
}

///|
/// Checks if all elements satisfy the given predicate.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [2, 4, 6]
///   inspect(arr.all(fn(x) { x % 2 == 0 }), content="true")
///   let arr2 : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr2.all(fn(x) { x % 2 == 0 }), content="false")
/// }
/// ```
#locals(f)
#alias(every)
pub fn[T] ReadOnlyArray::all(
  self : ReadOnlyArray[T],
  f : (T) -> Bool raise?,
) -> Bool raise? {
  for v in self {
    if !f(v) {
      return false
    }
  }
  true
}

///|
/// Checks if any element satisfies the given predicate.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 3, 5]
///   inspect(arr.any(fn(x) { x % 2 == 0 }), content="false")
///   let arr2 : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(arr2.any(fn(x) { x % 2 == 0 }), content="true")
/// }
/// ```
#locals(f)
#alias(exists)
pub fn[T] ReadOnlyArray::any(
  self : ReadOnlyArray[T],
  f : (T) -> Bool raise?,
) -> Bool raise? {
  for v in self {
    if f(v) {
      return true
    }
  }
  false
}

///|
/// Performs binary search on a sorted ReadOnlyArray.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 3, 5, 7, 9]
///   debug_inspect(arr.binary_search(5), content="Ok(2)")
///   debug_inspect(arr.binary_search(6), content="Err(3)")
/// }
/// ```
pub fn[T : Compare] ReadOnlyArray::binary_search(
  self : ReadOnlyArray[T],
  value : T,
) -> Result[Int32, Int32] {
  let len = self.length()
  for i = 0, j = len; i < j; {
    let h = i + (j - i) / 2
    if self.unsafe_get(h) < value {
      continue h + 1, j
    } else {
      continue i, h
    }
  } nobreak {
    if i < len && self.unsafe_get(i) == value {
      Ok(i)
    } else {
      Err(i)
    }
  }
}

///|
/// Performs binary search using a custom comparison function.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 3, 5, 7, 9]
///   let result = arr.binary_search_by(fn(x) { x.compare(5) })
///   debug_inspect(result, content="Ok(2)")
/// }
/// ```
#locals(cmp)
pub fn[T] ReadOnlyArray::binary_search_by(
  self : ReadOnlyArray[T],
  cmp : (T) -> Int32 raise?,
) -> Result[Int32, Int32] raise? {
  let len = self.length()
  for i = 0, j = len; i < j; {
    let h = i + (j - i) / 2
    if cmp(self.unsafe_get(h)) < 0 {
      continue h + 1, j
    } else {
      continue i, h
    }
  } nobreak {
    if i < len && cmp(self.unsafe_get(i)) == 0 {
      Ok(i)
    } else {
      Err(i)
    }
  }
}

///|
/// Splits the array into consecutive non-overlapping chunks of length `size`,
/// from left to right. The final chunk is shorter when `length` is not a
/// multiple of `size`. Each returned sub-view shares the original backing
/// storage — no allocation per chunk.
///
/// Panics if `size <= 0`.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5, 6, 7]
///   debug_inspect(
///     arr.chunks(3),
///     content=(
///       #|[<ArrayView: [1, 2, 3]>, <ArrayView: [4, 5, 6]>, <ArrayView: [7]>]
///     ),
///   )
/// }
/// ```
pub fn[T] ReadOnlyArray::chunks(
  self : ReadOnlyArray[T],
  size : Int32,
) -> Array[ArrayView[T]] {
  self[:].chunks(size)
}

///|
/// Returns all contiguous sub-views of length `size`, from left to right. The
/// result has `length - size + 1` entries when `size <= length`, and is empty
/// otherwise. Each sub-view shares the original backing storage.
///
/// Panics if `size <= 0`.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4]
///   debug_inspect(
///     arr.windows(2),
///     content=(
///       #|[<ArrayView: [1, 2]>, <ArrayView: [2, 3]>, <ArrayView: [3, 4]>]
///     ),
///   )
/// }
/// ```
pub fn[T] ReadOnlyArray::windows(
  self : ReadOnlyArray[T],
  size : Int32,
) -> Array[ArrayView[T]] {
  self[:].windows(size)
}

///|
/// Groups consecutive elements into chunks where each adjacent pair satisfies
/// `pred`. A new chunk starts as soon as `pred(prev, cur)` is `false`. Each
/// returned sub-view shares the original backing storage.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 1, 2, 2, 2, 3, 1]
///   debug_inspect(
///     arr.chunk_by((a, b) => a == b),
///     content=(
///       #|[
///       #|  <ArrayView: [1, 1]>,
///       #|  <ArrayView: [2, 2, 2]>,
///       #|  <ArrayView: [3]>,
///       #|  <ArrayView: [1]>,
///       #|]
///     ),
///   )
/// }
/// ```
pub fn[T] ReadOnlyArray::chunk_by(
  self : ReadOnlyArray[T],
  pred : (T, T) -> Bool raise?,
) -> Array[ArrayView[T]] raise? {
  self[:].chunk_by(pred)
}

///|
/// Yields all suffix views from the longest down to length 1 (and the empty
/// view if `include_empty=true`). Each suffix shares the original backing
/// storage.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2]
///   debug_inspect(
///     arr.suffixes().collect(),
///     content=(
///       #|[<ArrayView: [1, 2]>, <ArrayView: [2]>]
///     ),
///   )
///   debug_inspect(
///     arr.suffixes(include_empty=true).collect(),
///     content=(
///       #|[<ArrayView: [1, 2]>, <ArrayView: [2]>, <ArrayView: []>]
///     ),
///   )
/// }
/// ```
pub fn[T] ReadOnlyArray::suffixes(
  self : ReadOnlyArray[T],
  include_empty~ : Bool = false,
) -> Iter[ArrayView[T]] {
  self[:].suffixes(include_empty~)
}

///|
/// Performs a lexicographical comparison of two arrays.
///
/// Unlike the `Compare` trait implementation (shortlex — shorter arrays come
/// first), this method compares purely by element values; length only breaks
/// ties when one array is a prefix of the other.
///
/// # Example
/// ```mbt check
/// test {
///   let a : ReadOnlyArray[Int32] = [1, 2]
///   let b : ReadOnlyArray[Int32] = [1, 2, 3]
///   inspect(a.lexical_compare(b), content="-1")
///   inspect(b.lexical_compare(a), content="1")
///   inspect(b.lexical_compare(b), content="0")
///   let c : ReadOnlyArray[Int32] = [1, 2, 4]
///   inspect(b.lexical_compare(c), content="-1")
/// }
/// ```
pub fn[T : Compare] ReadOnlyArray::lexical_compare(
  self : ReadOnlyArray[T],
  other : ReadOnlyArray[T],
) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let min_len = if self_len < other_len { self_len } else { other_len }
  for i in 0..<min_len {
    let cmp = self.unsafe_get(i).compare(other.unsafe_get(i))
    if cmp != 0 {
      return cmp
    }
  }
  self_len.compare(other_len)
}

///|
/// Creates a view of a subarray.
/// Panics unless `0 <= start <= end <= length()`.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   let view = arr.exact_view(start=1, end=4)
///   inspect(view[0], content="2")
///   inspect(view[2], content="4")
/// }
/// ```
#intrinsic("%readonlyarray.view")
#alias(view, deprecated="Use `exact_view` instead")
#alias(sub, deprecated="Use `exact_view` instead")
pub fn[T] ReadOnlyArray::exact_view(
  self : ReadOnlyArray[T],
  start~ : Int32 = 0,
  end? : Int32,
) -> ArrayView[T] {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else {
    abort("View index out of bounds")
  }
  self.unsafe_view(start~, end~)
}

///|
/// Creates a view of a subarray, returning `None` when indices are invalid.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   let start = 1
///   let end = 4
///   debug_inspect(
///     arr.get_view(start~, end~),
///     content=(
///       #|Some(<ArrayView: [2, 3, 4]>)
///     ),
///   )
///   let start = 4
///   let end = 10
///   debug_inspect(arr.get_view(start~, end~), content="None")
/// }
/// ```
#intrinsic("%readonlyarray.view_opt")
pub fn[T] ReadOnlyArray::get_view(
  self : ReadOnlyArray[T],
  start~ : Int32 = 0,
  end? : Int32,
) -> ArrayView[T]? {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else { None }
  Some(self.unsafe_view(start~, end~))
}

///|
/// Creates a view of a subarray, clamping the requested range instead of
/// rejecting it. Same contract as `Array::clamped_view`.
/// Also available as `arr[start:end]`. Use `ReadOnlyArray::exact_view` to validate bounds.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[Int32] = [1, 2, 3, 4, 5]
///   debug_inspect(
///     arr.clamped_view(start=3, end=10),
///     content=(
///       #|<ArrayView: [4, 5]>
///     ),
///   )
///   debug_inspect(
///     arr.clamped_view(start=4, end=1),
///     content=(
///       #|<ArrayView: []>
///     ),
///   )
/// }
/// ```
#intrinsic("%readonlyarray.clamped_view")
#alias("_[_:_]")
pub fn[T] ReadOnlyArray::clamped_view(
  self : ReadOnlyArray[T],
  start~ : Int32 = 0,
  end? : Int32,
) -> ArrayView[T] {
  let len = self.length()
  let lo = clamp_offset(start, len)
  let hi = match end {
    None => len
    Some(end) => clamp_offset(end, len)
  }
  let hi = if hi > lo { hi } else { lo }
  self.unsafe_view(start=lo, end=hi)
}

///|
/// Joins the string-renderable elements with a separator.
///
/// # Example
/// ```mbt check
/// test {
///   let arr : ReadOnlyArray[String] = ["hello", "world", "moon"]
///   inspect(arr.join(","), content="hello,world,moon")
///   inspect(arr.join(" "), content="hello world moon")
/// }
/// ```
pub fn[A : ToStringView] ReadOnlyArray::join(
  self : ReadOnlyArray[A],
  separator : StringView,
) -> String {
  self[:].join(separator)
}

///|
/// Default implementation for ReadOnlyArray - returns empty array.
pub impl[T] Default for ReadOnlyArray[T] with fn default() {
  []
}

///|
#deprecated("Use Debug instead of Show for debugging purposes. See https://github.com/moonbitlang/core/blob/main/debug/README.mbt.md")
pub impl[T : Show] Show for ReadOnlyArray[T]

///|
/// Show implementation for ReadOnlyArray.
#warnings("-deprecated")
pub impl[T : Show] Show for ReadOnlyArray[T] with fn output(self, logger) {
  logger.write_iter(self.iter())
}

///|
pub impl[T : Eq] Eq for ReadOnlyArray[T] with fn equal(self, other) {
  if self.length() != other.length() {
    return false
  }
  for i, x in self {
    if x != other.unsafe_get(i) {
      return false
    }
  }
  true
}

///|
pub impl[T : Hash] Hash for ReadOnlyArray[T] with fn hash_combine(self, hasher) {
  for v in self {
    v.hash_combine(hasher)
  }
}

///|
pub impl[T : Compare] Compare for ReadOnlyArray[T] with fn compare(self, other) {
  let len_self = self.length()
  let len_other = other.length()
  let cmp = len_self.compare(len_other)
  guard cmp == 0 else { return cmp }
  for i in 0..<len_self {
    let cmp = self.unsafe_get(i).compare(other.unsafe_get(i))
    guard cmp == 0 else { break cmp }
  } nobreak {
    0
  }
}
