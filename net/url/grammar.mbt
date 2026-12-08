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
/// Bitmask flags for ASCII characters (`0..=127`) used for single-lookup
/// RFC 3986 validation and query encoding.
const FLAG_UNRESERVED : Int32 = 1

///|
const FLAG_SCHEME : Int32 = 2

///|
const FLAG_USERINFO : Int32 = 4

///|
const FLAG_PATH : Int32 = 8

///|
const FLAG_QF : Int32 = 16

///|
/// Precomputed RFC 3986 character class table for ASCII `0x00..=0x7F` (128 B).
/// - `unreserved`: `ALPHA / DIGIT / "-" / "." / "_" / "~"`
/// - `scheme`: `ALPHA / DIGIT / "+" / "-" / "."`
/// - `userinfo` (excluding `:`): `unreserved / sub-delims`
/// - `path` (unencoded): `unreserved / sub-delims / ":" / "@" / "/"`
/// - `query`/`fragment` (unencoded): `path / "?"`
let ascii_class : Bytes = Bytes::makei(128, c => {
  let mut flags = 0
  let is_alnum = (c >= 'a' && c <= 'z') ||
    (c >= 'A' && c <= 'Z') ||
    (c >= '0' && c <= '9')
  let is_unres = is_alnum || c == '-' || c == '.' || c == '_' || c == '~'
  let is_sub = match c {
    '!' | '$' | '&' | '\'' | '(' | ')' | '*' | '+' | ',' | ';' | '=' => true
    _ => false
  }
  if is_unres {
    flags = flags | FLAG_UNRESERVED | FLAG_USERINFO | FLAG_PATH | FLAG_QF
  }
  if is_sub {
    flags = flags | FLAG_USERINFO | FLAG_PATH | FLAG_QF
  }
  if is_alnum || c == '+' || c == '-' || c == '.' {
    flags = flags | FLAG_SCHEME
  }
  if c == ':' || c == '@' || c == '/' {
    flags = flags | FLAG_PATH | FLAG_QF
  }
  if c == '?' {
    flags = flags | FLAG_QF
  }
  flags.to_byte()
})

///|
fn hex_value(cu : Int32) -> Int32 {
  match cu {
    '0'..<='9' => cu - '0'
    'a'..<='f' => cu - 'a' + 10
    'A'..<='F' => cu - 'A' + 10
    _ => -1
  }
}

///|
fn is_alpha(cu : Int32) -> Bool {
  (cu >= 'a' && cu <= 'z') || (cu >= 'A' && cu <= 'Z')
}

///|
fn is_digit(cu : Int32) -> Bool {
  cu >= '0' && cu <= '9'
}

///|
fn is_unreserved(cu : Int32) -> Bool {
  cu < 128 && (ascii_class.unsafe_get(cu).to_int() & FLAG_UNRESERVED) != 0
}

///|
fn is_ctl(cu : Int32) -> Bool {
  cu < 0x20 || cu == 0x7F
}

///|
fn contains_ctl(s : StringView) -> Bool {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu < 0x20 || cu == 0x7F {
      return true
    }
    i += 1
  }
  false
}

///|
/// Validates a scheme per RFC 3986 §3.1 and returns its ASCII-lowercased form.
fn validate_and_lower_scheme(s : StringView) -> String raise Malformed {
  let len = s.length()
  if len == 0 {
    raise InvalidScheme
  }
  let first = s.unsafe_get(0).to_int()
  if !is_alpha(first) {
    raise InvalidScheme
  }
  let mut has_upper = first <= 'Z'
  let mut i = 1
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu >= 128 || (ascii_class.unsafe_get(cu).to_int() & FLAG_SCHEME) == 0 {
      raise InvalidScheme
    }
    if cu >= 'A' && cu <= 'Z' {
      has_upper = true
    }
    i += 1
  }
  if has_upper {
    s.to_lower().to_owned()
  } else {
    s.to_owned()
  }
}

///|
/// Validates a percent-escape starting at `i` (`s[i] == '%'`), returning the
/// decoded byte value (`0..=255`).
fn read_pct_byte(
  s : StringView,
  i : Int32,
  len : Int32,
) -> Int32 raise Malformed {
  if i + 2 >= len {
    raise InvalidEscape
  }
  let hi = hex_value(s.unsafe_get(i + 1).to_int())
  let lo = hex_value(s.unsafe_get(i + 2).to_int())
  if hi < 0 || lo < 0 {
    raise InvalidEscape
  }
  (hi << 4) | lo
}

