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
/// Legacy bounds-checked view using raw UTF-16 code-unit offsets relative to this view.
///
/// Requires `0 <= start_offset <= end_offset <= self.length()`; panics otherwise.
/// Omitted bounds default to the start and end of this view. Surrogate
/// boundaries are not checked: every `StringView` must be well-formed UTF-16,
/// so the caller must not split a surrogate pair. Use `exact_view(start~, end~)`
/// to validate text boundaries, or `clamped_view` for clamped slicing.
/// New raw code-unit algorithms can use `unsafe_view` with validated bounds.
// Compiler-generated lexmatch/lexscan calls may still trigger this deprecation
// until compiler lowering uses unsafe_view(start~, end~).
#deprecated("Use `clamped_view(start~, end~)` or `exact_view(start~, end~)` instead")
pub fn StringView::view(
  self : StringView,
  start_offset~ : Int32 = 0,
  end_offset? : Int32,
) -> StringView {
  let end_offset = if end_offset is Some(o) { o } else { self.length() }
  guard start_offset >= 0 &&
    start_offset <= end_offset &&
    end_offset <= self.length() else {
    abort("Invalid index for View")
  }
  self
  .str()
  .unsafe_view(start=self.start() + start_offset, end=self.start() + end_offset)
}

///|
/// Legacy bounds-checked view using raw UTF-16 code-unit offsets.
///
/// Requires `0 <= start_offset <= end_offset <= self.length()`; panics otherwise.
/// Omitted bounds default to the start and end of this string. Surrogate
/// boundaries are not checked: every `StringView` must be well-formed UTF-16,
/// so the caller must not split a surrogate pair. Use `exact_view(start~, end~)`
/// to validate text boundaries, or `clamped_view` for clamped slicing.
/// New raw code-unit algorithms can use `unsafe_view` with validated bounds.
// Compiler-generated lexmatch/lexscan calls may still trigger this deprecation
// until compiler lowering uses unsafe_view(start~, end~).
#deprecated("Use `clamped_view(start~, end~)` or `exact_view(start~, end~)` instead")
pub fn String::view(
  self : String,
  start_offset~ : Int32 = 0,
  end_offset? : Int32,
) -> StringView {
  let end_offset = if end_offset is Some(o) { o } else { self.length() }
  guard start_offset >= 0 &&
    start_offset <= end_offset &&
    end_offset <= self.length() else {
    abort("Invalid index for View")
  }
  self.unsafe_view(start=start_offset, end=end_offset)
}

///|
/// Splits an array into copied chunks separated by elements satisfying `pred`.
/// Leading and consecutive delimiters produce empty chunks, but a trailing
/// delimiter does not produce a final empty chunk. An empty array produces
/// no chunks.
///
/// Deprecated: splitting semantics are being reconsidered. Existing behavior
/// is preserved for compatibility.
#deprecated("Array::split is deprecated; splitting semantics are being reconsidered")
#locals(pred)
pub fn[T] Array::split(
  self : Array[T],
  pred : (T) -> Bool raise?,
) -> Array[Array[T]] raise? {
  let chunks = []
  for i = 0; i < self.length(); {
    let chunk = []
    let i = for i = i; i < self.length() && !pred(self[i]); {
      chunk.push(self[i])
      continue i + 1
    } nobreak {
      i
    }
    chunks.push(chunk)
    continue i + 1
  }
  chunks
}

///|
/// Encode a UTF-16 string into raw bytes.
///
/// Deprecated: use `@encoding/utf8.encode` for text encoding.
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = Bytes::from_array([b'A'])
///   inspect(bytes.length(), content="1")
/// }
/// ```
#deprecated("check `@encoding/utf8.encode`")
#coverage.skip
pub fn Bytes::of_string(str : String) -> Bytes {
  let arr = FixedArray::make(str.length() * 2, b'\x00')
  arr.blit_from_string(0, str, 0, str.length())
  arr.unsafe_reinterpret_as_bytes()
}

///|
/// Return a copied `Bytes` value.
///
/// Deprecated because `Bytes` is immutable and copying is usually unnecessary.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = b"abc"
///   let b = Bytes::makei(a.length(), i => a[i])
///   inspect(a == b, content="true")
/// }
/// ```
#deprecated("Bytes are immutable. Use `FixedArray::blit_from_bytes` if it's really necessary.")
#alias(clone, deprecated)
pub fn Bytes::copy(self : Bytes) -> Bytes {
  Bytes::makei(self.length(), i => self[i])
}

///|
/// Create a hash map.
/// The capacity of the map will be the smallest power of 2 that is
/// greater than or equal to the provided [capacity].
///
/// Deprecated: use `Map([], capacity=...)` instead.
#deprecated("Use `Map([], capacity=...)` instead")
pub fn[K, V] Map::new(capacity~ : Int32 = default_init_capacity) -> Map[K, V] {
  new_map(capacity)
}

