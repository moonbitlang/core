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
/// Error type for malformed percent-encoded input.
///
/// Raised when a `%` is not followed by two hexadecimal digits, or a run of
/// escaped bytes is not valid UTF-8.
#visibility(change_to="abstract")
#derive(@debug.Debug)
pub suberror Malformed {
  Malformed(StringView)
}

///|
pub impl Show for Malformed with fn output(_self, logger) {
  logger <+ "encoding/percent: malformed percent-encoded input"
}

///|
/// Precomputed ASCII hex lookup table (`0..=15` for hex digits, `0xFF` otherwise).
let hex_table : Bytes = Bytes::makei(128, c => {
  match c {
    '0'..<='9' => (c - '0').to_byte()
    'A'..<='F' => (c - 'A' + 10).to_byte()
    'a'..<='f' => (c - 'a' + 10).to_byte()
    _ => b'\xFF'
  }
})

///|
/// Converts an ASCII hexadecimal digit to `0..=15`, or `-1` if not hex.
fn hex_digit(code_unit : UInt16) -> Int32 {
  let c = code_unit.to_int()
  if c < 128 {
    let v = hex_table[c].to_int()
    if v != 0xFF {
      return v
    }
  }
  -1
}

///|
/// Reads two hexadecimal digits at `s[i]` and `s[i + 1]`, returning `0..=255`
/// or `-1` if truncated or not valid hex.
fn read_hex_byte(s : StringView, i : Int32, len : Int32) -> Int32 {
  if i + 1 >= len {
    return -1
  }
  let hi = hex_digit(s[i])
  let lo = hex_digit(s[i + 1])
  if hi < 0 || lo < 0 {
    return -1
  }
  (hi << 4) | lo
}

///|
/// Reads a UTF-8 continuation escape `%XX` (`0x80..=0xBF`) starting at `s[i]`
/// (where `s[i]` must be `'%'`), returning `0..=63` or `-1` if invalid.
fn read_utf8_cont(s : StringView, i : Int32, len : Int32) -> Int32 {
  if i + 2 >= len || s[i] != '%' {
    return -1
  }
  let b = read_hex_byte(s, i + 1, len)
  if (b & 0xC0) != 0x80 {
    return -1
  }
  b & 0x3F
}

///|
/// Decodes a maximal run of consecutive `%XX` escapes starting right after the
/// leading `%` (`after_pct[0..2]` is the first pair of hex digits) directly
/// into `builder` in a single pass with zero intermediate byte-buffer
/// allocation on valid UTF-8.
///
/// Returns the number of code units consumed from `after_pct`, or `-1` if
/// `lossy` is false and an escaped UTF-8 sequence is invalid.
/// Precondition: `first_byte == read_hex_byte(after_pct, 0, len) >= 0`.
fn decode_escape_run_into(
  builder : StringBuilder,
  after_pct : StringView,
  first_byte : Int32,
  lossy~ : Bool,
) -> Int32 {
  let len = after_pct.length()
  for i = 0, b0 = first_byte {
    let next_i = match b0 {
      0..<0x80 => {
        builder.write_char(b0.to_byte().to_char())
        i + 2
      }
      0xC2..<=0xDF => {
        let c1 = read_utf8_cont(after_pct, i + 2, len)
        if c1 < 0 {
          return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
        }
        let cp = ((b0 & 0x1F) << 6) | c1
        builder.write_char(cp.to_char().unwrap())
        i + 5
      }
      0xE0..<=0xEF => {
        let c1 = read_utf8_cont(after_pct, i + 2, len)
        let c2 = if c1 >= 0 {
          read_utf8_cont(after_pct, i + 5, len)
        } else {
          -1
        }
        if c2 < 0 {
          return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
        }
        let cp = ((b0 & 0x0F) << 12) | (c1 << 6) | c2
        if cp < 0x800 || (cp >= 0xD800 && cp <= 0xDFFF) {
          return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
        }
        builder.write_char(cp.to_char().unwrap())
        i + 8
      }
      0xF0..<=0xF4 => {
        let c1 = read_utf8_cont(after_pct, i + 2, len)
        let c2 = if c1 >= 0 {
          read_utf8_cont(after_pct, i + 5, len)
        } else {
          -1
        }
        let c3 = if c2 >= 0 {
          read_utf8_cont(after_pct, i + 8, len)
        } else {
          -1
        }
        if c3 < 0 {
          return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
        }
        let cp = ((b0 & 0x07) << 18) | (c1 << 12) | (c2 << 6) | c3
        if cp < 0x10000 || cp > 0x10FFFF {
          return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
        }
        builder.write_char(cp.to_char().unwrap())
        i + 11
      }
      _ => return decode_invalid_utf8_run(builder, after_pct, i, b0, lossy~)
    }
    if next_i >= len || after_pct[next_i] != '%' {
      return next_i
    }
    let next_b = read_hex_byte(after_pct, next_i + 1, len)
    if next_b < 0 {
      return next_i
    }
    continue next_i + 1, next_b
  }
}

