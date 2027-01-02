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
/// Errors raised when constructing a `CString`.
#derive(Eq, @debug.Debug)
pub suberror CStringError {
  /// Input contains an interior NUL byte (`0x00`) at the given 0-based byte
  /// offset.
  ///
  /// For `CString::from_bytes`, the offset is relative to the start of the
  /// input `BytesView`. For `CString::from_string`, the offset is the UTF-8
  /// byte offset of the first `U+0000` code unit in the encoded string.
  InteriorNul(Int32)
  /// Input `StringView` contains an unpaired UTF-16 leading (`0xD800..=0xDBFF`)
  /// or trailing (`0xDC00..=0xDFFF`) surrogate at the given 0-based UTF-16
  /// code-unit index relative to the start of the input `StringView`.
  InvalidUtf16(Int32)
}

///|
pub impl Show for CStringError with fn output(self, logger) {
  match self {
    InteriorNul(index) =>
      logger.write_string("interior NUL byte at index \{index}")
    InvalidUtf16(index) =>
      logger.write_string("unpaired UTF-16 surrogate at code unit \{index}")
  }
}

///|
let empty_bytes : Bytes = b"\x00"

///|
/// An owned, immutable, NUL-terminated byte sequence for C FFI.
///
/// Every `CString` maintains two invariants:
///
/// - Its backing `Bytes` ends with a single trailing `0x00` byte (an empty
///   `CString` stores `b"\x00"`).
/// - Its payload contains no interior `0x00` bytes.
///
/// A `CString` can store arbitrary non-NUL bytes, including non-UTF-8
/// sequences such as POSIX paths.
#derive(Eq, Compare, Hash)
#valtype
struct CString {
  bytes : Bytes
}

///|
pub impl @debug.Debug for CString with fn to_repr(self) {
  @debug.Repr::opaque_(
    "CString",
    @debug.Repr::literal(self.as_bytes().to_string()),
  )
}

///|
/// Constructs an owned `CString` from a raw byte slice, appending a trailing
/// NUL byte (`0x00`).
///
/// Arbitrary non-NUL bytes (including non-UTF-8 byte sequences) are preserved
/// losslessly. Raises `CStringError::InteriorNul(index)` with the 0-based byte
/// offset relative to `bytes` if any byte in `bytes` is `0x00`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let cs = @cstring.CString::from_bytes(b"hello")
///   inspect(cs.as_bytes_with_nul(), content="b\"hello\\x00\"")
/// }
/// ```
pub fn CString::from_bytes(bytes : BytesView) -> CString raise CStringError {
  let len = bytes.length()
  if len == 0 {
    return { bytes: empty_bytes, }
  }
  let data = bytes.data()
  let start = bytes.start_offset()
  for i in 0..<len {
    if data.unsafe_get(start + i) == b'\x00' {
      raise InteriorNul(i)
    }
  }
  let buf = FixedArray::make(len + 1, b'\x00')
  buf.blit_from_bytesview(0, bytes)
  { bytes: buf.unsafe_reinterpret_as_bytes(), }
}

