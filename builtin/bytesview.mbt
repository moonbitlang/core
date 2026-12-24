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
fn BytesView::bytes(self : BytesView) -> Bytes = "%bytesview.bytes"

///|
fn BytesView::start(self : BytesView) -> Int32 = "%bytesview.start"

///|
fn BytesView::end(self : BytesView) -> Int32 = "%bytesview.end"

///|
/// Returns the number of bytes in the view.
///
/// Parameters:
///
/// * `bytes_view` : The view of a byte sequence.
///
/// Returns an integer representing the length of the view.
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"\x00\x01\x02\x03\x04"
///   let view = bytes[2:4]
///   inspect(view.length(), content="2")
/// }
/// ```
#intrinsic("%bytesview.length")
pub fn BytesView::length(self : BytesView) -> Int32 {
  self.end() - self.start()
}

///|
/// Returns whether the bytes view is empty.
///
/// Example:
///
/// ```mbt check
/// test {
///   let view = b"\x00\x01"[1:1]
///   inspect(view.is_empty(), content="true")
///   let view = b"\x00\x01"[0:1]
///   inspect(view.is_empty(), content="false")
/// }
/// ```
pub fn BytesView::is_empty(self : BytesView) -> Bool {
  self.length() == 0
}

///|
/// Retrieves a byte from the view at the specified index.
///
/// Parameters:
///
/// * `self` : The bytes view to retrieve the byte from.
/// * `index` : The position in the view from which to retrieve the byte.
///
/// Returns the byte at the specified index.
///
/// Throws a runtime error if the index is out of bounds (less than 0 or greater
/// than or equal to the length of the view).
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"\x01\x02\x03\x04\x05"
///   let view = bytes[1:4] // view contains [0x02, 0x03, 0x04]
///   inspect(view[1], content="3")
/// }
/// ```
#intrinsic("%bytesview.get")
#alias("_[_]")
pub fn BytesView::at(self : BytesView, index : Int32) -> Byte {
  guard index >= 0 && index < self.length() else {
    index_out_of_bounds(self.length(), index)
  }
  self.bytes().unsafe_get(self.start() + index)
}

///|
/// Retrieves a byte from the view at the specified index.
///
/// Parameters:
///
/// * `self` : The bytes view to retrieve the byte from.
/// * `index` : The position in the view from which to retrieve the byte.
///
/// Returns the byte at the specified index, or None if the index is out of bounds.
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"\x01\x02\x03\x04\x05"
///   let view = bytes[1:4]
///   let result = view.get(1)
///   debug_inspect(
///     result,
///     content=(
///       #|Some(0x03)
///     ),
///   )
///   let bytes = b"\x01\x02\x03\x04\x05"
///   let view = bytes[1:4]
///   let result = view.get(5)
///   debug_inspect(result, content="None")
/// }
/// ```
#intrinsic("%bytesview.get_opt")
pub fn BytesView::get(self : BytesView, index : Int32) -> Byte? {
  guard index >= 0 && index < self.length() else { None }
  Some(self.bytes().unsafe_get(self.start() + index))
}

///|
/// Retrieves a byte at the specified index from a bytes view without performing
/// bounds checking.
///
/// Parameters:
///
/// * `self` : The bytes view to retrieve the byte from.
/// * `index` : The position in the view from which to retrieve the byte. The
/// index is relative to the start of the view, not the underlying bytes.
///
/// Returns a single byte from the specified position in the view.
///
/// Throws a panic if the index is out of bounds (less than 0 or greater than or
/// equal to the length of the view).
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"\x01\x02\x03\x04\x05"
///   let view = bytes[2:4] // view contains [0x03, 0x04]
///   inspect(view.unsafe_get(0), content="3")
/// }
/// ```
///
#intrinsic("%bytesview.unsafe_get")
#doc(hidden)
#unsafe
pub fn BytesView::unsafe_get(self : BytesView, index : Int32) -> Byte {
  self.bytes().unsafe_get(self.start() + index)
}

