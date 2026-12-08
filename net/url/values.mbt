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
/// A map from query parameter names to ordered lists of values, used for
/// `application/x-www-form-urlencoded` query strings and form bodies.
///
/// Keys are case-sensitive. Values for a given key preserve insertion order,
/// while `Values::encode` sorts keys in UTF-8 bytewise (Unicode scalar value)
/// lexicographic order.
#derive(Eq, @debug.Debug)
struct Values {
  data : Map[String, Array[String]]
}

///|
/// Creates an empty `Values` map.
pub fn Values::Values() -> Values {
  { data: {}, }
}

///|
/// Maximum initial entry-count hint passed to `Map` by `parse_query` so inputs
/// with many empty `&` delimiters or repeated keys cannot trigger oversized
/// upfront allocations.
const MAX_INITIAL_QUERY_CAPACITY : Int32 = 64

///|
/// Parses an `application/x-www-form-urlencoded` query string (without the
/// leading `'?'`) into a `Values` map.
///
/// Pairs are separated by `'&'`. Empty segments are ignored. A pair without
/// `'='` is treated as a key with an empty value `""`. Raises `UrlError` on
/// the first invalid pair (unescaped `';'`, invalid `%XX` escape, or invalid
/// UTF-8 escape sequence). Unlike Go's `url.ParseQuery`, partial results are
/// not returned alongside an error, valid UTF-8 is required, and no arbitrary
/// parameter count cap is enforced.
pub fn parse_query(query : StringView) -> Values raise UrlError {
  let len = query.length()
  if len == 0 {
    return Values()
  }
  let mut amp_count = 0
  for i in 0..<len {
    if query.unsafe_get(i) == '&' {
      amp_count += 1
      if amp_count >= MAX_INITIAL_QUERY_CAPACITY - 1 {
        break
      }
    }
  }
  let values : Values = { data: Map([], capacity=amp_count + 1), }
  let mut start = 0
  while start < len {
    let mut end = start
    let mut eq_idx = -1
    while end < len {
      let c = query.unsafe_get(end)
      if c == '&' {
        break
      }
      if c == ';' {
        raise UrlError("invalid semicolon separator in query")
      }
      if c == '=' && eq_idx < 0 {
        eq_idx = end
      }
      end += 1
    }
    if end > start {
      let (key_raw, val_raw) = if eq_idx >= 0 {
        (
          query.unsafe_view(start~, end=eq_idx),
          query.unsafe_view(start=eq_idx + 1, end~),
        )
      } else {
        (query.unsafe_view(start~, end~), query.unsafe_view(start=end, end~))
      }
      let key = unescape_query_component(key_raw)
      let val = if val_raw.length() > 0 {
        unescape_query_component(val_raw)
      } else {
        ""
      }
      values.add(key, val)
    }
    start = end + 1
  }
  values
}

///|
/// Returns the first value associated with `key`, or `None` if `key` is not
/// present.
pub fn Values::get(self : Values, key : String) -> String? {
  match self.data.get(key) {
    Some(vs) if vs.length() > 0 => Some(vs[0])
    _ => None
  }
}

///|
/// Returns a read-only view of all values associated with `key`, or an empty
/// view if `key` is not present.
pub fn Values::get_all(self : Values, key : String) -> ArrayView[String] {
  match self.data.get(key) {
    Some(vs) => vs
    None => []
  }
}

///|
/// Sets `key` to a single `value`, replacing any existing values.
pub fn Values::set(self : Values, key : String, value : String) -> Unit {
  self.data.set(key, [value])
}

///|
/// Appends `value` to the list of values associated with `key`.
pub fn Values::add(self : Values, key : String, value : String) -> Unit {
  match self.data.get(key) {
    Some(vs) => vs.push(value)
    None => self.data.set(key, [value])
  }
}

///|
/// Removes `key` and all of its associated values.
pub fn Values::remove(self : Values, key : String) -> Unit {
  self.data.remove(key)
}

///|
/// Reports whether `key` is present in `self`.
pub fn Values::has(self : Values, key : String) -> Bool {
  self.data.contains(key)
}

///|
/// Compares two strings in UTF-8 bytewise (Unicode scalar value) lexicographic
/// order, matching Go's `slices.Sort(keys)` in `url.Values.Encode` (unlike
/// MoonBit's default `String::compare`, which is shortlex).
fn compare_utf8_lexical(a : String, b : String) -> Int32 {
  let len_a = a.length()
  let len_b = b.length()
  let mut i = 0
  let mut j = 0
  while i < len_a && j < len_b {
    let ua = a.unsafe_get(i).to_int()
    let ub = b.unsafe_get(j).to_int()
    if ua < 0xD800 && ub < 0xD800 {
      if ua != ub {
        return if ua < ub { -1 } else { 1 }
      }
      i += 1
      j += 1
    } else {
      // Decode full Unicode scalar values so supplementary code points
      // (U+10000..U+10FFFF) sort after U+E000..U+FFFF as in UTF-8 byte order.
      let (ca, next_i) = if ua.is_leading_surrogate() &&
        i + 1 < len_a &&
        a.unsafe_get(i + 1).is_trailing_surrogate() {
        let lo = a.unsafe_get(i + 1).to_int()
        (0x10000 + ((ua - 0xD800) << 10) + (lo - 0xDC00), i + 2)
      } else {
        (ua, i + 1)
      }
      let (cb, next_j) = if ub.is_leading_surrogate() &&
        j + 1 < len_b &&
        b.unsafe_get(j + 1).is_trailing_surrogate() {
        let lo = b.unsafe_get(j + 1).to_int()
        (0x10000 + ((ub - 0xD800) << 10) + (lo - 0xDC00), j + 2)
      } else {
        (ub, j + 1)
      }
      if ca != cb {
        return if ca < cb { -1 } else { 1 }
      }
      i = next_i
      j = next_j
    }
  }
  if i < len_a {
    1
  } else if j < len_b {
    -1
  } else {
    0
  }
}

///|
/// Encodes the values into `application/x-www-form-urlencoded` form
/// (`"bar=baz&foo=quux"`), sorted in UTF-8 lexicographic key order.
///
/// Follows Go's `url.Values.Encode` percent-encoding set: RFC 3986 unreserved
/// characters (`A-Z a-z 0-9 - . _ ~`) are kept literal, spaces are encoded as
/// `'+'`, and all other UTF-8 bytes (including `'*'`) are `%XX`-encoded.
pub fn Values::encode(self : Values) -> String {
  let n = self.data.length()
  if n == 0 {
    return ""
  }
  let keys = Array(capacity=n)
  for k, _ in self.data {
    keys.push(k)
  }
  keys.sort_by(compare_utf8_lexical)
  let builder = StringBuilder(capacity=n * 16)
  let mut first = true
  for k in keys {
    guard self.data.get(k) is Some(vs) else { continue }
    if vs.length() == 1 {
      if !first {
        builder.write_char('&')
      }
      first = false
      write_escaped(builder, k, MODE_QUERY)
      builder.write_char('=')
      write_escaped(builder, vs[0], MODE_QUERY)
    } else {
      let escaped_key = escape_string(k, MODE_QUERY)
      for v in vs {
        if !first {
          builder.write_char('&')
        }
        first = false
        builder.write_string(escaped_key)
        builder.write_char('=')
        write_escaped(builder, v, MODE_QUERY)
      }
    }
  }
  builder.to_string()
}
