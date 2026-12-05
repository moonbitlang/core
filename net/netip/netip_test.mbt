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
fn assert_addr_parse_err(input : StringView) -> Unit raise {
  let err : @netip.ParseError = @test.expect_error(() => {
    @netip.Addr::parse(input)
  })
  @test.assert_eq(err.to_string().length() > 0, true)
}

///|
fn assert_addr_port_parse_err(input : StringView) -> Unit raise {
  let err : @netip.ParseError = @test.expect_error(() => {
    @netip.AddrPort::parse(input)
  })
  @test.assert_eq(err.to_string().length() > 0, true)
}

///|
fn assert_prefix_parse_err(input : StringView) -> Unit raise {
  let err : @netip.ParseError = @test.expect_error(() => {
    @netip.Prefix::parse(input)
  })
  @test.assert_eq(err.to_string().length() > 0, true)
}

///|
test "Addr::parse IPv4 valid and round-trip" {
  let cases : ReadOnlyArray[(String, Bytes)] = [
    ("0.0.0.0", b"\x00\x00\x00\x00"),
    ("1.2.3.4", b"\x01\x02\x03\x04"),
    ("127.0.0.1", b"\x7f\x00\x00\x01"),
    ("192.168.140.255", b"\xc0\xa8\x8c\xff"),
    ("255.255.255.255", b"\xff\xff\xff\xff"),
  ]
  for entry in cases {
    let (s, expected_bytes) = entry
    let addr = @netip.Addr::parse(s)
    @test.assert_eq(addr.is_v4(), true)
    @test.assert_eq(addr.is_v6(), false)
    @test.assert_eq(addr.zone(), "")
    @test.assert_eq(addr.to_string(), s)
    @test.assert_eq("\{addr}", s)
    @test.assert_eq(addr.to_bytes(), expected_bytes)
    let from4 = @netip.Addr::from_v4(
      expected_bytes[0],
      expected_bytes[1],
      expected_bytes[2],
      expected_bytes[3],
    )
    @test.assert_eq(addr, from4)
    @test.assert_eq(addr.hash(), from4.hash())
  }
}

///|
test "Addr::parse IPv4 invalid and leading zero rejection" {
  let invalid : ReadOnlyArray[String] = [
    "", "bad", "localhost", "1234", "01.2.3.4", "1.02.3.4", "1.2.03.4", "1.2.3.04",
    "00.0.0.0", "1.2.3.00", "010.000.015.001", "000001.00000002.00000003.000000004",
    "0300.0250.0214.0377", "0xc0.0xa8.0x8c.0xff", ".1.2.3", "1.2.3.", "1..2.3", "...",
    "1.2.3.4.5", "192.168.0.1.5.6", "192.168.12345", "127.0.1", "192.1234567", "127.1",
    "256.0.0.0", "192.168.300.1", "1.2.3.999", "1.2.3.4%eth0", "1.2.3.4:80", "1.2.3.4/24",
    " 1.2.3.4", "1.2.3.4 ", "+1.2.3.4", "-1.2.3.4", "1.2.3.4\u{0}",
  ]
  for s in invalid {
    assert_addr_parse_err(s)
  }
}