///|
/// Creates a new `View` from the given `Bytes`.
/// Panics unless `0 <= start <= end <= length()`.
/// 
/// # Example
/// 
/// ```mbt check
/// test {
///   let bs = b"\x00\x01\x02\x03\x04\x05"
///   let bv = bs.exact_view(start=1, end=4)
///   inspect(bv.length(), content="3")
///   @test.assert_eq(bv[0], b'\x01')
///   @test.assert_eq(bv[1], b'\x02')
///   @test.assert_eq(bv[2], b'\x03')
/// }
/// ```
#intrinsic("%bytes.view")
#alias(view, deprecated="Use `exact_view` instead")
#alias(sub, deprecated="Use `exact_view` instead")
pub fn Bytes::exact_view(
  self : Bytes,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else {
    abort("Invalid index for View")
  }
  self.unsafe_view(start~, end~)
}

///|
/// Returns a view of the bytes between `start` and `end`, or `None` if the range
/// is invalid. Unlike `Bytes::exact_view`, this variant does
/// not abort on out-of-bounds indices, making it suitable for composition with
/// pattern matching:
///
/// ```mbt check
/// test {
///   let bs = b"\x00\x01\x02\x03\x04\x05"
///   if bs.get_view(start=1) is Some([b'\x01', b'\x02', ..]) {
///     ()
///   } else {
///     abort("unreachable")
///   }
///   debug_inspect(bs.get_view(start=10), content="None")
/// }
/// ```
#intrinsic("%bytes.view_opt")
pub fn Bytes::get_view(
  self : Bytes,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView? {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else { None }
  Some(self.unsafe_view(start~, end~))
}

///|
/// Returns a sub-view of the view between `start` and `end`, or `None` if the
/// range is invalid. The optional variant of `BytesView::exact_view`.
#intrinsic("%bytesview.view_opt")
pub fn BytesView::get_view(
  self : BytesView,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView? {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else { None }
  Some(self.unsafe_view(start~, end~))
}

///|
/// Creates a new `View` from the given `View`.
/// Panics unless `0 <= start <= end <= length()` within the current view.
///
/// # Example
///
/// ```mbt check
/// test {
///   let bv = b"\x00\x01\x02\x03\x04\x05"[:]
///   let bv2 = bv.exact_view(start=1, end=4)
///   inspect(bv2.length(), content="3")
///   @test.assert_eq(bv2[1], b'\x02')
/// }
/// ```
#intrinsic("%bytesview.view")
#alias(view, deprecated="Use `exact_view` instead")
#alias(sub, deprecated="Use `exact_view` instead")
pub fn BytesView::exact_view(
  self : BytesView,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView {
  let len = self.length()
  let end = match end {
    Some(end) | (None with end = len) => end
  }
  guard start >= 0 && start <= end && end <= len else {
    abort("Invalid index for View")
  }
  self.unsafe_view(start~, end~)
}

///|
/// Returns a view of the bytes between `start` and `end`, clamping the
/// requested range instead of rejecting it.
///
/// Total: `start` and `end` are each pulled into `[0, length()]`, and an
/// inverted range yields an empty view at the clamped `start`, so this
/// function never aborts and never rejects a range. Intended for windowing
/// where the caller already knows the range may overrun, such as framing a
/// byte stream.
///
/// Also available as `bs[start:end]`. See `Bytes::exact_view` for the aborting
/// variant and `Bytes::get_view` for the exact `Option`-returning variant.
///
/// # Example
///
/// ```mbt check
/// test {
///   let bs = b"\x00\x01\x02\x03\x04\x05"
///   inspect(bs.clamped_view(start=4, end=100).length(), content="2")
///   inspect(bs.clamped_view(start=-2, end=2).length(), content="2")
///   inspect(bs.clamped_view(start=4, end=1).length(), content="0")
/// }
/// ```
#intrinsic("%bytes.clamped_view")
#alias("_[_:_]")
pub fn Bytes::clamped_view(
  self : Bytes,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView {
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
/// Returns a sub-view of the view between `start` and `end`, clamping the
/// requested range instead of rejecting it. Offsets are relative to the view;
/// same contract as `Bytes::clamped_view`.
/// Also available as `view[start:end]`. Use `BytesView::exact_view` to validate bounds.
///
/// # Example
///
/// ```mbt check
/// test {
///   let bv = b"\x00\x01\x02\x03\x04\x05"[1:4]
///   inspect(bv.clamped_view(start=1, end=100).length(), content="2")
///   inspect(bv.clamped_view(start=3, end=1).length(), content="0")
/// }
/// ```
#intrinsic("%bytesview.clamped_view")
#alias("_[_:_]")
pub fn BytesView::clamped_view(
  self : BytesView,
  start~ : Int32 = 0,
  end? : Int32,
) -> BytesView {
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
/// Returns an iterator over the `View`.
/// 
/// # Example
/// 
/// ```mbt check
/// test {
///   let bv = b"\x00\x01\x02\x03\x04\x05"[:]
///   let mut sum = 0
///   bv.iter().each(x => sum += x.to_int())
///   inspect(sum, content="15")
/// }
/// ```
#alias(iterator, deprecated)
pub fn BytesView::iter(self : BytesView) -> Iter[Byte] {
  let mut i = 0
  let len = self.length()
  Iter(size_hint=len) <| fn() {
    guard i < len else { None }
    let result = self.unsafe_get(i)
    i += 1
    Some(result)
  }
}

///|
/// Returns a reverse iterator over the `View`.
///
/// # Example
///
/// ```mbt check
/// test {
///   let bv = b"\x01\x02\x03"[:]
///   let values = bv.rev_iter().collect()
///   debug_inspect(values, content="[0x03, 0x02, 0x01]")
/// }
/// ```
// Released `moonc` does not know `%bytesview.rev_iter` yet and runs the body;
// drop `#warnings` once a released compiler knows it.
#intrinsic("%bytesview.rev_iter")
#warnings("-unknown_intrinsic")
pub fn BytesView::rev_iter(self : BytesView) -> Iter[Byte] {
  let len = self.length()
  let mut i = len
  Iter(size_hint=len) <| fn() {
    guard i > 0 else { None }
    i -= 1
    Some(self.unsafe_get(i))
  }
}

///|
/// Returns an iterator over the `View` with index.
/// 
/// Example:
///
/// ```mbt check
/// test {
///   let buf = StringBuilder(capacity=5)
///   let keys = []
///   let it = b"abcde"[:].iter2()
///   while it.next() is Some((i, x)) {
///     buf <+ "\{x}"
///     keys.push(i)
///   }
///   inspect(buf, content="979899100101")
///   debug_inspect(keys, content="[0, 1, 2, 3, 4]")
/// }
/// ```
#alias(iterator2, deprecated)
pub fn BytesView::iter2(self : BytesView) -> Iter2[Int32, Byte] {
  let mut i = 0
  let len = self.length()
  Iter(size_hint=len) <| fn() {
    guard i < len else { None }
    let result = (i, self.unsafe_get(i))
    i += 1
    Some(result)
  }
}

///|
fn[T : Logger] write_byte_hex(logger : T, byte : Byte) -> Unit {
  fn hex_digit(value : Int32) -> Char {
    if value < 10 {
      (value + '0'.to_int()).unsafe_to_char()
    } else {
      (value - 10 + 'a'.to_int()).unsafe_to_char()
    }
  }

  let value = byte.to_int()
  logger.write_char(hex_digit(value >> 4))
  logger.write_char(hex_digit(value & 0x0f))
}

///|
/// Writes the bytes with printable ASCII kept as-is and everything else
/// rendered as `\xHH`, without the surrounding `b"`/`"` added by `Show`.
fn[T : Logger] BytesView::escape_to(self : BytesView, logger : T) -> Unit {
  for byte in self {
    if byte is (b' '..<=b'~') && byte != b'"' && byte != b'\\' {
      logger.write_char(byte.to_char())
    } else {
      logger <+ "\\x\{cb => write_byte_hex(cb, byte)}"
    }
  }
}

///|
pub impl Show for BytesView with fn output(self, logger) {
  logger <+ "b\"\{cb => self.escape_to(cb)}\""
}

///|
pub impl Show for Bytes with fn output(self, logger) {
  Show::output(self[:], logger)
}

///|
/// Compares two views for equality. Returns true only if both views
/// have the same length and contain identical bytes in the same order.
///
/// Parameters:
///
/// * `self` : The first view to compare.
/// * `other` : The second view to compare.
///
/// Returns `true` if the byte sequences are equal, `false` otherwise.
///
/// Example:
/// ```mbt check
/// test {
///   let bytes = b"abcabc"
///   inspect(bytes[0:3] == bytes[3:6], content="true")
///   inspect(bytes[0:3] == bytes[2:5], content="false")
///   inspect(bytes[0:4] == bytes[3:6], content="false")
/// }
/// ```
pub impl Eq for BytesView with fn equal(self, other) -> Bool {
  let len = self.length()
  guard len == other.length() else { return false }
  self
  .bytes()
  .unsafe_range_equal(
    other.bytes(),
    start=self.start(),
    other_start=other.start(),
    len~,
  )
}

///|
/// Compares a `BytesView` to a `Bytes` byte-for-byte.
///
/// This is the cross-type equivalent of `==` and avoids materializing a fresh
/// `Bytes` (or a wrapping `BytesView`) when probing an owned-`Bytes`-keyed
/// container with a view-shaped key.
///
/// Returns `true` if the lengths match and every byte in `self` equals the
/// byte at the same index in `other`.
///
/// Example:
/// ```mbt check
/// test {
///   let buf = b"prefix_hello_suffix"
///   inspect(buf[7:12].equal_to_bytes(b"hello"), content="true")
///   inspect(buf[7:12].equal_to_bytes(b"world"), content="false")
/// }
/// ```
pub fn BytesView::equal_to_bytes(self : BytesView, other : Bytes) -> Bool {
  let len = self.length()
  guard len == other.length() else { return false }
  self
  .bytes()
  .unsafe_range_equal(other, start=self.start(), other_start=0, len~)
}

///|
/// Compares two views based on shortlex order. First compares the lengths of
/// the views, then compares bytes pairwise until a difference is found or
/// all bytes have been compared.
///
/// Parameters:
///
/// * `self` : The first view to compare.
/// * `other` : The second byte sequence to compare.
///
/// Returns an integer indicating the relative order:
///
/// * A negative value if `self` is less than `other`
/// * Zero if `self` equals `other`
/// * A positive value if `self` is greater than `other`
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"abcabc"
///   inspect(bytes[0:3].compare(bytes[3:6]), content="0") // abc = abc
///   inspect(bytes[0:3].compare(bytes[2:5]), content="-1") // abc < cab
///   inspect(bytes[1:4].compare(bytes[3:6]), content="1") // bca > abc
///   inspect(bytes[0:3].compare(bytes[0:4]), content="-1") // abc < abca
///   inspect(bytes[1:5].compare(bytes[2:5]), content="1") // bcab > cab
/// }
/// ```
pub impl Compare for BytesView with fn compare(self, other) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let cmp = self_len.compare(other_len)
  guard cmp == 0 else { return cmp }
  self.lexical_compare(other)
}

///|
/// Performs a lexicographical comparison of two byte views.
///
/// This method returns the lexicographical ordering by byte value. Unlike the
/// `Compare` trait implementation which uses shortlex order (shorter views come
/// first), this method compares based purely on byte values until a difference
/// is found.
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
///   inspect(b"\x01\x02"[:].lexical_compare(b"\x01\x02\x03"), content="-1")
///   inspect(b"\x01\x02\x03"[:].lexical_compare(b"\x01\x02"), content="1")
///   inspect(b"\x01\x02\x03"[:].lexical_compare(b"\x01\x02\x03"), content="0")
///   inspect(b"\x01\x02\x03"[:].lexical_compare(b"\x01\x02\x04"), content="-1")
/// }
/// ```
pub fn BytesView::lexical_compare(self : BytesView, other : BytesView) -> Int32 {
  self.bytesview_lexical_compare_impl(other)
}

///|
#cfg(any(target="native", target="wasm"))
fn BytesView::bytesview_lexical_compare_impl(
  self : BytesView,
  other : BytesView,
) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let min_len = if self_len < other_len { self_len } else { other_len }
  // Avoid v128 setup for the common case where long inputs differ immediately.
  if min_len >= 16 {
    let x = self.unsafe_get(0)
    let y = other.unsafe_get(0)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
    let x = self.unsafe_get(1)
    let y = other.unsafe_get(1)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
  }
  let self_bytes = unsafe_from_bytes(self.bytes())
  let other_bytes = unsafe_from_bytes(other.bytes())
  let self_start = self.start()
  let other_start = other.start()
  let mut i = 0
  let block_limit = min_len - min_len % 16
  while i < block_limit {
    let a = v128_load(self_bytes, self_start + i)
    let b = v128_load(other_bytes, other_start + i)
    let diff_bits = i8x16_bitmask(i8x16_eq(a, b)) ^ 0xFFFF
    if diff_bits != 0 {
      let lane = diff_bits.ctz()
      return self_bytes
        .unsafe_get(self_start + i + lane)
        .compare(other_bytes.unsafe_get(other_start + i + lane))
    }
    i += 16
  }
  while i < min_len {
    let x = self.unsafe_get(i)
    let y = other.unsafe_get(i)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
    i += 1
  }
  self_len.compare(other_len)
}

///|
#cfg(not(any(target="native", target="wasm")))
fn BytesView::bytesview_lexical_compare_impl(
  self : BytesView,
  other : BytesView,
) -> Int32 {
  let self_len = self.length()
  let other_len = other.length()
  let min_len = if self_len < other_len { self_len } else { other_len }
  // Same `x != y`-first loop as `StringView::lexical_compare`
  for i in 0..<min_len {
    let x = self.unsafe_get(i)
    let y = other.unsafe_get(i)
    if x != y {
      return if x < y { -1 } else { 1 }
    }
  }
  self_len.compare(other_len)
}

///|
/// Compares two byte ranges for equality without constructing intermediate
/// views.
///
/// `start` and `other_start` are relative to their respective views, and `len`
/// counts bytes. This validates the view-relative ranges before delegating to
/// `Bytes::unsafe_range_equal`.
///
/// # Panics
/// Panics if either start or `len` is negative, or if either range extends
/// beyond its view. An empty range at the end of a view is valid.
///
/// # Example
/// ```mbt check
/// test {
///   let left = b"xhello!"[1:6]
///   let right = b"yyhello?"[2:7]
///   inspect(
///     left.range_equal(right, start=0, other_start=0, len=5),
///     content="true",
///   )
/// }
/// ```
pub fn BytesView::range_equal(
  self : BytesView,
  start~ : Int32,
  other : BytesView,
  other_start~ : Int32,
  len~ : Int32,
) -> Bool {
  let self_len = self.length()
  let other_len = other.length()
  // Validate view-relative ranges before adding the backing bytes offsets.
  guard len >= 0 &&
    start >= 0 &&
    start <= self_len &&
    other_start >= 0 &&
    other_start <= other_len &&
    len <= self_len - start &&
    len <= other_len - other_start else {
    abort("BytesView::range_equal: invalid range")
  }
  self
  .bytes()
  .unsafe_range_equal(
    other.bytes(),
    start=self.start() + start,
    other_start=other.start() + other_start,
    len~,
  )
}

///|
/// Retrieves the underlying `Bytes` from a `View`.
pub fn BytesView::data(self : BytesView) -> Bytes {
  self.bytes()
}

///|
/// Retrieves the start index of the view.
pub fn BytesView::start_offset(self : BytesView) -> Int32 {
  self.start()
}

///|
/// Return a `Bytes` value containing exactly this view's range.
///
/// If the view spans the full underlying bytes, this returns the original value
/// without copying; otherwise it allocates and copies.
///
/// Example:
///
/// ```mbt check
/// test {
///   let b = b"hello"
///   inspect(b[1:4].to_owned().length(), content="3")
/// }
/// ```
#alias(to_bytes, deprecated="Use `to_owned` to allocate an owned `Bytes` from a `BytesView`")
pub fn BytesView::to_owned(self : BytesView) -> Bytes {
  if self.length() == self.bytes().length() {
    // If the view covers the entire bytes, return the original bytes to avoid copying
    return self.bytes()
  }
  // SAFETY: the copy below fills all `self.length()` bytes.
  let bytes = FixedArray::unsafe_make_uninit_bytes(self.length())
  bytes.blit_from_bytes(0, self.bytes(), self.start_offset(), self.length())
  unsafe_to_bytes(bytes)
}
