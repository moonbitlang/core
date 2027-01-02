// Copyright 2027 International Digital Economy Academy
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
/// Returns the source string being viewed.
fn StringView::str(self : StringView) -> String = "%stringview.str"

///|
/// Returns the starting UTF-16 code unit index into the string.
fn StringView::start(self : StringView) -> Int32 = "%stringview.start"

///|
/// Returns the ending UTF-16 code unit index into the string (not included).
fn StringView::end(self : StringView) -> Int32 = "%stringview.end"

///|
/// Returns the UTF-16 code unit at the given index.
/// 
/// This method has O(1) complexity.
/// Panics if the index is out of bounds.
#intrinsic("%stringview.get")
#alias("_[_]")
#alias(code_unit_at)
pub fn StringView::at(self : StringView, index : Int32) -> UInt16 {
  guard index >= 0 && index < self.length() else {
    index_out_of_bounds(self.length(), index)
  }
  self.unsafe_get(index)
}

///|
/// Returns the length of the view.
/// 
/// This method counts the charcodes(code unit) in the view and has O(1) complexity.
#intrinsic("%stringview.length")
pub fn StringView::length(self : StringView) -> Int32 {
  self.end() - self.start()
}

///|
/// Iterates over all suffixes of the view, advancing by a Unicode character at
/// a time. Each yielded suffix is itself a view into the original string.
pub fn StringView::suffixes(
  self : StringView,
  include_empty~ : Bool = false,
) -> Iter[StringView] {
  let str = self.str()
  let end = self.end()
  let mut next_start = self.start()
  let mut finished = false
  Iter(fn() -> StringView? {
    if finished {
      None
    } else if next_start == end {
      finished = true
      if include_empty {
        Some(str.unsafe_view(start=next_start, end~))
      } else {
        None
      }
    } else {
      let suffix = str.unsafe_view(start=next_start, end~)
      let code = str.unsafe_get(next_start)
      if code.is_leading_surrogate() &&
        next_start + 1 < end &&
        str.unsafe_get(next_start + 1).is_trailing_surrogate() {
        next_start += 2
      } else {
        next_start += 1
      }
      Some(suffix)
    }
  })
}

///|
/// Returns the original string that is being viewed.
pub fn StringView::data(self : StringView) -> String {
  self.str()
}

///|
/// Returns the starting offset (in UTF-16 code units) of this view into its
/// underlying string.
pub fn StringView::start_offset(self : StringView) -> Int32 {
  self.start()
}

///|
/// Returns the UTF-16 code unit at the given index without checking if the
/// index is within bounds.
///
/// This method has O(1) complexity.
#intrinsic("%stringview.unsafe_get")
#unsafe
pub fn StringView::unsafe_get(self : StringView, index : Int32) -> UInt16 {
  self.str().unsafe_get(self.start() + index)
}

///|
/// Returns an iterator over the UTF-16 code units of the string view.
///
/// This method yields code units, not Unicode characters. Surrogate pairs are
/// represented as two `UInt16` values.
///
/// When used directly in a `for` loop (`for u in view.code_unit_iter()` or
/// `for i, u in view.code_unit_iter()`), the compiler lowers the traversal to a
/// direct indexed loop without allocating an iterator.
// Drop `#warnings("-unknown_intrinsic")` once a released compiler knows `%stringview.code_unit_iter`.
#intrinsic("%stringview.code_unit_iter")
#warnings("-unknown_intrinsic")
pub fn StringView::code_unit_iter(self : StringView) -> Iter[UInt16] {
  let str = self.str()
  let start = self.start()
  let end = self.end()
  let mut index = start
  Iter(size_hint=end - start) <| fn() {
    guard index < end else { None }
    let cu = str.unsafe_get(index)
    index += 1
    Some(cu)
  }
}

///|
/// Returns the charcode(code unit) at the given index without checking if the
/// index is within bounds.
/// 
/// This method has O(1) complexity.
/// # Example
/// 
/// ```mbt check
/// test {
///   let str = "B🤣🤣C"
///   let view = str[:]
///   inspect(view.unsafe_get(0), content="66")
///   inspect(view.unsafe_get(1), content="55358")
///   inspect(view.unsafe_get(2), content="56611")
///   inspect(view.unsafe_get(3), content="55358")
///   inspect(view.unsafe_get(4), content="56611")
///   inspect(view.unsafe_get(5), content="67")
/// }
/// ```
#deprecated("Use `StringView::unsafe_get` instead")
#unsafe
pub fn StringView::unsafe_charcode_at(
  self : StringView,
  index : Int32,
) -> Int32 {
  self.str().unsafe_get(self.start() + index).to_int()
}