///|
/// Reads a UTF-8 continuation byte `%XX` (`0x80..=0xBF`) at `s[i..i+3]`.
fn read_pct_cont(
  s : StringView,
  i : Int32,
  len : Int32,
  invalid_utf8_err~ : Bool,
) -> Int32 raise Malformed {
  if i >= len || s.unsafe_get(i) != '%' {
    if invalid_utf8_err {
      raise InvalidUtf8
    }
    raise InvalidEscape
  }
  let b = read_pct_byte(s, i, len)
  if (b & 0xC0) != 0x80 {
    if invalid_utf8_err && b >= 0x80 {
      raise InvalidUtf8
    }
    raise InvalidEscape
  }
  b & 0x3F
}

///|
/// Decodes a non-ASCII (`b0 >= 0x80`) percent-encoded UTF-8 scalar value
/// starting at `i` (where `b0` is the already-decoded first byte at `s[i..i+3]`).
/// Returns the decoded Unicode scalar value (`0x80..=0x10FFFF`); callers advance
/// `i` by `pct_utf8_len(b0)`.
fn read_pct_utf8_non_ascii(
  s : StringView,
  i : Int32,
  len : Int32,
  b0 : Int32,
  invalid_utf8_err~ : Bool,
) -> Int32 raise Malformed {
  if b0 >= 0xC2 && b0 <= 0xDF {
    let c1 = read_pct_cont(s, i + 3, len, invalid_utf8_err~)
    ((b0 & 0x1F) << 6) | c1
  } else if b0 >= 0xE0 && b0 <= 0xEF {
    let c1 = read_pct_cont(s, i + 3, len, invalid_utf8_err~)
    let c2 = read_pct_cont(s, i + 6, len, invalid_utf8_err~)
    let cp = ((b0 & 0x0F) << 12) | (c1 << 6) | c2
    // Reject overlong 3-byte sequences (< 0x800) and UTF-16 surrogates.
    if cp < 0x800 || (cp >= 0xD800 && cp <= 0xDFFF) {
      if invalid_utf8_err {
        raise InvalidUtf8
      }
      raise InvalidEscape
    }
    cp
  } else if b0 >= 0xF0 && b0 <= 0xF4 {
    let c1 = read_pct_cont(s, i + 3, len, invalid_utf8_err~)
    let c2 = read_pct_cont(s, i + 6, len, invalid_utf8_err~)
    let c3 = read_pct_cont(s, i + 9, len, invalid_utf8_err~)
    let cp = ((b0 & 0x07) << 18) | (c1 << 12) | (c2 << 6) | c3
    // Reject overlong 4-byte sequences (< 0x10000) and > U+10FFFF.
    if cp < 0x10000 || cp > 0x10FFFF {
      if invalid_utf8_err {
        raise InvalidUtf8
      }
      raise InvalidEscape
    }
    cp
  } else if invalid_utf8_err {
    raise InvalidUtf8
  } else {
    raise InvalidEscape
  }
}

///|
fn pct_utf8_len(b0 : Int32) -> Int32 {
  if b0 <= 0xDF {
    6
  } else if b0 <= 0xEF {
    9
  } else {
    12
  }
}

///|
fn validate_mask_chars(
  s : StringView,
  mask : Int32,
  on_invalid : Malformed,
) -> Unit raise Malformed {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu < 128 && (ascii_class.unsafe_get(cu).to_int() & mask) != 0 {
      i += 1
    } else if cu == '%' {
      ignore(read_pct_byte(s, i, len))
      i += 3
    } else {
      raise on_invalid
    }
  }
}

///|
/// Validates wire-form userinfo subcomponent (`allow_colon = false` for
/// username so it cannot split into a password, `true` for password).
fn validate_userinfo_part(
  s : StringView,
  allow_colon~ : Bool,
) -> Unit raise Malformed {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu < 128 &&
      (
        (ascii_class.unsafe_get(cu).to_int() & FLAG_USERINFO) != 0 ||
        (allow_colon && cu == ':')
      ) {
      i += 1
    } else if cu == '%' {
      ignore(read_pct_byte(s, i, len))
      i += 3
    } else {
      raise InvalidUserinfo
    }
  }
}

