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
test "Parse IPv4 address" {
  assert_eq(@socket.Addr::parse("127.0.0.1:8080").to_string(), "127.0.0.1:8080")
  assert_eq(@socket.Addr::parse("0.0.0.0:8080").to_string(), "0.0.0.0:8080")
  assert_eq(
    @socket.Addr::parse("255.255.255.255:8080").to_string(),
    "255.255.255.255:8080",
  )
  assert_eq(
    @socket.Addr::parse("172.31.254.253:8080").to_string(),
    "172.31.254.253:8080",
  )
}

///|
test "bench IPv6 parsing" (b : @bench.T) {
  let batches = [
    (
      "compressed",
      [
        "[::]", "[::1]", "[fe80::1%3]", "[2001:db8::abcd:1]", "[1:2:3:4:5:6:7::]",
      ],
    ),
    ("full", ["[1:2:3:4:5:6:7:8]", "[ffff:1234:aBcD:0:0:44:dead:BeEf]"]),
    ("embedded IPv4", ["[::ffff:192.0.2.33]", "[1:2:3:4:5:6:192.0.2.33]"]),
    (
      "invalid",
      [
        "[abcde::1]", "[1:2::3::4]", "[1:2:3:4:5:6:7:8:9]", "[::ffff:192.0.2.256]",
      ],
    ),
  ]
  for (name, inputs) in batches {
    b.bench(name~, () => {
      for input in inputs {
        b.keep(Some(@socket.IpAddr(input)) catch { _ => None })
      }
    })
  }
}

///|
test "Parse invalid IPv4 address" {
  // Too short
  @test.assert_raise(() => @socket.Addr::parse("127.0.0.1"))

  // Too long
  @test.assert_raise(() => @socket.Addr::parse("127.0.0.1:8080:8080"))

  // Exactly four nonempty decimal octets, separated by literal dots.
  for ip in ["127.0.1", "1.2.3.4.5", "1..2.3", "1x2x3x4", "1.2.3.4."] {
    @test.assert_raise(() => @socket.Addr::parse("\{ip}:8080"))
  }

  // Invalid IP, out of range
  @test.assert_raise(() => @socket.Addr::parse("256.0.0.1:8080"))
}

///|
test "Parse IP address" {
  inspect(@socket.IpAddr("127.0.0.1"), content="127.0.0.1")
  let ipv6 = @socket.IpAddr("2a02:6b8::11:11")
  inspect(ipv6, content="[2a02:6b8::11:11]")
  assert_eq(ipv6, IpAddr("[2a02:6b8::11:11]"))
  inspect(@socket.IpAddr("::ffff:192.0.2.33"), content="[::ffff:192.0.2.33]")
}

///|
test "Construct IP address" {
  inspect(@socket.IpAddr::v4(0x7f000001), content="127.0.0.1")
  inspect(
    @socket.IpAddr::v6(
      b"\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01",
    ),
    content="[::1]",
  )
}

///|
test "Parse invalid IP address" {
  @test.assert_raise(() => @socket.IpAddr(""))
  @test.assert_raise(() => @socket.IpAddr("127.0.0.1:8080"))
  @test.assert_raise(() => @socket.IpAddr("256.0.0.1"))
  @test.assert_raise(() => @socket.IpAddr("1:2::6::8"))
}

///|
test "panic IpAddr::v6 rejects an invalid address length" {
  @socket.IpAddr::v6(b"") |> ignore
}

///|
async test "Parse IPv6 address" {
  let addr = @socket.Addr::parse("[2a02:6b8::11:11]:8080")
  assert_eq(addr.to_string(), "[2a02:6b8::11:11]:8080")
  assert_eq(
    @socket.Addr::parse("[0:0:0:0:0:0:0:0]:8080").to_string(),
    "[::]:8080",
  )
  assert_eq(
    @socket.Addr::parse("[0:0:0:0:0:0:0:1]:8080").to_string(),
    "[::1]:8080",
  )
  assert_eq(@socket.Addr::parse("[::1]:8080").to_string(), "[::1]:8080")
  assert_eq(
    @socket.Addr::parse("[::1%\{test_interface.wait()}]:8080").to_string(),
    "[::1%\{test_interface.wait()}]:8080",
  )
  assert_eq(
    @socket.Addr::parse("[::1%\{test_interface_index.wait()}]:8080").to_string(),
    "[::1%\{test_interface.wait()}]:8080",
  )
}

