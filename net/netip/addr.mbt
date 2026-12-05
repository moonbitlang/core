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
/// An immutable IPv4 or IPv6 address (with optional IPv6 scoped addressing
/// zone), mirroring Go's `net/netip.Addr`.
///
/// IPv4 addresses and IPv4-mapped IPv6 addresses (`::ffff:a.b.c.d`) are
/// distinct values: `is_v4()` is `false` and `is_v6()` is `true` for
/// IPv4-mapped IPv6 addresses.
#valtype
#derive(Eq, Hash)
struct Addr {
  is_v6 : Bool
  hi : UInt64
  lo : UInt64
  zone : String
}

///|
/// Creates an IPv4 address from four octets in network byte order.
pub fn Addr::from_v4(a : Byte, b : Byte, c : Byte, d : Byte) -> Addr {
  let lo = (a.to_uint64() << 24) |
    (b.to_uint64() << 16) |
    (c.to_uint64() << 8) |
    d.to_uint64()
  { is_v6: false, hi: 0UL, lo, zone: "", }
}

///|
/// Creates an IPv6 address from a 16-byte big-endian slice, with an optional
/// scoped addressing zone.
///
/// An IPv4-mapped IPv6 address (`::ffff:0:0/96`) is preserved as an IPv6
/// address. An empty `zone` means no zone. Raises `ParseError` if
/// `bytes.length() != 16`.
pub fn Addr::from_v6(
  bytes : BytesView,
  zone~ : String = "",
) -> Addr raise ParseError {
  if bytes.length() != 16 {
    raise ParseError("IPv6 address must be exactly 16 bytes")
  }
  let mut hi = 0UL
  for i in 0..<8 {
    hi = (hi << 8) | bytes.unsafe_get(i).to_uint64()
  }
  let mut lo = 0UL
  for i in 8..<16 {
    lo = (lo << 8) | bytes.unsafe_get(i).to_uint64()
  }
  { is_v6: true, hi, lo, zone, }
}

///|
/// Parses an IPv4 dotted-decimal octet sequence in `src[start:end]` into a
/// big-endian 32-bit value packed into the low 32 bits of a `UInt64`.
///
/// Rejects leading zeros (such as `01.2.3.4`), values > 255, missing or extra
/// octets, and any non-ASCII-digit characters.
fn parse_ipv4_range(
  src : StringView,
  start : Int32,
  end : Int32,
) -> UInt64 raise ParseError {
  let mut ip = 0UL
  let mut val = 0
  let mut octets = 0
  let mut digits = 0
  for i in start..<end {
    let cu = src.unsafe_get(i)
    if cu >= '0' && cu <= '9' {
      if digits == 1 && val == 0 {
        raise ParseError("IPv4 field has octet with leading zero")
      }
      val = val * 10 + (cu.to_int() - 48)
      digits += 1
      if val > 255 {
        raise ParseError("IPv4 field has value >255")
      }
    } else if cu == '.' {
      if digits == 0 || i + 1 == end {
        raise ParseError("IPv4 field must have at least one digit")
      }
      if octets == 3 {
        raise ParseError("IPv4 address too long")
      }
      ip = (ip << 8) | val.to_uint64()
      octets += 1
      val = 0
      digits = 0
    } else {
      raise ParseError("unexpected character in IPv4 address")
    }
  }
  if octets < 3 || digits == 0 {
    raise ParseError("IPv4 address too short")
  }
  (ip << 8) | val.to_uint64()
}

///|
fn parse_ipv4(src : StringView) -> Addr raise ParseError {
  let lo = parse_ipv4_range(src, 0, src.length())
  { is_v6: false, hi: 0UL, lo, zone: "", }
}

