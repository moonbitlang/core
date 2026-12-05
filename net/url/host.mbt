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
/// Reports whether `port` is either empty or matches `^:[0-9]*$`.
fn valid_optional_port(port : StringView) -> Bool {
  let len = port.length()
  if len == 0 {
    return true
  }
  if port.unsafe_get(0) != ':' {
    return false
  }
  for i in 1..<len {
    let c = port.unsafe_get(i)
    if c < '0' || c > '9' {
      return false
    }
  }
  true
}

///|
/// Validates and unescapes a non-bracketed host (`reg-name[:port]`) according
/// to RFC 3986 §3.2.2. Percent-encoding is permitted for UTF-8 non-ASCII bytes
/// and RFC 3986 §6.2.2.2 unreserved ASCII characters (such as `%65` -> `e`);
/// percent-encoded delimiters, spaces, control bytes, and `%25` are rejected
/// outside IPv6 zone literals.
fn unescape_reg_name(s : StringView) -> String raise UrlError {
  let len = s.length()
  let mut has_pct = false
  let mut i = 0
  while i < len {
    let c = s.unsafe_get(i).to_int()
    if c == '%' {
      has_pct = true
      if i + 2 >= len {
        raise UrlError("invalid URL escape in host")
      }
      let h1 = s.unsafe_get(i + 1).to_int()
      let h2 = s.unsafe_get(i + 2).to_int()
      if !is_hex(h1) || !is_hex(h2) {
        raise UrlError("invalid URL escape in host")
      }
      let v = (unhex(h1) << 4) | unhex(h2)
      if v < 0x80 && !is_unreserved(v) {
        raise UrlError("invalid URL escape in host")
      }
      i += 3
    } else {
      if c < 0x80 && should_escape_byte(c, MODE_HOST) {
        raise UrlError("invalid character in host")
      }
      i += 1
    }
  }
  if !has_pct {
    return s.to_owned()
  }
  @percent.decode(s) catch {
    _ => raise UrlError("invalid UTF-8 escape in host")
  }
}

///|
/// Validates and unescapes an RFC 6874 IPv6 zone identifier starting at `%25`.
/// Only ASCII unreserved characters (`A-Z a-z 0-9 - . _ ~`) are allowed
/// unescaped, and `%XX` escapes may decode to unreserved chars, `'%'` (`%25`),
/// or `' '` (`%20`, for Windows interface names). The same decoded character
/// set is enforced by `validate_decoded_host` and `write_host_escaped`.
fn unescape_zone(s : StringView) -> String raise UrlError {
  let len = s.length()
  let builder = StringBuilder(capacity=len)
  let mut i = 0
  while i < len {
    let c = s.unsafe_get(i).to_int()
    if c == '%' {
      if i + 2 >= len {
        raise UrlError("invalid URL escape in host zone")
      }
      let h1 = s.unsafe_get(i + 1).to_int()
      let h2 = s.unsafe_get(i + 2).to_int()
      if !is_hex(h1) || !is_hex(h2) {
        raise UrlError("invalid URL escape in host zone")
      }
      let v = (unhex(h1) << 4) | unhex(h2)
      if !is_unreserved(v) && v != '%' && v != ' ' {
        raise UrlError("invalid URL escape in host zone")
      }
      builder.write_char(v.unsafe_to_char())
      i += 3
    } else if is_unreserved(c) {
      builder.write_char(c.unsafe_to_char())
      i += 1
    } else {
      raise UrlError("invalid character in host zone")
    }
  }
  builder.to_string()
}

///|
/// Validates a dotted-decimal IPv4 address (4 octets 0..255 with no leading
/// zeros), used for IPv4-embedded IPv6 literals such as `::ffff:192.0.2.1`.
fn is_valid_ipv4(s : StringView) -> Bool {
  let len = s.length()
  if len == 0 {
    return false
  }
  let mut i = 0
  for octet in 0..<4 {
    if octet > 0 {
      if i >= len || s.unsafe_get(i) != '.' {
        return false
      }
      i += 1
    }
    if i >= len {
      return false
    }
    let first = s.unsafe_get(i)
    if first < '0' || first > '9' {
      return false
    }
    let mut val = first.to_int() - '0'
    let mut digits = 1
    i += 1
    while i < len {
      let c = s.unsafe_get(i)
      if c < '0' || c > '9' {
        break
      }
      if first == '0' {
        // Leading zero in IPv4 octet is invalid per RFC 3986 & Go netip.
        return false
      }
      digits += 1
      if digits > 3 {
        return false
      }
      val = val * 10 + (c.to_int() - '0')
      i += 1
    }
    if val > 255 {
      return false
    }
  }
  i == len
}