///|
/// Shifts the bits of a `Byte` value to the left by the given number of bit
/// positions.
///
/// Parameters:
///
/// - `self` : The `Byte` value whose bits are to be shifted.
/// - `count` : The number of bit positions to shift `self` to the left.
///
/// Returns the resulting `Byte` value after the bitwise left shift operation.
///
#deprecated("Use infix operator `<<` instead")
#coverage.skip
pub fn Byte::lsl(self : Byte, count : Int32) -> Byte {
  (self.to_int() << count).to_byte()
}

///|
/// Performs a logical (zero-filling) right shift of a `Byte` value by the
/// given number of bits.
///
/// Parameters:
///
/// - `self` : The `Byte` value to be shifted.
/// - `count` : The number of bits to shift `self` to the right.
///
/// Returns the result of the logical shift right operation as a `Byte`.
///
#deprecated("Use infix operator `>>` instead")
#coverage.skip
pub fn Byte::lsr(self : Byte, count : Int32) -> Byte {
  (self.to_uint() >> count).reinterpret_as_int().to_byte()
}

///|
/// Returns the Unicode code point at the given index without bounds checking.
#deprecated("Use `s.get_char(i).unwrap()` instead", skip_current_package=true)
#unsafe
pub fn String::unsafe_char_at(self : String, index : Int32) -> Char {
  let c1 = self.unsafe_get(index)
  if c1.is_leading_surrogate() {
    let c2 = self.unsafe_get(index + 1)
    code_point_of_surrogate_pair(c1.to_int(), c2.to_int())
  } else {
    c1.unsafe_to_char()
  }
}

///|
/// Creates a new empty array with an optional initial capacity.
///
/// Deprecated: use `Array(capacity=...)` instead.
#deprecated("Use `Array(capacity=...)` instead")
pub fn[T] Array::new(capacity~ : Int32 = 0) -> Array[T] {
  Array(capacity~)
}

///|
/// Creates an iterator that iterates over a range of Double with default step 1.0 .
/// To grow the range downward, set the `step` parameter to a negative value.
///
/// # Arguments
///
/// * `self` - The starting value of the range (inclusive).
/// * `end` - The ending value of the range (exclusive by default).
/// * `step` - The step size of the range (default 1.0).
/// * `inclusive` - Whether the ending value is inclusive (default false).
///
/// # Returns
///
/// Returns an iterator yielding `self`, `self + step`, `(self + step) + step`,
/// ..., stopping before `end` (or at `end` when `inclusive` is set). Returns
/// an empty iterator when `step` is `0.0`.
///
/// Deprecated: each element is the previous one plus `step`, so rounding
/// error accumulates (`0.0.until(1.0, step=0.1)` yields 11 elements, the last
/// `0.9999999999999999`). And once adding `step` no longer changes the
/// element, it is yielded forever: a `step` below the element's precision
/// (`1.0e16.until(1.0e16 + 100.0)`), an infinite start (`(-inf).until(0.0)`),
/// or an element that reached infinity with `inclusive` set and an infinite
/// `end`.
///
/// Use `@range.iter` (package `moonbitlang/core/range`) instead. It computes
/// element `k` as `start + k * step` and stops as soon as the next element
/// would not advance, so all of the cases above terminate. Its results differ
/// from this function's wherever rounding error has accumulated, wherever this
/// function would repeat an element, and for a zero `step`:
/// `@range.iter(start=x, end=x, step=0.0, inclusive=true)` yields `[x]`, while
/// this function yields nothing. For exact decimal end points, iterate over
/// integers and scale, e.g. `(0).until(10).map(k => k.to_double() / 10.0)`.
#deprecated("Use `@range.iter(start=start, end=end, step=..., inclusive=...)` instead; `Double::until` accumulates rounding error")
#coverage.skip
pub fn Double::until(
  self : Double,
  end : Double,
  step~ : Double = 1.0,
  inclusive~ : Bool = false,
) -> Iter[Double] {
  until_impl(self, end, step, inclusive)
}

///|
/// Raw `Double` to `UInt` truncation, with no handling of NaN, negative,
/// infinite or out-of-range inputs. For those inputs the result depends on the
/// backend: js wraps modulo 2^32, wasm traps, and native is undefined
/// behaviour.
///
/// Deprecated: use `Double::to_uint`, which saturates on every backend
/// (NaN and negative inputs give 0, too-large inputs give `@uint.MAX_VALUE`).
#deprecated("Use `Double::to_uint` instead; `trunc_double` is undefined for NaN and out-of-range inputs", skip_current_package=true)
pub fn UInt32::trunc_double(val : Double) -> UInt32 = "%f64.to_u32"

