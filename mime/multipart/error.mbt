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
/// Error raised when parsing or writing a MIME multipart message fails.
#derive(@debug.Debug)
suberror MultipartError {
  MultipartError(String)
}

///|
pub impl Show for MultipartError with fn output(self, logger) {
  let MultipartError(msg) = self
  logger.write_string(msg)
}

///|
/// Maximum number of MIME header entries accepted per part (matches Go's
/// default `multipartmaxheaders`).
const MAX_MIME_HEADERS : Int32 = 10000

///|
/// Maximum estimated header memory per part in bytes (10 MiB, matches Go's
/// `maxMIMEHeaderSize`).
const MAX_MIME_HEADER_SIZE : Int32 = 10 << 20

///|
/// Default maximum number of parts accepted by `parse` (matches Go's default
/// `multipartmaxparts`).
const DEFAULT_MAX_PARTS : Int32 = 1000

///|
/// Estimated per-header map entry overhead in bytes (matches Go's
/// `net/textproto` header memory accounting).
const HEADER_ENTRY_OVERHEAD : Int32 = 200

///|
/// Reports whether `b` is an RFC 2046 section 5.1.1 `bcharsnospace` byte.
fn is_boundary_char_no_space(b : Byte) -> Bool {
  (b >= b'A' && b <= b'Z') ||
  (b >= b'a' && b <= b'z') ||
  (b >= b'0' && b <= b'9') ||
  (match b {
    b'\''
    | b'('
    | b')'
    | b'+'
    | b'_'
    | b','
    | b'-'
    | b'.'
    | b'/'
    | b':'
    | b'='
    | b'?' => true
    _ => false
  })
}

///|
/// Validates `boundary` according to RFC 2046 section 5.1.1 (`1..=70` ASCII
/// bytes from `bchars`, not ending in space) and returns its ASCII bytes.
fn validate_boundary(boundary : StringView) -> Bytes raise MultipartError {
  let len = boundary.length()
  if len < 1 || len > 70 {
    raise MultipartError("multipart: invalid boundary length")
  }
  let end = len - 1
  let out = FixedArray::make(len, b'\x00')
  for i in 0..<len {
    let cu = boundary.unsafe_get(i)
    if cu > 0x7F {
      raise MultipartError("multipart: invalid boundary character")
    }
    let b = cu.to_byte()
    if is_boundary_char_no_space(b) || (b == b' ' && i != end) {
      out[i] = b
    } else {
      raise MultipartError("multipart: invalid boundary character")
    }
  }
  Bytes::from_array(out)
}

///|
/// Reports whether `b` is a valid RFC 7230 / RFC 9110 header field-name token
/// byte (`tchar`).
fn is_valid_header_field_byte(b : Byte) -> Bool {
  (b >= b'0' && b <= b'9') ||
  (b >= b'a' && b <= b'z') ||
  (b >= b'A' && b <= b'Z') ||
  (match b {
    b'!'
    | b'#'
    | b'$'
    | b'%'
    | b'&'
    | b'\''
    | b'*'
    | b'+'
    | b'-'
    | b'.'
    | b'^'
    | b'_'
    | b'`'
    | b'|'
    | b'~' => true
    _ => false
  })
}

///|
/// Reports whether `b` is a valid MIME/HTTP header value byte (HTAB, SP, VCHAR
/// `0x21..=0x7E`, or obs-text `0x80..=0xFF`; rejects CR, LF, NUL, and all
/// other ASCII control characters).
fn is_valid_header_value_byte(b : Byte) -> Bool {
  b == b'\t' || (b >= 0x20 && b != 0x7F)
}

///|
/// Returns the canonical MIME header key for an ASCII `String` (first letter
/// and each letter immediately following `-` uppercased, remaining ASCII
/// letters lowercased). If `s` is empty or contains non-token bytes, returns
/// `s` unchanged so `write` can reject it.
fn canonical_header_key_string(s : String) -> String {
  let len = s.length()
  if len == 0 {
    return s
  }
  let mut upper = true
  let mut needs_change = false
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu > 0x7F || !is_valid_header_field_byte(cu.to_byte()) {
      return s
    }
    let b = cu.to_byte()
    if upper && b >= b'a' && b <= b'z' {
      needs_change = true
    } else if !upper && b >= b'A' && b <= b'Z' {
      needs_change = true
    }
    upper = b == b'-'
  }
  if !needs_change {
    return s
  }
  let buf = StringBuilder(capacity=len)
  let mut next_upper = true
  for i in 0..<len {
    let b = s.unsafe_get(i).to_byte()
    let c = if next_upper && b >= b'a' && b <= b'z' {
      (b.to_int() - 32).unsafe_to_char()
    } else if !next_upper && b >= b'A' && b <= b'Z' {
      (b.to_int() + 32).unsafe_to_char()
    } else {
      b.to_int().unsafe_to_char()
    }
    buf.write_char(c)
    next_upper = b == b'-'
  }
  buf.to_string()
}

///|
/// Checks whether `name` matches an ASCII literal case-insensitively.
fn ascii_equal_fold_bytes(name : BytesView, expected : Bytes) -> Bool {
  let len = name.length()
  if len != expected.length() {
    return false
  }
  for i in 0..<len {
    let a = name[i]
    let b = expected[i]
    if a != b {
      let al = if a >= b'A' && a <= b'Z' { a + 32 } else { a }
      let bl = if b >= b'A' && b <= b'Z' { b + 32 } else { b }
      if al != bl {
        return false
      }
    }
  }
  true
}

///|
/// Validates and canonicalizes a header field name from raw bytes.
/// Interns the most common multipart header names to avoid allocations.
fn canonical_header_key_bytes(name : BytesView) -> String raise MultipartError {
  let len = name.length()
  if len == 0 {
    raise MultipartError("multipart: malformed header: empty field name")
  }
  // Fast path for the most common multipart headers.
  match len {
    19 if ascii_equal_fold_bytes(name, b"Content-Disposition") =>
      return "Content-Disposition"
    12 if ascii_equal_fold_bytes(name, b"Content-Type") => return "Content-Type"
    25 if ascii_equal_fold_bytes(name, b"Content-Transfer-Encoding") =>
      return "Content-Transfer-Encoding"
    14 if ascii_equal_fold_bytes(name, b"Content-Length") =>
      return "Content-Length"
    10 if ascii_equal_fold_bytes(name, b"Content-Id") => return "Content-Id"
    _ => ()
  }
  let buf = StringBuilder(capacity=len)
  let mut upper = true
  for i in 0..<len {
    let b = name[i]
    if !is_valid_header_field_byte(b) {
      raise MultipartError("multipart: malformed header field name")
    }
    let out_b = if upper && b >= b'a' && b <= b'z' {
      b.to_int() - 32
    } else if !upper && b >= b'A' && b <= b'Z' {
      b.to_int() + 32
    } else {
      b.to_int()
    }
    buf.write_char(out_b.unsafe_to_char())
    upper = b == b'-'
  }
  buf.to_string()
}
