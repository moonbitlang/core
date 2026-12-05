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
/// A single part in a MIME multipart message.
///
/// Header keys are normalized to canonical MIME header casing (for example,
/// `"Content-Disposition"` and `"Content-Type"`), matching Go's
/// `mime/multipart` and `net/textproto.CanonicalMIMEHeaderKey`. Repeated header
/// values parsed from wire bytes are preserved internally so `form_name()`,
/// `file_name()`, and `write()` retain Go `mime/multipart` semantics while
/// `headers()` returns a flat `Map[String, String]` with repeated values joined
/// by `", "`.
struct Part {
  headers : Map[String, Array[String]]
  body : BytesView
}

///|
/// Creates a `Part` from optional MIME headers and a raw body view.
///
/// Valid header names are normalized to canonical MIME casing; if `headers`
/// contains multiple keys that differ only by ASCII case, the later entry in
/// iteration order takes precedence. Invalid header names or values are
/// preserved on the `Part` and rejected when passed to `write`.
pub fn Part::Part(headers? : Map[String, String], body~ : BytesView) -> Part {
  let normalized : Map[String, Array[String]] = match headers {
    None => Map([])
    Some(src) => {
      let dst : Map[String, Array[String]] = Map([], capacity=src.length())
      for k, v in src {
        dst[canonical_header_key_string(k)] = [v]
      }
      dst
    }
  }
  { headers: normalized, body, }
}

///|
/// Escapes special characters in `Content-Disposition` quoted parameter values,
/// matching Go's `mime/multipart` (`\` -> `\\`, `"` -> `\"`, `\r` -> `%0D`,
/// `\n` -> `%0A`).
fn escape_quotes(s : StringView) -> String {
  let len = s.length()
  let mut needs_escape = false
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu == '\\' || cu == '"' || cu == '\r' || cu == '\n' {
      needs_escape = true
      break
    }
  }
  if !needs_escape {
    return s.to_owned()
  }
  let buf = StringBuilder(capacity=len + 8)
  let mut seg_start = 0
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    let repl = match cu {
      '\\' => "\\\\"
      '"' => "\\\""
      '\r' => "%0D"
      '\n' => "%0A"
      _ => continue
    }
    if i > seg_start {
      buf.write_substring(s.data(), s.start_offset() + seg_start, i - seg_start)
    }
    buf.write_string(repl)
    seg_start = i + 1
  }
  if seg_start < len {
    buf.write_substring(s.data(), s.start_offset() + seg_start, len - seg_start)
  }
  buf.to_string()
}

///|
/// Creates a `multipart/form-data` text field part with
/// `Content-Disposition: form-data; name="<name>"` and a UTF-8 encoded body.
pub fn Part::form_field(name~ : StringView, value~ : StringView) -> Part {
  let headers : Map[String, Array[String]] = Map([], capacity=1)
  let escaped_name = escape_quotes(name)
  headers["Content-Disposition"] = ["form-data; name=\"\{escaped_name}\""]
  { headers, body: @utf8.encode(value), }
}

///|
/// Creates a `multipart/form-data` file upload part with
/// `Content-Disposition: form-data; name="<name>"; filename="<filename>"` and
/// `Content-Type` (defaulting to `"application/octet-stream"`).
pub fn Part::form_file(
  name~ : StringView,
  filename~ : StringView,
  content_type? : StringView,
  body~ : BytesView,
) -> Part {
  let headers : Map[String, Array[String]] = Map([], capacity=2)
  let escaped_name = escape_quotes(name)
  let escaped_filename = escape_quotes(filename)
  headers["Content-Disposition"] = [
    "form-data; name=\"\{escaped_name}\"; filename=\"\{escaped_filename}\"",
  ]
  headers["Content-Type"] = [
    match content_type {
      None => "application/octet-stream"
      Some(ct) => ct.to_owned()
    },
  ]
  { headers, body, }
}

///|
/// Joins a non-empty list of header values with `", "` in linear time.
fn join_header_values(values : Array[String]) -> String {
  let n = values.length()
  if n == 0 {
    return ""
  }
  if n == 1 {
    return values[0]
  }
  let mut total_len = (n - 1) * 2
  for v in values {
    total_len += v.length()
  }
  let buf = StringBuilder(capacity=total_len)
  for i in 0..<n {
    if i > 0 {
      buf.write_string(", ")
    }
    buf.write_string(values[i])
  }
  buf.to_string()
}

