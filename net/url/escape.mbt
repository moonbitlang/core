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
const HEX_UPPER : Bytes = b"0123456789ABCDEF"

///|
// Bitmask flags for ASCII bytes that do NOT need escaping in each RFC 3986
// URL component.
//
// - MODE_PATH:     RFC 3986 §3.3 pchar / "/"
// - MODE_HOST:     RFC 3986 §3.2.2 reg-name + ":" (for host:port serialization)
// - MODE_USERINFO: RFC 3986 §3.2.1 userinfo excluding ":" (separator)
// - MODE_QUERY:    RFC 3986 §2.3 unreserved (space -> '+' in form encoding)
// - MODE_FRAGMENT: RFC 3986 §3.5 pchar / "/" / "?"
const MODE_PATH : Byte = 1

///|
const MODE_HOST : Byte = 2

///|
const MODE_USERINFO : Byte = 4

///|
const MODE_QUERY : Byte = 8

///|
const MODE_FRAGMENT : Byte = 16

///|
const FLAG_HEX : Byte = 32

///|
const FLAG_VALID_USERINFO : Byte = 64

///|
/// 128-entry ASCII lookup table.
/// - Bits 0..4: unescaped in Path / Host / Userinfo / Query / Fragment
/// - Bit 5: ASCII hexadecimal digit
/// - Bit 6: allowed raw character in userinfo (RFC 3986 §3.2.1 + '@' tolerance)
let ascii_table : ReadOnlyArray[Byte] = {
  let t = FixedArray::make(128, b'\x00')
  let all_modes : Byte = MODE_PATH |
    MODE_HOST |
    MODE_USERINFO |
    MODE_QUERY |
    MODE_FRAGMENT
  for i in 0..<128 {
    let mut flags : Byte = 0
    if (i >= 'a' && i <= 'z') ||
      (i >= 'A' && i <= 'Z') ||
      (i >= '0' && i <= '9') {
      flags = flags | all_modes | FLAG_VALID_USERINFO
      if (i >= '0' && i <= '9') ||
        (i >= 'a' && i <= 'f') ||
        (i >= 'A' && i <= 'F') {
        flags = flags | FLAG_HEX
      }
    } else if i == '-' || i == '_' || i == '.' || i == '~' {
      flags = flags | all_modes | FLAG_VALID_USERINFO
    } else {
      // RFC 3986 §3.2.2 reg-name sub-delims, plus ':' for host:port.
      match i {
        '!'
        | '$'
        | '&'
        | '\''
        | '('
        | ')'
        | '*'
        | '+'
        | ','
        | ';'
        | '='
        | ':' => flags = flags | MODE_HOST
        _ => ()
      }
      // RFC 3986 §3.3 path: sub-delims / ":" / "@" / "/".
      match i {
        '!'
        | '$'
        | '&'
        | '\''
        | '('
        | ')'
        | '*'
        | '+'
        | ','
        | ';'
        | '='
        | ':'
        | '@'
        | '/' => flags = flags | MODE_PATH
        _ => ()
      }
      // RFC 3986 §3.2.1 userinfo encoding: sub-delims (':' '@' '/' '?' escaped).
      match i {
        '!' | '$' | '&' | '\'' | '(' | ')' | '*' | '+' | ',' | ';' | '=' =>
          flags = flags | MODE_USERINFO
        _ => ()
      }
      // RFC 3986 §3.5 fragment: pchar / "/" / "?".
      match i {
        '!'
        | '$'
        | '&'
        | '\''
        | '('
        | ')'
        | '*'
        | '+'
        | ','
        | ';'
        | '='
        | ':'
        | '@'
        | '/'
        | '?' => flags = flags | MODE_FRAGMENT
        _ => ()
      }
      // Valid raw characters in userinfo during parsing (RFC 3986 §3.2.1 + '@').
      match i {
        ':'
        | '!'
        | '$'
        | '&'
        | '\''
        | '('
        | ')'
        | '*'
        | '+'
        | ','
        | ';'
        | '='
        | '%'
        | '@' => flags = flags | FLAG_VALID_USERINFO
        _ => ()
      }
    }
    t[i] = flags
  }
  ReadOnlyArray::from_iter(t.iter())
}