///|
/// Parses an RFC 4291 / RFC 5952 IPv6 address (with optional `::` compression,
/// embedded trailing IPv4, and optional `%zone` suffix).
fn parse_ipv6(
  src : StringView,
  allow_zone~ : Bool = true,
) -> Addr raise ParseError {
  let total_len = src.length()
  let mut addr_end = total_len
  let mut zone_start = -1
  for i in 0..<total_len {
    if src.unsafe_get(i) == '%' {
      if !allow_zone {
        raise ParseError("IPv6 zones cannot be present in a prefix")
      }
      addr_end = i
      if i + 1 == total_len {
        raise ParseError("zone must be a non-empty string")
      }
      zone_start = i + 1
      break
    }
  }
  let mut pos = 0
  let mut has_ellipsis = false
  if addr_end >= 2 && src.unsafe_get(0) == ':' && src.unsafe_get(1) == ':' {
    has_ellipsis = true
    pos = 2
    if pos == addr_end {
      let zone = if zone_start >= 0 {
        src[zone_start:total_len].to_owned()
      } else {
        ""
      }
      return { is_v6: true, hi: 0UL, lo: 0UL, zone, }
    }
  }
  let mut pre_hi = 0UL
  let mut pre_lo = 0UL
  let mut post_hi = 0UL
  let mut post_lo = 0UL
  let mut count_before = 0
  let mut count_after = 0
  while count_before + count_after < 8 {
    let group_start = pos
    let mut acc = 0UL
    let mut digits = 0
    while pos < addr_end {
      let cu = src.unsafe_get(pos)
      let nib = if cu >= '0' && cu <= '9' {
        cu.to_int() - 48
      } else if cu >= 'a' && cu <= 'f' {
        cu.to_int() - 87
      } else if cu >= 'A' && cu <= 'F' {
        cu.to_int() - 55
      } else {
        break
      }
      digits += 1
      if digits > 4 {
        raise ParseError("each IPv6 group must have 4 or fewer digits")
      }
      acc = (acc << 4) | nib.to_uint64()
      pos += 1
    }
    if digits == 0 {
      raise ParseError(
        "each colon-separated IPv6 field must have at least one digit",
      )
    }
    if pos < addr_end && src.unsafe_get(pos) == '.' {
      if !has_ellipsis && count_before != 6 {
        raise ParseError(
          "embedded IPv4 address must replace the final 2 fields of the address",
        )
      }
      if has_ellipsis && count_before + count_after + 2 >= 8 {
        raise ParseError(
          "too many hex fields to fit an embedded IPv4 at the end of the address",
        )
      }
      let v4 = parse_ipv4_range(src, group_start, addr_end)
      if !has_ellipsis {
        pre_lo = pre_lo | v4
        count_before = 8
      } else {
        post_hi = (post_hi << 32) | (post_lo >> 32)
        post_lo = (post_lo << 32) | v4
        count_after += 2
      }
      pos = addr_end
      break
    }
    if !has_ellipsis {
      if count_before < 4 {
        pre_hi = pre_hi | (acc << ((3 - count_before) * 16))
      } else {
        pre_lo = pre_lo | (acc << ((7 - count_before) * 16))
      }
      count_before += 1
    } else {
      post_hi = (post_hi << 16) | (post_lo >> 48)
      post_lo = (post_lo << 16) | acc
      count_after += 1
    }
    if pos == addr_end {
      break
    }
    if src.unsafe_get(pos) != ':' {
      raise ParseError("unexpected character in IPv6 address, want colon")
    }
    if pos + 1 == addr_end {
      raise ParseError("colon must be followed by more characters")
    }
    pos += 1
    if src.unsafe_get(pos) == ':' {
      if has_ellipsis {
        raise ParseError("multiple :: in IPv6 address")
      }
      has_ellipsis = true
      pos += 1
      if pos == addr_end {
        break
      }
    }
  }
  if pos != addr_end {
    raise ParseError("trailing garbage after IPv6 address")
  }
  let total_groups = count_before + count_after
  if !has_ellipsis {
    if total_groups < 8 {
      raise ParseError("IPv6 address string too short")
    }
    let zone = if zone_start >= 0 {
      src[zone_start:total_len].to_owned()
    } else {
      ""
    }
    { is_v6: true, hi: pre_hi, lo: pre_lo, zone, }
  } else {
    if total_groups >= 8 {
      raise ParseError("the :: must expand to at least one field of zeros")
    }
    let zone = if zone_start >= 0 {
      src[zone_start:total_len].to_owned()
    } else {
      ""
    }
    { is_v6: true, hi: pre_hi | post_hi, lo: pre_lo | post_lo, zone, }
  }
}

