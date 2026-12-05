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
/// An immutable IP address prefix (CIDR network), mirroring Go's
/// `net/netip.Prefix`.
///
/// The first `bits()` bits of `addr()` specify the network; the remaining bits
/// match any host address. `bits()` is always in `0..=32` for IPv4 or
/// `0..=128` for IPv6, and `addr()` never carries an IPv6 zone.
#valtype
#derive(Eq, Hash)
struct Prefix {
  addr : Addr
  bits : Int32
}

///|
/// Constructs a `Prefix` from `addr` and prefix length `bits`.
///
/// Any IPv6 zone on `addr` is stripped (matching Go's `netip.PrefixFrom`), and
/// host bits are not zeroed (use `Prefix::masked` for canonical masking).
/// Raises `ParseError` if `bits` is out of range (`0..=32` for IPv4,
/// `0..=128` for IPv6).
pub fn Prefix::Prefix(addr : Addr, bits : Int32) -> Prefix raise ParseError {
  let max_bits = if addr.is_v6 { 128 } else { 32 }
  if bits < 0 || bits > max_bits {
    raise ParseError("prefix length out of range")
  }
  { addr: addr.without_zone(), bits, }
}

///|
/// Parses `src` as a CIDR prefix (`"192.168.1.0/24"`, `"2001:db8::/32"`).
///
/// IPv6 zones, leading signs, and leading zeros in the prefix length (such as
/// `"/08"` or `"/00"`) are rejected, matching Go's `net/netip.ParsePrefix`.
/// Host bits are preserved as given; use `Prefix::masked` to zero them.
pub fn Prefix::parse(src : StringView) -> Prefix raise ParseError {
  let len = src.length()
  let mut slash = -1
  for i = len - 1; i >= 0; i = i - 1 {
    if src.unsafe_get(i) == '/' {
      slash = i
      break
    }
  }
  if slash < 0 {
    raise ParseError("no '/' in prefix")
  }
  let addr = parse_addr(src[0:slash], allow_zone=false)
  let bits_start = slash + 1
  let bits_len = len - bits_start
  if bits_len == 0 {
    raise ParseError("bad bits after slash")
  }
  if bits_len > 1 {
    let first = src.unsafe_get(bits_start)
    if first < '1' || first > '9' {
      raise ParseError("bad bits after slash")
    }
  }
  let mut bits = 0
  for i in bits_start..<len {
    let cu = src.unsafe_get(i)
    if cu < '0' || cu > '9' {
      raise ParseError("bad bits after slash")
    }
    bits = bits * 10 + (cu.to_int() - 48)
    if bits > 128 {
      raise ParseError("prefix length out of range")
    }
  }
  let max_bits = if addr.is_v6 { 128 } else { 32 }
  if bits > max_bits {
    raise ParseError("prefix length out of range")
  }
  { addr, bits, }
}

///|
/// Returns the IP address of `self` (unmasked, without zone).
pub fn Prefix::addr(self : Prefix) -> Addr {
  self.addr
}

///|
/// Returns the prefix length in bits (`0..=32` for IPv4, `0..=128` for IPv6).
pub fn Prefix::bits(self : Prefix) -> Int32 {
  self.bits
}

///|
fn mask_v4_lo(lo : UInt64, bits : Int32) -> UInt64 {
  if bits == 0 {
    0UL
  } else {
    lo & ((0xFFFF_FFFFUL << (32 - bits)) & 0xFFFF_FFFFUL)
  }
}

///|
fn mask_v6_hi(hi : UInt64, bits : Int32) -> UInt64 {
  if bits == 0 {
    0UL
  } else if bits < 64 {
    hi & (0xFFFF_FFFF_FFFF_FFFFUL << (64 - bits))
  } else {
    hi
  }
}

///|
fn mask_v6_lo(lo : UInt64, bits : Int32) -> UInt64 {
  if bits <= 64 {
    0UL
  } else if bits < 128 {
    lo & (0xFFFF_FFFF_FFFF_FFFFUL << (128 - bits))
  } else {
    lo
  }
}

///|
/// Returns `self` in canonical form with all host bits beyond `bits()` cleared
/// to zero.
pub fn Prefix::masked(self : Prefix) -> Prefix {
  if !self.addr.is_v6 {
    let lo = mask_v4_lo(self.addr.lo, self.bits)
    { addr: { is_v6: false, hi: 0UL, lo, zone: "", }, bits: self.bits, }
  } else {
    let hi = mask_v6_hi(self.addr.hi, self.bits)
    let lo = mask_v6_lo(self.addr.lo, self.bits)
    { addr: { is_v6: true, hi, lo, zone: "", }, bits: self.bits, }
  }
}

///|
/// Reports whether the network `self` contains `addr`.
///
/// IPv4 and IPv6 (including IPv4-mapped IPv6) never match across address
/// families, and zoned IPv6 addresses never match any prefix.
pub fn Prefix::contains(self : Prefix, addr : Addr) -> Bool {
  if addr.zone != "" || self.addr.is_v6 != addr.is_v6 {
    return false
  }
  if !self.addr.is_v6 {
    (addr.lo ^ self.addr.lo) >> (32 - self.bits) == 0UL
  } else if self.bits == 0 {
    true
  } else if self.bits <= 64 {
    (addr.hi ^ self.addr.hi) >> (64 - self.bits) == 0UL
  } else {
    addr.hi == self.addr.hi &&
    (addr.lo ^ self.addr.lo) >> (128 - self.bits) == 0UL
  }
}

///|
/// Reports whether `self` and `other` contain any IP address in common.
///
/// Prefixes of different address families (including IPv4 vs IPv4-mapped IPv6)
/// never overlap.
pub fn Prefix::overlaps(self : Prefix, other : Prefix) -> Bool {
  if self.addr.is_v6 != other.addr.is_v6 {
    return false
  }
  let min_bits = if self.bits < other.bits { self.bits } else { other.bits }
  if min_bits == 0 {
    return true
  }
  if !self.addr.is_v6 {
    (self.addr.lo ^ other.addr.lo) >> (32 - min_bits) == 0UL
  } else if min_bits <= 64 {
    (self.addr.hi ^ other.addr.hi) >> (64 - min_bits) == 0UL
  } else {
    self.addr.hi == other.addr.hi &&
    (self.addr.lo ^ other.addr.lo) >> (128 - min_bits) == 0UL
  }
}

///|
/// Compares two prefixes in the same total order as Go's
/// `net/netip.Prefix.Compare`: address family (IPv4 before IPv6), then masked
/// prefix address, then prefix length, then unmasked address.
pub impl Compare for Prefix with fn compare(self, other) {
  let c_masked = self.masked().addr.compare(other.masked().addr)
  if c_masked != 0 {
    return c_masked
  }
  let c_bits = self.bits.compare(other.bits)
  if c_bits != 0 {
    return c_bits
  }
  self.addr.compare(other.addr)
}

///|
fn[L : Logger] Prefix::write_to(self : Prefix, logger : L) -> Unit {
  self.addr.write_to(logger)
  logger.write_char('/')
  write_decimal_u8(logger, self.bits)
}

///|
pub impl Show for Prefix with fn output(self, logger) {
  self.write_to(logger)
}

///|
pub impl Show for Prefix with fn to_string(self) {
  let sb = StringBuilder(capacity=self.addr.string_capacity(extra=4))
  self.write_to(sb)
  sb.to_string()
}

///|
pub impl @debug.Debug for Prefix with fn to_repr(self) {
  @debug.Repr::opaque_("Prefix", @debug.Repr::string(Show::to_string(self)))
}