///|
/// Returns a copy of this part's MIME headers with canonicalized keys
/// (for example, `"Content-Disposition"` and `"Content-Type"`). Repeated header
/// values for the same key are joined with `", "`.
pub fn Part::headers(self : Part) -> Map[String, String] {
  let copy : Map[String, String] = Map([], capacity=self.headers.length())
  for k, values in self.headers {
    copy[k] = join_header_values(values)
  }
  copy
}

///|
/// Returns the raw body bytes of this part as a `BytesView`.
///
/// For parts returned by `parse`, this view borrows directly from the input
/// buffer without copying.
pub fn Part::body(self : Part) -> BytesView {
  self.body
}

///|
/// Returns the first `Content-Disposition` header value on this part, if any.
fn Part::first_content_disposition(self : Part) -> String? {
  match self.headers.get("Content-Disposition") {
    Some(values) if !values.is_empty() => Some(values[0])
    _ => None
  }
}

///|
/// Returns the `name` parameter if this part's first `Content-Disposition`
/// header has type `"form-data"`; otherwise returns `""`.
pub fn Part::form_name(self : Part) -> String {
  match self.first_content_disposition() {
    None => ""
    Some(v) =>
      match parse_content_disposition(v) {
        None => ""
        Some((disp, params)) =>
          if disp == "form-data" {
            params.get("name").unwrap_or("")
          } else {
            ""
          }
      }
  }
}

///|
/// Returns the `filename` parameter of this part's first `Content-Disposition`
/// header (including RFC 2231 `filename*` / continuation decoding for receiver
/// compatibility).
///
/// If non-empty, any POSIX `/` directory prefix is stripped (matching RFC 7578
/// section 4.2 and Go's Unix `filepath.Base` behavior). Returns `""` if no
/// filename parameter is present or the header is malformed.
pub fn Part::file_name(self : Part) -> String {
  match self.first_content_disposition() {
    None => ""
    Some(v) =>
      match parse_content_disposition(v) {
        None => ""
        Some((_, params)) =>
          match params.get("filename") {
            None | Some("") => ""
            Some(filename) => posix_base(filename)
          }
      }
  }
}

///|
/// Strips POSIX `/` directory path prefixes from `path`, matching `path.Base`.
fn posix_base(path : String) -> String {
  if path.is_empty() {
    return ""
  }
  let mut end = path.length()
  while end > 0 && path.unsafe_get(end - 1) == '/' {
    end -= 1
  }
  if end == 0 {
    return "/"
  }
  let mut start = end
  while start > 0 && path.unsafe_get(start - 1) != '/' {
    start -= 1
  }
  if start == 0 && end == path.length() {
    return path
  }
  path.unsafe_substring(start~, end~)
}

///|
/// Reports whether UTF-16 code unit `cu` is an RFC 2045 `tspecial`.
fn is_tspecial_cu(cu : UInt16) -> Bool {
  match cu {
    '('
    | ')'
    | '<'
    | '>'
    | '@'
    | ','
    | ';'
    | ':'
    | '\\'
    | '"'
    | '/'
    | '['
    | ']'
    | '?'
    | '=' => true
    _ => false
  }
}

///|
/// Reports whether UTF-16 code unit `cu` is an RFC 2045 `token` character.
fn is_mime_token_cu(cu : UInt16) -> Bool {
  cu > 0x20 && cu < 0x7F && !is_tspecial_cu(cu)
}

///|
/// Reports whether UTF-16 code unit `cu` is ASCII whitespace.
fn is_ascii_space_cu(cu : UInt16) -> Bool {
  cu == ' ' || cu == '\t' || cu == '\r' || cu == '\n'
}