///|
fn parse_addr(
  src : StringView,
  allow_zone~ : Bool = true,
) -> Addr raise ParseError {
  let len = src.length()
  for i in 0..<len {
    let cu = src.unsafe_get(i)
    if cu == '.' {
      return parse_ipv4(src)
    } else if cu == ':' {
      return parse_ipv6(src, allow_zone~)
    } else if cu == '%' {
      raise ParseError("missing IPv6 address")
    }
  }
  raise ParseError("unable to parse IP")
}

///|
/// Parses `src` as an IPv4 or IPv6 address.
///
/// Accepts strict dotted-decimal IPv4 (`"192.0.2.1"`, rejecting leading zeros),
/// RFC 4291 / RFC 5952 IPv6 (`"2001:db8::1"`), embedded IPv4
/// (`"::ffff:192.0.2.1"`), and IPv6 with a non-empty scoped addressing zone
/// (`"fe80::1%eth0"`). Raises `ParseError` on malformed input.
pub fn Addr::parse(src : StringView) -> Addr raise ParseError {
  parse_addr(src)
}

///|
/// Reports whether `self` is an IPv4 address.
///
/// Returns `false` for IPv4-mapped IPv6 addresses (`::ffff:0:0/96`).
pub fn Addr::is_v4(self : Addr) -> Bool {
  !self.is_v6
}

///|
/// Reports whether `self` is an IPv6 address (including IPv4-mapped IPv6
/// addresses).
pub fn Addr::is_v6(self : Addr) -> Bool {
  self.is_v6
}

///|
fn Addr::is_4_in_6(self : Addr) -> Bool {
  self.is_v6 && self.hi == 0UL && self.lo >> 32 == 0xFFFFUL
}

///|
fn Addr::without_zone(self : Addr) -> Addr {
  if self.zone == "" {
    self
  } else {
    { is_v6: self.is_v6, hi: self.hi, lo: self.lo, zone: "", }
  }
}

///|
/// Reports whether `self` is a loopback address (`127.0.0.0/8`, `::1`, or
/// IPv4-mapped `::ffff:127.0.0.0/104`).
pub fn Addr::is_loopback(self : Addr) -> Bool {
  if !self.is_v6 || self.is_4_in_6() {
    ((self.lo >> 24) & 0xFFUL) == 127UL
  } else {
    self.hi == 0UL && self.lo == 1UL
  }
}

///|
/// Reports whether `self` is a private address according to RFC 1918
/// (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, including IPv4-mapped
/// IPv6 equivalents) or RFC 4193 (`fc00::/7`).
pub fn Addr::is_private(self : Addr) -> Bool {
  if !self.is_v6 || self.is_4_in_6() {
    let b0 = (self.lo >> 24) & 0xFFUL
    let b1 = (self.lo >> 16) & 0xFFUL
    b0 == 10UL ||
    (b0 == 172UL && (b1 & 0xF0UL) == 16UL) ||
    (b0 == 192UL && b1 == 168UL)
  } else {
    ((self.hi >> 56) & 0xFEUL) == 0xFCUL
  }
}

///|
/// Reports whether `self` is the unspecified address (`0.0.0.0` or unzoned
/// `::`).
///
/// Matches Go's `net/netip.Addr.IsUnspecified`: returns `false` for zoned
/// `::%zone` and for IPv4-mapped `::ffff:0.0.0.0`.
pub fn Addr::is_unspecified(self : Addr) -> Bool {
  self.hi == 0UL && self.lo == 0UL && self.zone == ""
}