///|
/// Returns the number of Unicode characters in this view.
/// 
/// Note this has O(n) complexity where n is the length of the code points in 
/// the view.
pub fn StringView::char_length(self : StringView) -> Int32 {
  self.str().char_length(start=self.start(), end=self.end())
}

///|
/// Materialize this view into an owned `String`.
///
/// This crosses an ownership boundary and generally allocates. Use format
/// strings (`"\{view}"`) or `Show::to_string(view)` when you only need a
/// display representation — those paths go through the `Show` trait and are
/// not flagged.
///
/// # Examples
///
/// ```mbt check
/// test {
///   let str = "Hello World"
///   let view = str.exact_view(
///     start=str.offset_of_nth_char(0).unwrap(),
///     end=str.offset_of_nth_char(5).unwrap(),
///   ) // "Hello"
///   inspect(view.to_owned(), content="Hello")
/// }
/// ```
#alias(to_string, deprecated="Use `to_owned` to allocate an owned String from a StringView; use `Show::to_string` or format strings for display")
pub fn StringView::to_owned(self : StringView) -> String {
  // when `self == self.str()`, `String::unsafe_substring` would return original string, which doesn't create a new copy.
  self.str().unsafe_substring(start=self.start(), end=self.end())
}

///|
pub impl Show for StringView with fn output(self, logger) {
  logger.write_view(self)
}

///|
pub impl Show for StringView with fn to_string(self) {
  self.to_owned()
}

///|
/// Returns an iterator over the Unicode characters in the string view.
#alias(iterator, deprecated)
pub fn StringView::iter(self : StringView) -> Iter[Char] {
  let start = self.start()
  let end = self.end()
  let mut index = start
  Iter(fn() {
    guard index < end else { None }
    let c1 = self.str().unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < self.end() {
      let c2 = self.str().unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        index += 2
        return Some(code_point_of_surrogate_pair(c1.to_int(), c2.to_int()))
      }
    }
    index += 1
    Some(c1.unsafe_to_char())
  })
}

///|
/// Returns an iterator over the Unicode characters in the string view,
/// yielding pairs of (character index, character).
#alias(iterator2, deprecated)
pub fn StringView::iter2(self : StringView) -> Iter2[Int32, Char] {
  let start = self.start()
  let end = self.end()
  let mut index = start
  let mut char_index = 0
  Iter(fn() {
    guard index < end else { None }
    let c1 = self.str().unsafe_get(index)
    if c1.is_leading_surrogate() && index + 1 < self.end() {
      let c2 = self.str().unsafe_get(index + 1)
      if c2.is_trailing_surrogate() {
        let result = (
          char_index,
          code_point_of_surrogate_pair(c1.to_int(), c2.to_int()),
        )
        index += 2
        char_index += 1
        return Some(result)
      }
    }
    let result = (char_index, c1.unsafe_to_char())
    index += 1
    char_index += 1
    Some(result)
  })
}

///|
/// Returns an iterator over the Unicode characters in the string view in reverse order.
#alias(rev_iterator, deprecated)
pub fn StringView::rev_iter(self : StringView) -> Iter[Char] {
  let start = self.start()
  let end = self.end()
  let mut index = end
  Iter(fn() {
    guard index > start else { None }
    index -= 1
    let c1 = self.str().unsafe_get(index)
    if c1.is_trailing_surrogate() && index - 1 >= 0 {
      let c2 = self.str().unsafe_get(index - 1)
      if c2.is_leading_surrogate() {
        index -= 1
        return Some(code_point_of_surrogate_pair(c2.to_int(), c1.to_int()))
      }
    }
    Some(c1.unsafe_to_char())
  })
}

///|
/// Checks if all characters in the string view match the condition.
///
/// # Example
///
/// ```mbt check
/// test {
///   let view = "zabc!"[1:4]
///   assert_true(view.all(c => c.is_ascii_lowercase()))
///   assert_false(view.all(c => c == 'a'))
/// }
/// ```
#locals(f)
#alias(every)
pub fn StringView::all(
  self : StringView,
  f : (Char) -> Bool raise?,
) -> Bool raise? {
  for c in self {
    if !f(c) {
      return false
    }
  }
  true
}