///|
/// Validates a bare IPv6 address (without brackets or `%zone`), including
/// IPv4-embedded forms like `::ffff:192.0.2.1`, matching RFC 4291 / Go
/// `netip.ParseAddr` (strictly rejecting plain IPv4 and zero-length `::`).
fn is_valid_ipv6(s : StringView) -> Bool {
  let len = s.length()
  if len < 2 {
    return false
  }
  let mut i = 0
  let mut groups = 0
  let mut has_ellipsis = false
  if s.unsafe_get(0) == ':' {
    if s.unsafe_get(1) != ':' {
      return false
    }
    has_ellipsis = true
    i = 2
    if i == len {
      return true
    }
  }
  while i < len {
    if groups >= 8 {
      return false
    }
    // Check if the remainder starts an embedded IPv4 address (contains '.' before ':').
    let mut scan = i
    let mut saw_dot = false
    while scan < len {
      let ch = s.unsafe_get(scan)
      if ch == ':' {
        break
      }
      if ch == '.' {
        saw_dot = true
        break
      }
      scan += 1
    }
    if saw_dot {
      // Embedded IPv4 occupies the final 2 16-bit groups (32 bits).
      if !is_valid_ipv4(s.unsafe_view(start=i, end=len)) {
        return false
      }
      groups += 2
      i = len
      break
    }
    // Parse 1..4 hex digits.
    let mut digits = 0
    while i < len && is_hex(s.unsafe_get(i).to_int()) {
      digits += 1
      if digits > 4 {
        return false
      }
      i += 1
    }
    if digits == 0 {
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
      // Trailing single colon is invalid.
      return false
    }
    if s.unsafe_get(i) == ':' {
      if has_ellipsis {
        return false
      }
      has_ellipsis = true
      i += 1
      if i == len {
        break
      }
    }
  }
  if has_ellipsis {
    // `::` must elide at least one 16-bit group.
    groups < 8
  } else {
    groups == 8
  }
}

///|
/// Finds the first occurrence of `"%25"` in `s`, returning its index or `-1`.
fn find_pct25(s : StringView) -> Int32 {
  let len = s.length()
  let mut i = 0
  while i + 2 < len {
    if s.unsafe_get(i) == '%' &&
      s.unsafe_get(i + 1) == '2' &&
      s.unsafe_get(i + 2) == '5' {
      return i
    }
    i += 1
  }
  -1
}

///|
fn last_index_char(s : StringView, target : Char) -> Int32 {
  let target_u16 = target.to_int().to_uint16()
  let mut i = s.length() - 1
  while i >= 0 {
    if s.unsafe_get(i) == target_u16 {
      return i
    }
    i -= 1
  }
  -1
}

///|
fn index_char(s : StringView, target : Char) -> Int32 {
  let target_u16 = target.to_int().to_uint16()
  for i in 0..<s.length() {
    if s.unsafe_get(i) == target_u16 {
      return i
    }
  }
  -1
}

///|
/// Parses an authority host (`host[:port]` or `[ipv6[%25zone]][:port]`)
/// enforcing strict RFC 3986 §3.2.2 host and port syntax uniformly across all
/// schemes.
fn parse_host(host : StringView) -> String raise UrlError {
  let open_idx = last_index_char(host, '[')
  if open_idx > 0 {
    raise UrlError("invalid IP-literal")
  }
  if open_idx == 0 {
    let close_idx = index_char(host, ']')
    if close_idx < 0 {
      raise UrlError("missing ']' in host")
    }
    let colon_port = host.unsafe_view(start=close_idx + 1, end=host.length())
    if !valid_optional_port(colon_port) {
      raise UrlError("invalid port after host")
    }
    let inner = host.unsafe_view(start=1, end=close_idx)
    let zone_idx = find_pct25(inner)
    let unescaped_hostname = if zone_idx >= 0 {
      let addr_part = inner.unsafe_view(start=0, end=zone_idx)
      if !is_valid_ipv6(addr_part) {
        raise UrlError("invalid IPv6 host")
      }
      let zone_part = unescape_zone(
        inner.unsafe_view(start=zone_idx, end=inner.length()),
      )
      // `zone_part` starts with decoded '%' from `%25`; zone name must be non-empty.
      if zone_part.length() <= 1 {
        raise UrlError("empty IPv6 zone identifier")
      }
      addr_part.to_owned() + zone_part
    } else {
      if !is_valid_ipv6(inner) {
        raise UrlError("invalid IPv6 host")
      }
      inner.to_owned()
    }
    let builder = StringBuilder(
      capacity=unescaped_hostname.length() + colon_port.length() + 2,
    )
    builder.write_char('[')
    builder.write_string(unescaped_hostname)
    builder.write_char(']')
    builder.write_view(colon_port)
    return builder.to_string()
  }
  let first_colon = index_char(host, ':')
  if first_colon >= 0 &&
    !valid_optional_port(host.unsafe_view(start=first_colon, end=host.length())) {
    raise UrlError("invalid port after host")
  }
  unescape_reg_name(host)
}