///|
/// Reports whether `self` is a multicast address (`224.0.0.0/4`, `ff00::/8`,
/// or IPv4-mapped `::ffff:224.0.0.0/100`).
pub fn Addr::is_multicast(self : Addr) -> Bool {
  if !self.is_v6 || self.is_4_in_6() {
    ((self.lo >> 24) & 0xF0UL) == 0xE0UL
  } else {
    self.hi >> 56 == 0xFFUL
  }
}

///|
/// Returns the IPv6 scoped addressing zone of `self`, or `""` if none.
pub fn Addr::zone(self : Addr) -> String {
  self.zone
}

///|
/// Returns `self` in big-endian byte representation: 4 bytes for IPv4, or 16
/// bytes for IPv6 (excluding any zone).
pub fn Addr::to_bytes(self : Addr) -> Bytes {
  if !self.is_v6 {
    let lo = self.lo
    Bytes::makei(4, fn(i) { (lo >> ((3 - i) * 8)).to_byte() })
  } else {
    let hi = self.hi
    let lo = self.lo
    Bytes::makei(16, fn(i) {
      if i < 8 {
        (hi >> ((7 - i) * 8)).to_byte()
      } else {
        (lo >> ((15 - i) * 8)).to_byte()
      }
    })
  }
}

///|
/// Bijectively reorders UTF-16 code units so that surrogates (`0xD800..=0xDFFF`)
/// sort after `0xE000..=0xFFFF`, matching UTF-8 / Unicode scalar value order
/// for valid strings while remaining a strict total order on all strings.
fn utf8_order_key(cu : UInt16) -> Int32 {
  let v = cu.to_int()
  if v < 0xD800 {
    v
  } else if v >= 0xE000 {
    v - 0x0800
  } else {
    v + 0x2000
  }
}

///|
fn compare_zones(a : String, b : String) -> Int32 {
  let len_a = a.length()
  let len_b = b.length()
  let min_len = if len_a < len_b { len_a } else { len_b }
  for i in 0..<min_len {
    let x = a.unsafe_get(i)
    let y = b.unsafe_get(i)
    if x != y {
      let kx = utf8_order_key(x)
      let ky = utf8_order_key(y)
      return if kx < ky { -1 } else { 1 }
    }
  }
  len_a.compare(len_b)
}

///|
/// Compares two IP addresses in the same total order as Go's
/// `net/netip.Addr.Compare`: IPv4 sorts before IPv6, then numerically by
/// address bytes, then lexicographically by IPv6 zone.
pub impl Compare for Addr with fn compare(self, other) {
  if self.is_v6 != other.is_v6 {
    return if self.is_v6 { 1 } else { -1 }
  }
  if self.hi != other.hi {
    return if self.hi < other.hi { -1 } else { 1 }
  }
  if self.lo != other.lo {
    return if self.lo < other.lo { -1 } else { 1 }
  }
  if self.is_v6 {
    compare_zones(self.zone, other.zone)
  } else {
    0
  }
}

///|
fn[L : Logger] write_decimal_u8(logger : L, x : Int32) -> Unit {
  if x >= 100 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 100))
    logger.write_char(Int32::unsafe_to_char(48 + x / 10 % 10))
  } else if x >= 10 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 10))
  }
  logger.write_char(Int32::unsafe_to_char(48 + x % 10))
}

///|
fn[L : Logger] write_decimal_u16(logger : L, x : Int32) -> Unit {
  if x >= 10000 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 10000))
  }
  if x >= 1000 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 1000 % 10))
  }
  if x >= 100 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 100 % 10))
  }
  if x >= 10 {
    logger.write_char(Int32::unsafe_to_char(48 + x / 10 % 10))
  }
  logger.write_char(Int32::unsafe_to_char(48 + x % 10))
}

///|
fn hex_char(n : Int32) -> Char {
  Int32::unsafe_to_char(if n < 10 { 48 + n } else { 87 + n })
}

