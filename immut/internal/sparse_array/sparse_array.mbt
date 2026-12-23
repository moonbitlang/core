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
/// A sparse array with at most 32 elements, where elements are not required to have contiguous index.
/// Empty elements don't waste any space, without losing constant-time access
#derive(Eq)
pub struct SparseArray[X] {
  // record which elements are present
  elem_info : Bitset
  data : FixedArray[X]
}

///|
/// Return an empty value.
pub fn[X] empty() -> SparseArray[X] {
  { elem_info: empty_bitset, data: [], }
}

///|
/// Create a singleton value.
#owned(value)
pub fn[X] singleton(idx : Int32, value : X) -> SparseArray[X] {
  { elem_info: empty_bitset.insert(idx), data: [value], }
}

///|
/// Get value with `get` access semantics.
pub fn[X] SparseArray::get(self : SparseArray[X], idx : Int32) -> X? {
  if self.elem_info.has(idx) {
    Some(self.data[self.elem_info.index_of(idx)])
  } else {
    None
  }
}

///|
fn[X] SparseArray::unsafe_get(self : SparseArray[X], idx : Int32) -> X {
  self.data[self.elem_info.index_of(idx)]
}

///|
/// Create a two-element value.
#owned(value1, value2)
pub fn[X] doubleton(
  idx1 : Int32,
  value1 : X,
  idx2 : Int32,
  value2 : X,
) -> SparseArray[X] {
  {
    elem_info: empty_bitset.insert(idx1).insert(idx2),
    data: if idx1 < idx2 {
      [value1, value2]
    } else {
      [value2, value1]
    },
  }
}

///|
/// Create a sparse array from sorted unique indices and corresponding data.
///
/// The caller must ensure that `indices` are sorted, unique, and have the same
/// length as `data`.
#owned(data)
pub fn[X] from_sorted_fixed_array(
  indices : FixedArray[Int32],
  data : FixedArray[X],
) -> SparseArray[X] {
  let mut elem_info = empty_bitset
  for idx in indices {
    elem_info = elem_info.insert(idx)
  }
  { elem_info, data, }
}

///|
/// Add a new element into the sparse array.
/// `idx` must be absent from `self`
#owned(value)
pub fn[X] SparseArray::insert(
  self : SparseArray[X],
  idx : Int32,
  value : X,
) -> SparseArray[X] {
  let old_data = self.data
  let old_len = old_data.length()
  let new_len = old_len + 1
  let pos_of_new_item = self.elem_info.index_of(idx)
  let new_data = FixedArray::make_and_blit(
    old_data,
    allocate_len=new_len,
    init=value,
    len=pos_of_new_item,
  )
  new_data[pos_of_new_item] = value
  FixedArray::unsafe_blit(
    new_data,
    pos_of_new_item + 1,
    old_data,
    pos_of_new_item,
    old_len - pos_of_new_item,
  )
  { elem_info: self.elem_info.insert(idx), data: new_data, }
}

///|
/// Removes an element at the specified index from the sparse array.
/// `idx` must be in `self`
pub fn[X] SparseArray::remove(
  self : SparseArray[X],
  idx : Int32,
) -> SparseArray[X] {
  let old_data = self.data
  let old_len = old_data.length()
  let pos_of_removed_item = self.elem_info.index_of(idx)
  let new_data = FixedArray::make_and_blit(
    old_data,
    allocate_len=old_len - 1,
    init=old_data.unsafe_get(0),
    len=pos_of_removed_item,
  )
  FixedArray::unsafe_blit(
    new_data,
    pos_of_removed_item,
    old_data,
    pos_of_removed_item + 1,
    old_len - pos_of_removed_item - 1,
  )
  { elem_info: self.elem_info.remove(idx), data: new_data, }
}

///|
/// Combine two sparse arrays into one.
/// `self` is expected to be non-empty.
pub fn[X] SparseArray::union(
  self : SparseArray[X],
  other : SparseArray[X],
  f : (X, X) -> X raise?,
) -> SparseArray[X] raise? {
  let union_elem_info = self.elem_info.union(other.elem_info)
  let data = FixedArray::make(union_elem_info.length(), self.data[0])
  for rest = union_elem_info, index = 0; rest != empty_bitset; {
    let idx = rest.first_idx()
    data[index] = match self.get(idx) {
      None => other.unsafe_get(idx)
      Some(value1) =>
        match other.get(idx) {
          None => value1
          Some(value2) => f(value1, value2)
        }
    }
    continue rest.remove(idx), index + 1
  }
  { elem_info: union_elem_info, data, }
}

///|
fn[A] FixedArray::copy_prefix(
  self : FixedArray[A],
  len~ : Int32,
) -> FixedArray[A] {
  FixedArray::make_and_blit(self, allocate_len=len, init=self[0], len~)
}

