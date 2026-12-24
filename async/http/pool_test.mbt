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
async fn with_pool_server(f : async (@async.TaskGroup) -> Unit) -> Unit {
  @async.with_timeout(5000, () => @async.with_task_group(f))
}

///|
// The response identifies the accepted TCP connection, so the tests observe
// reuse through the public API without depending on the pool's bookkeeping.
async fn pool_server(group : @async.TaskGroup, log : Array[String]) -> String {
  let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  let mut accepted = 0
  group.spawn_bg(no_wait=true) <| () => {
    server.run_forever() <| tcp => {
      accepted += 1
      let id = accepted.to_string()
      let conn = @http.ServerConnection(tcp)
      defer conn.close()
      for ;; {
        let req = conn.read_request()
        log.push(req.path)
        conn.skip_request_body()
        let headers : @http.Headers = { "Id": id }
        match req.path {
          "/close" => headers["Connection"] = "keep-alive, ClOsE"
          "/body" => {
            conn
            ..send_response(200, "OK", extra_headers=headers)
            ..write(b"abc")
            .end_response()
            continue
          }
          "/extra" => {
            tcp.write(
              b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\nunsolicited",
            )
            continue
          }
          "/old" => {
            tcp.write(b"HTTP/1.0 200 OK\r\nContent-Length: 0\r\n\r\n")
            continue
          }
          "/truncated" => {
            tcp.write(b"HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nabc")
            break
          }
          "/upgrade" => {
            conn
            ..send_response(101, "Switching Protocols", extra_headers=headers)
            .end_response()
            conn.enter_passthrough_mode()
            conn.write(b"ok")
            ignore(conn.read_all())
            break
          }
          _ => ()
        }
        conn..send_response(200, "OK", extra_headers=headers).end_response()
        if req.path == "/eof" {
          break
        }
      }
    }
  }
  "http://\{server.local_addr()}"
}

///|
async fn connection_id(client : @http.Client, url : String) -> String {
  let (response, _) = client.get(url)
  response.headers["Id"]
}

///|
async test "pool reuses a completed exchange exactly once" {
  with_pool_server() <| group => {
    let url = pool_server(group, [])
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let (header, first) = client.get_stream(url + "/body")
    inspect(header.headers["Id"], content="1")
    inspect(first.text.read_all(), content="abc")
    first.close()
    let (header, second) = client.get_stream(url + "/body")
    first.close()
    inspect(header.headers["Id"], content="1")
    ignore(@test.expect_error_async(() => first.request(Get, "/")))
    second.skip_response_body()
    second.close()
    inspect(connection_id(client, url), content="1")
    let (_, unread) = client.get_stream(url + "/body")
    unread.close()
    inspect(connection_id(client, url + "/close"), content="2")
    let (r, _) = client.get(url, extra_headers={ "Connection": "Close" })
    inspect(r.headers["Id"], content="3")
    inspect(connection_id(client, url), content="4")
    ignore(client.get(url + "/old"))
    inspect(connection_id(client, url), content="5")
    ignore(client.get(url + "/extra"))
    inspect(connection_id(client, url), content="6")
    inspect(connection_id(client, url + "/eof"), content="6")
    @async.sleep(30)
    inspect(connection_id(client, url), content="7")
  }
}

///|
async test "pool never replays a failed request or reuses the failed connection" {
  with_pool_server() <| group => {
    let log = []
    let url = pool_server(group, log)
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    inspect(connection_id(client, url), content="1")
    ignore(
      @test.expect_error_async(() => {
        client.post_text(url + "/truncated", "payload")
      }),
    )
    inspect(connection_id(client, url), content="2")
    json_inspect(log, content=["/", "/truncated", "/"])
  }
}

