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
/// Consumes a leading RFC 2045 token from `v[pos..len]` and returns the index
/// immediately after the token (equal to `pos` if no token char matched).
fn scan_token_end(v : StringView, pos : Int32, len : Int32) -> Int32 {
  let mut i = pos
  while i < len && is_token_char(v.unsafe_get(i)) {
    i += 1
  }
  i
}

///|
/// Consumes a leading RFC 2045 token from `v[pos..len]` after Go's
/// `strings.ToLower` mapping.
fn scan_lowered_token_end(v : StringView, pos : Int32, len : Int32) -> Int32 {
  let mut i = pos
  while i < len && is_lowered_token_char(v.unsafe_get(i)) {
    i += 1
  }
  i
}

///|
/// Advances `pos` past any Unicode whitespace characters.
fn skip_space(v : StringView, pos : Int32, len : Int32) -> Int32 {
  let mut i = pos
  while i < len && is_space_cu(v.unsafe_get(i)) {
    i += 1
  }
  i
}

///|
/// Consumes an RFC 2045 parameter value (either a token or a quoted-string)
/// starting at `pos` in `v[0..len]`. Returns `Some((value, next_pos))` on
/// success or `None` on failure.
fn consume_value(v : StringView, pos : Int32, len : Int32) -> (String, Int32)? {
  if pos >= len {
    return None
  }
  if v.unsafe_get(pos) != '"' {
    let end = scan_token_end(v, pos, len)
    if end == pos {
      return None
    }
    return Some((v.unsafe_view(start=pos, end~).to_owned(), end))
  }
  // Parse a quoted-string. Delay StringBuilder allocation until a backslash
  // escape is actually encountered.
  let content_start = pos + 1
  let mut i = content_start
  let mut buf : StringBuilder? = None
  let mut literal_start = content_start
  while i < len {
    let cu = v.unsafe_get(i)
    if cu == '"' {
      let value = match buf {
        None => v.unsafe_view(start=content_start, end=i).to_owned()
        Some(b) => {
          if i > literal_start {
            b.write_view(v.unsafe_view(start=literal_start, end=i))
          }
          b.to_string()
        }
      }
      return Some((value, i + 1))
    }
    // Match Go's MSIE-compatible backslash unescaping: only unescape
    // backslashes preceding a tspecial character.
    if cu == '\\' && i + 1 < len && is_tspecial(v.unsafe_get(i + 1)) {
      let b = match buf {
        Some(existing) => existing
        None => {
          let created = StringBuilder(capacity=i - content_start + 16)
          buf = Some(created)
          created
        }
      }
      if i > literal_start {
        b.write_view(v.unsafe_view(start=literal_start, end=i))
      }
      // Safety: `is_tspecial` above only returns true for ASCII code units (< 128).
      #trust_unsafe
      b.write_char(v.unsafe_get(i + 1).to_int().unsafe_to_char())
      i += 2
      literal_start = i
      continue
    }
    if cu == '\r' || cu == '\n' {
      return None
    }
    i += 1
  }
  // Unterminated quoted-string.
  None
}

///|
/// Consumes a `; key=value` media parameter starting at `pos` (after leading
/// whitespace has already been skipped). Returns `Some((key, value, next_pos))`
/// or `None` if no valid parameter can be consumed.
fn consume_media_param(
  v : StringView,
  pos : Int32,
  len : Int32,
) -> (String, String, Int32)? {
  let mut i = skip_space(v, pos, len)
  if i >= len || v.unsafe_get(i) != ';' {
    return None
  }
  i = skip_space(v, i + 1, len)
  let key_start = i
  let key_end = scan_token_end(v, key_start, len)
  if key_end == key_start {
    return None
  }
  i = skip_space(v, key_end, len)
  if i >= len || v.unsafe_get(i) != '=' {
    return None
  }
  i = skip_space(v, i + 1, len)
  match consume_value(v, i, len) {
    None => None
    Some((value, next_pos)) => {
      let key = ascii_lower_view(v.unsafe_view(start=key_start, end=key_end))
      Some((key, value, next_pos))
    }
  }
}

///|
/// Reports whether `s` equals `expected` (which must be lowercase ASCII)
/// after Go's `strings.ToLower` mapping.
fn eq_ignore_case_ascii(s : StringView, expected : String) -> Bool {
  let len = s.length()
  if len != expected.length() {
    return false
  }
  for i in 0..<len {
    if lower_to_ascii_cu(s.unsafe_get(i)) != expected.unsafe_get(i) {
      return false
    }
  }
  true
}