///|
fn is_hex(c : Int32) -> Bool {
  c >= 0 && c < 128 && (ascii_table[c] & FLAG_HEX) != 0
}

///|
fn is_unreserved(c : Int32) -> Bool {
  c >= 0 && c < 128 && (ascii_table[c] & MODE_QUERY) != 0
}

///|
fn unhex(c : Int32) -> Int32 {
  if c >= '0' && c <= '9' {
    c - '0'
  } else if c >= 'a' && c <= 'f' {
    c - 'a' + 10
  } else {
    c - 'A' + 10
  }
}

///|
fn should_escape_byte(c : Int32, mode : Byte) -> Bool {
  c < 0 || c >= 128 || (ascii_table[c] & mode) == 0
}

///|
fn is_valid_userinfo(s : StringView) -> Bool {
  for i in 0..<s.length() {
    let c = s.unsafe_get(i).to_int()
    if c >= 128 || (ascii_table[c] & FLAG_VALID_USERINFO) == 0 {
      return false
    }
  }
  true
}

///|
fn contains_ctl(s : StringView) -> Bool {
  for i in 0..<s.length() {
    let c = s.unsafe_get(i).to_int()
    if c < 0x20 || c == 0x7F {
      return true
    }
  }
  false
}

///|
fn write_pct(builder : StringBuilder, byte : Int32) -> Unit {
  builder.write_char('%')
  builder.write_char(HEX_UPPER[(byte >> 4) & 0x0F].to_char())
  builder.write_char(HEX_UPPER[byte & 0x0F].to_char())
}

///|
/// Appends `s` escaped according to `mode` directly to `builder`.
/// In `MODE_QUERY`, ASCII space is written as `'+'` per
/// `application/x-www-form-urlencoded`.
fn write_escaped(builder : StringBuilder, s : StringView, mode : Byte) -> Unit {
  let len = s.length()
  let is_query = mode == MODE_QUERY
  let mut i = 0
  let mut literal_start = 0
  while i < len {
    let unit = s.unsafe_get(i).to_int()
    if unit < 0x80 {
      if (ascii_table[unit] & mode) != 0 {
        i += 1
        continue
      }
      if literal_start < i {
        builder.write_view(s.unsafe_view(start=literal_start, end=i))
      }
      if is_query && unit == ' ' {
        builder.write_char('+')
      } else {
        write_pct(builder, unit)
      }
      i += 1
    } else {
      if literal_start < i {
        builder.write_view(s.unsafe_view(start=literal_start, end=i))
      }
      if unit < 0x800 {
        write_pct(builder, 0xC0 | (unit >> 6))
        write_pct(builder, 0x80 | (unit & 0x3F))
        i += 1
      } else if unit.is_leading_surrogate() &&
        i + 1 < len &&
        s.unsafe_get(i + 1).is_trailing_surrogate() {
        let low = s.unsafe_get(i + 1).to_int()
        let cp = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
        write_pct(builder, 0xF0 | (cp >> 18))
        write_pct(builder, 0x80 | ((cp >> 12) & 0x3F))
        write_pct(builder, 0x80 | ((cp >> 6) & 0x3F))
        write_pct(builder, 0x80 | (cp & 0x3F))
        i += 2
      } else {
        let scalar = if unit.is_leading_surrogate() ||
          unit.is_trailing_surrogate() {
          0xFFFD
        } else {
          unit
        }
        write_pct(builder, 0xE0 | (scalar >> 12))
        write_pct(builder, 0x80 | ((scalar >> 6) & 0x3F))
        write_pct(builder, 0x80 | (scalar & 0x3F))
        i += 1
      }
    }
    literal_start = i
  }
  if literal_start < len {
    builder.write_view(s.unsafe_view(start=literal_start, end=len))
  }
}