///|
async test "pool FIFO delivery survives cancellation before and after handoff" {
  with_pool_server() <| group => {
    let log = []
    let url = pool_server(group, log)
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let (_, held) = client.get_stream(url)
    let cancelled = group.spawn(() => client.get(url + "/cancelled"))
    let delivered = group.spawn(() => client.get(url + "/delivered"))
    let first = group.spawn(() => connection_id(client, url + "/first"))
    let second = group.spawn(() => connection_id(client, url + "/second"))
    @async.pause()
    cancelled.cancel()
    @async.pause()
    json_inspect(log, content=["/"])
    held.close()
    delivered.cancel()
    inspect(first.wait(), content="1")
    inspect(second.wait(), content="1")
    json_inspect(log, content=["/", "/first", "/second"])
    // An extra slot leaked by double release would let this request through.
    let (_, held) = client.get_stream(url)
    defer held.close()
    inspect(
      @async.with_timeout_opt(30, () => connection_id(client, url)) is None,
      content="true",
    )
  }
}

///|
async test "pool idle cap evicts across ports, active connections are independent" {
  with_pool_server() <| group => {
    let a = pool_server(group, [])
    let b = pool_server(group, [])
    let client = @http.Client(
      max_connections_per_host=1,
      max_idle_connections=1,
    )
    defer client.close()
    let (_, held) = client.get_stream(a)
    inspect(connection_id(client, b), content="1")
    held.close()
    inspect(connection_id(client, a), content="1")
    inspect(connection_id(client, b), content="2")
  }
}

///|
async test "pool detaches passthrough immediately and shuts down waiters" {
  with_pool_server() <| group => {
    let url = pool_server(group, [])
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let (_, upgrade) = client.get_stream(url + "/upgrade")
    defer upgrade.close()
    upgrade.enter_passthrough_mode()
    let (r, held) = client.get_stream(url + "/body")
    defer held.close()
    inspect(r.headers["Id"], content="2")
    let waiter = group.spawn(() => {
      @test.expect_error_async(() => client.get(url))
    })
    @async.pause()
    client.close()
    client.close()
    ignore(waiter.wait())
    ignore(@test.expect_error_async(() => client.get(url)))
    inspect(held.text.read_all(), content="abc")
    inspect(upgrade.read_exactly(2), content="b\"ok\"")
  }
}

///|
async test "idle and lifetime timers close sockets without further pool activity" {
  with_pool_server() <| group => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    let url = "http://\{server.local_addr()}"
    for
      client in [
        @http.Client(idle_timeout=50),
        Client(max_connection_lifetime=50),
      ] {
      defer client.close()
      let done = group.spawn(() => client.get(url))
      let peer = server.accept()
      defer peer.close()
      ignore(peer.read_until(b"\r\n\r\n"))
      peer.write(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n")
      ignore(done.wait())
      inspect(peer.read() is None, content="true")
    }
  }
}

///|
async test "lifetime expires the older socket even when it returns to the pool last" {
  with_pool_server() <| group => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    let client = @http.Client(max_connection_lifetime=500)
    defer client.close()
    let first = group.spawn(() => {
      client.get_stream("http://\{server.local_addr()}")
    })
    let peer = server.accept()
    defer peer.close()
    ignore(peer.read_until(b"\r\n\r\n"))
    peer.write(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n")
    let (_, held) = first.wait()
    defer held.close()

    // Give the younger connection a later lifetime deadline, then return
    // the older one while the timer is already set for the younger one.
    @async.sleep(250)
    let other = pool_server(group, [])
    inspect(connection_id(client, other), content="1")
    held.close()
    inspect(peer.read() is None, content="true")
    inspect(connection_id(client, other), content="1")
  }
}

///|
async test "lifetime expiry keeps an active lease until it is returned" {
  with_pool_server() <| group => {
    let url = pool_server(group, [])
    let client = @http.Client(
      max_connections_per_host=1,
      max_connection_lifetime=40,
    )
    defer client.close()
    let (_, held) = client.get_stream(url + "/body")
    defer held.close()
    let next = group.spawn(() => connection_id(client, url))
    @async.sleep(100)
    inspect(next.try_wait() is None, content="true")
    inspect(held.text.read_all(), content="abc")
    held.close()
    inspect(next.wait(), content="2")
  }
}