///|
test "Addr::parse IPv6 valid and RFC 5952 canonical formatting" {
  let cases : ReadOnlyArray[(String, String, String)] = [
    ("::", "::", ""),
    ("0:0:0:0:0:0:0:0", "::", ""),
    ("0000:0000:0000:0000:0000:0000:0000:0000", "::", ""),
    ("::1", "::1", ""),
    ("0000:0000:0000:0000:0000:0000:0000:0001", "::1", ""),
    ("1::", "1::", ""),
    (
      "fd7a:115c:a1e0:ab12:4843:cd96:626b:430b", "fd7a:115c:a1e0:ab12:4843:cd96:626b:430b",
      "",
    ),
    ("fd7a:115c::626b:430b", "fd7a:115c::626b:430b", ""),
    ("fd7a:115c:a1e0:ab12:4843:cd96::", "fd7a:115c:a1e0:ab12:4843:cd96::", ""),
    // Single zero group MUST NOT be compressed (RFC 5952 §4.2.2)
    (
      "fd7a:115c:a1e0:ab12:4843:cd96:626b::", "fd7a:115c:a1e0:ab12:4843:cd96:626b:0",
      "",
    ),
    (
      "fd7a:115c:a1e0::4843:cd96:626b:430b", "fd7a:115c:a1e0:0:4843:cd96:626b:430b",
      "",
    ),
    ("2001:db8:0:1:1:1:1:1", "2001:db8:0:1:1:1:1:1", ""),
    ("0:1:2:3:4:5:6:7", "0:1:2:3:4:5:6:7", ""),
    ("1:2:3:4:5:6:7:0", "1:2:3:4:5:6:7:0", ""),
    // Longest zero run wins (RFC 5952 §4.2.3)
    ("2001:0:0:1:0:0:0:1", "2001:0:0:1::1", ""),
    ("0:0:1:0:0:0:1:1", "0:0:1::1:1", ""),
    ("1:0:0:1:0:0:0:0", "1:0:0:1::", ""),
    // Equal-length zero runs: leftmost wins (RFC 5952 §4.2.3)
    ("2001:0:0:1:0:0:1:1", "2001::1:0:0:1:1", ""),
    ("0:0:1:0:0:1:0:0", "::1:0:0:1:0:0", ""),
    ("1:0:0:0:1:0:0:0", "1::1:0:0:0", ""),
    // Uppercase normalized to lowercase, leading zeros stripped
    ("FD9E:1A04:F01D::1", "fd9e:1a04:f01d::1", ""),
    ("2001:0DB8:0001:0002:0003:0004:0005:0006", "2001:db8:1:2:3:4:5:6", ""),
    // IPv4-mapped IPv6 (::ffff:0:0/96)
    ("::ffff:192.0.2.1", "::ffff:192.0.2.1", ""),
    ("::ffff:192.168.140.255", "::ffff:192.168.140.255", ""),
    ("0:0:0:0:0:ffff:192.0.2.1", "::ffff:192.0.2.1", ""),
    ("::ffff:c000:0201", "::ffff:192.0.2.1", ""),
    ("::ffff:0:0", "::ffff:0.0.0.0", ""),
    ("::ffff:0.0.0.0", "::ffff:0.0.0.0", ""),
    ("::ffff:0:1", "::ffff:0.0.0.1", ""),
    ("0:0:0:0:0:ffff:ffff:ffff", "::ffff:255.255.255.255", ""),
    ("0:0:0:0:0:ffff:0:0%lo0", "::ffff:0.0.0.0%lo0", "lo0"),
    ("::ffff:0:0%lo0", "::ffff:0.0.0.0%lo0", "lo0"),
    // Not IPv4-mapped (outside ::ffff:0:0/96)
    ("0:0:0:0:0:fffe:0:0", "::fffe:0:0", ""),
    ("0:0:0:0:1:ffff:0:0", "::1:ffff:0:0", ""),
    ("0:0:0:0:0:0:0:ffff", "::ffff", ""),
    ("0:0:0:0:0:0:ffff:0", "::ffff:0", ""),
    ("::ffff:0:0:0", "::ffff:0:0:0", ""),
    ("::192.0.2.1", "::c000:201", ""),
    ("1:2:3:4:5:6:192.0.2.1", "1:2:3:4:5:6:c000:201", ""),
    ("1::2:3:4:5:192.0.2.1", "1:0:2:3:4:5:c000:201", ""),
    ("1:2::ffff:192.168.140.255", "1:2::ffff:c0a8:8cff", ""),
    // Zones
    ("::%eth0", "::%eth0", "eth0"),
    ("fe80::1%eth0", "fe80::1%eth0", "eth0"),
    ("fe80::1%eth0.100", "fe80::1%eth0.100", "eth0.100"),
    ("fe80::1%eth0%1", "fe80::1%eth0%1", "eth0%1"),
    ("fe80::1%:", "fe80::1%:", ":"),
    ("fe80::1% ", "fe80::1% ", " "),
    (
      "fd7a:115c:a1e0:ab12:4843:cd96:626b:430b%eth0", "fd7a:115c:a1e0:ab12:4843:cd96:626b:430b%eth0",
      "eth0",
    ),
    ("1:2::ffff:192.168.140.255%eth1", "1:2::ffff:c0a8:8cff%eth1", "eth1"),
    ("::ffff:192.168.140.255%eth1", "::ffff:192.168.140.255%eth1", "eth1"),
  ]
  for entry in cases {
    let (input, want_str, want_zone) = entry
    let addr = @netip.Addr::parse(input)
    @test.assert_eq(addr.is_v6(), true)
    @test.assert_eq(addr.is_v4(), false)
    @test.assert_eq(addr.zone(), want_zone)
    @test.assert_eq(addr.to_string(), want_str)
    @test.assert_eq("\{addr}", want_str)
    // Round-trip through to_string()
    let reparsed = @netip.Addr::parse(addr.to_string())
    @test.assert_eq(reparsed, addr)
    @test.assert_eq(reparsed.hash(), addr.hash())
    // Round-trip through to_bytes() + from_v6()
    let bytes = addr.to_bytes()
    @test.assert_eq(bytes.length(), 16)
    let rebuilt = @netip.Addr::from_v6(bytes, zone=addr.zone())
    @test.assert_eq(rebuilt, addr)
  }
}