///|
fn[L : Logger] write_hex_u16(logger : L, x : Int32) -> Unit {
  if x >= 0x1000 {
    logger.write_char(hex_char((x >> 12) & 0xF))
  }
  if x >= 0x100 {
    logger.write_char(hex_char((x >> 8) & 0xF))
  }
  if x >= 0x10 {
    logger.write_char(hex_char((x >> 4) & 0xF))
  }
  logger.write_char(hex_char(x & 0xF))
}

///|
fn[L : Logger] write_v4_low32(logger : L, lo : UInt64) -> Unit {
  write_decimal_u8(logger, ((lo >> 24) & 0xFFUL).to_int())
  logger.write_char('.')
  write_decimal_u8(logger, ((lo >> 16) & 0xFFUL).to_int())
  logger.write_char('.')
  write_decimal_u8(logger, ((lo >> 8) & 0xFFUL).to_int())
  logger.write_char('.')
  write_decimal_u8(logger, (lo & 0xFFUL).to_int())
}

///|
fn Addr::v6_group(self : Addr, i : Int32) -> Int32 {
  if i < 4 {
    ((self.hi >> ((3 - i) * 16)) & 0xFFFFUL).to_int()
  } else {
    ((self.lo >> ((7 - i) * 16)) & 0xFFFFUL).to_int()
  }
}

///|
fn[L : Logger] Addr::write_to(self : Addr, logger : L) -> Unit {
  if !self.is_v6 {
    write_v4_low32(logger, self.lo)
    return
  }
  if self.is_4_in_6() {
    logger.write_string("::ffff:")
    write_v4_low32(logger, self.lo)
    if self.zone != "" {
      logger.write_char('%')
      logger.write_string(self.zone)
    }
    return
  }
  // RFC 5952 Section 4: compress the longest run of >= 2 zero 16-bit groups,
  // breaking ties in favor of the leftmost run.
  let mut zero_start = 8
  let mut zero_len = 0
  let mut i = 0
  while i < 8 {
    if self.v6_group(i) == 0 {
      let mut j = i + 1
      while j < 8 && self.v6_group(j) == 0 {
        j += 1
      }
      let run_len = j - i
      if run_len >= 2 && run_len > zero_len {
        zero_start = i
        zero_len = run_len
      }
      i = j + 1
    } else {
      i += 1
    }
  }
  let zero_end = zero_start + zero_len
  let mut k = 0
  while k < 8 {
    if k == zero_start {
      logger.write_string("::")
      k = zero_end
      if k >= 8 {
        break
      }
    } else if k > 0 {
      logger.write_char(':')
    }
    write_hex_u16(logger, self.v6_group(k))
    k += 1
  }
  if self.zone != "" {
    logger.write_char('%')
    logger.write_string(self.zone)
  }
}

///|
const MAX_PREALLOC_CAPACITY : Int32 = 1024

///|
/// Computes an overflow-safe initial `StringBuilder` capacity from a small
/// fixed base (`base + extra <= 64`) and an arbitrary non-negative zone length.
fn bounded_string_capacity(
  base : Int32,
  zone_len : Int32,
  extra : Int32,
) -> Int32 {
  let fixed = base + extra
  if zone_len <= 0 {
    fixed
  } else {
    let limit = MAX_PREALLOC_CAPACITY - fixed - 1
    if zone_len > limit {
      MAX_PREALLOC_CAPACITY
    } else {
      fixed + 1 + zone_len
    }
  }
}

///|
fn Addr::string_capacity(self : Addr, extra~ : Int32 = 0) -> Int32 {
  let base = if !self.is_v6 { 15 } else if self.is_4_in_6() { 22 } else { 39 }
  bounded_string_capacity(base, self.zone.length(), extra)
}

///|
pub impl Show for Addr with fn output(self, logger) {
  self.write_to(logger)
}

///|
pub impl Show for Addr with fn to_string(self) {
  let sb = StringBuilder(capacity=self.string_capacity())
  self.write_to(sb)
  sb.to_string()
}

///|
pub impl @debug.Debug for Addr with fn to_repr(self) {
  @debug.Repr::opaque_("Addr", @debug.Repr::string(Show::to_string(self)))
}