///|
async test "CONNECT reuse is scoped by destination, proxy credentials and tunnel identity" {
  with_pool_server() <| group => {
    let log = []
    // This server handles both CONNECT and the HTTP requests sent through it.
    let endpoint = pool_server(group, log)
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let url = "http://example.org/path"
    let p = @http.Proxy(endpoint, username="user", password="a")
    let (r, _) = client.get(url, proxy=p)
    inspect(r.headers["Id"], content="1")
    let same = @http.Proxy(endpoint + "/", username="user", password="a")
    let (r, held) = client.get_stream("http://EXAMPLE.org:80/path", proxy=same)
    defer held.close()
    inspect(r.headers["Id"], content="1")
    let other = @http.Proxy(endpoint, username="user", password="b")
    let (r, _) = client.get(url, proxy=other)
    inspect(r.headers["Id"], content="2")
    let (r, _) = client.get("http://example.org:81/path", proxy=p)
    inspect(r.headers["Id"], content="3")
    held.close()
    let (r, _) = client.get(url, proxy=p)
    inspect(r.headers["Id"], content="1")
    json_inspect(log, content=[
      "example.org:80", "/path", "/path", "example.org:80", "/path", "example.org:81",
      "/path", "/path",
    ])
    async fn tunnel(_ : StringView, _ : UInt16) {
      let conn = client.request_stream(Connect, endpoint)
      errdefer conn.close()
      ignore(conn.end_request())
      conn.enter_passthrough_mode()
      conn
    }
    let proxy = @http.Proxy::custom_tunnel(tunnel)
    let (r, _) = client.get(url, proxy~)
    inspect(r.headers["Id"], content="4")
    let (r, _) = client.get(url, proxy~)
    inspect(r.headers["Id"], content="4")
    let (r, _) = client.get(url, proxy=@http.Proxy::custom_tunnel(tunnel))
    inspect(r.headers["Id"], content="5")
  }
}

///|
async test "failed and cancelled tunnel setup transfer reserved capacity" {
  with_pool_server() <| group => {
    let url = pool_server(group, [])
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let mut attempts = 0
    let proxy = @http.Proxy::custom_tunnel((_host, _port) => {
      attempts += 1
      if attempts == 1 {
        @async.sleep(10000)
      } else if attempts == 2 {
        raise Failure("setup failed")
      }
      let conn = @http.ClientConnection(url)
      errdefer conn.close()
      conn.enter_passthrough_mode()
      conn
    })
    let blocked = group.spawn(() => client.get(url, proxy~))
    let failed = group.spawn(() => {
      @test.expect_error_async(() => client.get(url, proxy~))
    })
    let next = group.spawn(() => client.get(url, proxy~))
    @async.pause()
    inspect(attempts, content="1")
    blocked.cancel()
    ignore(failed.wait())
    let (r, _) = next.wait()
    inspect(r.code, content="200")
    inspect(attempts, content="3")
  }
}

///|
async test "HTTP and HTTPS on the same port share capacity but never a transport" {
  with_pool_server() <| group => {
    let url = pool_server(group, [])
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let mut attempts = 0
    let proxy = @http.Proxy::custom_tunnel((_host, _port) => {
      attempts += 1
      if attempts > 1 {
        raise Failure("second transport")
      }
      let conn = @http.ClientConnection(url)
      errdefer conn.close()
      conn.enter_passthrough_mode()
      conn
    })
    let (_, held) = client.get_stream("http://example.org:443", proxy~)
    defer held.close()
    let next = group.spawn(() => {
      @test.expect_error_async(() => client.get("https://example.org", proxy~))
    })
    @async.pause()
    inspect(attempts, content="1")
    held.close()
    ignore(next.wait())
    inspect(attempts, content="2")
  }
}

///|
async test "closing a client during handoff retires the delivered socket" {
  with_pool_server() <| group => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    let url = "http://\{server.local_addr()}"
    let client = @http.Client(max_connections_per_host=1)
    defer client.close()
    let first = group.spawn(() => client.get_stream(url))
    let peer = server.accept()
    defer peer.close()
    ignore(peer.read_until(b"\r\n\r\n"))
    peer.write(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n")
    let (_, held) = first.wait()
    let next = group.spawn(() => @test.expect_error_async(() => client.get(url)))
    @async.pause()
    held.close()
    client.close()
    ignore(next.wait())
    inspect(peer.read() is None, content="true")
  }
}