///|
test "Addr::parse IPv6 invalid" {
  let invalid : ReadOnlyArray[String] = [
    ":", ":::", ":1", "::1:", "1:::", "fe80:", "1:2:3:4:5:6:7", "1:2:3:4:5:6:7:8:9",
    "1:2:3:4::5:6:7:8", "1:2:3:4:5:6:7:8::", "::1:2:3:4:5:6:7:8", "fe801::1", "0:0:0:0:0:ffff:0:00000",
    "0:0:0:0:00000:ffff:127.1.2.3", "fe80:tail:scal:e::", "::gggg%eth0", "fe80:1?:1",
    "fe80::1::1", "fe80::1%", "::%", "%eth0", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:192.168.140.255",
    "ffff::ffff:ffff:ffff:ffff:ffff:ffff:192.168.140.255", "1:2:3:4:5:6::1.2.3.4",
    "::1:2:3:4:5:6:1.2.3.4", "1:2:3:4:5:1.2.3.4", "::ffff:192.168.140.bad", "::ffff:1.2.03.4",
    "::ffff:1.2.3.z", "::ffff:1.2.3.256", "::ffff:1.2.3", "::ffff:1.2.3.4:5", "[::1]",
    "::1 ", " ::1", "fe80::1\u{0}",
  ]
  for s in invalid {
    assert_addr_parse_err(s)
  }
}

///|
test "Addr::from_v6 validation and BytesView non-zero offset" {
  let padded = b"\xaa\xbb\x20\x01\x0d\xb8\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\xcc\xdd"
  let addr = @netip.Addr::from_v6(padded[2:18])
  inspect(addr, content="2001:db8::1")
  inspect(addr.zone(), content="")
  let zoned = @netip.Addr::from_v6(padded[2:18], zone="en0")
  inspect(zoned, content="2001:db8::1%en0")
  inspect(zoned.zone(), content="en0")
  let unzoned = @netip.Addr::from_v6(padded[2:18], zone="")
  @test.assert_eq(unzoned, addr)

  let bad_lens : ReadOnlyArray[Int32] = [0, 4, 15, 17, 20]
  for bad_len in bad_lens {
    let bad = Bytes::make(bad_len, b'\x00')
    let _ : @netip.ParseError = @test.expect_error(() => {
      @netip.Addr::from_v6(bad)
    })
  }
}