///|
/// Cold fallback when an escaped UTF-8 sequence is invalid: returns `-1` in
/// strict mode, or collects the remaining contiguous `%XX` bytes of the run and
/// decodes them with `@utf8.decode_lossy` to match WHATWG maximal-subpart
/// replacement semantics.
fn decode_invalid_utf8_run(
  builder : StringBuilder,
  after_pct : StringView,
  start : Int32,
  first_byte : Int32,
  lossy~ : Bool,
) -> Int32 {
  guard lossy else { return -1 }
  let len = after_pct.length()
  let buf = @buffer.Buffer(capacity=16)
  buf.write_byte(first_byte.to_byte())
  let mut i = start + 2
  while i < len && after_pct[i] == '%' {
    let b = read_hex_byte(after_pct, i + 1, len)
    if b < 0 {
      break
    }
    buf.write_byte(b.to_byte())
    i += 3
  }
  builder.write_string(@utf8.decode_lossy(buf.contents()))
  i
}

///|
/// Decodes a percent-encoded URI component back to text.
///
/// Every `%XX` escape (hexadecimal digits in either case) is decoded to one
/// byte, and each maximal run of consecutive escapes is decoded as UTF-8.
/// Everything else, including unescaped non-ASCII characters, is copied
/// through unchanged: a `+` stays a `+`, and a byte order mark is kept.
/// Escapes are decoded exactly once, so `%2520` decodes to `%20`.
///
/// Raises `Malformed` if a `%` is not followed by two hexadecimal digits or
/// if a run of escaped bytes is not valid UTF-8 (truncated or overlong
/// sequences, encoded surrogates, and code points above U+10FFFF). This is
/// the input that makes JavaScript's `decodeURIComponent` throw.
pub fn decode(text : StringView) -> String raise Malformed {
  match decode_impl(text, lossy=false) {
    Some(decoded) => decoded
    None => raise Malformed(text)
  }
}

///|
/// Decodes a percent-encoded URI component, repairing malformed input
/// instead of raising.
///
/// A `%` that is not followed by two hexadecimal digits is kept as a literal
/// `%` and decoding resumes at the next character, so `%2%41` decodes to
/// `%2A`. A run of escaped bytes that is not valid UTF-8 is decoded like
/// `@utf8.decode_lossy`, with each malformed subsequence replaced by U+FFFD.
/// Whenever `decode` succeeds, `decode_lossy` returns the same string.
pub fn decode_lossy(text : StringView) -> String {
  // The implementation only reports failure in strict mode.
  decode_impl(text, lossy=true).unwrap()
}

