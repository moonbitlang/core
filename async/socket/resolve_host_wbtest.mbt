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
async test "resolve failure" {
  assert_true(
    (@test.expect_error_async <| () => {
      Addr::resolve("does.not.exist", port=443)
    })
    is ResolveHostnameError(_),
  )
}

///|
test "Addr::to_os_addr rejects invalid IPv6 length" {
  for bad_bytes in [b"", b"x", Bytes::make(15, 0), Bytes::make(17, 0)] {
    let addr : Addr = { ip: Ipv6(bad_bytes, scope_id=0), port: 80, }
    try addr.to_os_addr() catch {
      InvalidAddr => ()
    } noraise {
      _ => fail("expected InvalidAddr for \{bad_bytes.length()} bytes")
    }
  }
}

///|
async test "short and oversized IpAddr::Ipv6 rejected cleanly without C UB or panic" {
  let bad_lengths : Array[Bytes] = [
    b"",
    b"x",
    Bytes::make(15, 0),
    Bytes::make(17, 0),
    Bytes::make(32, 0xff),
  ]
  let udp_server = UdpServer(Addr::parse("[::1]:0"))
  defer udp_server.close()
  let udp_client = UdpClient(udp_server.local_addr())
  defer udp_client.close()
  for bad_bytes in bad_lengths {
    let bad_ip = Ipv6(bad_bytes, scope_id=0)
    let bad_addr : Addr = { ip: bad_ip, port: 80, }
    let bad_bind : Addr = { ip: bad_ip, port: 0, }
    try Tcp::connect(bad_addr) catch {
      InvalidAddr => ()
      err => fail("Tcp::connect: expected InvalidAddr, got \{err}")
    } noraise {
      conn => {
        conn.close()
        fail("Tcp::connect unexpectedly succeeded")
      }
    }
    try TcpServer(bad_bind) catch {
      InvalidAddr => ()
      err => fail("TcpServer: expected InvalidAddr, got \{err}")
    } noraise {
      server => {
        server.close()
        fail("TcpServer unexpectedly succeeded")
      }
    }
    try UdpClient(bad_addr) catch {
      InvalidAddr => ()
      err => fail("UdpClient: expected InvalidAddr, got \{err}")
    } noraise {
      client => {
        client.close()
        fail("UdpClient unexpectedly succeeded")
      }
    }
    try UdpServer(bad_bind) catch {
      InvalidAddr => ()
      err => fail("UdpServer: expected InvalidAddr, got \{err}")
    } noraise {
      server => {
        server.close()
        fail("UdpServer unexpectedly succeeded")
      }
    }
    try udp_client.connect(bad_addr) catch {
      InvalidAddr => ()
      err => fail("UdpClient::connect: expected InvalidAddr, got \{err}")
    } noraise {
      _ => fail("UdpClient::connect unexpectedly succeeded")
    }
    try udp_server.send(b"hi", bad_addr) catch {
      InvalidAddr => ()
      err => fail("UdpServer::send: expected InvalidAddr, got \{err}")
    } noraise {
      _ => fail("UdpServer::send unexpectedly succeeded")
    }
    try udp_server.join_multicast_group_v6(bad_ip) catch {
      InvalidAddr => ()
      err => fail("join_multicast_group_v6: expected InvalidAddr, got \{err}")
    } noraise {
      _ => fail("join_multicast_group_v6 unexpectedly succeeded")
    }
  }
}

///|
test "panic Addr::Addr rejects short IPv6 address" {
  Addr(Ipv6(b"x", scope_id=0), 80) |> ignore
}

///|
test "panic Addr::Addr rejects oversized IPv6 address" {
  Addr(Ipv6(Bytes::make(17, 0), scope_id=0), 80) |> ignore
}

///|
test "panic IpAddr::to_string rejects short IPv6 address" {
  Ipv6(b"x", scope_id=0).to_string() |> ignore
}

///|
test "panic IpAddr::to_string rejects oversized IPv6 address" {
  Ipv6(Bytes::make(17, 0), scope_id=0).to_string() |> ignore
}

///|
test "panic IpAddr::is_multicast rejects empty IPv6 address" {
  Ipv6(b"", scope_id=0).is_multicast() |> ignore
}

///|
test "panic IpAddr::is_multicast rejects short multicast-prefixed IPv6 address" {
  Ipv6(b"\xff", scope_id=0).is_multicast() |> ignore
}

///|
test "panic IpAddr::is_multicast rejects oversized IPv6 address" {
  Ipv6(Bytes::make(17, 0xff), scope_id=0).is_multicast() |> ignore
}

///|
test "panic write_ipv6_str rejects invalid length" {
  let logger = StringBuilder()
  write_ipv6_str(b"x", logger)
}

///|
test "panic OsAddr::new_ipv6 rejects invalid length" {
  OsAddr::new_ipv6(b"x", 80, scope_id=0) |> ignore
}

///|
test "panic OsAddr::is_ipv6 rejects empty buffer" {
  OsAddr(b"").is_ipv6() |> ignore
}
