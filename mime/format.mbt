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
fn write_percent_byte(buf : StringBuilder, b : Int32) -> Unit {
  buf.write_char('%')
  buf.write_char(upper_hex_char((b >> 4) & 0xF))
  buf.write_char(upper_hex_char(b & 0xF))
}

///|
/// Writes `value` percent-encoded as UTF-8 per RFC 2231 section 7.
fn write_rfc2231_encoded(buf : StringBuilder, value : String) -> Unit {
  let len = value.length()
  let mut i = 0
  let mut literal_start = 0
  while i < len {
    let cu = value.unsafe_get(i)
    if cu < 0x80 {
      if is_attr_char(cu) {
        i += 1
        continue
      }
      if i > literal_start {
        buf.write_view(value.unsafe_view(start=literal_start, end=i))
      }
      write_percent_byte(buf, cu.to_int())
      i += 1
      literal_start = i
    } else {
      if i > literal_start {
        buf.write_view(value.unsafe_view(start=literal_start, end=i))
      }
      if cu < 0x800 {
        let c = cu.to_int()
        write_percent_byte(buf, 0xC0 | (c >> 6))
        write_percent_byte(buf, 0x80 | (c & 0x3F))
        i += 1
      } else if cu.is_leading_surrogate() &&
        i + 1 < len &&
        value.unsafe_get(i + 1).is_trailing_surrogate() {
        let lo = value.unsafe_get(i + 1)
        let cp = 0x10000 +
          ((cu.to_int() - 0xD800) << 10) +
          (lo.to_int() - 0xDC00)
        write_percent_byte(buf, 0xF0 | (cp >> 18))
        write_percent_byte(buf, 0x80 | ((cp >> 12) & 0x3F))
        write_percent_byte(buf, 0x80 | ((cp >> 6) & 0x3F))
        write_percent_byte(buf, 0x80 | (cp & 0x3F))
        i += 2
      } else {
        // Match the UTF-8 encoder: replace unpaired surrogates with U+FFFD.
        let c = if cu.is_leading_surrogate() || cu.is_trailing_surrogate() {
          0xFFFD
        } else {
          cu.to_int()
        }
        write_percent_byte(buf, 0xE0 | (c >> 12))
        write_percent_byte(buf, 0x80 | ((c >> 6) & 0x3F))
        write_percent_byte(buf, 0x80 | (c & 0x3F))
        i += 1
      }
      literal_start = i
    }
  }
  if literal_start < len {
    buf.write_view(value.unsafe_view(start=literal_start, end=len))
  }
}

///|
/// Writes `value` as an RFC 2045 quoted-string, escaping `"` and `\`.
fn write_quoted_string(buf : StringBuilder, value : String) -> Unit {
  buf.write_char('"')
  let len = value.length()
  let mut start = 0
  for i in 0..<len {
    let cu = value.unsafe_get(i)
    if cu == '"' || cu == '\\' {
      if i > start {
        buf.write_view(value.unsafe_view(start~, end=i))
      }
      buf.write_char('\\')
      start = i
    }
  }
  if start < len {
    buf.write_view(value.unsafe_view(start~, end=len))
  }
  buf.write_char('"')
}

///|
/// Serializes media type `t` and optional parameters `params` conforming to
/// RFC 2045, RFC 2231, and RFC 2616, matching Go's `mime.FormatMediaType`
/// semantics.
///
/// The media type and parameter names are written in lowercase, with
/// parameters sorted lexicographically by key. Parameter values are emitted as
/// bare tokens when valid, quoted-strings (escaping `"` and `\`) when ASCII
/// printable or tab (`'\t'`), or RFC 2231 `key*=utf-8''...` percent-encoded
/// values when containing non-ASCII characters or control characters other
/// than `'\t'`. A tab stays literal in a quoted-string and is emitted as `%09`
/// when another character in the same value triggers RFC 2231 encoding.
///
/// Raises `MimeError` if `t` is not a valid `type` or `type/subtype` token, or
/// if any parameter name in `params` is not a valid RFC 2045 token (unlike
/// Go's `mime.FormatMediaType`, which returns `""`).
pub fn format_media_type(
  t : StringView,
  params? : Map[String, String],
) -> String raise MimeError {
  let tlen = t.length()
  let mut slash = -1
  for i in 0..<tlen {
    if t.unsafe_get(i) == '/' {
      slash = i
      break
    }
  }
  if slash < 0 {
    if !is_token(t) {
      raise InvalidMediaType
    }
  } else {
    let major = t.unsafe_view(start=0, end=slash)
    let sub = t.unsafe_view(start=slash + 1, end=tlen)
    if !is_token(major) || !is_token(sub) {
      raise InvalidMediaType
    }
  }

  guard params is Some(params) && !params.is_empty() else {
    return ascii_lower_view(t)
  }

  let keys : Array[String] = Array(capacity=params.length())
  for k, _ in params {
    if !is_token(k) {
      raise InvalidParamName
    }
    keys.push(k)
  }
  if keys.length() > 1 {
    keys.sort_by(fn(a, b) { a.lexical_compare(b) })
  }

  let buf = StringBuilder(capacity=tlen + keys.length() * 24)
  write_ascii_lower(buf, t)
  for attribute in keys {
    let value = params[attribute]
    buf <+ "; "
    write_ascii_lower(buf, attribute)
    if needs_encoding(value) {
      buf <+ "*=utf-8''"
      write_rfc2231_encoded(buf, value)
    } else if is_token(value) {
      buf.write_char('=')
      buf.write_string(value)
    } else {
      buf.write_char('=')
      write_quoted_string(buf, value)
    }
  }
  buf.to_string()
}