///|
/// Validates wire-form path characters: *( pchar / "/" ).
fn validate_path_chars(s : StringView) -> Unit raise Malformed {
  validate_mask_chars(s, FLAG_PATH, InvalidPath)
}

///|
/// Validates wire-form query or fragment characters: *( pchar / "/" / "?" ).
fn validate_query_or_fragment(
  s : StringView,
  is_query~ : Bool,
) -> Unit raise Malformed {
  validate_mask_chars(
    s,
    FLAG_QF,
    if is_query {
      InvalidQuery
    } else {
      InvalidFragment
    },
  )
}

///|
/// Parses an optional port after `':'` as a 16-bit unsigned integer (`0..=65535`).
/// An empty port (`""`, as in `http://example.com:/`) returns `None`.
fn parse_port_opt(s : StringView) -> UInt16? raise Malformed {
  if s.is_empty() {
    return None
  }
  let mut val = 0
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if !is_digit(cu) {
      raise InvalidPort
    }
    val = val * 10 + (cu - '0')
    if val > 65535 {
      raise InvalidPort
    }
    i += 1
  }
  Some(val.to_uint16())
}

///|
/// Validates an RFC 3986 §3.2.2 IPv4address (`dec-octet "." dec-octet "." dec-octet "." dec-octet`).
/// Leading zeros (other than a single "0") are rejected per RFC 3986.
fn is_valid_ipv4(s : StringView) -> Bool {
  let len = s.length()
  let mut i = 0
  let mut octets = 0
  while octets < 4 {
    if octets > 0 {
      if i >= len || s.unsafe_get(i) != '.' {
        return false
      }
      i += 1
    }
    if i >= len {
      return false
    }
    let start = i
    let first = s.unsafe_get(i).to_int()
    if !is_digit(first) {
      return false
    }
    let mut val = 0
    while i < len && is_digit(s.unsafe_get(i).to_int()) {
      let d = s.unsafe_get(i).to_int() - '0'
      val = val * 10 + d
      if val > 255 {
        return false
      }
      i += 1
    }
    // Reject leading zeros such as "01" or "00".
    if i - start > 1 && first == '0' {
      return false
    }
    octets += 1
  }
  i == len
}

///|
/// Validates an RFC 3986 §3.2.2 IPv6address (without brackets or zone ID).
fn is_valid_ipv6_addr(s : StringView) -> Bool {
  let len = s.length()
  if len < 2 {
    return false
  }
  let mut i = 0
  let mut groups = 0
  let mut seen_double_colon = false
  // Handle leading "::"
  if s.unsafe_get(0) == ':' {
    if s.unsafe_get(1) != ':' {
      return false
    }
    seen_double_colon = true
    i = 2
    if i == len {
      return true
    }
  }
  while i < len {
    if groups >= 8 {
      return false
    }
    // Scan a hex group or possible trailing IPv4 address.
    let seg_start = i
    let mut hex_count = 0
    while i < len && hex_value(s.unsafe_get(i).to_int()) >= 0 {
      hex_count += 1
      i += 1
    }
    // Check if this segment is actually an embedded IPv4 address (contains '.').
    if i < len && s.unsafe_get(i) == '.' {
      // IPv4 takes 2 groups (32 bits) and must be the remainder of the string.
      if groups > 6 {
        return false
      }
      if !is_valid_ipv4(s.unsafe_view(start=seg_start, end=len)) {
        return false
      }
      groups += 2
      i = len
      break
    }
    if hex_count == 0 || hex_count > 4 {
      return false
    }
    groups += 1
    if i == len {
      break
    }
    if s.unsafe_get(i) != ':' {
      return false
    }
    i += 1
    if i == len {
      // Trailing single ':' is invalid.
      return false
    }
    if s.unsafe_get(i) == ':' {
      if seen_double_colon {
        return false
      }
      seen_double_colon = true
      i += 1
      // Trailing "::" is valid.
      if i == len {
        break
      }
    }
  }
  if seen_double_colon {
    groups < 8
  } else {
    groups == 8
  }
}