///|
test "Addr classification predicates match Go 1.26.5 net/netip" {
  // (input, is_loopback, is_private, is_unspecified, is_multicast)
  let cases : ReadOnlyArray[(String, Bool, Bool, Bool, Bool)] = [
    ("0.0.0.0", false, false, true, false),
    ("126.255.255.255", false, false, false, false),
    ("127.0.0.0", true, false, false, false),
    ("127.0.0.1", true, false, false, false),
    ("127.255.255.255", true, false, false, false),
    ("128.0.0.0", false, false, false, false),
    ("9.255.255.255", false, false, false, false),
    ("10.0.0.0", false, true, false, false),
    ("10.255.255.255", false, true, false, false),
    ("11.0.0.0", false, false, false, false),
    ("172.15.255.255", false, false, false, false),
    ("172.16.0.0", false, true, false, false),
    ("172.31.255.255", false, true, false, false),
    ("172.32.0.0", false, false, false, false),
    ("192.167.255.255", false, false, false, false),
    ("192.168.0.0", false, true, false, false),
    ("192.168.255.255", false, true, false, false),
    ("192.169.0.0", false, false, false, false),
    ("223.255.255.255", false, false, false, false),
    ("224.0.0.0", false, false, false, true),
    ("239.255.255.255", false, false, false, true),
    ("240.0.0.0", false, false, false, false),
    ("255.255.255.255", false, false, false, false),
    // IPv6
    ("::", false, false, true, false),
    ("::%eth0", false, false, false, false),
    ("::1", true, false, false, false),
    ("::1%eth0", true, false, false, false),
    ("::2", false, false, false, false),
    ("2001:db8::1", false, false, false, false),
    ("fbff:ffff::1", false, false, false, false),
    ("fc00::", false, true, false, false),
    ("fd12:3456::1", false, true, false, false),
    ("fdff:ffff:ffff:ffff:ffff:ffff:ffff:ffff", false, true, false, false),
    ("fe00::", false, false, false, false),
    ("fe80::1%eth0", false, false, false, false),
    ("feff:ffff::1", false, false, false, false),
    ("ff00::", false, false, false, true),
    ("ff02::1", false, false, false, true),
    ("ff02::1%eth0", false, false, false, true),
    ("ffff:ffff::1", false, false, false, true),
    // IPv4-mapped IPv6 (unmapped for loopback/private/multicast, NOT unspecified)
    ("::ffff:0.0.0.0", false, false, false, false),
    ("::ffff:127.0.0.1", true, false, false, false),
    ("::ffff:10.0.0.1", false, true, false, false),
    ("::ffff:172.16.0.1", false, true, false, false),
    ("::ffff:192.168.1.1", false, true, false, false),
    ("::ffff:224.0.0.1", false, false, false, true),
    ("::ffff:8.8.8.8", false, false, false, false),
  ]
  for entry in cases {
    let (s, loop_, priv_, unspec, mcast) = entry
    let addr = @netip.Addr::parse(s)
    @test.assert_eq(addr.is_loopback(), loop_)
    @test.assert_eq(addr.is_private(), priv_)
    @test.assert_eq(addr.is_unspecified(), unspec)
    @test.assert_eq(addr.is_multicast(), mcast)
  }
}

///|
test "AddrPort::parse valid, bracket rules, and leading zero port matching Go" {
  let cases : ReadOnlyArray[(String, String, UInt16, String)] = [
    ("1.2.3.4:80", "1.2.3.4", 80, "1.2.3.4:80"),
    ("0.0.0.0:0", "0.0.0.0", 0, "0.0.0.0:0"),
    ("255.255.255.255:65535", "255.255.255.255", 65535, "255.255.255.255:65535"),
    // Go netip.ParseAddrPort uses strconv.ParseUint(port, 10, 16)
    ("1.2.3.4:00", "1.2.3.4", 0, "1.2.3.4:0"),
    ("1.2.3.4:080", "1.2.3.4", 80, "1.2.3.4:80"),
    ("[::]:80", "::", 80, "[::]:80"),
    ("[::1]:443", "::1", 443, "[::1]:443"),
    ("[1::CAFE]:80", "1::cafe", 80, "[1::cafe]:80"),
    ("[fe80::1%eth0]:8080", "fe80::1%eth0", 8080, "[fe80::1%eth0]:8080"),
    ("[fe80::1%a:b]:80", "fe80::1%a:b", 80, "[fe80::1%a:b]:80"),
    (
      "[::FFFF:192.168.140.255]:80", "::ffff:192.168.140.255", 80, "[::ffff:192.168.140.255]:80",
    ),
    (
      "[::FFFF:192.168.140.255%en0]:80", "::ffff:192.168.140.255%en0", 80, "[::ffff:192.168.140.255%en0]:80",
    ),
  ]
  for entry in cases {
    let (input, want_addr, want_port, want_str) = entry
    let ap = @netip.AddrPort::parse(input)
    @test.assert_eq(ap.addr().to_string(), want_addr)
    @test.assert_eq(ap.port(), want_port)
    @test.assert_eq(ap.to_string(), want_str)
    @test.assert_eq("\{ap}", want_str)
    let constructed = @netip.AddrPort(ap.addr(), ap.port())
    @test.assert_eq(constructed, ap)
    @test.assert_eq(constructed.hash(), ap.hash())
  }
}

///|
test "AddrPort::parse invalid inputs and port overflow" {
  let invalid : ReadOnlyArray[String] = [
    "", "1.2.3.4", "1.2.3.4:", ":80", ":0", "1.2.3.4:65536", "1.1.1.1:123456", "1.2.3.4:99999999999999999999",
    "1.2.3.4:-1", "1.2.3.4:+80", "1.2.3.4:80a", "1.2.3.4: 80", "[1.2.3.4]:80", "::1:80",
    "fe80::1:1234", "fe80::1%eth0:80", "[::1:80", "::1]:80", "[]:80", "[::1]:", "[::1]:65536",
    "[fe80::1%]:80", "[%eth0]:80", "[1.2.3.4%eth0]:80", "01.2.3.4:80",
  ]
  for s in invalid {
    assert_addr_port_parse_err(s)
  }
}