///|
/// Raw `Double` to `UInt64` truncation, with no handling of NaN, negative,
/// infinite or out-of-range inputs. For those inputs the result depends on the
/// backend: js throws a `RangeError`, wasm traps, and native is undefined
/// behaviour.
///
/// Deprecated: use `Double::to_uint64`, which saturates on every backend
/// (NaN and negative inputs give 0, too-large inputs give `@uint64.MAX_VALUE`).
#deprecated("Use `Double::to_uint64` instead; `trunc_double` is undefined for NaN and out-of-range inputs", skip_current_package=true)
pub fn UInt64::trunc_double(val : Double) -> UInt64 = "%f64.to_u64"

///|
/// Creates a new byte sequence of `len` zero bytes.
#deprecated("Use `Bytes::make(len, b'\\x00')` instead")
pub fn Bytes::new(len : Int32) -> Bytes {
  Bytes::make(len, b'\x00')
}

///|
/// Returns the number of buckets in the internal table.
///
/// Deprecated: the bucket count is an implementation detail. Size the table
/// with the constructor's `capacity` hint, which counts entries.
#deprecated("The bucket count is an implementation detail; the constructor's `capacity` hint is the only sizing control")
pub fn[K, V] Map::capacity(self : Map[K, V]) -> Int32 {
  self.capacity
}

///|
/// Converts an `Int` to a `Double`. Wasm-named duplicate of `Int::to_double`.
#deprecated("Use `x.to_double()` (`Int::to_double`) instead")
pub fn Double::from_int(i : Int32) -> Double = "%i32_to_f64"

///|
/// Converts an `Int` to an `Int64`. Duplicate of `Int::to_int64`.
#deprecated("Use `x.to_int64()` (`Int::to_int64`) instead")
pub fn Int64::from_int(i : Int32) -> Int64 = "%i32_to_i64"

///|
/// Converts a `UInt` to a `Double`. Wasm-named duplicate of `UInt::to_double`.
#deprecated("Use `x.to_double()` (`UInt::to_double`) instead")
pub fn Double::convert_uint(val : UInt32) -> Double = "%u32.to_f64"

///|
/// Converts a `UInt64` to a `Double`. Wasm-named duplicate of
/// `UInt64::to_double`.
#deprecated("Use `x.to_double()` (`UInt64::to_double`) instead")
pub fn Double::convert_uint64(val : UInt64) -> Double = "%u64.to_f64"

///|
/// Zero-extends a `UInt` to a `UInt64`. Wasm-named duplicate of
/// `UInt::to_uint64`.
#deprecated("Use `x.to_uint64()` (`UInt::to_uint64`) instead")
pub fn UInt64::extend_uint(val : UInt32) -> UInt64 = "%u32.to_u64"

///|
/// Construct an `Iter2` from a pair-producing function.
/// If the number of remaining pairs is known, pass it as `size_hint`.
#deprecated("Use `Iter2(Iter(f))` or `Iter2(Iter(f, size_hint=n))` instead")
#owned(f)
pub fn[X, Y] Iter2::new(f : () -> (X, Y)?, size_hint? : Int32) -> Iter2[X, Y] {
  let size_hint = match size_hint {
    Some(n) if n > 0 => Some(n)
    Some(_) => Some(0)
    None => None
  }
  Iter2({ f, size_hint, })
}

///|
/// Returns an `ArrayView` containing the UTF-16 code units of the string.
///
/// This method yields code units, not Unicode characters. Surrogate pairs are
/// represented as two `UInt16` values.
#deprecated("Use `code_unit_iter` instead; `code_units` may allocate on some backends")
#intrinsic("%string.code_units")
pub fn String::code_units(self : String) -> ArrayView[UInt16] {
  FixedArray::makei(self.length(), i => self.unsafe_get(i))
}

///|
/// Returns an `ArrayView` containing the UTF-16 code units of the string view.
///
/// This method yields code units, not Unicode characters. Surrogate pairs are
/// represented as two `UInt16` values.
///
/// Note: the default implementation copies the entire underlying string into a
/// fresh `FixedArray` and then slices it, so the returned view does not alias
/// the original string's storage. Some backends lower the intrinsic to a
/// zero-copy view instead.
#deprecated("Use `code_unit_iter` instead; `code_units` may allocate on some backends")
#intrinsic("%stringview.code_units")
pub fn StringView::code_units(self : StringView) -> ArrayView[UInt16] {
  FixedArray::makei(self.str().length(), i => self.str().unsafe_get(i))[self.start():self.end()]
}