///|
/// Validates the inner content of an RFC 3986 + RFC 6874 IP-literal `[...]`,
/// i.e., `IPv6address [ "%25" ZoneID ]`.
fn is_valid_ipv6_literal(inner : StringView) -> Bool {
  if inner.is_empty() {
    return false
  }
  match inner.find_code_unit('%') {
    None => is_valid_ipv6_addr(inner)
    Some(pct_idx) => {
      // RFC 6874: zone delimiter MUST be "%25" followed by non-empty ZoneID.
      let len = inner.length()
      if pct_idx + 3 >= len ||
        inner.unsafe_get(pct_idx + 1) != '2' ||
        inner.unsafe_get(pct_idx + 2) != '5' {
        return false
      }
      if !is_valid_ipv6_addr(inner.unsafe_view(start=0, end=pct_idx)) {
        return false
      }
      // Validate ZoneID = 1*( unreserved / pct-encoded ), rejecting control bytes.
      let mut j = pct_idx + 3
      while j < len {
        let cu = inner.unsafe_get(j).to_int()
        if cu == '%' {
          if j + 2 >= len {
            return false
          }
          let hi = hex_value(inner.unsafe_get(j + 1).to_int())
          let lo = hex_value(inner.unsafe_get(j + 2).to_int())
          if hi < 0 || lo < 0 {
            return false
          }
          let b = (hi << 4) | lo
          if is_ctl(b) {
            return false
          }
          j += 3
        } else if is_unreserved(cu) {
          j += 1
        } else {
          return false
        }
      }
      true
    }
  }
}

///|
/// Validates a non-bracketed `reg-name` host (without `:port`).
fn validate_reg_name(host : StringView) -> Unit raise Malformed {
  let len = host.length()
  let mut i = 0
  while i < len {
    let cu = host.unsafe_get(i).to_int()
    if cu < 128 && (ascii_class.unsafe_get(cu).to_int() & FLAG_USERINFO) != 0 {
      i += 1
    } else if cu == '[' || cu == ']' {
      raise InvalidIpLiteral
    } else if cu == '%' {
      let b0 = read_pct_byte(host, i, len)
      // Per RFC 3986 + Go security rule, %-encoding in reg-name is only
      // permitted for valid UTF-8 non-ASCII byte sequences (>= 0x80).
      if b0 < 0x80 {
        raise InvalidEscape
      }
      ignore(read_pct_utf8_non_ascii(host, i, len, b0, invalid_utf8_err=true))
      i += pct_utf8_len(b0)
    } else {
      raise InvalidHost
    }
  }
}

///|
/// Validates a standalone wire-form RFC 3986 host (without `:port`):
/// either `[IPv6address[%25ZoneID]]` or a `reg-name`.
fn validate_host(host : StringView) -> Unit raise Malformed {
  if host.is_empty() {
    return
  }
  if host.unsafe_get(0) == '[' {
    let len = host.length()
    if len < 2 || host.unsafe_get(len - 1) != ']' {
      raise InvalidIpLiteral
    }
    if !is_valid_ipv6_literal(host.unsafe_view(start=1, end=len - 1)) {
      raise InvalidIpLiteral
    }
    return
  }
  validate_reg_name(host)
}

///|
/// Parses and validates an authority's `host[:port]` subcomponent into
/// `(wire_host, optional_port)`.
fn parse_host_port(host_port : StringView) -> (String, UInt16?) raise Malformed {
  let len = host_port.length()
  if len == 0 {
    return ("", None)
  }
  if host_port.unsafe_get(0) == '[' {
    guard host_port.find_code_unit(']') is Some(close_idx) else {
      raise InvalidIpLiteral
    }
    let inner = host_port.unsafe_view(start=1, end=close_idx)
    if !is_valid_ipv6_literal(inner) {
      raise InvalidIpLiteral
    }
    let host = host_port.unsafe_view(start=0, end=close_idx + 1).to_owned()
    let after = close_idx + 1
    if after == len {
      return (host, None)
    }
    if host_port.unsafe_get(after) != ':' {
      raise InvalidPort
    }
    return (
      host,
      parse_port_opt(host_port.unsafe_view(start=after + 1, end=len)),
    )
  }
  match host_port.find_code_unit(':') {
    Some(colon_idx) => {
      let h = host_port.unsafe_view(start=0, end=colon_idx)
      let p = host_port.unsafe_view(start=colon_idx + 1, end=len)
      validate_reg_name(h)
      (h.to_owned(), parse_port_opt(p))
    }
    None => {
      validate_reg_name(host_port)
      (host_port.to_owned(), None)
    }
  }
}
