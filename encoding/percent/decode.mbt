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
/// Converts an ASCII hexadecimal digit (validated by `re"[0-9A-Fa-f]"`) to its
/// numeric value `0..=15`.
fn hex_value(code_unit : UInt16) -> Int32 {
  let c = code_unit.to_int()
  if c <= '9' {
    c - '0'
  } else if c <= 'F' {
    c - 'A' + 10
  } else {
    c - 'a' + 10
  }
}

///|
/// Parses the two hexadecimal digits at `offset` and `offset + 1` of a matched
/// escape run into a single byte.
fn parse_hex_at(run : StringView, offset : Int32) -> Byte {
  ((hex_value(run[offset]) << 4) | hex_value(run[offset + 1])).to_byte()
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
/// Decodes an escaped byte buffer as UTF-8, honoring `lossy`.
fn decode_utf8_bytes(bytes : Bytes, lossy~ : Bool) -> String? {
  if lossy {
    Some(@utf8.decode_lossy(bytes))
  } else {
    try @utf8.decode(bytes) catch {
      _ => None
    } noraise {
      decoded => Some(decoded)
    }
  }
}

///|
/// Decodes a non-empty run of consecutive `%XX` escapes (starting right after
/// the leading `%`, matched by `re"^[0-9A-Fa-f]{2}(?:%[0-9A-Fa-f]{2})*"`) into
/// `builder`. Leading ASCII escapes are written directly without allocating a
/// byte buffer; once a byte >= 0x80 appears, the remaining bytes of the run
/// are decoded together as UTF-8. Returns `false` if `lossy` is false and the
/// escaped bytes are not valid UTF-8.
fn decode_escape_run(
  builder : StringBuilder,
  run : StringView,
  lossy~ : Bool,
) -> Bool {
  let len = run.length()
  for i = 0; i < len; i = i + 3 {
    let byte = parse_hex_at(run, i)
    if byte < 0x80 {
      builder.write_char(byte.to_char())
    } else {
      let escaped = Bytes::makei((len - i + 1) / 3, fn(k) {
        parse_hex_at(run, i + k * 3)
      })
      guard decode_utf8_bytes(escaped, lossy~) is Some(decoded) else {
        return false
      }
      builder.write_string(decoded)
      break
    }
  }
  true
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
  // Decode the first escape run before allocating a builder when possible:
  // if the entire input is a single run of `%XX` escapes (no surrounding
  // literals), return `@utf8.decode`'s result directly without a double scan.
  let (builder, first_tail) = lexmatch first_after_pct {
    (re"^[0-9A-Fa-f]{2}(?:%[0-9A-Fa-f]{2})*" as run, after=tail) => {
      if first_lit.is_empty() && tail.is_empty() {
        let escaped = Bytes::makei((run.length() + 1) / 3, fn(k) {
          parse_hex_at(run, k * 3)
        })
        return decode_utf8_bytes(escaped, lossy~)
      }
      // The output has at most `text.length()` UTF-16 code units.
      let builder = StringBuilder(capacity=text.length())
      builder.write_view(first_lit)
      guard decode_escape_run(builder, run, lossy~) else { return None }
      (builder, tail)
    }
    _ => {
      guard lossy else { return None }
      let builder = StringBuilder(capacity=text.length())
      builder.write_view(first_lit)
      builder.write_char('%')
      (builder, first_after_pct)
    }
  }
  for rest = first_tail {
    lexmatch rest {
      (re"%", before=lit, after=after_pct) => {
        builder.write_view(lit)
        let after_run = lexmatch after_pct {
          (re"^[0-9A-Fa-f]{2}(?:%[0-9A-Fa-f]{2})*" as run, after=tail) => {
            guard decode_escape_run(builder, run, lossy~) else { return None }
            tail
          }
          _ => {
            guard lossy else { return None }
            builder.write_char('%')
            after_pct
          }
        }
        continue after_run
      }
      _ => {
        builder.write_view(rest)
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
        lexmatch after_pct {
          (re"^[0-9A-Fa-f]{2}(?:%[0-9A-Fa-f]{2})*" as run, after=tail) => {
            let len = run.length()
            for i = 0; i < len; i = i + 3 {
              buffer.write_byte(parse_hex_at(run, i))
            }
            continue tail
          }
          _ => raise Malformed(text)
        }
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
