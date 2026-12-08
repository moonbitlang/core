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
/// Decodes an `application/x-www-form-urlencoded` query component back to text.
fn decode_query_component(text : StringView) -> String raise Malformed {
  let normalized = if text.contains_char('+') {
    text.replace_all(old="+", new=" ")
  } else {
    text
  }
  @percent.decode(normalized) catch {
    _ => raise InvalidEscape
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
  for segment in query.split("&") {
    if segment.is_empty() {
      continue
    }
    if segment.contains_char(';') {
      raise InvalidQuerySemicolon
    }
    match segment.split_once("=") {
      None => result.push((decode_query_component(segment), ""))
      Some((k, v)) =>
        result.push((decode_query_component(k), decode_query_component(v)))
    }
  }
  result
}

///|
/// Encodes `(key, value)` pairs into an `application/x-www-form-urlencoded`
/// query string (`"k1=v1&k2=v2"`), preserving the input order.
pub fn encode_query(params : ArrayView[(String, String)]) -> String {
  if params.is_empty() {
    return ""
  }
  let buf = StringBuilder()
  for i, pair in params {
    if i > 0 {
      buf.write_char('&')
    }
    buf.write_string(@percent.encode(pair.0).replace_all(old="%20", new="+"))
    buf.write_char('=')
    buf.write_string(@percent.encode(pair.1).replace_all(old="%20", new="+"))
  }
  buf.to_string()
}