///|
/// Only keep indices present in both sparse arrays, and merge values with f.
pub fn[X] SparseArray::intersection(
  self : SparseArray[X],
  other : SparseArray[X],
  f : (X, X) -> X? raise?,
) -> SparseArray[X]? raise? {
  let inter_elem_info = self.elem_info.intersection(other.elem_info)
  guard inter_elem_info != 0 else { return None }
  let data = FixedArray::make(inter_elem_info.length(), self.data[0])
  for rest = inter_elem_info, index = 0, elem_info = inter_elem_info; rest != 0; {
    let idx = rest.first_idx()
    match f(self.unsafe_get(idx), other.unsafe_get(idx)) {
      Some(value) => {
        data[index] = value
        continue rest.remove(idx), index + 1, elem_info
      }
      None => continue rest.remove(idx), index, elem_info.remove(idx)
    }
  } nobreak {
    if elem_info == empty_bitset {
      None
    } else if elem_info == inter_elem_info {
      Some({ elem_info, data, })
    } else {
      Some({ elem_info, data: data.copy_prefix(len=index), })
    }
  }
}

///|
/// Keep every index of self: an index absent from other keeps its value, an
/// index present in both keeps f's result, or is dropped when f returns None.
/// Returns `None` if the result is empty. `self` is expected to be non-empty.
pub fn[X] SparseArray::difference(
  self : SparseArray[X],
  other : SparseArray[X],
  f : (X, X) -> X?,
) -> SparseArray[X]? {
  let self_elem_info = self.elem_info
  let data = FixedArray::make(self_elem_info.length(), self.data[0])
  for rest = self_elem_info, index = 0, elem_info = self_elem_info; rest !=
     empty_bitset; {
    let idx = rest.first_idx()
    match other.get(idx) {
      None => {
        data[index] = self.unsafe_get(idx)
        continue rest.remove(idx), index + 1, elem_info
      }
      Some(value2) =>
        match f(self.unsafe_get(idx), value2) {
          None => continue rest.remove(idx), index, elem_info.remove(idx)
          Some(v) => {
            data[index] = v
            continue rest.remove(idx), index + 1, elem_info
          }
        }
    }
  } nobreak {
    if elem_info == empty_bitset {
      None
    } else if elem_info == self_elem_info {
      Some({ elem_info, data, })
    } else {
      Some({ elem_info, data: data.copy_prefix(len=index), })
    }
  }
}

///|
/// Function `map`.
pub fn[X, Y] SparseArray::map(
  self : SparseArray[X],
  f : (X) -> Y raise?,
) -> SparseArray[Y] raise? {
  { elem_info: self.elem_info, data: self.data.map(f), }
}

///|
/// Keep the elements for which `pred` returns `Some`, each replaced by the
/// value `pred` returns; `None` if no element is kept. `self` is expected to
/// be non-empty.
///
/// If `pred` returns every element unchanged (`physical_equal` to its
/// input), `self` itself is returned and nothing is allocated. That is why
/// `pred` maps `X` to `X?` rather than to another element type.
pub fn[X] SparseArray::filter_map(
  self : SparseArray[X],
  pred : (X) -> X? raise?,
) -> SparseArray[X]? raise? {
  let old_data = self.data
  let len = old_data.length()
  // Scan without allocating until `pred` first drops or replaces an element.
  for rest = self.elem_info, i = 0; rest != empty_bitset; {
    let idx = rest.first_idx()
    let old = old_data.unsafe_get(i)
    let first = pred(old)
    if first is Some(v) && physical_equal(v, old) {
      continue rest.remove(idx), i + 1
    }
    // First change, at position `i`: copy the unchanged prefix, then
    // filter the remaining elements into the new array.
    let data = FixedArray::make_and_blit(
      old_data,
      allocate_len=len,
      init=old,
      len=i,
    )
    let (elem_info, index) = match first {
      None => (self.elem_info.remove(idx), i)
      Some(v) => {
        data[i] = v
        (self.elem_info, i + 1)
      }
    }
    for rest = rest.remove(idx), j = i + 1, elem_info = elem_info, index = index; rest !=
       empty_bitset; {
      let idx = rest.first_idx()
      match pred(old_data.unsafe_get(j)) {
        None => continue rest.remove(idx), j + 1, elem_info.remove(idx), index
        Some(v) => {
          data[index] = v
          continue rest.remove(idx), j + 1, elem_info, index + 1
        }
      }
    } nobreak {
      return if elem_info == empty_bitset {
        None
      } else if index == len {
        Some({ elem_info, data, })
      } else {
        Some({ elem_info, data: data.copy_prefix(len=index), })
      }
    }
  } nobreak {
    Some(self)
  }
}

// replace an existing element in the sparse array.

///|
/// Function `replace`.
#owned(value)
pub fn[X] SparseArray::replace(
  self : SparseArray[X],
  idx : Int32,
  value : X,
) -> SparseArray[X] {
  let new_data = self.data.copy()
  new_data[self.elem_info.index_of(idx)] = value
  { elem_info: self.elem_info, data: new_data, }
}

///|
/// Return the size of a sparse array
#alias(size, deprecated)
pub fn[X] SparseArray::length(self : SparseArray[X]) -> Int32 {
  self.data.length()
}

///|
/// Iterate through elements in a sparse array
pub fn[X] SparseArray::each(
  self : SparseArray[X],
  f : (X) -> Unit raise?,
) -> Unit raise? {
  for i in 0..<self.elem_info.length() {
    f(self.data[i])
  }
}