///|
/// Shared scanner for `decode` and `decode_lossy`. Returns `None` when
/// `lossy` is false and the input is malformed; with `lossy` set it always
/// returns `Some`.
fn decode_impl(text : StringView, lossy~ : Bool) -> String? {
  // Fast path: when there is no `%` anywhere, return the text directly
  // without allocating a builder (and zero-alloc when `text` spans the whole
  // underlying string).
  let (first_lit, first_after_pct) = lexmatch text {
    (re"%", before=lit, after=after_pct) => (lit, after_pct)
    _ => return Some(text.to_owned())
  }
  let builder = StringBuilder(capacity=text.length())
  for lit = first_lit, after_pct = first_after_pct {
    builder.write_view(lit)
    let len = after_pct.length()
    let b0 = read_hex_byte(after_pct, 0, len)
    let next_rest = if b0 >= 0 {
      let consumed = decode_escape_run_into(builder, after_pct, b0, lossy~)
      if consumed < 0 {
        return None
      }
      if consumed == len {
        break
      }
      after_pct[consumed:]
    } else {
      guard lossy else { return None }
      builder.write_char('%')
      after_pct
    }
    lexmatch next_rest {
      (re"%", before=next_lit, after=next_after) =>
        continue next_lit, next_after
      _ => {
        builder.write_view(next_rest)
        break
      }
    }
  }
  Some(builder.to_string())
}

///|
/// Decodes a percent-encoded URI component back to raw bytes.
///
/// The input view must contain well-formed UTF-16. Each `%XX` escape contributes
/// one byte. Literal characters between escapes are encoded as UTF-8.
/// Any byte sequence round-trips through `encode_bytes`.
///
/// Raises `Malformed` if a `%` is not followed by two hexadecimal digits.
pub fn decode_to_bytes(text : StringView) -> Bytes raise Malformed {
  let buffer = @buffer.Buffer(capacity=text.length())
  for rest = text {
    lexmatch rest {
      (re"%", before=lit, after=after_pct) => {
        if !lit.is_empty() {
          write_literal_utf8(buffer, lit)
        }
        let len = after_pct.length()
        let first = read_hex_byte(after_pct, 0, len)
        if first < 0 {
          raise Malformed(text)
        }
        buffer.write_byte(first.to_byte())
        let mut i = 2
        while i < len && after_pct[i] == '%' {
          let b = read_hex_byte(after_pct, i + 1, len)
          if b < 0 {
            raise Malformed(text)
          }
          buffer.write_byte(b.to_byte())
          i += 3
        }
        if i == len {
          break
        }
        continue after_pct[i:]
      }
      _ => {
        if !rest.is_empty() {
          write_literal_utf8(buffer, rest)
        }
        break
      }
    }
  }
  buffer.to_bytes()
}

///|
/// Writes a span of literal characters as UTF-8. An unpaired surrogate code
/// unit is written as U+FFFD (0xEF 0xBF 0xBD), matching `encode`.
fn write_literal_utf8(buffer : @buffer.Buffer, text : StringView) -> Unit {
  for ch in text {
    let unit = ch.to_int()
    if unit < 0x80 {
      buffer.write_byte(unit.to_byte())
    } else if unit < 0x800 {
      buffer.write_byte((0xC0 | (unit >> 6)).to_byte())
      buffer.write_byte((0x80 | (unit & 0x3F)).to_byte())
    } else if unit < 0x10000 {
      // Either a BMP scalar value or an unpaired surrogate, which is
      // replaced by U+FFFD (0xEF 0xBF 0xBD) like `encode` does.
      let scalar = if unit.is_leading_surrogate() ||
        unit.is_trailing_surrogate() {
        0xFFFD
      } else {
        unit
      }
      buffer.write_byte((0xE0 | (scalar >> 12)).to_byte())
      buffer.write_byte((0x80 | ((scalar >> 6) & 0x3F)).to_byte())
      buffer.write_byte((0x80 | (scalar & 0x3F)).to_byte())
    } else {
      buffer.write_byte((0xF0 | (unit >> 18)).to_byte())
      buffer.write_byte((0x80 | ((unit >> 12) & 0x3F)).to_byte())
      buffer.write_byte((0x80 | ((unit >> 6) & 0x3F)).to_byte())
      buffer.write_byte((0x80 | (unit & 0x3F)).to_byte())
    }
  }
}