///|
/// Validates an already-decoded host passed to `Url::Url(...)` (e.g.
/// `"example.com:8080"`, `"[::1]:8080"`, `"[fe80::1%en0]:8080"`, `"中.com"`).
fn validate_decoded_host(host : StringView) -> String raise UrlError {
  if host.length() == 0 {
    return ""
  }
  if contains_ctl(host) {
    raise UrlError("invalid control character in host")
  }
  let open_idx = last_index_char(host, '[')
  if open_idx > 0 {
    raise UrlError("invalid IP-literal")
  }
  if open_idx == 0 {
    let close_idx = index_char(host, ']')
    if close_idx < 0 {
      raise UrlError("missing ']' in host")
    }
    let colon_port = host.unsafe_view(start=close_idx + 1, end=host.length())
    if !valid_optional_port(colon_port) {
      raise UrlError("invalid port after host")
    }
    let inner = host.unsafe_view(start=1, end=close_idx)
    let pct_idx = index_char(inner, '%')
    if pct_idx >= 0 {
      let addr_part = inner.unsafe_view(start=0, end=pct_idx)
      let zone_part = inner.unsafe_view(start=pct_idx + 1, end=inner.length())
      if !is_valid_ipv6(addr_part) {
        raise UrlError("invalid IPv6 host")
      }
      if zone_part.length() == 0 {
        raise UrlError("empty IPv6 zone identifier")
      }
      for i in 0..<zone_part.length() {
        let c = zone_part.unsafe_get(i).to_int()
        if !is_unreserved(c) && c != '%' && c != ' ' {
          raise UrlError("invalid character in host zone")
        }
      }
    } else if !is_valid_ipv6(inner) {
      raise UrlError("invalid IPv6 host")
    }
    return host.to_owned()
  }
  let first_colon = index_char(host, ':')
  if first_colon >= 0 &&
    !valid_optional_port(host.unsafe_view(start=first_colon, end=host.length())) {
    raise UrlError("invalid port after host")
  }
  for i in 0..<host.length() {
    let c = host.unsafe_get(i).to_int()
    if c < 0x80 && should_escape_byte(c, MODE_HOST) {
      raise UrlError("invalid character in host")
    }
  }
  host.to_owned()
}

///|
/// Serializes a validated host into `builder`, encoding RFC 6874 IPv6 zone
/// identifiers (`%` -> `%25`, space -> `%20`) and non-ASCII reg-names.
fn write_host_escaped(builder : StringBuilder, host : String) -> Unit {
  let len = host.length()
  if len == 0 {
    return
  }
  if host.unsafe_get(0) == '[' {
    let pct_idx = index_char(host, '%')
    if pct_idx < 0 {
      builder.write_string(host)
      return
    }
    let close_idx = index_char(host, ']')
    builder.write_view(host.unsafe_view(start=0, end=pct_idx))
    // Escape '%' as %25 and zone bytes outside unreserved (e.g. ' ' -> %20, '%' -> %25).
    let zone_end = if close_idx >= 0 { close_idx } else { len }
    for i in pct_idx..<zone_end {
      let c = host.unsafe_get(i).to_int()
      if is_unreserved(c) {
        builder.write_char(c.unsafe_to_char())
      } else {
        write_pct(builder, c)
      }
    }
    if close_idx >= 0 {
      builder.write_view(host.unsafe_view(start=close_idx, end=len))
    }
    return
  }
  write_escaped(builder, host, MODE_HOST)
}

///|
/// Separates `host` and `port` from `host_port`, stripping brackets from IPv6
/// literals (matching Go 1.26.5 `URL.Hostname` / `URL.Port`).
fn split_host_port(host_port : String) -> (String, String) {
  let len = host_port.length()
  let mut host : StringView = host_port
  let mut port : StringView = ""
  let colon = last_index_char(host, ':')
  if colon >= 0 && valid_optional_port(host.unsafe_view(start=colon, end=len)) {
    port = host.unsafe_view(start=colon + 1, end=len)
    host = host.unsafe_view(start=0, end=colon)
  }
  let hlen = host.length()
  if hlen >= 2 && host.unsafe_get(0) == '[' && host.unsafe_get(hlen - 1) == ']' {
    host = host.unsafe_view(start=1, end=hlen - 1)
  }
  (host.to_owned(), port.to_owned())
}
