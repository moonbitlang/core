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
fn write_pct_escape(builder : StringBuilder, byte : Int32) -> Unit {
  builder.write_char('%')
  builder.write_char(HEX_UPPER[(byte >> 4) & 0x0F].to_char())
  builder.write_char(HEX_UPPER[byte & 0x0F].to_char())
}

///|
fn write_query_component(builder : StringBuilder, text : StringView) -> Unit {
  let len = text.length()
  let mut i = 0
  let mut literal_start = 0
  while i < len {
    let unit = text.unsafe_get(i).to_int()
    if unit < 0x80 {
      if is_unreserved(unit) {
        i += 1
        continue
      }
      builder.write_view(text.unsafe_view(start=literal_start, end=i))
      if unit == ' ' {
        builder.write_char('+')
      } else {
        write_pct_escape(builder, unit)
      }
      i += 1
    } else {
      builder.write_view(text.unsafe_view(start=literal_start, end=i))
      if unit < 0x800 {
        write_pct_escape(builder, 0xC0 | (unit >> 6))
        write_pct_escape(builder, 0x80 | (unit & 0x3F))
        i += 1
      } else if unit.is_leading_surrogate() &&
        i + 1 < len &&
        text.unsafe_get(i + 1).is_trailing_surrogate() {
        let low = text.unsafe_get(i + 1).to_int()
        let cp = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
        write_pct_escape(builder, 0xF0 | (cp >> 18))
        write_pct_escape(builder, 0x80 | ((cp >> 12) & 0x3F))
        write_pct_escape(builder, 0x80 | ((cp >> 6) & 0x3F))
        write_pct_escape(builder, 0x80 | (cp & 0x3F))
        i += 2
      } else {
        let scalar = if unit.is_leading_surrogate() ||
          unit.is_trailing_surrogate() {
          0xFFFD
        } else {
          unit
        }
        write_pct_escape(builder, 0xE0 | (scalar >> 12))
        write_pct_escape(builder, 0x80 | ((scalar >> 6) & 0x3F))
        write_pct_escape(builder, 0x80 | (scalar & 0x3F))
        i += 1
      }
    }
    literal_start = i
  }
  builder.write_view(text.unsafe_view(start=literal_start, end=len))
}

///|
/// Encodes a string as an `application/x-www-form-urlencoded` query component.
///
/// Unreserved RFC 3986 characters (`A-Z a-z 0-9 - . _ ~`) are kept literally,
/// ASCII space (`' '`) is encoded as `'+'`, and all other UTF-8 bytes are
/// percent-encoded as uppercase `%XX`. Unpaired UTF-16 surrogates are encoded
/// as U+FFFD (`%EF%BF%BD`).
///
/// For strict RFC 3986 component encoding where spaces become `%20`, use
/// `@encoding/percent.encode`.
pub fn encode_query_component(text : StringView) -> String {
  let builder = StringBuilder(capacity=text.length())
  write_query_component(builder, text)
  builder.to_string()
}

///|
/// Decodes an `application/x-www-form-urlencoded` query component back to text.
///
/// `'+'` is decoded to `' '`, and each maximal run of `%XX` escapes is decoded
/// strictly as UTF-8. Raises `Malformed` if a `'%'` is not followed by two
/// hexadecimal digits or if an escaped byte sequence is not valid UTF-8.
///
/// For strict RFC 3986 percent-decoding where `'+'` stays `'+'`, use
/// `@encoding/percent.decode`.
pub fn decode_query_component(text : StringView) -> String raise Malformed {
  let len = text.length()
  let mut i = 0
  let mut literal_start = 0
  let mut builder : StringBuilder? = None
  let mut bytes_opt : @buffer.Buffer? = None
  while i < len {
    let cu = text.unsafe_get(i)
    if cu != '%' && cu != '+' {
      i += 1
      continue
    }
    let b = match builder {
      Some(existing) => existing
      None => {
        let created = StringBuilder(capacity=len)
        builder = Some(created)
        created
      }
    }
    if i > literal_start {
      b.write_view(text.unsafe_view(start=literal_start, end=i))
    }
    if cu == '+' {
      b.write_char(' ')
      i += 1
    } else {
      let bytes = match bytes_opt {
        Some(existing) => {
          existing.reset()
          existing
        }
        None => {
          let created = @buffer.Buffer()
          bytes_opt = Some(created)
          created
        }
      }
      while i < len && text.unsafe_get(i) == '%' {
        let decoded_byte = read_pct_byte(text, i, len)
        bytes.write_byte(decoded_byte.to_byte())
        i += 3
      }
      let decoded = @utf8.decode(bytes.contents()) catch {
        _ => raise InvalidUtf8
      }
      b.write_string(decoded)
    }
    literal_start = i
  }
  match builder {
    None => text.to_owned()
    Some(b) => {
      if literal_start < len {
        b.write_view(text.unsafe_view(start=literal_start, end=len))
      }
      b.to_string()
    }
  }
}

///|
/// Decodes an `application/x-www-form-urlencoded` query string into an ordered
/// array of `(key, value)` pairs.
///
/// Parameters are separated by `'&'`. Empty segments are skipped, and a
/// segment without `'='` decodes as `(key, "")`. Unencoded `';'` separators
/// are rejected with `Malformed` (following Go's `url.ParseQuery`), and invalid
/// percent-escapes or invalid escaped UTF-8 raise `Malformed`.
///
/// Unlike Go's `url.ParseQuery`, this function raises on the first error rather
/// than returning partial results, and preserves original parameter order and
/// duplicate keys.
pub fn decode_query(
  query : StringView,
) -> Array[(String, String)] raise Malformed {
  let result : Array[(String, String)] = []
  let len = query.length()
  let mut start = 0
  while start < len {
    let mut end = start
    while end < len && query.unsafe_get(end) != '&' {
      end += 1
    }
    if end > start {
      let segment = query.unsafe_view(start~, end~)
      if index_of_char(segment, ';') >= 0 {
        raise InvalidQuerySemicolon
      }
      match index_of_char(segment, '=') {
        -1 => {
          let k = decode_query_component(segment)
          result.push((k, ""))
        }
        eq_idx => {
          let k = decode_query_component(
            segment.unsafe_view(start=0, end=eq_idx),
          )
          let v = decode_query_component(
            segment.unsafe_view(start=eq_idx + 1, end=segment.length()),
          )
          result.push((k, v))
        }
      }
    }
    start = end + 1
  }
  result
}

///|
/// Encodes `(key, value)` pairs into an `application/x-www-form-urlencoded`
/// query string (`"k1=v1&k2=v2"`), preserving the input order.
pub fn encode_query(params : ArrayView[(String, String)]) -> String {
  if params.length() == 0 {
    return ""
  }
  let buf = StringBuilder()
  for i, pair in params {
    if i > 0 {
      buf.write_char('&')
    }
    write_query_component(buf, pair.0)
    buf.write_char('=')
    write_query_component(buf, pair.1)
  }
  buf.to_string()
}