///|
/// Checks if any character in the string view matches the condition.
///
/// # Example
///
/// ```mbt check
/// test {
///   let view = "zabc!"[1:4]
///   assert_true(view.any(c => c == 'b'))
///   assert_false(view.any(c => c.is_ascii_digit()))
/// }
/// ```
#locals(f)
#alias(exists)
pub fn StringView::any(
  self : StringView,
  f : (Char) -> Bool raise?,
) -> Bool raise? {
  for c in self {
    if f(c) {
      return true
    }
  }
  false
}

///|
/// Compares two UTF-16 code unit ranges for equality.
///
/// `start` and `other_start` are relative to their respective views, and `len`
/// counts code units, not Unicode characters. Range boundaries may fall inside
/// surrogate pairs: this only compares code units and does not construct a
/// string or a `StringView`.
///
/// # Panics
/// Panics if either start or `len` is negative, or if either range extends
/// beyond its view. An empty range at the end of a view is valid.
///
/// # Example
/// ```mbt check
/// test {
///   let left = "xhello!"[1:6]
///   let right = "yyhello?"[2:7]
///   inspect(
///     left.range_equal(right, start=0, other_start=0, len=5),
///     content="true",
///   )
/// }
/// ```
pub fn StringView::range_equal(
  self : StringView,
  start~ : Int32,
  other : StringView,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  let self_len = self.length()
  let other_len = other.length()
  // Validate view-relative ranges before adding the backing string offsets.
  guard len >= 0 &&
    start >= 0 &&
    start <= self_len &&
    other_start >= 0 &&
    other_start <= other_len &&
    len <= self_len - start &&
    len <= other_len - other_start else {
    abort("StringView::range_equal: invalid range")
  }
  self
  .str()
  .unsafe_range_equal(
    other.str(),
    start=self.start() + start,
    other_start=other.start() + other_start,
    len~,
  )
}

///|
/// **UNSAFE**: Compares two UTF-16 code unit ranges for equality without bounds
/// checking.
///
/// `start` and `other_start` are relative to their respective views, and `len`
/// counts code units, not Unicode characters. Range boundaries may fall inside
/// surrogate pairs: this only compares code units and does not construct a
/// string or a `StringView`.
///
/// # Safety
/// Both offsets and `len` must be nonnegative, and both ranges
/// `[start, start + len)` and `[other_start, other_start + len)` must be fully
/// within their respective views. An empty range at the end of a view is valid.
/// Violating these requirements causes undefined behavior.
///
/// Use `range_equal` to check the range bounds.
#unsafe
pub fn StringView::unsafe_range_equal(
  self : StringView,
  start~ : Int32,
  other : StringView,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  self
  .str()
  .unsafe_range_equal(
    other.str(),
    start=self.start() + start,
    other_start=other.start() + other_start,
    len~,
  )
}

///|
/// Compares two views for equality. Returns true only if both views
/// have the same length and contain identical characters in the same order.
pub impl Eq for StringView with fn equal(self, other) {
  let len = self.length()
  guard len == other.length() else { return false }
  if physical_equal(self.str(), other.str()) && self.start() == other.start() {
    return true
  }
  self
  .str()
  .unsafe_range_equal(
    other.str(),
    start=self.start(),
    other_start=other.start(),
    len~,
  )
}

///|
/// Compares a `StringView` to a `String` code-unit-for-code-unit.
///
/// This is the cross-type equivalent of `==` and avoids materializing a fresh
/// `String` (or a wrapping `StringView`) when probing an owned-`String`-keyed
/// container with a view-shaped key. When the view spans an entire backing
/// string that is physically the same as `other`, this short-circuits.
///
/// Returns `true` if the lengths match and every UTF-16 code unit in `self`
/// equals the code unit at the same index in `other`.
///
/// Example:
/// ```mbt check
/// test {
///   let s = "say hello to everyone"
///   inspect(s.exact_view(start=4, end=9).equal_to_string("hello"), content="true")
///   inspect(
///     s.exact_view(start=4, end=9).equal_to_string("world"),
///     content="false",
///   )
/// }
/// ```
pub fn StringView::equal_to_string(self : StringView, other : String) -> Bool {
  let len = self.length()
  guard len == other.length() else { return false }
  if physical_equal(self.str(), other) && self.start() == 0 {
    return true
  }
  self.str().unsafe_range_equal(other, start=self.start(), other_start=0, len~)
}