///|
/// Validates all `%XX` escapes in `s` and returns the number of `%` escapes,
/// or `-1` if any `%` escape is malformed.
fn count_percent_escapes(s : StringView) -> Int32 {
  let len = s.length()
  let mut i = 0
  let mut percents = 0
  while i < len {
    if s.unsafe_get(i) != '%' {
      i += 1
      continue
    }
    percents += 1
    if i + 2 >= len ||
      hex_value(s.unsafe_get(i + 1)) < 0 ||
      hex_value(s.unsafe_get(i + 2)) < 0 {
      return -1
    }
    i += 3
  }
  percents
}

///|
/// Appends percent-unescaped UTF-8 bytes of `s` into `out`.
/// Caller must have validated all `%XX` escapes with `count_percent_escapes`.
fn unescape_validated_into(s : StringView, out : Array[Byte]) -> Unit {
  let len = s.length()
  let mut j = 0
  let mut literal_start = 0
  while j < len {
    if s.unsafe_get(j) == '%' {
      if j > literal_start {
        append_utf8(out, s.unsafe_view(start=literal_start, end=j))
      }
      let hi = hex_value(s.unsafe_get(j + 1))
      let lo = hex_value(s.unsafe_get(j + 2))
      out.push(((hi << 4) | lo).to_byte())
      j += 3
      literal_start = j
    } else {
      j += 1
    }
  }
  if literal_start < len {
    append_utf8(out, s.unsafe_view(start=literal_start, end=len))
  }
}

///|
/// Validates percent-hex escapes in `s` and appends the unescaped UTF-8 bytes
/// to `out`. Returns `false` (leaving `out` unchanged) if any `%` escape is
/// malformed.
fn percent_hex_unescape_into(s : StringView, out : Array[Byte]) -> Bool {
  let percents = count_percent_escapes(s)
  if percents < 0 {
    return false
  }
  if percents == 0 {
    append_utf8(out, s)
    return true
  }
  unescape_validated_into(s, out)
  true
}

///|
/// Splits an RFC 2231 `charset'lang'value` string, validates that `charset` is
/// `us-ascii` or `utf-8` (case-insensitive), and returns the `value` slice.
fn split_2231_header(v : StringView) -> StringView? {
  let len = v.length()
  let mut first_quote = -1
  for i in 0..<len {
    if v.unsafe_get(i) == '\'' {
      first_quote = i
      break
    }
  }
  if first_quote < 0 {
    return None
  }
  let mut second_quote = -1
  for i in (first_quote + 1)..<len {
    if v.unsafe_get(i) == '\'' {
      second_quote = i
      break
    }
  }
  if second_quote < 0 {
    return None
  }
  let charset = v.unsafe_view(start=0, end=first_quote)
  if !eq_ignore_case_ascii(charset, "utf-8") &&
    !eq_ignore_case_ascii(charset, "us-ascii") {
    return None
  }
  Some(v.unsafe_view(start=second_quote + 1, end=len))
}

///|
/// Decodes a single-part RFC 2231 extended parameter value (`charset'lang'val`).
fn decode_2231_enc(v : StringView) -> String? {
  match split_2231_header(v) {
    None => None
    Some(ext_val) => {
      let percents = count_percent_escapes(ext_val)
      if percents < 0 {
        return None
      }
      if percents == 0 {
        return Some(ext_val.to_owned())
      }
      let out : Array[Byte] = Array(capacity=ext_val.length() - 2 * percents)
      unescape_validated_into(ext_val, out)
      Some(@utf8.decode_lossy(Bytes::from_array(out)))
    }
  }
}

///|
/// Decodes an RFC 2231 `charset'lang'val` part directly into `out`.
fn decode_2231_enc_into(v : StringView, out : Array[Byte]) -> Bool {
  match split_2231_header(v) {
    None => false
    Some(ext_val) => percent_hex_unescape_into(ext_val, out)
  }
}