///|
test "Parse invalid IPv6 address" {
  let invalid = [
    "", "1:2:3:4:5:6:7", "1:2:3:4:5:6:7:8:9", "1:2:::6:7:8", "1:2::6::8", ":1:2:3:4:5:6:7",
    "1:2:3:4:5:6:7:", "1::2:", "12345::", "::１２", "1:2:3:4::5:6:7:8", "::1:2:3:4:5:6:192.0.2.1",
    "1::192.0.2.1:2", "192.0.2.1::",
  ]
  for ip in invalid {
    @test.assert_raise(() => @socket.Addr::parse("[\{ip}]:8080"))
  }
}

///|
test "IPv6 group and IPv4 tail placement" {
  let cases = [
    ("::", "0:0:0:0:0:0:0:0"),
    ("::2:3:4:5:6:7:8", "0:2:3:4:5:6:7:8"),
    ("AbCd::3:4:5:6:7:8", "abcd:0:3:4:5:6:7:8"),
    ("1:2:3:4:5:6:7::", "1:2:3:4:5:6:7:0"),
    ("1:2:3:4:5::192.0.2.33", "1:2:3:4:5:0:c000:221"),
    ("1:2:3:4:5:6:0000192.0.2.33", "1:2:3:4:5:6:c000:221"),
  ]
  for (input, full) in cases {
    assert_eq(@socket.IpAddr(input), IpAddr(full))
  }
}

///|
test "Parse IPv6 address with ipv4" {
  let addr = @socket.Addr::parse("[::ffff:192.0.2.33]:8080")
  assert_eq(addr.to_string(), "[::ffff:192.0.2.33]:8080")
  let addr = @socket.Addr::parse("[::FFFF:192.0.2.33]:8080")
  assert_eq(addr.to_string(), "[::ffff:192.0.2.33]:8080")
  // Not enough groups
  @test.assert_raise(() => @socket.Addr::parse("[1:2:3:4:5:127.0.0.1]:8080"))
  // Too many groups
  @test.assert_raise(() => @socket.Addr::parse("[1:2:3:4:5:6:7:127.0.0.1]:8080"))
}

///|
test "Addr promotes equal, compare and hash" {
  let a = @socket.Addr::parse("127.0.0.1:80")
  let b = @socket.Addr::parse("127.0.0.1:80")
  let c = @socket.Addr::parse("127.0.0.1:81")
  let eq : (@socket.Addr, @socket.Addr) -> Bool = @socket.Addr::equal
  let cmp : (@socket.Addr, @socket.Addr) -> Int32 = @socket.Addr::compare
  let hash : (@socket.Addr) -> Int32 = @socket.Addr::hash
  inspect(eq(a, b), content="true")
  inspect(a.equal(c), content="false")
  inspect(cmp(a, b), content="0")
  inspect(a.compare(c) < 0, content="true")
  inspect(hash(a) == b.hash(), content="true")
}