///|
/// Views are ordered based on shortlex order by their charcodes (code units). This 
/// orders Unicode characters based on their positions in the code charts. This is
/// not necessarily the same as "alphabetical" order, which varies by language
/// and locale.
pub impl Compare for StringView with fn compare(self, other) {
  let self_len = self.length()
  let other_len = other.length()
  let cmp = self_len.compare(other_len)
  guard cmp == 0 else { return cmp }
  if physical_equal(self.str(), other.str()) && self.start() == other.start() {
    return 0
  }
  // Same `x != y`-first loop as `StringView::lexical_compare`
  for i in 0..<self_len {
    let x = self.unsafe_get(i)
    let y = other.unsafe_get(i)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
  }
  0
}

///|
/// Performs a lexicographical comparison of two string views.
///
/// This method compares the views character by character (UTF-16 code unit by code unit),
/// similar to Java's `String.compareTo()`. Unlike the `Compare` trait implementation which
/// uses shortlex order (shorter strings come first), this method compares based purely on
/// character values until a difference is found or one view is exhausted.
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
///   let str = "abc"
///   inspect(
///     str
///     .exact_view(start=0, end=2)
///     .lexical_compare(str.exact_view(start=0, end=3)),
///     content="-1",
///   )
///   inspect(
///     str
///     .exact_view(start=0, end=3)
///     .lexical_compare(str.exact_view(start=0, end=2)),
///     content="1",
///   )
///   inspect(
///     str
///     .exact_view(start=0, end=2)
///     .lexical_compare(str.exact_view(start=1, end=3)),
///     content="-1",
///   )
/// }
/// ```
///
/// # Note
///
/// Since MoonBit strings are UTF-16 encoded (like Java), this comparison operates on
/// UTF-16 code units, not Unicode code points. Surrogate pairs (used for characters
/// outside the Basic Multilingual Plane) are compared as individual code units.
pub fn StringView::lexical_compare(
  self : StringView,
  other : StringView,
) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let min_len = if self_len < other_len { self_len } else { other_len }

  // Compare code unit by code unit up to the minimum length. Test `x != y` and
  // order only on a mismatch: `x.compare(y) != 0` would compute the -1/0/1
  // result on every iteration, and the backends do not fold it back into
  // `x != y`.
  for i in 0..<min_len {
    let x = self.unsafe_get(i)
    let y = other.unsafe_get(i)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
  }

  // If all code units match up to min_len, the shorter one is lexicographically smaller
  self_len.compare(other_len)
}

///|
/// Folds an ASCII uppercase code unit (`'A'..'Z'`) to its lowercase form. Code
/// units outside that range — including all non-ASCII code units — are returned
/// unchanged.
fn ascii_fold_lower_u16(c : UInt16) -> UInt16 {
  // One wrapping compare covers both bounds: `c < 'A'` wraps to a huge value.
  if c - 'A' < 26 {
    c | 0x20
  } else {
    c
  }
}

///|
/// Reports whether two *distinct* code units are equal under ASCII case
/// folding. ASCII letter pairs differ only in bit 5 (`0x20`), and the member
/// with that bit set is the lowercase letter, so this checks both facts
/// instead of folding each side.
#inline
fn ascii_case_pair_u16(a : UInt16, b : UInt16) -> Bool {
  (a ^ b) == 0x20 && (a | 0x20) - 'a' < 26
}

///|
/// Performs a lexicographical comparison of two string views, treating ASCII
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
/// are compared one by one (UTF-16 code unit by code unit) and, when one view
/// is a prefix of the other, the shorter view is considered less. The result
/// is independent of which view is `self`.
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
///   inspect(
///     "Hello".exact_view().compare_ignore_ascii_case("hello".exact_view()),
///     content="0",
///   )
///   inspect(
///     "ABC".exact_view().compare_ignore_ascii_case("abd".exact_view()),
///     content="-1",
///   )
///   inspect(
///     "abc".exact_view().compare_ignore_ascii_case("AB".exact_view()),
///     content="1",
///   )
/// }
/// ```
pub fn StringView::compare_ignore_ascii_case(
  self : StringView,
  other : StringView,
) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let min_len = if self_len < other_len { self_len } else { other_len }
  for i in 0..<min_len {
    let a = self.unsafe_get(i)
    let b = other.unsafe_get(i)
    if a == b || ascii_case_pair_u16(a, b) {
      continue
    }
    // Every case-equal pair was skipped above, so the folded units differ:
    // folding happens only at this one deciding position.
    return if ascii_fold_lower_u16(a) < ascii_fold_lower_u16(b) {
      -1
    } else {
      1
    }
  }
  self_len.compare(other_len)
}