///|
/// Parses a media type value and any optional parameters per RFC 1521,
/// RFC 2045, and RFC 2231, matching Go's `mime.ParseMediaType` semantics.
///
/// Media types are the values found in `Content-Type` and `Content-Disposition`
/// headers (RFC 2183), including both `type/subtype` and single-token
/// dispositions such as `attachment` or `form-data`.
///
/// On success, returns `(mediatype, params)` where `mediatype` is trimmed of
/// whitespace and converted to lowercase, and `params` maps lowercase parameter
/// names to values with their original case preserved. RFC 2231 extended
/// parameters (`key*=utf-8''...` / `us-ascii''...`) and continuations
/// (`key*0`, `key*0*`, `key*1`, ...) are decoded and reassembled into `params`.
///
/// Raises `MimeError` if the media type is missing or malformed, any parameter
/// has invalid syntax, or a parameter name is duplicated with a different value.
/// Unlike Go's `mime.ParseMediaType` (which returns a partial media type on
/// `ErrInvalidMediaParameter`), this function raises `MimeError` directly.
/// Invalid UTF-8 byte sequences in decoded RFC 2231 values are replaced with
/// `U+FFFD`.
pub fn parse_media_type(
  v : StringView,
) -> (String, Map[String, String]) raise MimeError {
  let len = v.length()
  // Find first ';' separating base media type from parameters.
  let mut semi = len
  for i in 0..<len {
    if v.unsafe_get(i) == ';' {
      semi = i
      break
    }
  }

  // Trim whitespace from the base media type.
  let base_start = skip_space(v, 0, semi)
  let mut base_end = semi
  while base_end > base_start && is_space_cu(v.unsafe_get(base_end - 1)) {
    base_end -= 1
  }

  // Validate media type / disposition syntax after Go's lowercase mapping.
  let typ_end = scan_lowered_token_end(v, base_start, base_end)
  if typ_end == base_start {
    raise NoMediaType
  }
  if typ_end < base_end {
    if v.unsafe_get(typ_end) != '/' {
      raise ExpectedSlashAfterFirstToken
    }
    let sub_start = typ_end + 1
    let sub_end = scan_lowered_token_end(v, sub_start, base_end)
    if sub_end == sub_start {
      raise ExpectedTokenAfterSlash
    }
    if sub_end != base_end {
      raise UnexpectedContentAfterMediaSubtype
    }
  }
  let mediatype = lower_media_type_view(
    v.unsafe_view(start=base_start, end=base_end),
  )

  let params : Map[String, String] = Map([])
  let mut continuation : Map[String, Map[String, String]]? = None

  let mut pos = semi
  while pos < len {
    pos = skip_space(v, pos, len)
    if pos >= len {
      break
    }
    match consume_media_param(v, pos, len) {
      None => {
        // Ignore a single trailing semicolon (plus surrounding whitespace).
        if v.unsafe_get(pos) == ';' && skip_space(v, pos + 1, len) == len {
          break
        }
        raise InvalidMediaParameter
      }
      Some((key, value, next_pos)) => {
        // Locate '*' in key to detect RFC 2231 continuations / extended params.
        let mut star_idx = -1
        for i in 0..<key.length() {
          if key.unsafe_get(i) == '*' {
            star_idx = i
            break
          }
        }
        let pmap = if star_idx < 0 {
          params
        } else {
          let cont = match continuation {
            Some(c) => c
            None => {
              let created : Map[String, Map[String, String]] = Map([])
              continuation = Some(created)
              created
            }
          }
          let base_name = key.unsafe_view(start=0, end=star_idx).to_owned()
          match cont.get(base_name) {
            Some(existing) => existing
            None => {
              let created : Map[String, String] = Map([])
              cont[base_name] = created
              created
            }
          }
        }
        match pmap.get(key) {
          Some(existing) => if existing != value { raise DuplicateParamName }
          None => pmap[key] = value
        }
        pos = next_pos
      }
    }
  }

  // Reassemble RFC 2231 extended parameters and continuations.
  match continuation {
    None => ()
    Some(cont) => {
      let bytes : Array[Byte] = []
      for key, piece_map in cont {
        let single_part_key = "\{key}*"
        match piece_map.get(single_part_key) {
          Some(val) => {
            match decode_2231_enc(val) {
              Some(decv) => params[key] = decv
              None => ()
            }
            continue
          }
          None => ()
        }

        bytes.clear()
        let mut valid = false
        for n = 0; ; n = n + 1 {
          let simple_part = "\{key}*\{n}"
          match piece_map.get(simple_part) {
            Some(val) => {
              valid = true
              append_utf8(bytes, val)
              continue
            }
            None => ()
          }
          let encoded_part = "\{simple_part}*"
          match piece_map.get(encoded_part) {
            None => break
            Some(val) => {
              valid = true
              if n == 0 {
                let _ = decode_2231_enc_into(val, bytes)
              } else {
                let _ = percent_hex_unescape_into(val, bytes)
              }
            }
          }
        }
        if valid {
          params[key] = @utf8.decode_lossy(Bytes::from_array(bytes))
        }
      }
    }
  }

  (mediatype, params)
}