///|
/// Lowercases an ASCII range `s[start:end]` into a `String`, returning `None`
/// if any code unit in the range is non-ASCII.
fn ascii_lower_range(s : String, start : Int32, end : Int32) -> String? {
  let len = end - start
  let mut has_upper = false
  for i in start..<end {
    let cu = s.unsafe_get(i)
    if cu > 0x7F {
      return None
    }
    if cu >= 'A' && cu <= 'Z' {
      has_upper = true
    }
  }
  if !has_upper {
    return Some(s.unsafe_substring(start~, end~))
  }
  let buf = StringBuilder(capacity=len)
  for i in start..<end {
    let cu = s.unsafe_get(i)
    if cu >= 'A' && cu <= 'Z' {
      buf.write_char((cu.to_int() + 32).unsafe_to_char())
    } else {
      buf.write_char(cu.to_int().unsafe_to_char())
    }
  }
  Some(buf.to_string())
}

///|
/// Skips leading ASCII whitespace in `s` starting at `pos`.
fn skip_ws(s : String, pos : Int32) -> Int32 {
  let len = s.length()
  let mut i = pos
  while i < len && is_ascii_space_cu(s.unsafe_get(i)) {
    i += 1
  }
  i
}

///|
/// Consumes an RFC 2045 token from `s` starting at `pos`, returning the end
/// index (equal to `pos` if no token char was matched).
fn scan_token(s : String, pos : Int32) -> Int32 {
  let len = s.length()
  let mut i = pos
  while i < len && is_mime_token_cu(s.unsafe_get(i)) {
    i += 1
  }
  i
}

///|
/// Validates a media type / disposition string (either `token` or
/// `token/token`), matching Go's `mime.checkMediaTypeDisposition`.
fn valid_disposition_type(s : String) -> Bool {
  let len = s.length()
  if len == 0 {
    return false
  }
  let end1 = scan_token(s, 0)
  if end1 == 0 {
    return false
  }
  if end1 == len {
    return true
  }
  if s.unsafe_get(end1) != '/' {
    return false
  }
  let end2 = scan_token(s, end1 + 1)
  end2 > end1 + 1 && end2 == len
}

///|
/// Consumes an RFC 2045 parameter value (token or quoted-string) starting at
/// `pos`, returning `(value, next_pos)` or `None` on syntax error.
fn consume_param_value(s : String, pos : Int32) -> (String, Int32)? {
  let len = s.length()
  if pos >= len {
    return None
  }
  if s.unsafe_get(pos) != '"' {
    let end = scan_token(s, pos)
    if end == pos {
      return None
    }
    return Some((s.unsafe_substring(start=pos, end~), end))
  }
  let buf = StringBuilder(capacity=16)
  let mut i = pos + 1
  let mut seg_start = i
  while i < len {
    let cu = s.unsafe_get(i)
    if cu == '"' {
      if i > seg_start {
        buf.write_substring(s, seg_start, i - seg_start)
      }
      return Some((buf.to_string(), i + 1))
    }
    if cu == '\r' || cu == '\n' {
      return None
    }
    // Match Go's mime.consumeValue: unescape `\` only before RFC 2045 tspecials
    // (preserving MSIE unescaped Windows path backslashes before alphanumerics).
    if cu == '\\' && i + 1 < len && is_tspecial_cu(s.unsafe_get(i + 1)) {
      if i > seg_start {
        buf.write_substring(s, seg_start, i - seg_start)
      }
      buf.write_char(s.unsafe_get(i + 1).to_int().unsafe_to_char())
      i += 2
      seg_start = i
      continue
    }
    i += 1
  }
  None
}

///|
/// Parses a single ASCII hex digit into `0..=15`, or `-1` if invalid.
fn hex_nibble(cu : UInt16) -> Int32 {
  if cu >= '0' && cu <= '9' {
    cu.to_int() - 48
  } else if cu >= 'a' && cu <= 'f' {
    cu.to_int() - 87
  } else if cu >= 'A' && cu <= 'F' {
    cu.to_int() - 55
  } else {
    -1
  }
}

///|
/// Reports whether `s[start:end]` contains an unpaired UTF-16 surrogate code unit.
fn has_unpaired_surrogate_range(s : String, start : Int32, end : Int32) -> Bool {
  let mut i = start
  while i < end {
    let cu = s.unsafe_get(i)
    if cu >= 0xD800 && cu <= 0xDBFF {
      if i + 1 < end {
        let low = s.unsafe_get(i + 1)
        if low >= 0xDC00 && low <= 0xDFFF {
          i += 2
          continue
        }
      }
      return true
    } else if cu >= 0xDC00 && cu <= 0xDFFF {
      return true
    }
    i += 1
  }
  false
}