///|
/// Tests two string views for equality, treating ASCII letters as
/// case-insensitive.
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
///   inspect(
///     "Hello".exact_view().equal_ignore_ascii_case("hello".exact_view()),
///     content="true",
///   )
///   inspect(
///     "Hello".exact_view().equal_ignore_ascii_case("world".exact_view()),
///     content="false",
///   )
///   inspect(
///     "abc".exact_view().equal_ignore_ascii_case("ab".exact_view()),
///     content="false",
///   )
/// }
/// ```
pub fn StringView::equal_ignore_ascii_case(
  self : StringView,
  other : StringView,
) -> Bool {
  let len = self.length()
  if len != other.length() {
    return false
  }
  for i in 0..<len {
    let a = self.str().unsafe_get(self.start() + i)
    let b = other.str().unsafe_get(other.start() + i)
    if a != b && !ascii_case_pair_u16(a, b) {
      return false
    }
  }
  true
}

///|
/// Convert char array to string view.
pub fn StringView::from_array(chars : ArrayView[Char]) -> StringView {
  String::from_array(chars)
}

///|
/// Convert char iterator to string view.
#alias(from_iterator, deprecated)
pub fn StringView::from_iter(iter : Iter[Char]) -> StringView {
  String::from_iter(iter)
}

///|
/// Returns a view of the string between `start` and `end`, or `None` if the
/// range is invalid — either out of bounds or splitting a UTF-16 surrogate
/// pair. Unlike `String::exact_view`, this variant does not
/// abort, making it suitable for composition with pattern matching:
///
/// ```mbt check
/// test {
///   let s = "Hello🤣World"
///   debug_inspect(
///     s.get_view(end=5).map(v => v.to_owned()),
///     content="Some(\"Hello\")",
///   )
///   // Splitting a surrogate pair is rejected rather than panicking.
///   debug_inspect(s.get_view(end=6), content="None")
///   debug_inspect(s.get_view(start=100), content="None")
/// }
/// ```
#intrinsic("%string.view_opt")
pub fn String::get_view(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView? {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else { None }
  if start < len && self.unsafe_get(start).is_trailing_surrogate() {
    return None
  }
  if end < len && self.unsafe_get(end).is_trailing_surrogate() {
    return None
  }
  Some(self.unsafe_view(start~, end~))
}

///|
/// Returns a sub-view of the view between `start` and `end`, or `None` if the
/// range is invalid — either out of bounds or splitting a UTF-16 surrogate
/// pair. The optional variant of `StringView::exact_view`.
#intrinsic("%stringview.view_opt")
pub fn StringView::get_view(
  self : StringView,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView? {
  let str_len = self.str().length()
  let abs_end = match end {
    None => self.end()
    Some(end) => self.start() + end
  }
  let abs_start = self.start() + start
  guard abs_start >= self.start() &&
    abs_start <= abs_end &&
    abs_end <= self.end() else {
    None
  }
  if abs_start < str_len &&
    self.str().unsafe_get(abs_start).is_trailing_surrogate() {
    return None
  }
  if abs_end < str_len && self.str().unsafe_get(abs_end).is_trailing_surrogate() {
    return None
  }
  Some(self.str().unsafe_view(start=abs_start, end=abs_end))
}

///|
/// Clamps a view-relative `start` offset into `[base, end_bound]` and snaps it
/// forward past a split UTF-16 surrogate pair, returning the resulting absolute
/// offset in `self`.
///
/// Precondition: `0 <= base <= end_bound <= self.length()`.
/// Used by `String::clamped_view`, `StringView::clamped_view`, and compiler
/// lowering for `%string.clamped_view` / `%stringview.clamped_view`.
#doc(hidden)
#unsafe
pub fn String::unsafe_clamp_start_offset(
  self : String,
  base : Int32,
  end_bound : Int32,
  start : Int32,
) -> Int32 {
  let len = end_bound - base
  if start <= 0 {
    base
  } else if start >= len {
    end_bound
  } else {
    let pos = base + start
    if self.unsafe_get(pos).is_trailing_surrogate() &&
      self.unsafe_get(pos - 1).is_leading_surrogate() {
      pos + 1
    } else {
      pos
    }
  }
}

///|
/// Clamps a view-relative `end` offset into `[lo, end_bound]` and snaps it
/// backward before a split UTF-16 surrogate pair, returning the resulting
/// absolute offset in `self`.
///
/// Precondition: `0 <= base <= lo <= end_bound <= self.length()`.
/// Used by `String::clamped_view`, `StringView::clamped_view`, and compiler
/// lowering for `%string.clamped_view` / `%stringview.clamped_view`.
#doc(hidden)
#unsafe
pub fn String::unsafe_clamp_end_offset(
  self : String,
  base : Int32,
  lo : Int32,
  end_bound : Int32,
  end : Int32,
) -> Int32 {
  let rel_lo = lo - base
  let len = end_bound - base
  if end <= rel_lo {
    lo
  } else if end >= len {
    end_bound
  } else {
    let pos = base + end
    if self.unsafe_get(pos).is_trailing_surrogate() &&
      self.unsafe_get(pos - 1).is_leading_surrogate() {
      pos - 1
    } else {
      pos
    }
  }
}

///|
/// Returns the largest well-formed view contained in the requested range.
/// Total: out-of-range offsets are clamped to the string, an offset that
/// would split a surrogate pair is snapped inward (`start` forward, `end`
/// backward), and an inverted range yields an empty view — this function
/// never aborts and never cuts a surrogate pair in half.
///
/// Intended for truncation where the exact cut point does not matter, such
/// as short summaries: the result is at most one character shorter than the
/// requested range on each side.
///
/// Also available as `s[start:end]`, with UTF-16 code-unit offsets. Negative
/// offsets clamp to zero. See `String::exact_view` for the aborting variant and
/// `String::get_view` for the exact `Option`-returning variant. Use
/// `String::split_at` for a lossless split: `s[:i]` and `s[i:]` both exclude a
/// character whose surrogate pair contains `i`.
///
/// # Example
///
/// ```mbt check
/// test {
///   let s = "ab😀cd"
///   inspect(s.clamped_view(end=3), content="ab") // 3 splits 😀: snapped to 2
///   inspect(s.clamped_view(start=3), content="cd") // snapped to 4
///   inspect(s.clamped_view(end=100), content="ab😀cd") // clamped
///   inspect(s.clamped_view(start=3, end=3), content="") // inside the pair
/// }
/// ```
// `moonc v1.0.0-rc2+ca74ebe6d` does not know `%string.clamped_view` yet and
// runs the body; drop `#warnings` once a released compiler knows it.
#intrinsic("%string.clamped_view")
#warnings("-unknown_intrinsic")
#inline
#alias("_[_:_]")
pub fn String::clamped_view(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView {
  let len = self.length()
  let lo = self.unsafe_clamp_start_offset(0, len, start)
  let hi = match end {
    None => len
    Some(e) => self.unsafe_clamp_end_offset(0, lo, len, e)
  }
  self.unsafe_view(start=lo, end=hi)
}

///|
/// Returns the largest well-formed sub-view contained in the requested range
/// of this view; offsets are relative to the view. Total like
/// `String::clamped_view`: clamps out-of-range offsets, snaps
/// surrogate-splitting offsets inward, and yields an empty view for an
/// inverted range.
/// Also available as `view[start:end]`, with UTF-16 code-unit offsets relative
/// to the view. Use `StringView::exact_view` to validate bounds and surrogate
/// boundaries, or `StringView::split_at` for a lossless split.
///
/// # Example
///
/// ```mbt check
/// test {
///   let v = "xx ab😀cd".exact_view(start=3)
///   inspect(v.clamped_view(end=3), content="ab")
///   inspect(v.clamped_view(start=3), content="cd")
/// }
/// ```
// `moonc v1.0.0-rc2+ca74ebe6d` does not know `%stringview.clamped_view` yet and
// runs the body; drop `#warnings` once a released compiler knows it.
#intrinsic("%stringview.clamped_view")
#warnings("-unknown_intrinsic")
#inline
#alias("_[_:_]")
pub fn StringView::clamped_view(
  self : StringView,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView {
  let str = self.str()
  let base = self.start()
  let end_bound = self.end()
  let lo = str.unsafe_clamp_start_offset(base, end_bound, start)
  let hi = match end {
    None => end_bound
    Some(e) => str.unsafe_clamp_end_offset(base, lo, end_bound, e)
  }
  str.unsafe_view(start=lo, end=hi)
}

///|
/// Splits the string into a well-formed `(prefix, suffix)` pair at the given
/// code-unit offset: the cut point is `at` clamped to the string and snapped
/// down to the nearest character boundary, so the prefix never exceeds `at`
/// units and a character straddling the cut goes to the suffix.
///
/// Total, O(1), and lossless: `prefix + suffix == self` always holds —
/// unlike composing two `clamped_view` calls, which would drop a character
/// straddling the cut from both halves.
///
/// # Example
///
/// ```mbt check
/// test {
///   let s = "ab😀cd"
///   let (p, q) = s.split_at(3) // 3 splits 😀: the cut snaps down to 2
///   inspect(p, content="ab")
///   inspect(q, content="😀cd")
///   let (p2, q2) = s.split_at(100) // clamped
///   inspect(p2, content="ab😀cd")
///   inspect(q2, content="")
/// }
/// ```
#hint_return_multi_value
pub fn String::split_at(self : String, at : Int32) -> (StringView, StringView) {
  let len = self.length()
  let mut cut = if at < 0 { 0 } else if at > len { len } else { at }
  if cut > 0 &&
    cut < len &&
    self.unsafe_get(cut).is_trailing_surrogate() &&
    self.unsafe_get(cut - 1).is_leading_surrogate() {
    cut -= 1
  }
  (self.unsafe_view(start=0, end=cut), self.unsafe_view(start=cut, end=len))
}

///|
/// Splits the view into a well-formed `(prefix, suffix)` pair at the given
/// view-relative code-unit offset; same contract as `String::split_at`.
///
/// # Example
///
/// ```mbt check
/// test {
///   let v = "xx ab😀cd".exact_view(start=3)
///   let (p, q) = v.split_at(3)
///   inspect(p, content="ab")
///   inspect(q, content="😀cd")
/// }
/// ```
#hint_return_multi_value
pub fn StringView::split_at(
  self : StringView,
  at : Int32,
) -> (StringView, StringView) {
  let len = self.length()
  let mut cut = if at < 0 { 0 } else if at > len { len } else { at }
  let str = self.str()
  let base = self.start()
  if cut > 0 &&
    cut < len &&
    str.unsafe_get(base + cut).is_trailing_surrogate() &&
    str.unsafe_get(base + cut - 1).is_leading_surrogate() {
    cut -= 1
  }
  (
    str.unsafe_view(start=base, end=base + cut),
    str.unsafe_view(start=base + cut, end=self.end()),
  )
}

///|
/// Validates a view-relative `start` offset against `[base, end_bound]` and
/// rejects splitting a UTF-16 surrogate pair, returning the resulting absolute
/// offset in `self`.
///
/// Precondition: `0 <= base <= end_bound <= self.length()`, and `base` /
/// `end_bound` lie on UTF-16 character boundaries in `self`.
/// Used by `String::exact_view`, `StringView::exact_view`, and compiler
/// lowering for `%string.view` / `%stringview.view`.
#doc(hidden)
#unsafe
pub fn String::unsafe_exact_start_offset(
  self : String,
  base : Int32,
  end_bound : Int32,
  start : Int32,
) -> Int32 {
  let len = end_bound - base
  guard! start >= 0 && start <= len
  let pos = base + start
  if start > 0 && start < len {
    guard! !self.unsafe_get(pos).is_trailing_surrogate()
  }
  pos
}

///|
/// Validates a view-relative `end` offset against `[lo, end_bound]` and
/// rejects splitting a UTF-16 surrogate pair, returning the resulting absolute
/// offset in `self`.
///
/// Precondition: `0 <= base <= lo <= end_bound <= self.length()`, and `base`,
/// `lo`, `end_bound` lie on UTF-16 character boundaries in `self`.
/// Used by `String::exact_view`, `StringView::exact_view`, and compiler
/// lowering for `%string.view` / `%stringview.view`.
#doc(hidden)
#unsafe
pub fn String::unsafe_exact_end_offset(
  self : String,
  base : Int32,
  lo : Int32,
  end_bound : Int32,
  end : Int32,
) -> Int32 {
  let rel_lo = lo - base
  let len = end_bound - base
  guard! end >= rel_lo && end <= len
  let pos = base + end
  if end > rel_lo && end < len {
    guard! !self.unsafe_get(pos).is_trailing_surrogate()
  }
  pos
}

///|
/// Creates a view of a string with proper UTF-16 boundary validation.
///
/// # Parameters
///
/// - `start` : Starting UTF-16 code unit index (default: 0), counting from the
///   beginning of the string
/// - `end` : Ending UTF-16 code unit index (optional)
///   - If `None`: extends to the end of the string
///   - Otherwise: counts from the beginning of the string
///
/// # Returns
///
/// - A `View` representing the specified substring range
///
/// # Panics
///
/// - If start or end indices are out of valid range
/// - If start or end position would split a UTF-16 surrogate pair
///
/// This prevents creating views that would split surrogate pairs, which would
/// result in invalid Unicode characters.
///
/// # Performance
///
/// This function has O(1) complexity as it only performs boundary checks
/// without scanning the string content.
///
/// # Examples
///
/// ```mbt check
/// test {
///   let str = "Hello🤣World"
///   let view1 = str.exact_view(start=0, end=5)
///   inspect(view1, content="Hello")
///   let view2 = str.exact_view(start=7)
///   inspect(view2, content="World")
/// }
/// ```
// `moonc v1.0.0-rc2+ca74ebe6d` does not know `%string.view` yet and
// runs the body; drop `#warnings` once a released compiler knows it.
#intrinsic("%string.view")
#warnings("-unknown_intrinsic")
#inline
#alias(sub, deprecated="Use `exact_view` instead")
pub fn String::exact_view(
  self : String,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView {
  let len = self.length()
  let lo = self.unsafe_exact_start_offset(0, len, start)
  let hi = match end {
    None => len
    Some(e) => self.unsafe_exact_end_offset(0, lo, len, e)
  }
  self.unsafe_view(start=lo, end=hi)
}

///|
/// Creates a subview of an existing view with proper UTF-16 boundary validation.
///
/// # Parameters
///
/// - `start` : Starting UTF-16 code unit index relative to this view (default: 0),
///   counting from the beginning of this view
/// - `end` : Ending UTF-16 code unit index relative to this view (optional)
///   - If `None`: extends to the end of this view
///   - Otherwise: counts from the beginning of this view
///
/// # Returns
///
/// - A `View` representing the specified subrange of this view
///
/// # Panics
///
/// - If start or end indices are out of this view's range
/// - If start or end position would split a UTF-16 surrogate pair
///
/// This prevents creating views that would split surrogate pairs, which would
/// result in invalid Unicode characters.
///
/// # Performance
///
/// This function has O(1) complexity as it only performs boundary checks
/// without scanning the string content.
///
/// # Examples
///
/// ```mbt check
/// test {
///   let str = "Hello🤣World"[1:11] // "ello🤣Worl"
///   let view1 = str.exact_view(start=0, end=6)
///   inspect(view1, content="ello🤣")
///   let view2 = str.exact_view(start=8)
///   inspect(view2, content="rl")
/// }
/// ```
// `moonc v1.0.0-rc2+ca74ebe6d` does not know `%stringview.view` yet and
// runs the body; drop `#warnings` once a released compiler knows it.
#intrinsic("%stringview.view")
#warnings("-unknown_intrinsic")
#inline
#alias(sub, deprecated="Use `exact_view` instead")
pub fn StringView::exact_view(
  self : StringView,
  start~ : Int32 = 0,
  end? : Int32,
) -> StringView {
  let str = self.str()
  let base = self.start()
  let end_bound = self.end()
  let lo = str.unsafe_exact_start_offset(base, end_bound, start)
  let hi = match end {
    None => end_bound
    Some(e) => str.unsafe_exact_end_offset(base, lo, end_bound, e)
  }
  str.unsafe_view(start=lo, end=hi)
}

///|
/// Test if the length of the view is equal to the given length.
/// 
/// This has O(n) complexity where n is the length in the parameter.
pub fn StringView::char_length_eq(self : StringView, len : Int32) -> Bool {
  self.str().char_length_eq(len, start=self.start(), end=self.end())
}

///|
/// Test if the length of the view is greater than or equal to the given length.
/// 
/// This has O(n) complexity where n is the length in the parameter.
pub fn StringView::char_length_ge(self : StringView, len : Int32) -> Bool {
  self.str().char_length_ge(len, start=self.start(), end=self.end())
}

///|
/// Returns the UTF-16 index of the i-th (zero-indexed) Unicode character of
/// the view. If i is negative, it returns the index of the (n + i)-th character
/// where n is the total number of Unicode characters in the view.
pub fn StringView::offset_of_nth_char(self : StringView, i : Int32) -> Int32? {
  if self.str().offset_of_nth_char(i, start=self.start(), end=self.end())
    is Some(index) {
    Some(index - self.start())
  } else {
    None
  }
}

///|
/// The empty view of a string
pub impl Default for StringView with fn default() {
  ""
}

///|
/// Create a new string by repeating the given character `value` `length` times.
pub fn StringView::make(length : Int32, value : Char) -> StringView {
  String::make(length, value)
}

///|
pub impl Add for StringView with fn add(self, other) {
  [..self, ..other]
}
