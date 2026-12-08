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
fn is_scheme_char(cu : Int32) -> Bool {
  is_alpha(cu) || is_digit(cu) || cu == '+' || cu == '-' || cu == '.'
}

///|
/// RFC 3986 §2.3: unreserved = ALPHA / DIGIT / "-" / "." / "_" / "~"
fn is_unreserved(cu : Int32) -> Bool {
  is_alpha(cu) ||
  is_digit(cu) ||
  cu == '-' ||
  cu == '.' ||
  cu == '_' ||
  cu == '~'
}

///|
/// RFC 3986 §2.2: sub-delims = "!" / "$" / "&" / "'" / "(" / ")" / "*" / "+" / "," / ";" / "="
fn is_sub_delim(cu : Int32) -> Bool {
  match cu {
    '!' | '$' | '&' | '\'' | '(' | ')' | '*' | '+' | ',' | ';' | '=' => true
    _ => false
  }
}

///|
/// RFC 3986 §3.3: pchar (excluding pct-encoded) = unreserved / sub-delims / ":" / "@"
fn is_pchar_unencoded(cu : Int32) -> Bool {
  is_unreserved(cu) || is_sub_delim(cu) || cu == ':' || cu == '@'
}

///|
fn is_ctl(cu : Int32) -> Bool {
  cu < 0x20 || cu == 0x7F
}

///|
fn contains_ctl(s : StringView) -> Bool {
  s.any(c => c < ' ' || c == '\u{007F}')
}

///|
/// Validates a scheme per RFC 3986 §3.1 and returns its ASCII-lowercased form.
fn validate_and_lower_scheme(s : StringView) -> String raise Malformed {
  let len = s.length()
  if len == 0 || !is_alpha(s.unsafe_get(0).to_int()) {
    raise InvalidScheme
  }
  let mut i = 1
  while i < len {
    if !is_scheme_char(s.unsafe_get(i).to_int()) {
      raise InvalidScheme
    }
    i += 1
  }
  s.to_lower().to_owned()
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
fn validate_pct_chars(
  s : StringView,
  allowed : (Int32) -> Bool,
  on_invalid : Malformed,
) -> Unit raise Malformed {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu == '%' {
      ignore(read_pct_byte(s, i, len))
      i += 3
    } else if allowed(cu) {
      i += 1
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
  validate_pct_chars(
    s,
    cu => is_unreserved(cu) || is_sub_delim(cu) || (allow_colon && cu == ':'),
    InvalidUserinfo,
  )
}

///|
/// Validates wire-form path characters: *( pchar / "/" ).
fn validate_path_chars(s : StringView) -> Unit raise Malformed {
  validate_pct_chars(s, cu => is_pchar_unencoded(cu) || cu == '/', InvalidPath)
}

///|
/// Validates wire-form query or fragment characters: *( pchar / "/" / "?" ).
fn validate_query_or_fragment(
  s : StringView,
  is_query~ : Bool,
) -> Unit raise Malformed {
  validate_pct_chars(
    s,
    cu => is_pchar_unencoded(cu) || cu == '/' || cu == '?',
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
  match inner.split_once("%") {
    None => is_valid_ipv6_addr(inner)
    Some((addr, after_pct)) => {
      // RFC 6874: zone delimiter MUST be "%25" followed by non-empty ZoneID.
      guard after_pct.strip_prefix("25") is Some(zone) && !zone.is_empty() else {
        return false
      }
      if !is_valid_ipv6_addr(addr) {
        return false
      }
      // Validate ZoneID = 1*( unreserved / pct-encoded ), rejecting control bytes.
      let len = zone.length()
      let mut j = 0
      while j < len {
        let cu = zone.unsafe_get(j).to_int()
        if cu == '%' {
          if j + 2 >= len {
            return false
          }
          let hi = hex_value(zone.unsafe_get(j + 1).to_int())
          let lo = hex_value(zone.unsafe_get(j + 2).to_int())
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
    if cu == '[' || cu == ']' {
      raise InvalidIpLiteral
    }
    if cu == '%' {
      let bytes = @buffer.Buffer()
      while i < len && host.unsafe_get(i) == '%' {
        let b = read_pct_byte(host, i, len)
        // Per RFC 3986 + Go security rule, %-encoding in reg-name is only
        // permitted for non-ASCII bytes (>= 0x80).
        if b < 0x80 {
          raise InvalidEscape
        }
        bytes.write_byte(b.to_byte())
        i += 3
      }
      // Require percent-encoded non-ASCII runs in reg-name to be valid UTF-8
      // so invalid/overlong sequences such as %FF or %C0%AF are rejected.
      ignore(@utf8.decode(bytes.contents()) catch { _ => raise InvalidUtf8 })
    } else if is_unreserved(cu) || is_sub_delim(cu) {
      i += 1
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
  if host.strip_prefix("[") is Some(rest) {
    guard rest.strip_suffix("]") is Some(inner) && is_valid_ipv6_literal(inner) else {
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
  if host_port.is_empty() {
    return ("", None)
  }
  if host_port.strip_prefix("[") is Some(rest) {
    guard rest.split_once("]") is Some((inner, after)) else {
      raise InvalidIpLiteral
    }
    if !is_valid_ipv6_literal(inner) {
      raise InvalidIpLiteral
    }
    let host = host_port.unsafe_view(start=0, end=inner.length() + 2).to_owned()
    if after.is_empty() {
      return (host, None)
    }
    guard after.strip_prefix(":") is Some(port_digits) else {
      raise InvalidPort
    }
    return (host, parse_port_opt(port_digits))
  }
  match host_port.split_once(":") {
    Some((h, p)) => {
      validate_reg_name(h)
      (h.to_owned(), parse_port_opt(p))
    }
    None => {
      validate_reg_name(host_port)
      (host_port.to_owned(), None)
    }
  }
}