///|
test "Prefix::Prefix constructor strips zone and validates bits" {
  let v4 = @netip.Addr::parse("192.168.1.42")
  let p4 = @netip.Prefix(v4, 24)
  inspect(p4, content="192.168.1.42/24")
  inspect(p4.addr(), content="192.168.1.42")
  inspect(p4.bits(), content="24")
  inspect(p4.masked(), content="192.168.1.0/24")

  let zoned = @netip.Addr::parse("fe80::1234%eth0")
  let p6 = @netip.Prefix(zoned, 64)
  inspect(p6, content="fe80::1234/64")
  inspect(p6.addr().zone(), content="")
  inspect(p6.masked(), content="fe80::/64")

  // Boundary lengths
  inspect(@netip.Prefix(v4, 0).masked(), content="0.0.0.0/0")
  inspect(@netip.Prefix(v4, 32).masked(), content="192.168.1.42/32")
  inspect(@netip.Prefix(zoned, 0).masked(), content="::/0")
  inspect(@netip.Prefix(zoned, 128).masked(), content="fe80::1234/128")

  // Out-of-range bits
  let bad_v4_bits : ReadOnlyArray[Int32] = [-1, -100, 33, 128, 255]
  for bad in bad_v4_bits {
    let _ : @netip.ParseError = @test.expect_error(() => @netip.Prefix(v4, bad))
  }
  let bad_v6_bits : ReadOnlyArray[Int32] = [-1, -100, 129, 255]
  for bad in bad_v6_bits {
    let _ : @netip.ParseError = @test.expect_error(() => {
      @netip.Prefix(zoned, bad)
    })
  }
}

///|
test "Prefix::parse invalid inputs" {
  let invalid : ReadOnlyArray[String] = [
    "", "192.168.0.0", "1.2.3.4/", "/24", "1.257.1.1/24", "01.2.3.4/24", "1.1.1.0/q",
    "1.1.1.0/-1", "1.1.1.0/+32", "1.1.1.0/-32", "1.1.1.0/00", "1.1.1.0/08", "1.1.1.0/032",
    "1.1.1.0/0032", "1.1.1.0/33", "1.1.1.0/999999999999", "2001::/129", "2001::/00",
    "2001::/08", "2001::/-1", "2001::/+64", "1.1.1.0%a/24", "2001:db8::%a/32", "fe80::1%eth0/64",
  ]
  for s in invalid {
    assert_prefix_parse_err(s)
  }
}

///|
test "Prefix::masked across /0, /1, /32, /63, /64, /65, /96, /127, /128" {
  let cases : ReadOnlyArray[(String, String)] = [
    ("192.168.1.42/0", "0.0.0.0/0"),
    ("192.168.1.42/1", "128.0.0.0/1"),
    ("192.168.1.42/24", "192.168.1.0/24"),
    ("192.168.1.43/31", "192.168.1.42/31"),
    ("192.168.1.42/32", "192.168.1.42/32"),
    ("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/0", "::/0"),
    ("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/1", "8000::/1"),
    ("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/63", "ffff:ffff:ffff:fffe::/63"),
    ("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/64", "ffff:ffff:ffff:ffff::/64"),
    (
      "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/65", "ffff:ffff:ffff:ffff:8000::/65",
    ),
    (
      "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/96", "ffff:ffff:ffff:ffff:ffff:ffff::/96",
    ),
    (
      "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/127", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:fffe/127",
    ),
    (
      "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/128", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff/128",
    ),
    ("::ffff:192.0.2.1/96", "::ffff:0.0.0.0/96"),
    ("::ffff:192.0.2.42/120", "::ffff:192.0.2.0/120"),
  ]
  for entry in cases {
    let (input, want) = entry
    let p = @netip.Prefix::parse(input)
    @test.assert_eq(p.masked().to_string(), want)
  }
}

