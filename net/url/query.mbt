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
  builder.write_char(HEX_UPPER.unsafe_get((byte >> 4) & 0x0F).to_char())
  builder.write_char(HEX_UPPER.unsafe_get(byte & 0x0F).to_char())
}

///|
/// Writes `text` encoded as an `application/x-www-form-urlencoded` component
/// directly into `builder` (unreserved literal, `' '` → `'+'`, all other UTF-8
/// bytes `%XX`; unpaired UTF-16 surrogates become U+FFFD `%EF%BF%BD`).
fn write_query_component(builder : StringBuilder, text : StringView) -> Unit {
  let len = text.length()
  let mut i = 0
  let mut literal_start = 0
  while i < len {
    let unit = text.unsafe_get(i).to_int()
    if unit < 128 {
      if (ascii_class.unsafe_get(unit).to_int() & FLAG_UNRESERVED) != 0 {
        i += 1
        continue
      }
      if i > literal_start {
        builder.write_view(text.unsafe_view(start=literal_start, end=i))
      }
      if unit == ' ' {
        builder.write_char('+')
      } else {
        write_pct_escape(builder, unit)
      }
      i += 1
    } else {
      if i > literal_start {
        builder.write_view(text.unsafe_view(start=literal_start, end=i))
      }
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
  if literal_start < len {
    builder.write_view(text.unsafe_view(start=literal_start, end=len))
  }
}

///|
/// Decodes an `application/x-www-form-urlencoded` query component back to text
/// without intermediate byte buffers.
fn decode_query_component(text : StringView) -> String raise Malformed {
  let len = text.length()
  let mut i = 0
  let mut literal_start = 0
  let mut builder : StringBuilder? = None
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
      let b0 = read_pct_byte(text, i, len)
      if b0 < 0x80 {
        b.write_char(b0.unsafe_to_char())
        i += 3
      } else {
        let cp = read_pct_utf8_non_ascii(
          text,
          i,
          len,
          b0,
          invalid_utf8_err=false,
        )
        b.write_char(cp.unsafe_to_char())
        i += pct_utf8_len(b0)
      }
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
    let mut eq_idx = -1
    while end < len {
      let cu = query.unsafe_get(end)
      if cu == '&' {
        break
      }
      if cu == ';' {
        raise InvalidQuerySemicolon
      }
      if cu == '=' && eq_idx < 0 {
        eq_idx = end
      }
      end += 1
    }
    if end > start {
      if eq_idx < 0 {
        result.push(
          (decode_query_component(query.unsafe_view(start~, end~)), ""),
        )
      } else {
        let k = decode_query_component(query.unsafe_view(start~, end=eq_idx))
        let v = decode_query_component(
          query.unsafe_view(start=eq_idx + 1, end~),
        )
        result.push((k, v))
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
  let n = params.length()
  if n == 0 {
    return ""
  }
  let mut cap = n * 2 - 1
  for pair in params {
    cap += pair.0.length() + pair.1.length()
  }
  let buf = StringBuilder(capacity=cap)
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
