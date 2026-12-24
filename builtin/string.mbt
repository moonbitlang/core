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
fn unsafe_make_string(length : Int32, value : Char) -> String = "$moonbit.unsafe_make_string"

///|
/// Create new string of `length`, where each character is `value`
///
/// ```mbt check
/// test {
///   @test.assert_eq(String::make(5, 'S'), "SSSSS")
/// }
/// ```
pub fn String::make(length : Int32, value : Char) -> String {
  guard length >= 0 else { abort("invalid length") }
  if value.to_int() <= 0xFFFF {
    unsafe_make_string(length, value)
  } else {
    let buf = StringBuilder(capacity=2 * length)
    for _ in 0..<length {
      buf.write_char(value)
    }
    buf.to_string()
  }
}

///|
fn code_point_of_surrogate_pair(leading : Int32, trailing : Int32) -> Char {
  ((leading - 0xD800) * 0x400 + trailing - 0xDC00 + 0x10000).unsafe_to_char()
}

///|
/// Returns the number of Unicode code points (characters) in the string.
///
/// This method counts actual Unicode characters, properly handling surrogate pairs
/// that represent single characters like emojis. For the raw UTF-16 code unit count,
/// use `length()` instead.
///
/// # Examples
///
/// ```mbt check
/// #cfg(not(any(target="native", target="wasm")))
/// test {
///   let s = "Hello🤣"
///   inspect(s.char_length(), content="6") // 6 actual characters
///   inspect(s.length(), content="7")
/// } // 5 ASCII chars + 1 surrogate pair (2 code units)
/// ```
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#alias(codepoint_length, deprecated)
#cfg(not(any(target="native", target="wasm")))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> Int32 {
  let end = if end is Some(o) { o } else { self.length() }
  guard start >= 0 && start <= end && end <= self.length() else {
    abort("invalid start or end index for String::codepoint_length")
  }
  for utf16_index = start, char_count = 0
      utf16_index < end
      utf16_index = utf16_index + 1, char_count = char_count + 1 {
    let c1 = self.unsafe_get(utf16_index)
    if c1.is_leading_surrogate() && utf16_index + 1 < end {
      let c2 = self.unsafe_get(utf16_index + 1)
      if c2.is_trailing_surrogate() {
        continue utf16_index + 2, char_count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    char_count
  }
}

///|
/// Returns the number of Unicode code points (characters) in the string.
///
/// This method counts actual Unicode characters, properly handling surrogate pairs
/// that represent single characters like emojis. For the raw UTF-16 code unit count,
/// use `length()` instead.
///
/// # Examples
///
/// ```mbt check
/// #cfg(any(target="native", target="wasm"))
/// test {
///   let s = "Hello🤣"
///   inspect(s.char_length(), content="6") // 6 actual characters
///   inspect(s.length(), content="7")
/// } // 5 ASCII chars + 1 surrogate pair (2 code units)
/// ```
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#alias(codepoint_length, deprecated)
#cfg(any(target="native", target="wasm"))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> Int32 {
  let end = if end is Some(o) { o } else { self.length() }
  guard start >= 0 && start <= end && end <= self.length() else {
    abort("invalid start or end index for String::codepoint_length")
  }
  if end - start >= CHAR_LENGTH_SIMD_THRESHOLD {
    return string_char_length_simd(self, start, end)
  }
  for utf16_index = start, char_count = 0
      utf16_index < end
      utf16_index = utf16_index + 1, char_count = char_count + 1 {
    let c1 = self.unsafe_get(utf16_index)
    if c1.is_leading_surrogate() && utf16_index + 1 < end {
      let c2 = self.unsafe_get(utf16_index + 1)
      if c2.is_trailing_surrogate() {
        continue utf16_index + 2, char_count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    char_count
  }
}

///|
/// Unsafe variant of `substring`.
#intrinsic("%string.substring")
#unsafe
pub fn String::unsafe_substring(
  str : String,
  start~ : Int32,
  end~ : Int32,
) -> String {
  if start == 0 && end == str.length() {
    return str
  }
  let len = end - start
  let bytes = FixedArray::make(len * 2, b'\x00')
  bytes.blit_from_string(0, str, start, len)
  bytes.unsafe_reinterpret_as_bytes().to_unchecked_string()
}

///|
/// Compares two UTF-16 code unit ranges for equality.
///
/// Offsets and `len` count code units, not Unicode characters. Range boundaries
/// may fall inside surrogate pairs: this only compares code units and does not
/// construct a string or a `StringView`.
///
/// # Panics
/// Panics if either offset or `len` is negative, or if either range extends
/// beyond its string. An empty range at the end of a string is valid.
///
/// # Example
/// ```mbt check
/// test {
///   inspect(
///     "xhello".range_equal("hello!", start=1, other_start=0, len=5),
///     content="true",
///   )
///   // These characters share their leading surrogate, but not their trailing one.
///   inspect(
///     "😀".range_equal("😁", start=0, other_start=0, len=1),
///     content="true",
///   )
///   inspect(
///     "😀".range_equal("😁", start=1, other_start=1, len=1),
///     content="false",
///   )
/// }
/// ```
pub fn String::range_equal(
  self : String,
  start~ : Int32,
  other : String,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  let self_len = self.length()
  let other_len = other.length()
  // Validate offsets before subtracting, avoiding overflow in offset + len.
  guard len >= 0 &&
    start >= 0 &&
    start <= self_len &&
    other_start >= 0 &&
    other_start <= other_len &&
    len <= self_len - start &&
    len <= other_len - other_start else {
    abort("String::range_equal: invalid range")
  }
  self.unsafe_range_equal(other, start~, other_start~, len~)
}

///|
/// **UNSAFE**: Compares two UTF-16 code unit ranges for equality without bounds
/// checking.
///
/// ⚠️ **Warning: This function is unsafe and can cause undefined behavior!**
///
/// # Safety
/// - **No bounds checking**: caller must ensure both ranges
///   `[start, start + len)` and `[other_start, other_start + len)` are fully
///   within their respective strings.
/// - Both offsets and `len` must be nonnegative. An empty range at the end of
///   a string is valid.
///
/// Range boundaries may fall inside surrogate pairs: this only compares code
/// units and does not construct a string or a `StringView`. Use `range_equal`
/// to check the range bounds.
///
/// # Parameters
/// - `self`, `other`: the two strings
/// - `start`, `other_start`: starting code unit offsets
/// - `len`: number of code units to compare
///
/// This is the shared intrinsic-backed primitive for view/owned equality
/// comparisons (e.g. `StringView == StringView`, `StringView::has_prefix`).
/// The function body is the fallback implementation for targets without the
/// intrinsic.
///
/// Native lowers the intrinsic to `memcmp`, so the body only runs on wasm,
/// wasm-gc and js. On wasm, ranges of at least eight code units are compared
/// eight units at a time by `string_range_equal_simd`.
///
/// TODO: this wasm body is a library workaround for a compiler gap. The wasm
/// backend does not lower this intrinsic, although it already has vectorized
/// runtime routines for whole-object equality (compiler/ideas#2608). Once it
/// does, delete the `#cfg(target="wasm")` definition, the vector helper, the
/// wasm-only `all_true` helpers in `simd.mbt` and the `#cfg(target="wasm")`
/// tests of the vector helpers in `range_equal_wbtest.mbt`, then drop
/// `#cfg(not(target="wasm"))` from the scalar definition below.
#cfg(target="wasm")
#intrinsic("%string.unsafe_range_equal")
#unsafe
pub fn String::unsafe_range_equal(
  self : String,
  start~ : Int32,
  other : String,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  if len >= 8 {
    return string_range_equal_simd(self, start, other, other_start, len)
  }
  for i in 0..<len {
    guard self.unsafe_get(start + i) == other.unsafe_get(other_start + i) else {
      return false
    }
  }
  true
}

///|
/// Compares two UTF-16 code unit ranges for equality without bounds checking.
///
/// Offsets and `len` count code units, not Unicode characters. Range boundaries
/// may fall inside surrogate pairs: this only compares code units and does not
/// construct a string or a `StringView`.
///
/// # Safety
/// Both offsets and `len` must be nonnegative, and both ranges
/// `[start, start + len)` and `[other_start, other_start + len)` must be fully
/// within their respective strings. An empty range at the end of a string is
/// valid. Violating these requirements causes undefined behavior.
///
/// Use `range_equal` to check the range bounds.
#cfg(not(target="wasm"))
#intrinsic("%string.unsafe_range_equal")
#unsafe
pub fn String::unsafe_range_equal(
  self : String,
  start~ : Int32,
  other : String,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  for i in 0..<len {
    guard self.unsafe_get(start + i) == other.unsafe_get(other_start + i) else {
      return false
    }
  }
  true
}

///|
/// Vector body of `String::unsafe_range_equal` for `len >= 8`. It compares
/// eight code units per step; a remainder of one to seven units is covered by
/// one more load of the last eight units of each range, which overlaps the
/// previous block and stays inside both ranges because `len >= 8`.
#cfg(target="wasm")
fn string_range_equal_simd(
  left : String,
  left_off : Int32,
  right : String,
  right_off : Int32,
  len : Int32,
) -> Bool {
  for i = 0; i + 8 <= len; i = i + 8 {
    let a = v128_load_i16x8(left, left_off + i)
    let b = v128_load_i16x8(right, right_off + i)
    guard i16x8_all_true(i16x8_eq(a, b)) else { return false }
  }
  if (len & 7) != 0 {
    let a = v128_load_i16x8(left, left_off + len - 8)
    let b = v128_load_i16x8(right, right_off + len - 8)
    return i16x8_all_true(i16x8_eq(a, b))
  }
  true
}

///|
/// Returns a new string containing characters from the original string starting
/// at `start` index up to (but not including) `end` index.
///
/// Parameters:
///
/// * `string` : The source string from which to extract the substring.
/// * `start` : The starting index of the substring (inclusive). Defaults to 0.
/// * `end` : The ending index of the substring (exclusive). Defaults to the
/// length of the string.
///
/// Returns a new string containing the specified substring.
///
#deprecated("Use `str[:]` or `str[:].to_string()` instead", skip_current_package=true)
pub fn String::substring(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> String {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard! start >= 0 && start <= end && end <= len
  self.unsafe_substring(start~, end~)
}

///|
/// Iterates over all suffixes of the string as views that reuse the
/// original storage. Surrogate pairs stay intact while advancing.
pub fn String::suffixes(
  self : String,
  include_empty~ : Bool = false,
) -> Iter[StringView] {
  self[:].suffixes(include_empty~)
}

///|
test "substring/empty" {
  let s = "test"
  inspect(s.substring(start=2, end=2), content="")
  inspect(s.substring(start=4, end=4), content="")
  inspect("".substring(), content="")
}

///|
test "panic substring/invalid_range" {
  let s = "test"
  ignore(s.substring(start=-1))
  ignore(s.substring(end=5))
  ignore(s.substring(start=3, end=2))
}

///|
test "substring/basic" {
  inspect("Hello world".substring(start=0, end=5), content="Hello")
  inspect("Hello world".substring(start=6, end=11), content="world")
  inspect("Hello world".substring(start=0), content="Hello world")
  inspect("Hello world".substring(start=6), content="world")
}

///|
test "substring/boundary" {
  inspect("".substring(start=0, end=0), content="")
  inspect("a".substring(start=0, end=1), content="a")
  inspect("abc".substring(start=0), content="abc")
  inspect("abc".substring(start=1), content="bc")
  inspect("abc".substring(start=0, end=3), content="abc")
}

///|
test "panic substring/out_of_bounds" {
  ignore("hello".substring(start=-1, end=4))
  ignore("hello".substring(start=6, end=4))
  ignore("hello".substring(start=0, end=6))
}

///|
/// Strings are ordered based on shortlex order by their charcodes (code units). This 
/// orders Unicode characters based on their positions in the code charts. This is
/// not necessarily the same as "alphabetical" order, which varies by language
/// and locale.
pub impl Compare for String with fn compare(self, other) {
  let len = self.length()
  match len.compare(other.length()) {
    0 => {
      // Same `x != y`-first loop as `StringView::lexical_compare`
      for i in 0..<len {
        let x = self.unsafe_get(i)
        let y = other.unsafe_get(i)
        if x != y {
          return if x < y { -1 } else { 1 }
        }
      }
      0
    }
    order => order
  }
}

///|
/// The empty string
pub impl Default for String with fn default() {
  ""
}

///|
/// `String` holds a sequence of UTF-16 code units encoded in little endian format
#deprecated("Check `@encoding/utf8.encode`")
pub fn String::to_bytes(self : String) -> Bytes {
  let array = FixedArray::make(self.length() * 2, b'\x00')
  array.blit_from_string(0, self, 0, self.length())
  array |> unsafe_to_bytes
}

///|
fn unsafe_to_bytes(array : FixedArray[Byte]) -> Bytes = "%identity"

///|
/// Converts the String into an array of Chars.
pub fn String::to_array(self : String) -> Array[Char] {
  // A direct `for .. in` decodes surrogate pairs inline; going through
  // `iter()` costs a closure call per character.
  let chars : Array[Char] = Array(capacity=self.length())
  for c in self {
    chars.push(c)
  }
  chars
}

///|
/// Returns an iterator over the UTF-16 code units of the string.
///
/// This method yields code units, not Unicode characters. Surrogate pairs are
/// represented as two `UInt16` values.
///
/// When used directly in a `for` loop (`for u in s.code_unit_iter()` or
/// `for i, u in s.code_unit_iter()`), the compiler lowers the traversal to a
/// direct indexed loop without allocating an iterator.
// Drop `#warnings("-unknown_intrinsic")` once a released compiler knows `%string.code_unit_iter`.
#intrinsic("%string.code_unit_iter")
#warnings("-unknown_intrinsic")
pub fn String::code_unit_iter(self : String) -> Iter[UInt16] {
  let len = self.length()
  let mut index = 0
  Iter(
    fn() {
      guard index < len else { None }
      let cu = self.unsafe_get(index)
      index += 1
      Some(cu)
    },
    size_hint=len,
  )
}

///|
/// Returns an iterator over the Unicode characters in the string.
///
/// Note: This iterator yields Unicode characters, not Utf16 code units.
/// As a result, the count of characters returned by `iter().count()` may not be equal to the length of the string returned by `length()`.
///
/// ```mbt check
/// test {
///   let s = "Hello, World!🤣"
///   @test.assert_eq(s.iter().count(), 14) // Unicode characters
///   @test.assert_eq(s.length(), 15)
/// } // Utf16 code units
/// ```
#alias(iterator, deprecated)
pub fn String::iter(self : String) -> Iter[Char] {
  let len = self.length()
  let mut index = 0
  Iter(fn() {
    guard index < len else { None }
    let c1 = self.unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < len {
      let c2 = self.unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        let c = code_point_of_surrogate_pair(c1.to_int(), c2.to_int())
        index += 2
        return Some(c)
      }
    }
    index += 1
    //TODO: handle garbage input
    Some(c1.unsafe_to_char())
  })
}

///|
/// Return an iterator via `iter2`.
#alias(iterator2, deprecated)
pub fn String::iter2(self : String) -> Iter2[Int32, Char] {
  self.iter().iter2()
}

///|
/// Checks if all characters in the string match the condition.
///
/// # Example
///
/// ```mbt check
/// test {
///   assert_true("abc".all(c => c.is_ascii_lowercase()))
///   assert_false("abc1".all(c => c.is_ascii_lowercase()))
/// }
/// ```
#locals(f)
#alias(every)
pub fn String::all(self : String, f : (Char) -> Bool raise?) -> Bool raise? {
  for c in self {
    if !f(c) {
      return false
    }
  }
  true
}

///|
/// Checks if any character in the string matches the condition.
///
/// # Example
///
/// ```mbt check
/// test {
///   assert_true("abc1".any(c => c.is_ascii_digit()))
///   assert_false("abc".any(c => c.is_ascii_digit()))
/// }
/// ```
#locals(f)
#alias(exists)
pub fn String::any(self : String, f : (Char) -> Bool raise?) -> Bool raise? {
  for c in self {
    if f(c) {
      return true
    }
  }
  false
}

///|
/// Returns an iterator that yields characters from the end to the start of the string. This function handles
/// Unicode surrogate pairs correctly, ensuring that characters are not split across surrogate pairs.
///
/// # Parameters
///
/// - `self` : The input `String` to be iterated in reverse.
///
/// # Returns
///
/// - An `Iter[Char]` that yields characters from the end to the start of the string.
///
/// # Behavior
///
/// - The function iterates over the string in reverse order.
/// - If a trailing surrogate is encountered, it checks for a preceding leading surrogate to form a complete Unicode code point.
/// - Yields each character or combined code point to the iterator.
/// - Stops once the beginning of the string is reached, after which the iterator yields `None`.
///
/// # Examples
///
/// ```mbt check
/// test {
///   let input = "Hello, World!"
///   let reversed = input.rev_iter().collect()
///   @test.assert_eq(reversed, [
///     '!', 'd', 'l', 'r', 'o', 'W', ' ', ',', 'o', 'l', 'l', 'e', 'H',
///   ])
/// }
/// ```
#alias(rev_iterator, deprecated)
pub fn String::rev_iter(self : String) -> Iter[Char] {
  self[:].rev_iter()
}

///|
/// Returns the index of the n-th (zero-indexed) character within the range [start, end).
fn String::offset_of_nth_char_forward(
  self : String,
  n : Int32,
  start_offset~ : Int32,
  end_offset~ : Int32,
) -> Int32? {
  guard start_offset >= 0 && start_offset <= end_offset else {
    abort("Invalid start index")
  }
  let (utf16_offset, char_count) = for utf16_offset = start_offset, char_count = 0; utf16_offset <
                                      end_offset &&
                                      char_count < n; {
    let c = self.unsafe_get(utf16_offset)
    // check if this is a surrogate pair
    if c.is_leading_surrogate() {
      continue utf16_offset + 2, char_count + 1
    } else {
      continue utf16_offset + 1, char_count + 1
    }
  } nobreak {
    (utf16_offset, char_count)
  }
  // Return None if either:
  // 1. We couldn't reach the requested character offset
  // 2. The resulting offset is beyond the end of the string
  // This handles the empty string case correctly.
  if char_count < n || utf16_offset >= end_offset {
    None
  } else {
    Some(utf16_offset)
  }
}

///|
/// Returns the index of the n-th (zero-indexed) character within the range [start, end).
/// self[end] is counted as the 0-th character (though it might not exist if end = self.length()).
fn String::offset_of_nth_char_backward(
  self : String,
  n : Int32,
  start_offset~ : Int32,
  end_offset~ : Int32,
) -> Int32? {
  // Iterating backwards from the end of the string.
  // Invariant: utf16_offset always points to the previous character
  let (utf16_offset, char_count) = for utf16_offset = end_offset, char_count = 0; utf16_offset -
                                      1 >=
                                      start_offset &&
                                      char_count < n; {
    let c = self.unsafe_get(utf16_offset - 1)
    if c.is_trailing_surrogate() {
      continue utf16_offset - 2, char_count + 1
    } else {
      continue utf16_offset - 1, char_count + 1
    }
  } nobreak {
    (utf16_offset, char_count)
  }
  if char_count < n || utf16_offset < start_offset {
    None
  } else {
    Some(utf16_offset)
  }
}

///|
/// Returns the UTF-16 index of the i-th (zero-indexed) Unicode character 
/// within the range [start, end). If i is negative, it returns the index of 
/// the (n + i)-th character where n is the number of Unicode characters 
/// in the range [start, end).
/// 
/// This functions assumes that the string is valid UTF-16.
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::offset_of_nth_char(
  self : String,
  i : Int32,
  start~ : Int32 = 0,
  end? : Int32,
) -> Int32? {
  let end = if end is Some(o) { o } else { self.length() }
  if i >= 0 {
    // forward case
    self.offset_of_nth_char_forward(i, start_offset=start, end_offset=end)
  } else if i < start - end {
    // The UTF-16 code unit count is an upper bound on the code point count.
    // Surrogate pairs can make the backward scan reject an index within
    // that bound. Comparing before negation also avoids overflow for MIN_INT.
    None
  } else {
    // backward case
    self.offset_of_nth_char_backward(-i, start_offset=start, end_offset=end)
  }
}

///|
/// Test if the length of the string is equal to the given length.
///
/// This has O(n) complexity where n is the length in the parameter.
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#cfg(not(any(target="native", target="wasm")))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length_eq(
  self : String,
  len : Int32,
  start~ : Int32 = 0,
  end? : Int32,
) -> Bool {
  let end = if end is Some(o) { o } else { self.length() }
  if start < end && (start < 0 || end > self.length()) {
    abort("index out of bounds")
  }
  for index = start, count = 0
      index < end && count < len
      index = index + 1, count = count + 1 {
    let c1 = self.unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < end {
      let c2 = self.unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        continue index + 2, count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    count == len && index == end
  }
}

///|
/// Test if the length of the string is equal to the given length.
///
/// This has O(n) complexity where n is the length in the parameter.
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#cfg(any(target="native", target="wasm"))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length_eq(
  self : String,
  len : Int32,
  start~ : Int32 = 0,
  end? : Int32,
) -> Bool {
  let end = if end is Some(o) { o } else { self.length() }
  if start < end {
    if start < 0 || end > self.length() {
      abort("index out of bounds")
    }
    if len >= CHAR_LENGTH_SIMD_THRESHOLD &&
      end - start >= CHAR_LENGTH_SIMD_THRESHOLD {
      return string_char_length_cmp_simd(self, len, start, end, exact=true)
    }
  }
  for index = start, count = 0
      index < end && count < len
      index = index + 1, count = count + 1 {
    let c1 = self.unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < end {
      let c2 = self.unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        continue index + 2, count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    count == len && index == end
  }
}

///|
/// Test if the length of the string is greater than or equal to the given length.
///
/// This has O(n) complexity where n is the length in the parameter.
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#cfg(not(any(target="native", target="wasm")))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length_ge(
  self : String,
  len : Int32,
  start~ : Int32 = 0,
  end? : Int32,
) -> Bool {
  let end = if end is Some(o) { o } else { self.length() }
  if start < end && (start < 0 || end > self.length()) {
    abort("index out of bounds")
  }
  for index = start, count = 0
      index < end && count < len
      index = index + 1, count = count + 1 {
    let c1 = self.unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < end {
      let c2 = self.unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        continue index + 2, count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    count >= len
  }
}

///|
/// Test if the length of the string is greater than or equal to the given length.
///
/// This has O(n) complexity where n is the length in the parameter.
///
/// `start` and `end` are UTF-16 code-unit offsets delimiting `[start, end)`.
/// They default to zero and the string length, respectively.
#cfg(any(target="native", target="wasm"))
#label_migration(start, alias=start_offset, msg="Use start= instead")
#label_migration(end, alias=end_offset, msg="Use end= instead")
pub fn String::char_length_ge(
  self : String,
  len : Int32,
  start~ : Int32 = 0,
  end? : Int32,
) -> Bool {
  let end = if end is Some(o) { o } else { self.length() }
  if start < end {
    if start < 0 || end > self.length() {
      abort("index out of bounds")
    }
    if len >= CHAR_LENGTH_SIMD_THRESHOLD &&
      end - start >= CHAR_LENGTH_SIMD_THRESHOLD {
      return string_char_length_cmp_simd(self, len, start, end, exact=false)
    }
  }
  for index = start, count = 0
      index < end && count < len
      index = index + 1, count = count + 1 {
    let c1 = self.unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < end {
      let c2 = self.unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        continue index + 2, count + 1
      } else {
        abort("invalid surrogate pair")
      }
    }
  } nobreak {
    count >= len
  }
}

///|
/// Performs a lexicographical comparison of two strings.
///
/// This method compares the strings character by character (UTF-16 code unit by code unit),
/// similar to Java's `String.compareTo()`. Unlike the `Compare` trait implementation which
/// uses shortlex order (shorter strings come first), this method compares based purely on
/// character values until a difference is found or one string is exhausted.
///
/// # Returns
///
/// - A negative integer if `self` is lexicographically less than `other`
/// - Zero if `self` is lexicographically equal to `other`
/// - A positive integer if `self` is lexicographically greater than `other`
///
/// # Example
///
/// ```mbt check
/// test {
///   inspect("ab".lexical_compare("abc"), content="-1")
///   inspect("abc".lexical_compare("ab"), content="1")
///   inspect("abc".lexical_compare("abc"), content="0")
///   inspect("abc".lexical_compare("abd"), content="-1")
/// }
/// ```
///
/// # Note
///
/// Since MoonBit strings are UTF-16 encoded (like Java), this comparison operates on
/// UTF-16 code units, not Unicode code points. Surrogate pairs (used for characters
/// outside the Basic Multilingual Plane) are compared as individual code units.
pub fn String::lexical_compare(self : String, other : String) -> Int32 {
  self[:].lexical_compare(other)
}

///|
/// Performs a lexicographical comparison of two strings, treating ASCII
/// letters as case-insensitive.
///
/// Each pair of UTF-16 code units is compared after folding ASCII `'A'..'Z'`
/// onto `'a'..'z'`. Non-ASCII code units are compared by their raw value, so
/// this function does **not** perform Unicode case folding (e.g. `'Ä'` and
/// `'ä'` are still considered different). Use this when you only need to
/// match ASCII identifiers, headers, file extensions, or similar protocol
/// text — not for human-language text where locale-dependent folding matters.
///
/// Aside from case folding, the semantics match `lexical_compare`: characters
/// are compared one by one and, when one string is a prefix of the other, the
/// shorter string is considered less. The result is independent of which
/// string is `self`.
///
/// # Returns
///
/// - A negative integer if `self` is less than `other`
/// - Zero if `self` is equal to `other` under ASCII case folding
/// - A positive integer if `self` is greater than `other`
///
/// # Example
///
/// ```mbt check
/// test {
///   inspect("Hello".compare_ignore_ascii_case("hello"), content="0")
///   inspect("ABC".compare_ignore_ascii_case("abd"), content="-1")
///   inspect("abc".compare_ignore_ascii_case("AB"), content="1")
///   // Non-ASCII letters are NOT folded
///   inspect("Ä".compare_ignore_ascii_case("ä") != 0, content="true")
/// }
/// ```
pub fn String::compare_ignore_ascii_case(
  self : String,
  other : String,
) -> Int32 {
  self[:].compare_ignore_ascii_case(other)
}

///|
/// Tests two strings for equality, treating ASCII letters as case-insensitive.
///
/// ASCII `'A'..'Z'` are folded onto `'a'..'z'` before comparison; all other
/// code units (including non-ASCII letters like `'Ä'`) are compared by their
/// raw UTF-16 value. Use this for ASCII-only protocol text — HTTP headers,
/// file extensions, identifiers — not for human-language text where Unicode
/// case folding matters.
///
/// Equivalent to `self.compare_ignore_ascii_case(other) == 0` but short-
/// circuits on length mismatch and on the first differing code unit, so it
/// is preferred when only equality is needed.
///
/// # Example
///
/// ```mbt check
/// test {
///   inspect("Hello".equal_ignore_ascii_case("hello"), content="true")
///   inspect("Hello".equal_ignore_ascii_case("world"), content="false")
///   inspect("abc".equal_ignore_ascii_case("ab"), content="false")
///   // Non-ASCII letters are NOT folded
///   inspect("Ä".equal_ignore_ascii_case("ä"), content="false")
/// }
/// ```
pub fn String::equal_ignore_ascii_case(self : String, other : String) -> Bool {
  self[:].equal_ignore_ascii_case(other)
}

///|
/// Convert char array to string.
///
/// ```mbt check
/// test {
///   let s = String::from_array(['H', 'e', 'l', 'l', 'o'])
///   @test.assert_eq(s, "Hello")
/// }
/// ```
///
/// Do not convert large data to `Array[Char]` and build a string with `String::from_array`.
///
/// For efficiency considerations, it's recommended to use `Buffer` instead.
pub fn String::from_array(chars : ArrayView[Char]) -> String {
  let buf = StringBuilder(capacity=chars.length() * 4)
  for c in chars {
    buf.write_char(c)
  }
  buf.to_string()
}

///|
/// Convert char iterator to string,
#alias(from_iterator, deprecated)
pub fn String::from_iter(iter : Iter[Char]) -> String {
  let buf = StringBuilder()
  for c in iter {
    buf.write_char(c)
  }
  buf.to_string()
}
