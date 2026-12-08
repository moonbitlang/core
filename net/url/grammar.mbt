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
const FLAG_USERINFO : Int32 = 2

///|
const FLAG_PATH : Int32 = 4

///|
const FLAG_QF : Int32 = 8

///|
/// Precomputed RFC 3986 character class table for ASCII `0x00..=0x7F` (128 B).
/// - `unreserved`: `ALPHA / DIGIT / "-" / "." / "_" / "~"`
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
fn is_unreserved(cu : Int32) -> Bool {
  cu < 128 && (ascii_class.unsafe_get(cu).to_int() & FLAG_UNRESERVED) != 0
}

///|
fn is_ctl(cu : Int32) -> Bool {
  cu < 0x20 || cu == 0x7F
}

///|
fn contains_ctl(s : StringView) -> Bool {
  for i in 0..<s.length() {
    let cu = s[i].to_int()
    if cu < 0x20 || cu == 0x7F {
      return true
    }
  }
  false
}

///|
/// Validates a scheme per RFC 3986 §3.1 and returns its ASCII-lowercased form.
fn validate_and_lower_scheme(s : StringView) -> String raise Malformed {
  guard s is ['A'..<='Z' | 'a'..<='z' as first, .. rest] else {
    raise InvalidScheme
  }
  let mut has_upper = first <= 'Z'
  for rest = rest {
    match rest {
      [] => break
      ['A'..<='Z', .. tail] => {
        has_upper = true
        continue tail
      }
      ['a'..<='z' | '0'..<='9' | '+' | '-' | '.', .. tail] => continue tail
      _ => raise InvalidScheme
    }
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
  for i in 0..<s.length() {
    let cu = s.unsafe_get(i).to_int()
    if cu < '0' || cu > '9' {
      raise InvalidPort
    }
    val = val * 10 + (cu - '0')
    if val > 65535 {
      raise InvalidPort
    }
  }
  Some(val.to_uint16())
}

///|
/// Validates an RFC 3986 §3.2.2 IPv4address (`dec-octet "." dec-octet "." dec-octet "." dec-octet`).
/// Leading zeros (other than a single "0") are rejected per RFC 3986.
fn is_valid_ipv4(s : StringView) -> Bool {
  let mut rest = s
  for octets in 0..<4 {
    if octets > 0 {
      guard rest is ['.', .. next] else { return false }
      rest = next
    }
    guard rest is ['0'..<='9' as first, .. next] else { return false }
    let mut val = first.to_int() - '0'
    let mut digits = 1
    rest = next
    while rest is ['0'..<='9' as ch, .. tail] {
      val = val * 10 + (ch.to_int() - '0')
      if val > 255 {
        return false
      }
      digits += 1
      rest = tail
    }
    // Reject leading zeros such as "01" or "00".
    if digits > 1 && first == '0' {
      return false
    }
  }
  rest.is_empty()
}

///|
/// Validates an RFC 3986 §3.2.2 IPv6address (without brackets or zone ID).
fn is_valid_ipv6_addr(s : StringView) -> Bool {
  let (init_rest, init_dc) = match s {
    [.. "::", .. tail] => (tail, true)
    [':', ..] | [] => return false
    _ => (s, false)
  }
  let mut rest = init_rest
  let mut seen_double_colon = init_dc
  let mut groups = 0
  while !rest.is_empty() {
    if groups >= 8 {
      return false
    }
    // Scan a hex group or possible trailing IPv4 address.
    let seg_start = rest
    let len = rest.length()
    let mut hex_count = 0
    while hex_count < len && hex_value(rest.unsafe_get(hex_count).to_int()) >= 0 {
      hex_count += 1
    }
    rest = rest.unsafe_view(start=hex_count, end=len)
    // Check if this segment is actually an embedded IPv4 address (contains '.').
    if rest is ['.', ..] {
      // IPv4 takes 2 groups (32 bits) and must be the remainder of the string.
      if groups > 6 || !is_valid_ipv4(seg_start) {
        return false
      }
      groups += 2
      break
    }
    if hex_count == 0 || hex_count > 4 {
      return false
    }
    groups += 1
    match rest {
      [] => break
      [.. "::", .. tail] =>
        if seen_double_colon {
          return false
        } else {
          seen_double_colon = true
          rest = tail
        }
      [':', .. tail] if !tail.is_empty() => rest = tail
      _ => return false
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
      guard inner.unsafe_view(start=pct_idx, end=inner.length())
        is [.. "%25", .. zone] &&
        !zone.is_empty() else {
        return false
      }
      if !is_valid_ipv6_addr(inner.unsafe_view(start=0, end=pct_idx)) {
        return false
      }
      // Validate ZoneID = 1*( unreserved / pct-encoded ), rejecting control bytes.
      let zlen = zone.length()
      let mut j = 0
      while j < zlen {
        let cu = zone.unsafe_get(j).to_int()
        if cu == '%' {
          if j + 2 >= zlen {
            return false
          }
          let hi = hex_value(zone.unsafe_get(j + 1).to_int())
          let lo = hex_value(zone.unsafe_get(j + 2).to_int())
          if hi < 0 || lo < 0 || is_ctl((hi << 4) | lo) {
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
  match host {
    [] => ()
    ['[', .. inner, ']'] =>
      if !is_valid_ipv6_literal(inner) {
        raise InvalidIpLiteral
      }
    ['[', ..] => raise InvalidIpLiteral
    _ => validate_reg_name(host)
  }
}

///|
/// Parses and validates an authority's `host[:port]` subcomponent into
/// `(wire_host, optional_port)`.
fn parse_host_port(host_port : StringView) -> (String, UInt16?) raise Malformed {
  match host_port {
    [] => ("", None)
    ['[', ..] => {
      guard host_port.find_code_unit(']') is Some(close_idx) else {
        raise InvalidIpLiteral
      }
      let inner = host_port.unsafe_view(start=1, end=close_idx)
      if !is_valid_ipv6_literal(inner) {
        raise InvalidIpLiteral
      }
      let host = host_port.unsafe_view(start=0, end=close_idx + 1).to_owned()
      match host_port.unsafe_view(start=close_idx + 1, end=host_port.length()) {
        [] => (host, None)
        [':', .. port_part] => (host, parse_port_opt(port_part))
        _ => raise InvalidPort
      }
    }
    _ =>
      match host_port.find_code_unit(':') {
        Some(colon_idx) => {
          let h = host_port.unsafe_view(start=0, end=colon_idx)
          let p = host_port.unsafe_view(
            start=colon_idx + 1,
            end=host_port.length(),
          )
          validate_reg_name(h)
          (h.to_owned(), parse_port_opt(p))
        }
        None => {
          validate_reg_name(host_port)
          (host_port.to_owned(), None)
        }
      }
  }
}