///|
test "Prefix::contains and IPv4 vs IPv4-in-IPv6 distinction" {
  let cases : ReadOnlyArray[(String, String, Bool)] = [
    ("9.8.7.6/0", "9.8.7.6", true),
    ("9.8.7.6/0", "0.0.0.0", true),
    ("9.8.7.6/0", "255.255.255.255", true),
    ("9.8.7.6/16", "9.8.7.6", true),
    ("9.8.7.6/16", "9.8.6.4", true),
    ("9.8.7.6/16", "9.9.7.6", false),
    ("9.8.7.6/32", "9.8.7.6", true),
    ("9.8.7.6/32", "9.8.7.7", false),
    ("::1/0", "::", true),
    ("::1/0", "::1", true),
    ("::1/0", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff", true),
    ("::1/64", "::2", true),
    ("::1/64", "0:0:0:1::1", false),
    ("::1/65", "::7fff:ffff:ffff:ffff", true),
    ("::1/65", "::8000:0:0:0", false),
    ("::1/127", "::0", true),
    ("::1/127", "::1", true),
    ("::1/127", "::2", false),
    ("::1/128", "::1", true),
    ("::1/128", "::2", false),
    // High-word mismatch with identical low 64 bits beyond /64
    ("2001:db8::1/65", "2001:db9::1", false),
    ("2001:db8::1/128", "2001:db9::1", false),
    // Zoned IPv6 never matches any prefix
    ("::/0", "::%eth0", false),
    ("::1/128", "::1%eth0", false),
    ("fe80::/10", "fe80::1%eth0", false),
    // Family distinction: IPv4 vs IPv6 and IPv4-mapped IPv6
    ("0.0.0.0/0", "::", false),
    ("0.0.0.0/0", "::ffff:1.2.3.4", false),
    ("192.0.2.0/24", "::ffff:192.0.2.1", false),
    ("::/0", "1.2.3.4", false),
    ("::ffff:0:0/96", "192.0.2.1", false),
    ("::ffff:0:0/96", "::ffff:192.0.2.1", true),
    ("::ffff:192.0.2.0/120", "::ffff:192.0.2.99", true),
    ("::ffff:192.0.2.0/120", "::ffff:192.0.3.1", false),
  ]
  for entry in cases {
    let (pfx_s, addr_s, want) = entry
    let pfx = @netip.Prefix::parse(pfx_s)
    let addr = @netip.Addr::parse(addr_s)
    @test.assert_eq(pfx.contains(addr), want)
    @test.assert_eq(pfx.masked().contains(addr), want)
  }
}

///|
test "Prefix::overlaps" {
  let cases : ReadOnlyArray[(String, String, Bool)] = [
    ("0.0.0.0/0", "1.2.3.4/32", true),
    ("1.2.3.4/32", "0.0.0.0/0", true),
    ("192.168.1.0/24", "192.168.1.128/25", true),
    ("192.168.1.55/24", "192.168.1.200/25", true),
    ("192.168.1.0/25", "192.168.1.128/25", false),
    ("192.168.1.0/24", "192.168.2.0/24", false),
    ("10.0.0.0/8", "10.1.2.3/32", true),
    ("10.0.0.1/32", "10.0.0.1/32", true),
    ("10.0.0.1/32", "10.0.0.2/32", false),
    ("::/0", "2001:db8::1/128", true),
    ("2001:db8::/32", "2001:db8:1::/48", true),
    ("2001:db8:1::5/64", "2001:db8:1::9/128", true),
    ("2001:db8:1::/65", "2001:db8:1:0:8000::/65", false),
    ("2001:db8::/32", "2001:db9::/32", false),
    // High-word mismatch with identical low 64 bits beyond /64
    ("2001:db8::1/96", "2001:db9::1/96", false),
    ("2001:db8::1/128", "2001:db9::1/128", false),
    // Different families never overlap
    ("0.0.0.0/0", "::/0", false),
    ("192.0.2.0/24", "::ffff:192.0.2.0/120", false),
    ("0.0.0.0/0", "::ffff:0:0/96", false),
    // IPv4-mapped IPv6 prefixes overlap within IPv6
    ("::ffff:0:0/96", "::ffff:192.0.2.0/120", true),
  ]
  for entry in cases {
    let (a_s, b_s, want) = entry
    let a = @netip.Prefix::parse(a_s)
    let b = @netip.Prefix::parse(b_s)
    @test.assert_eq(a.overlaps(b), want)
    @test.assert_eq(b.overlaps(a), want)
  }
}

///|
test "Compare ordering matches Go net/netip for Addr, AddrPort, and Prefix" {
  let addrs : ReadOnlyArray[String] = [
    "0.0.0.0", "1.2.3.4", "10.0.0.1", "255.255.255.255", "::", "::%a", "::%eth10",
    "::%eth2", "::%\u{E000}", "::%\u{10000}", "::1", "::ffff:0.0.0.0", "::ffff:1.2.3.4",
    "2001:db8::1", "fe80::1", "fe80::1%a", "fe80::1%eth0", "fe80::1%eth10", "fe80::1%eth2",
    "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
  ]
  let parsed_addrs : Array[@netip.Addr] = []
  for s in addrs {
    parsed_addrs.push(@netip.Addr::parse(s))
  }
  for i in 0..<parsed_addrs.length() {
    @test.assert_eq(parsed_addrs[i].compare(parsed_addrs[i]), 0)
    @test.assert_eq(parsed_addrs[i].equal(parsed_addrs[i]), true)
    for j in (i + 1)..<parsed_addrs.length() {
      @test.assert_eq(parsed_addrs[i].compare(parsed_addrs[j]), -1)
      @test.assert_eq(parsed_addrs[j].compare(parsed_addrs[i]), 1)
      @test.assert_eq(parsed_addrs[i].equal(parsed_addrs[j]), false)
    }
  }

  let addr_ports : ReadOnlyArray[String] = [
    "0.0.0.0:0", "1.2.3.4:80", "1.2.3.4:443", "1.2.3.5:80", "[::]:0", "[::1]:80",
    "[::1]:443", "[fe80::1%eth10]:80", "[fe80::1%eth2]:80",
  ]
  let parsed_aps : Array[@netip.AddrPort] = []
  for s in addr_ports {
    parsed_aps.push(@netip.AddrPort::parse(s))
  }
  for i in 0..<parsed_aps.length() {
    @test.assert_eq(parsed_aps[i].compare(parsed_aps[i]), 0)
    for j in (i + 1)..<parsed_aps.length() {
      @test.assert_eq(parsed_aps[i].compare(parsed_aps[j]), -1)
      @test.assert_eq(parsed_aps[j].compare(parsed_aps[i]), 1)
    }
  }

  // Go Prefix.Compare: family -> masked addr -> bits -> unmasked addr
  let prefixes : ReadOnlyArray[String] = [
    "0.0.0.0/0", "1.2.3.4/0", "0.0.0.0/8", "10.0.0.0/8", "10.0.0.0/24", "10.0.0.5/24",
    "10.0.0.0/25", "10.0.0.1/32", "192.0.0.0/8", "::/0", "2001:db8::/32", "2001:db8::1/32",
    "2001:db8::/64", "2001:db8::1/128", "2001:db9::/32",
  ]
  let parsed_pfxs : Array[@netip.Prefix] = []
  for s in prefixes {
    parsed_pfxs.push(@netip.Prefix::parse(s))
  }
  for i in 0..<parsed_pfxs.length() {
    @test.assert_eq(parsed_pfxs[i].compare(parsed_pfxs[i]), 0)
    for j in (i + 1)..<parsed_pfxs.length() {
      @test.assert_eq(parsed_pfxs[i].compare(parsed_pfxs[j]), -1)
      @test.assert_eq(parsed_pfxs[j].compare(parsed_pfxs[i]), 1)
    }
  }
}

///|
test "non-zero StringView offsets" {
  let s1 = "prefix=192.0.2.1;suffix"
  inspect(@netip.Addr::parse(s1[7:16]), content="192.0.2.1")

  let s2 = ">>>fe80::1%eth0.10<<<"
  let v6 = @netip.Addr::parse(s2[3:18])
  inspect(v6, content="fe80::1%eth0.10")
  inspect(v6.zone(), content="eth0.10")

  let s3 = "((([::ffff:192.0.2.1%en0]:8443)))"
  let ap = @netip.AddrPort::parse(s3[3:30])
  inspect(ap, content="[::ffff:192.0.2.1%en0]:8443")
  inspect(ap.port(), content="8443")

  let s4 = "cidr=2001:db8::1/48!"
  let pfx = @netip.Prefix::parse(s4[5:19])
  inspect(pfx, content="2001:db8::1/48")
  inspect(pfx.masked(), content="2001:db8::/48")
}

///|
test "Debug representation and Map key usage" {
  let addr = @netip.Addr::parse("2001:db8::1")
  let ap = @netip.AddrPort::parse("[2001:db8::1]:443")
  let pfx = @netip.Prefix::parse("2001:db8::/32")
  debug_inspect(addr, content="<Addr: \"2001:db8::1\">")
  debug_inspect(ap, content="<AddrPort: \"[2001:db8::1]:443\">")
  debug_inspect(pfx, content="<Prefix: \"2001:db8::/32\">")

  let map : Map[@netip.Addr, Int32] = Map([])
  map[addr] = 1
  map[@netip.Addr::parse("2001:0db8:0:0:0:0:0:1")] = 2
  inspect(map.length(), content="1")
  debug_inspect(map.get(addr), content="Some(2)")
}

///|
test "exhaustive 256 IPv6 zero-group patterns match RFC 5952 and Go 1.26.5" {
  for mask in 0..<256 {
    let groups : FixedArray[Int32] = FixedArray::makei(8, fn(g) {
      if ((mask >> g) & 1) != 0 {
        g + 1
      } else {
        0
      }
    })
    let bytes = Bytes::makei(16, fn(i) {
      if i % 2 == 1 {
        groups[i / 2].to_byte()
      } else {
        b'\x00'
      }
    })
    let addr = @netip.Addr::from_v6(bytes)
    // Independent RFC 5952 Section 4 reference
    let mut best_start = -1
    let mut best_len = 0
    let mut i = 0
    while i < 8 {
      if groups[i] == 0 {
        let mut j = i
        while j < 8 && groups[j] == 0 {
          j += 1
        }
        if j - i >= 2 && j - i > best_len {
          best_start = i
          best_len = j - i
        }
        i = j
      } else {
        i += 1
      }
    }
    let sb = StringBuilder()
    if best_start < 0 {
      for g in 0..<8 {
        if g > 0 {
          sb.write_char(':')
        }
        sb.write_string(groups[g].to_string())
      }
    } else {
      for g in 0..<best_start {
        if g > 0 {
          sb.write_char(':')
        }
        sb.write_string(groups[g].to_string())
      }
      sb.write_string("::")
      let after = best_start + best_len
      for g in after..<8 {
        if g > after {
          sb.write_char(':')
        }
        sb.write_string(groups[g].to_string())
      }
    }
    let expected = sb.to_string()
    @test.assert_eq(addr.to_string(), expected)
    let reparsed = @netip.Addr::parse(expected)
    @test.assert_eq(reparsed, addr)
  }
}

///|
test "quickcheck round-trip for IPv4, IPv6, AddrPort, and Prefix" {
  @quickcheck.check(
    (tup : (Byte, Byte, Byte, Byte, UInt16, Byte)) => {
      let (a, b, c, d, port, raw_bits) = tup
      let addr = @netip.Addr::from_v4(a, b, c, d)
      let parsed = @netip.Addr::parse(addr.to_string())
      let ap = @netip.AddrPort(addr, port)
      let ap_parsed = @netip.AddrPort::parse(ap.to_string())
      let bits = raw_bits.to_int() % 33
      let pfx = @netip.Prefix(addr, bits)
      let pfx_parsed = @netip.Prefix::parse(pfx.to_string())
      parsed == addr &&
      parsed.to_bytes() == addr.to_bytes() &&
      ap_parsed == ap &&
      pfx_parsed == pfx &&
      pfx.contains(addr) &&
      pfx.masked().contains(addr) &&
      pfx.overlaps(pfx.masked())
    },
    count=300,
  )

  @quickcheck.check(
    (tup : (UInt64, UInt64, UInt16, Byte)) => {
      let (hi, lo, port, raw_bits) = tup
      let bytes = Bytes::makei(16, fn(i) {
        if i < 8 {
          (hi >> ((7 - i) * 8)).to_byte()
        } else {
          (lo >> ((15 - i) * 8)).to_byte()
        }
      })
      let addr = @netip.Addr::from_v6(bytes)
      let parsed = @netip.Addr::parse(addr.to_string())
      let ap = @netip.AddrPort(addr, port)
      let ap_parsed = @netip.AddrPort::parse(ap.to_string())
      let bits = raw_bits.to_int() % 129
      let pfx = @netip.Prefix(addr, bits)
      let pfx_parsed = @netip.Prefix::parse(pfx.to_string())
      parsed == addr &&
      parsed.to_bytes() == bytes &&
      ap_parsed == ap &&
      pfx_parsed == pfx &&
      pfx.contains(addr) &&
      pfx.masked().contains(addr) &&
      pfx.overlaps(pfx.masked())
    },
    count=300,
  )
}