///|
test "Parse address with non-decimal numbers" {
  // leading zeros stay decimal
  assert_eq(@socket.Addr::parse("010.0.0.1:080").to_string(), "10.0.0.1:80")
  assert_eq(
    @socket.Addr::parse("[::ffff:010.0.0.1]:8080").to_string(),
    "[::ffff:10.0.0.1]:8080",
  )
  // base prefixes, underscores and signs
  @test.assert_raise(() => @socket.Addr::parse("0x7f.0.0.1:8080"))
  @test.assert_raise(() => @socket.Addr::parse("0o17.0.0.1:8080"))
  @test.assert_raise(() => @socket.Addr::parse("1_0.0.0.1:8080"))
  @test.assert_raise(() => @socket.Addr::parse("+1.0.0.1:8080"))
  @test.assert_raise(() => @socket.Addr::parse("[::ffff:0x7f.0.0.1]:8080"))
  @test.assert_raise(() => @socket.Addr::parse("[::0x1]:8080"))
  @test.assert_raise(() => @socket.Addr::parse("[::1_2]:8080"))
  @test.assert_raise(() => @socket.Addr::parse("[1:2:3:4:5:6:7:0x8]:8080"))
  // a zone that is not decimal is looked up as an interface name
  for zone in ["0x1", "1_0"] {
    let addr = "[::1%\{zone}]:8080"
    try @socket.if_nametoindex(zone, context="test") catch {
      _ => @test.assert_raise(() => @socket.Addr::parse(addr))
    } noraise {
      index =>
        assert_eq(
          @socket.Addr::parse(addr),
          @socket.Addr::parse("[::1%\{index}]:8080"),
        )
    }
  }
}

///|
test "Addr::parse rejects bare IPv6 addresses" {
  let invalid = [
    "2001:db8::1:80", "2001:db8:85a3::8a2e:370:7334", "::1:80", "::1", "::ffff:192.0.2.33:80",
    "0:0:0:0:0:0:0:80", "fe80::1%1:80", "[127.0.0.1]:80", "[::1]:8080:9090",
  ]
  for raw in invalid {
    try @socket.Addr::parse(raw) catch {
      @socket.InvalidAddr => ()
      err => fail("expected InvalidAddr for \{raw}, got \{err}")
    } noraise {
      addr => fail("expected InvalidAddr for \{raw}, got \{addr}")
    }
  }
  assert_eq(
    @socket.Addr::parse("[2001:db8::1]:80").to_string(),
    "[2001:db8::1]:80",
  )
  assert_eq(
    @socket.Addr::parse("[2001:db8:85a3::8a2e:370:7334]:80").to_string(),
    "[2001:db8:85a3::8a2e:370:7334]:80",
  )
  assert_eq(@socket.Addr::parse("[::1]:80").to_string(), "[::1]:80")
  assert_eq(
    @socket.IpAddr::parse("2001:db8::1:80").to_string(),
    "[2001:db8::1:80]",
  )
}

///|
test "panic IpAddr::v6 rejects oversized address" {
  @socket.IpAddr::v6(Bytes::make(17, 0)) |> ignore
}

///|
test "ifname works outside and across event loops" {
  let mut iface = ""
  @event_loop.with_event_loop(() => iface = test_interface.wait())
  let index = @socket.if_nametoindex(iface, context="test")
  assert_true(index > 0)
  assert_eq(@socket.if_indextoname(index, context="test"), iface)
  assert_eq(
    @socket.IpAddr::parse("fe80::1%\{iface}").to_string(),
    "[fe80::1%\{iface}]",
  )
  assert_eq(
    @socket.Addr::parse("[fe80::1%\{iface}]:8080").to_string(),
    "[fe80::1%\{iface}]:8080",
  )
  if @event_loop.platform is Linux {
    assert_eq(@socket.IpAddr::parse("fe80::1%lo").to_string(), "[fe80::1%lo]")
  }
  @event_loop.with_event_loop(() => {
    assert_eq(
      @socket.IpAddr::parse("fe80::1%\{iface}").to_string(),
      "[fe80::1%\{iface}]",
    )
    if @event_loop.platform is Linux {
      assert_eq(@socket.IpAddr::parse("fe80::1%lo").to_string(), "[fe80::1%lo]")
    }
  })
  assert_eq(
    @socket.IpAddr::parse("fe80::1%\{iface}").to_string(),
    "[fe80::1%\{iface}]",
  )
  if @event_loop.platform is Linux {
    assert_eq(@socket.IpAddr::parse("fe80::1%lo").to_string(), "[fe80::1%lo]")
  }
}