///|
/// Returns `s` escaped according to `mode`, avoiding allocation if no byte
/// needs escaping.
fn escape_string(s : String, mode : Byte) -> String {
  let len = s.length()
  let mut needs_escape = false
  for i in 0..<len {
    let unit = s.unsafe_get(i).to_int()
    if unit >= 0x80 || (ascii_table[unit] & mode) == 0 {
      needs_escape = true
      break
    }
  }
  if !needs_escape {
    return s
  }
  let builder = StringBuilder(capacity=len + 8)
  write_escaped(builder, s, mode)
  builder.to_string()
}

///|
/// Computes the preserved raw encoding hint for a path or fragment that has
/// already passed `unescape_component`.
///
/// - Returns `""` when canonical re-encoding of the decoded component produces
///   the same string (the common case, zero allocations).
/// - Returns `raw` directly when `raw` has non-canonical `%XX` escapes (e.g.
///   `%2F`, `%2A`, lowercase `%2f`) and no unescaped characters outside `mode`.
/// - When `raw` has BOTH non-canonical `%XX` escapes AND literal characters
///   outside `mode` (e.g. `/a%2Fb/é`), returns a normalized raw string that
///   preserves every existing `%XX` escape verbatim while percent-encoding the
///   unescaped literals so segment boundaries like `%2F` are never lost.
fn compute_raw_hint(
  raw : StringView,
  mode : Byte,
  preserve_colon~ : Bool = false,
) -> String {
  let len = raw.length()
  let mut has_noncanonical = false
  let mut has_unescaped_literal = false
  let mut i = 0
  while i < len {
    let c = raw.unsafe_get(i).to_int()
    if c == '%' {
      if i + 2 >= len {
        return ""
      }
      let h1 = raw.unsafe_get(i + 1).to_int()
      let h2 = raw.unsafe_get(i + 2).to_int()
      if !is_hex(h1) || !is_hex(h2) {
        return ""
      }
      let v = (unhex(h1) << 4) | unhex(h2)
      if (h1 >= 'a' && h1 <= 'f') ||
        (h2 >= 'a' && h2 <= 'f') ||
        (v < 0x80 && !should_escape_byte(v, mode)) {
        has_noncanonical = true
      }
      i += 3
    } else if preserve_colon && c == ':' {
      has_noncanonical = true
      i += 1
    } else if c < 0x80 && (ascii_table[c] & mode) != 0 {
      i += 1
    } else {
      has_unescaped_literal = true
      i += 1
    }
  }
  if !has_noncanonical {
    return ""
  }
  if !has_unescaped_literal {
    return raw.to_owned()
  }
  // Preserve every existing `%XX` escape (and literal ':' when requested)
  // verbatim while escaping unencoded spans.
  let builder = StringBuilder(capacity=len + 8)
  let mut j = 0
  let mut span_start = 0
  while j < len {
    let ch = raw.unsafe_get(j)
    if ch == '%' {
      if span_start < j {
        write_escaped(builder, raw.unsafe_view(start=span_start, end=j), mode)
      }
      builder.write_view(raw.unsafe_view(start=j, end=j + 3))
      j += 3
      span_start = j
    } else if preserve_colon && ch == ':' {
      if span_start < j {
        write_escaped(builder, raw.unsafe_view(start=span_start, end=j), mode)
      }
      builder.write_char(':')
      j += 1
      span_start = j
    } else {
      j += 1
    }
  }
  if span_start < len {
    write_escaped(builder, raw.unsafe_view(start=span_start, end=len), mode)
  }
  builder.to_string()
}