///|
/// Appends percent-hex-unescaped bytes from `s[start:]` into `out`.
/// Returns `false` if any `%` escape is malformed, if an unpaired UTF-16
/// surrogate is encountered, or if `ascii_only` is true and any resulting byte
/// is non-ASCII.
fn append_percent_unescaped(
  s : String,
  start : Int32,
  out : Array[Byte],
  ascii_only : Bool,
) -> Bool {
  let len = s.length()
  let mut i = start
  while i < len {
    let cu = s.unsafe_get(i)
    if cu == '%' {
      if i + 2 >= len {
        return false
      }
      let hi = hex_nibble(s.unsafe_get(i + 1))
      let lo = hex_nibble(s.unsafe_get(i + 2))
      if hi < 0 || lo < 0 {
        return false
      }
      let b = ((hi << 4) | lo).to_byte()
      if ascii_only && b >= 0x80 {
        return false
      }
      out.push(b)
      i += 3
    } else if cu < 0x80 {
      out.push(cu.to_byte())
      i += 1
    } else {
      if ascii_only {
        return false
      }
      // Encode any literal non-ASCII UTF-16 scalar values as UTF-8 bytes.
      let seg_start = i
      i += 1
      while i < len && s.unsafe_get(i) >= 0x80 {
        i += 1
      }
      if has_unpaired_surrogate_range(s, seg_start, i) {
        return false
      }
      let utf8_bytes = @utf8.encode(s.exact_view(start=seg_start, end=i))
      for j in 0..<utf8_bytes.length() {
        out.push(utf8_bytes[j])
      }
    }
  }
  true
}

///|
/// Splits an RFC 2231 `charset'language'value` string, validates charset
/// (`utf-8` or `us-ascii`), and returns `(ascii_only, value_start_offset)`.
fn parse_2231_header(s : String) -> (Bool, Int32)? {
  let len = s.length()
  let mut q1 = -1
  for i in 0..<len {
    if s.unsafe_get(i) == '\'' {
      q1 = i
      break
    }
  }
  if q1 <= 0 {
    return None
  }
  let mut q2 = -1
  for i in (q1 + 1)..<len {
    if s.unsafe_get(i) == '\'' {
      q2 = i
      break
    }
  }
  if q2 < 0 {
    return None
  }
  guard ascii_lower_range(s, 0, q1) is Some(charset) else { return None }
  if charset == "utf-8" {
    Some((false, q2 + 1))
  } else if charset == "us-ascii" {
    Some((true, q2 + 1))
  } else {
    None
  }
}

///|
/// Decodes an RFC 2231 single extended parameter value (`charset'lang'val`).
fn decode_2231_single(v : String) -> String? {
  guard parse_2231_header(v) is Some((ascii_only, val_start)) else {
    return None
  }
  let buf : Array[Byte] = Array(capacity=v.length() - val_start)
  if !append_percent_unescaped(v, val_start, buf, ascii_only) {
    return None
  }
  let bytes = Bytes::from_array(buf)
  let decoded = @utf8.decode(bytes) catch { _ => return None }
  Some(decoded)
}

///|
/// Accumulator for RFC 2231 starred parameters sharing a base parameter name.
priv struct ContinuationBucket {
  mut invalid : Bool
  pieces : Map[String, String]
}

