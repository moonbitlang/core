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
/// An immutable IP address and 16-bit port number, mirroring Go's
/// `net/netip.AddrPort`.
#valtype
#derive(Eq, Compare, Hash)
struct AddrPort {
  addr : Addr
  port : UInt16
}

///|
/// Constructs an `AddrPort` from an IP address and port number.
pub fn AddrPort::AddrPort(addr : Addr, port : UInt16) -> AddrPort {
  { addr, port, }
}

///|
fn parse_port(
  src : StringView,
  start : Int32,
  end : Int32,
) -> UInt16 raise ParseError {
  if start >= end {
    raise ParseError("no port")
  }
  let mut val = 0
  for i in start..<end {
    let cu = src.unsafe_get(i)
    if cu < '0' || cu > '9' {
      raise ParseError("invalid port")
    }
    val = val * 10 + (cu.to_int() - 48)
    if val > 65535 {
      raise ParseError("port out of range")
    }
  }
  val.to_uint16()
}

///|
/// Parses `src` as an `AddrPort` (`"1.2.3.4:80"`, `"[::1]:443"`,
/// `"[fe80::1%eth0]:8080"`).
///
/// IPv6 addresses must be enclosed in square brackets, and IPv4 addresses must
/// not be bracketed. No name resolution is performed. Matches Go's
/// `net/netip.ParseAddrPort`.
pub fn AddrPort::parse(src : StringView) -> AddrPort raise ParseError {
  let len = src.length()
  let mut colon = -1
  for i = len - 1; i >= 0; i = i - 1 {
    if src.unsafe_get(i) == ':' {
      colon = i
      break
    }
  }
  if colon < 0 {
    raise ParseError("not an ip:port")
  }
  if colon == 0 {
    raise ParseError("no IP")
  }
  let port = parse_port(src, colon + 1, len)
  let mut ip_start = 0
  let mut ip_end = colon
  let mut bracketed = false
  if src.unsafe_get(0) == '[' {
    if colon < 2 || src.unsafe_get(colon - 1) != ']' {
      raise ParseError("missing ]")
    }
    ip_start = 1
    ip_end = colon - 1
    bracketed = true
  }
  let addr = if bracketed {
    parse_ipv6(src[ip_start:ip_end])
  } else {
    parse_ipv4(src[ip_start:ip_end])
  }
  { addr, port, }
}

///|
/// Returns the IP address of `self`.
pub fn AddrPort::addr(self : AddrPort) -> Addr {
  self.addr
}

///|
/// Returns the port number of `self`.
pub fn AddrPort::port(self : AddrPort) -> UInt16 {
  self.port
}

///|
fn[L : Logger] AddrPort::write_to(self : AddrPort, logger : L) -> Unit {
  if self.addr.is_v6 {
    logger.write_char('[')
    self.addr.write_to(logger)
    logger.write_char(']')
  } else {
    self.addr.write_to(logger)
  }
  logger.write_char(':')
  write_decimal_u16(logger, self.port.to_int())
}

///|
pub impl Show for AddrPort with fn output(self, logger) {
  self.write_to(logger)
}

///|
pub impl Show for AddrPort with fn to_string(self) {
  let extra = if self.addr.is_v6 { 8 } else { 6 }
  let sb = StringBuilder(capacity=self.addr.string_capacity(extra~))
  self.write_to(sb)
  sb.to_string()
}

///|
pub impl @debug.Debug for AddrPort with fn to_repr(self) {
  @debug.Repr::opaque_("AddrPort", @debug.Repr::string(Show::to_string(self)))
}