///|
/// Percent-decodes a non-query component (`+` stays literal). Uses an
/// allocation-minimal ASCII fast path when all `%XX` escapes are `< 0x80` and
/// delegates to `@percent.decode` whenever non-ASCII UTF-8 escapes occur.
fn unescape_component(s : StringView) -> String raise UrlError {
  let len = s.length()
  let mut has_pct = false
  let mut has_non_ascii_pct = false
  let mut i = 0
  while i < len {
    if s.unsafe_get(i) == '%' {
      has_pct = true
      if i + 2 >= len {
        raise UrlError("invalid URL escape")
      }
      let h1 = s.unsafe_get(i + 1).to_int()
      let h2 = s.unsafe_get(i + 2).to_int()
      if !is_hex(h1) || !is_hex(h2) {
        raise UrlError("invalid URL escape")
      }
      if unhex(h1) >= 8 {
        has_non_ascii_pct = true
      }
      i += 3
    } else {
      i += 1
    }
  }
  if !has_pct {
    return s.to_owned()
  }
  if has_non_ascii_pct {
    return @percent.decode(s) catch {
      _ => raise UrlError("invalid URL escape")
    }
  }
  let builder = StringBuilder(capacity=len)
  let mut start = 0
  let mut j = 0
  while j < len {
    if s.unsafe_get(j) == '%' {
      if start < j {
        builder.write_view(s.unsafe_view(start~, end=j))
      }
      let b = (unhex(s.unsafe_get(j + 1).to_int()) << 4) |
        unhex(s.unsafe_get(j + 2).to_int())
      builder.write_char(b.unsafe_to_char())
      j += 3
      start = j
    } else {
      j += 1
    }
  }
  if start < len {
    builder.write_view(s.unsafe_view(start~, end=len))
  }
  builder.to_string()
}

///|
/// Decodes an `application/x-www-form-urlencoded` key or value (`+` -> space,
/// `%XX` -> UTF-8 bytes), delegating non-ASCII UTF-8 escapes to
/// `@percent.decode`.
fn unescape_query_component(s : StringView) -> String raise UrlError {
  let len = s.length()
  let mut has_pct = false
  let mut has_plus = false
  let mut has_non_ascii_pct = false
  let mut i = 0
  while i < len {
    let c = s.unsafe_get(i)
    if c == '%' {
      has_pct = true
      if i + 2 >= len {
        raise UrlError("invalid URL escape")
      }
      let h1 = s.unsafe_get(i + 1).to_int()
      let h2 = s.unsafe_get(i + 2).to_int()
      if !is_hex(h1) || !is_hex(h2) {
        raise UrlError("invalid URL escape")
      }
      if unhex(h1) >= 8 {
        has_non_ascii_pct = true
      }
      i += 3
    } else {
      if c == '+' {
        has_plus = true
      }
      i += 1
    }
  }
  if !has_pct && !has_plus {
    return s.to_owned()
  }
  if has_non_ascii_pct {
    if !has_plus {
      return @percent.decode(s) catch {
        _ => raise UrlError("invalid URL escape")
      }
    }
    let replaced = StringBuilder(capacity=len)
    let mut start = 0
    for k in 0..<len {
      if s.unsafe_get(k) == '+' {
        if start < k {
          replaced.write_view(s.unsafe_view(start~, end=k))
        }
        replaced.write_char(' ')
        start = k + 1
      }
    }
    if start < len {
      replaced.write_view(s.unsafe_view(start~, end=len))
    }
    return @percent.decode(replaced.to_string()) catch {
      _ => raise UrlError("invalid URL escape")
    }
  }
  let builder = StringBuilder(capacity=len)
  let mut start = 0
  let mut j = 0
  while j < len {
    let c = s.unsafe_get(j)
    if c == '+' {
      if start < j {
        builder.write_view(s.unsafe_view(start~, end=j))
      }
      builder.write_char(' ')
      j += 1
      start = j
    } else if c == '%' {
      if start < j {
        builder.write_view(s.unsafe_view(start~, end=j))
      }
      let b = (unhex(s.unsafe_get(j + 1).to_int()) << 4) |
        unhex(s.unsafe_get(j + 2).to_int())
      builder.write_char(b.unsafe_to_char())
      j += 3
      start = j
    } else {
      j += 1
    }
  }
  if start < len {
    builder.write_view(s.unsafe_view(start~, end=len))
  }
  builder.to_string()
}