///|
/// Parses a `Content-Disposition` header value (RFC 2183 / RFC 2045 / RFC 2231)
/// into `(lowercase_disposition, params_map)`.
fn parse_content_disposition(v : String) -> (String, Map[String, String])? {
  let len = v.length()
  // Find first ';' to separate disposition type from parameters.
  let mut semi = len
  for i in 0..<len {
    if v.unsafe_get(i) == ';' {
      semi = i
      break
    }
  }
  let mut base_start = 0
  while base_start < semi && is_ascii_space_cu(v.unsafe_get(base_start)) {
    base_start += 1
  }
  let mut base_end = semi
  while base_end > base_start && is_ascii_space_cu(v.unsafe_get(base_end - 1)) {
    base_end -= 1
  }
  guard ascii_lower_range(v, base_start, base_end) is Some(disp) else {
    return None
  }
  if !valid_disposition_type(disp) {
    return None
  }

  let params : Map[String, String] = Map([])
  let mut continuation : Map[String, ContinuationBucket]? = None

  let mut pos = semi
  while pos < len {
    pos = skip_ws(v, pos)
    if pos >= len {
      break
    }
    if v.unsafe_get(pos) != ';' {
      return None
    }
    pos = skip_ws(v, pos + 1)
    if pos >= len {
      // Ignore trailing semicolon (matches Go's mime.ParseMediaType).
      break
    }
    let key_end = scan_token(v, pos)
    if key_end == pos {
      return None
    }
    guard ascii_lower_range(v, pos, key_end) is Some(key) else { return None }
    pos = skip_ws(v, key_end)
    if pos >= len || v.unsafe_get(pos) != '=' {
      return None
    }
    pos = skip_ws(v, pos + 1)
    guard consume_param_value(v, pos) is Some((value, next_pos)) else {
      return None
    }
    pos = next_pos

    // Check if `key` contains '*' (RFC 2231 extended / continuation parameter).
    let mut star_idx = -1
    for j in 0..<key.length() {
      if key.unsafe_get(j) == '*' {
        star_idx = j
        break
      }
    }
    if star_idx >= 0 {
      let base_name = key.unsafe_substring(start=0, end=star_idx)
      let cont = match continuation {
        Some(c) => c
        None => {
          let c : Map[String, ContinuationBucket] = Map([])
          continuation = Some(c)
          c
        }
      }
      let bucket = match cont.get(base_name) {
        Some(b) => b
        None => {
          let b : ContinuationBucket = { invalid: false, pieces: Map([]), }
          cont[base_name] = b
          b
        }
      }
      match bucket.pieces.get(key) {
        Some(existing) if existing != value => bucket.invalid = true
        _ => bucket.pieces[key] = value
      }
    } else {
      match params.get(key) {
        Some(existing) if existing != value => return None
        _ => params[key] = value
      }
    }
  }

  // Resolve RFC 2231 extended parameters and continuations.
  if continuation is Some(cont) {
    for base_name, bucket in cont {
      if bucket.invalid {
        continue
      }
      let piece_map = bucket.pieces
      let single_key = "\{base_name}*"
      if piece_map.get(single_key) is Some(sv) {
        // Accept single `name*` only when it is the sole starred key for this parameter.
        if piece_map.length() == 1 {
          if decode_2231_single(sv) is Some(decoded) {
            params[base_name] = decoded
          }
        }
        continue
      }
      let acc : Array[Byte] = []
      let mut consumed_sections : Int32 = 0
      let mut failed = false
      let mut ascii_only = false
      for n = 0; ; n = n + 1 {
        let simple_key = "\{base_name}*\{n}"
        let encoded_key = "\{simple_key}*"
        match (piece_map.get(simple_key), piece_map.get(encoded_key)) {
          (Some(_), Some(_)) => {
            failed = true
            break
          }
          (Some(pv), None) => {
            consumed_sections += 1
            if has_unpaired_surrogate_range(pv, 0, pv.length()) {
              failed = true
              break
            }
            let raw = @utf8.encode(pv)
            for j in 0..<raw.length() {
              let b = raw[j]
              if ascii_only && b >= 0x80 {
                failed = true
                break
              }
              acc.push(b)
            }
            if failed {
              break
            }
          }
          (None, Some(pv)) => {
            consumed_sections += 1
            if n == 0 {
              match parse_2231_header(pv) {
                None => {
                  failed = true
                  break
                }
                Some((is_ascii, val_start)) => {
                  ascii_only = is_ascii
                  if !append_percent_unescaped(pv, val_start, acc, ascii_only) {
                    failed = true
                    break
                  }
                }
              }
            } else if !append_percent_unescaped(pv, 0, acc, ascii_only) {
              failed = true
              break
            }
          }
          (None, None) => break
        }
      }
      // Reject gaps, missing section 0, or extraneous `*` keys (RFC 2231 §3).
      if !failed &&
        consumed_sections > 0 &&
        consumed_sections == piece_map.length() {
        let bytes = Bytes::from_array(acc)
        let decoded : String? = Some(@utf8.decode(bytes)) catch { _ => None }
        if decoded is Some(s) {
          params[base_name] = s
        }
      }
    }
  }

  Some((disp, params))
}
