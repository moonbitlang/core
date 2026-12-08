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
  for b in @utf8.encode(value) {
    let c = b.to_int()
    if is_attr_char(c.to_uint16()) {
      buf.write_char(b.to_char())
    } else {
      write_percent_byte(buf, c)
    }
  }
}

///|
/// Writes `value` as an RFC 2045 quoted-string, escaping `"` and `\`.
fn write_quoted_string(buf : StringBuilder, value : String) -> Unit {
  buf.write_char('"')
  let mut cur : StringView = value
  for ;; {
    lexmatch cur {
      (re"[\"\\]" as ch, before=lit, after=next) => {
        buf.write_view(lit)
        buf.write_char('\\')
        buf.write_char(ch)
        cur = next
      }
      _ => {
        buf.write_view(cur)
        break
      }
    }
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
  lexmatch t {
    re"^[!#-'*+\-.0-9A-Z^-~]+(?:/[!#-'*+\-.0-9A-Z^-~]+)?$" => ()
    _ => raise InvalidMediaType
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

  let buf = StringBuilder(capacity=t.length() + keys.length() * 24)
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