///|
/// Constructs an owned `CString` by strictly encoding a UTF-16 `StringView`
/// into UTF-8 and appending a trailing NUL byte (`0x00`).
///
/// Raises `CStringError::InteriorNul(byte_offset)` with the UTF-8 byte offset
/// if `str` contains `U+0000`, or `CStringError::InvalidUtf16(code_unit_index)`
/// with the 0-based UTF-16 code-unit index relative to `str` if `str` contains
/// an unpaired leading or trailing surrogate. Validation is identical across
/// all compilation targets.
///
/// Example:
///
/// ```mbt check
/// test {
///   let cs = @cstring.CString::from_string("hello")
///   inspect(cs.as_bytes_with_nul(), content="b\"hello\\x00\"")
/// }
/// ```
pub fn CString::from_string(str : StringView) -> CString raise CStringError {
  let len = str.length()
  if len == 0 {
    return { bytes: empty_bytes, }
  }
  let src = str.data()
  let start = str.start_offset()
  let end = start + len
  let utf8_len = for index = start, written = 0; index < end; {
    let unit = src.unsafe_get(index)
    let code = unit.to_int()
    if code == 0 {
      raise InteriorNul(written)
    } else if code < 0x80 {
      continue index + 1, written + 1
    } else if code < 0x800 {
      continue index + 1, written + 2
    } else if unit.is_leading_surrogate() {
      if index + 1 < end && src.unsafe_get(index + 1).is_trailing_surrogate() {
        continue index + 2, written + 4
      } else {
        raise InvalidUtf16(index - start)
      }
    } else if unit.is_trailing_surrogate() {
      raise InvalidUtf16(index - start)
    } else {
      continue index + 1, written + 3
    }
  } nobreak {
    written
  }
  let buf = FixedArray::make(utf8_len + 1, b'\x00')
  for index = start, written = 0; index < end; {
    let unit = src.unsafe_get(index)
    let code = unit.to_int()
    if code < 0x80 {
      buf.unsafe_set(written, code.to_byte())
      continue index + 1, written + 1
    } else if code < 0x800 {
      buf.unsafe_set(written, (0xC0 | (code >> 6)).to_byte())
      buf.unsafe_set(written + 1, (0x80 | (code & 0x3F)).to_byte())
      continue index + 1, written + 2
    } else if unit.is_leading_surrogate() {
      let trail = src.unsafe_get(index + 1).to_int()
      let scalar = ((code - 0xD800) << 10) + (trail - 0xDC00) + 0x10000
      buf.unsafe_set(written, (0xF0 | (scalar >> 18)).to_byte())
      buf.unsafe_set(written + 1, (0x80 | ((scalar >> 12) & 0x3F)).to_byte())
      buf.unsafe_set(written + 2, (0x80 | ((scalar >> 6) & 0x3F)).to_byte())
      buf.unsafe_set(written + 3, (0x80 | (scalar & 0x3F)).to_byte())
      continue index + 2, written + 4
    } else {
      buf.unsafe_set(written, (0xE0 | (code >> 12)).to_byte())
      buf.unsafe_set(written + 1, (0x80 | ((code >> 6) & 0x3F)).to_byte())
      buf.unsafe_set(written + 2, (0x80 | (code & 0x3F)).to_byte())
      continue index + 1, written + 3
    }
  }
  { bytes: buf.unsafe_reinterpret_as_bytes(), }
}

///|
/// Returns the underlying immutable, NUL-terminated `Bytes` without copying.
///
/// The returned `Bytes` always has length `self.length() + 1`, ends with
/// `b'\x00'`, and contains no interior `b'\x00'` bytes. It can be passed
/// directly to `#borrow` native C FFI declarations expecting `const char *`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let cs = @cstring.CString::from_string("abc")
///   inspect(cs.as_bytes_with_nul(), content="b\"abc\\x00\"")
/// }
/// ```
pub fn CString::as_bytes_with_nul(self : CString) -> Bytes {
  self.bytes
}

///|
/// Returns a view of the non-NUL payload bytes (excluding the trailing `0x00`).
///
/// Example:
///
/// ```mbt check
/// test {
///   let cs = @cstring.CString::from_string("abc")
///   inspect(cs.as_bytes(), content="b\"abc\"")
/// }
/// ```
pub fn CString::as_bytes(self : CString) -> BytesView {
  self.bytes[:self.bytes.length() - 1]
}

///|
/// Returns the byte length of the payload, excluding the trailing NUL byte.
///
/// Example:
///
/// ```mbt check
/// test {
///   let cs = @cstring.CString::from_string("abc")
///   inspect(cs.length(), content="3")
/// }
/// ```
pub fn CString::length(self : CString) -> Int32 {
  self.bytes.length() - 1
}

///|
/// Returns `true` if the payload is empty (i.e. only the trailing NUL byte is
/// stored).
///
/// Example:
///
/// ```mbt check
/// test {
///   let empty = @cstring.CString::from_string("")
///   inspect(empty.is_empty(), content="true")
/// }
/// ```
pub fn CString::is_empty(self : CString) -> Bool {
  self.bytes.length() == 1
}
