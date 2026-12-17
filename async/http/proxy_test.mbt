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
async test "passthrough mode" {
  let log = []
  @async.with_task_group() <| group => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    let server_addr = server.local_addr()
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      let conn = @http.ServerConnection(conn)
      defer conn.close()
      let request = conn.read_request()
      debug_inspect(request.meth, content="Connect")
      inspect(request.path, content="/path")
      conn..send_response(200, "OK").end_response()
      conn.enter_passthrough_mode()
      while conn.text.read() is Some(packet) {
        log.push("server received: \{packet}")
      }
    }
    let client = @http.ClientConnection("http://127.0.0.1:\{server_addr.port}")
    defer client.close()
    let response = client..request(Connect, "/path").end_request()
    inspect(response.code, content="200")
    client.enter_passthrough_mode()
    for packet in ["abcd", "efgh", "ijkl"] {
      log.push("client sending: \{packet}")
      client.text.write(packet)
      @async.sleep(200)
    }
  }
  json_inspect(log, content=[
    "client sending: abcd", "server received: abcd", "client sending: efgh", "server received: efgh",
    "client sending: ijkl", "server received: ijkl",
  ])
}

///|
async test "passthrough mode remaining data" {
  @async.with_task_group() <| group => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    let server_addr = server.local_addr()
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      let conn = @http.ServerConnection(conn)
      defer conn.close()
      let request = conn.read_request()
      debug_inspect(request.meth, content="Get")
      inspect(request.path, content="/")
      conn.enter_passthrough_mode()
      inspect(conn.text.read_all(), content="remaining data")
    }
    let client = @socket.Tcp::connect(
      @socket.Addr::parse("127.0.0.1:\{server_addr.port}"),
    )
    defer client.close()
    client.write(b"GET / HTTP/1.1\r\n\r\nremaining data")
  }
}

///|
async fn handle_connect(
  log : Array[String],
  request : @http.RequestHeader,
  conn : @http.ServerConnection,
) -> Unit {
  guard request.meth is Connect else {
    conn..send_response(400, "BadRequest").end_response()
    return
  }
  guard request.headers.get("Host") is Some(host) && host == request.path else {
    conn..send_response(400, "BadRequest").end_response()
    return
  }
  guard request.path.rev_find(":") is Some(index) else {
    conn..send_response(400, "BadRequest").end_response()
    return
  }
  let client = try {
    let host = request.path[:index]
    let port = @string.parse_uint(request.path[index + 1:]).to_uint16()
    @socket.Tcp::connect_to_host(host, port~)
  } catch {
    err if !@async.is_being_cancelled() => {
      conn..send_response(502, "BadGateway").end_response()
      raise err
    }
    err => raise err
  }
  defer client.close()
  log.push("proxy server: connected to \{request.path} successfully")
  conn..send_response(200, "OK").end_response()
  conn.enter_passthrough_mode()
  @async.with_task_group() <| group => {
    group.spawn_bg(() => conn.write_reader(client))
    group.spawn_bg(() => client.write_reader(conn))
  }
}

///|
async test "custom tunnel" {
  let log = []
  let proxy_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let proxy_port = proxy_server.local_addr().port
  let target_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let target_port = target_server.local_addr().port
  @async.with_task_group() <| group => {
    group.spawn_bg(no_wait=true) <| () => {
      proxy_server.run_forever() <| ((request, conn) => {
        handle_connect(log, request, conn)
      })
    }
    group.spawn_bg(no_wait=true) <| () => {
      target_server.run_forever() <| ((request, conn) => {
        log.push("target server: received \{request.path}")
        conn..send_response(200, "OK").end_response()
      })
    }
    async fn setup_tunnel(hostname : StringView, port : UInt16) {
      log.push("custom tunnel: connecting to \{hostname}:\{port}")
      let conn = @http.ClientConnection("http://127.0.0.1:\{proxy_port}")
      errdefer conn.close()
      let response = conn..request(Connect, "\{hostname}:\{port}").end_request()
      inspect(response.code, content="200")
      conn..skip_response_body().enter_passthrough_mode()
      conn
    }
    let proxy = @http.Proxy::custom_tunnel(setup_tunnel)
    let client = @http.Client()
    defer client.close()
    let (response, _) = client.get(
      "http://127.0.0.1:\{target_port}/custom-tunnel",
      proxy~,
    )
    inspect(response.code, content="200")
  }
  for i in 0..<log.length() {
    log[i] = log[i].replace_all(old=":\{target_port}", new=":XXXXX")
  }
  json_inspect(log, content=[
    "custom tunnel: connecting to 127.0.0.1:XXXXX", "proxy server: connected to 127.0.0.1:XXXXX successfully",
    "target server: received /custom-tunnel",
  ])
}

///|
async test "basic proxy authentication" {
  let proxy_authorizations = []
  @async.with_task_group() <| group => {
    let proxy_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let proxy_port = proxy_server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      proxy_server.run_forever() <| ((request, conn) => {
        proxy_authorizations.push(
          request.headers.get("Proxy-Authorization").unwrap_or("missing"),
        )
        handle_connect([], request, conn)
      })
    }
    let target_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let target_port = target_server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      target_server.run_forever() <| ((_request, conn) => {
        conn..send_response(200, "OK").end_response()
      })
    }
    let proxy = @http.Proxy(
      "http://127.0.0.1:\{proxy_port}",
      username="moon",
      password="bit",
    )
    let (response, _) = @http.get("http://127.0.0.1:\{target_port}", proxy~)
    inspect(response.code, content="200")
  }
  json_inspect(proxy_authorizations, content=["Basic bW9vbjpiaXQ="])
}

///|
async test "proxied https request" {
  let log = []
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => handle_connect(log, req, conn))
    }
    let (_, result) = @http.get(
      "https://www.moonbitlang.com",
      proxy=Proxy("http://127.0.0.1:\{port}"),
    )
    assert_true(result.text().has_prefix("<!doctype html>"))
  }
  json_inspect(log, content=[
    "proxy server: connected to www.moonbitlang.com:443 successfully",
  ])
}

///|
async test "proxied http request" {
  let log = []
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => handle_connect(log, req, conn))
    }
    let (_, result) = @http.get(
      "http://www.example.org",
      proxy=Proxy("http://127.0.0.1:\{port}"),
    )
    inspect(result.text()[:15], content="<!doctype html>")
  }
  json_inspect(log, content=[
    "proxy server: connected to www.example.org:80 successfully",
  ])
}

///|
async test "proxied misc request" {
  let log = []
  let proxy_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let proxy_server_addr = proxy_server.local_addr()
  let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  let port = server.local_addr().port
  @async.with_task_group() <| group => {
    group.spawn_bg(no_wait=true) <| () => {
      proxy_server.run_forever() <| ((req, conn) => {
        handle_connect(log, req, conn)
      })
    }
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| conn => {
        let conn = @http.ServerConnection(conn)
        defer conn.close()
        for ;; {
          let request = conn.read_request()
          let body = conn.text.read_all()
          log.push(
            "target server: received request \{@debug.to_string(request.meth)} \{request.path} \{body}",
          )
          conn..send_response(200, "OK").end_response()
        }
      }
    }
    let proxy = @http.Proxy("http://127.0.0.1:\{proxy_server_addr.port}")
    let _ = @http.get("http://127.0.0.1:\{port}", proxy~)
    let _ = @http.put_text("http://127.0.0.1:\{port}", "abcd", proxy~)
    let _ = @http.post_text("http://127.0.0.1:\{port}", "efgh", proxy~)
  }
  for i in 0..<log.length() {
    log[i] = log[i].replace_all(old=":\{port}", new=":XXXXX")
  }
  json_inspect(log, content=[
    "proxy server: connected to 127.0.0.1:XXXXX successfully", "target server: received request Get / ",
    "proxy server: connected to 127.0.0.1:XXXXX successfully", "target server: received request Put / abcd",
    "proxy server: connected to 127.0.0.1:XXXXX successfully", "target server: received request Post / efgh",
  ])
}

///|
async test "proxy error" {
  let proxy_server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let port = proxy_server.local_addr().port
  @async.with_task_group() <| group => {
    group.spawn_bg(no_wait=true) <| () => {
      proxy_server.run_forever() <| ((_, conn) => {
        conn.send_response(407, "ProxyAuthenticationRequired")
        conn.end_response()
      })
    }
    debug_inspect(
      @test.expect_error_async(() => {
        @http.get(
          "https://www.moonbitlang.com",
          proxy=Proxy("http://127.0.0.1:\{port}"),
        )
      }),
      content=(
        #|ProxyError(
        #|  {
        #|    code: 407,
        #|    reason: "ProxyAuthenticationRequired",
        #|    headers: { "Content-Length": "0" },
        #|    cookies: [],
        #|  },
        #|)
      ),
    )
  }
}

///|
async test "proxy at an IPv6 address" {
  @async.with_task_group() <| group => {
    let proxy = @socket.TcpServer(@socket.Addr::parse("[::1]:0"))
    let proxy_port = proxy.local_addr().port
    group.spawn_bg() <| () => {
      defer proxy.close()
      let conn = proxy.accept()
      let conn = @http.ServerConnection(conn)
      defer conn.close()
      let request = conn.read_request()
      debug_inspect(request.meth, content="Connect")
      inspect(request.path, content="[::1]:8080")
      conn..send_response(502, "BadGateway").end_response()
    }
    let result = try {
      ignore(
        @http.get(
          "http://[::1]:8080/",
          proxy=Proxy("http://[::1]:\{proxy_port}"),
        ),
      )
      "connected"
    } catch {
      @http.ProxyError(response) => "proxy error \{response.code}"
      err => raise err
    }
    inspect(result, content="proxy error 502")
  }
}

///|
async test "Server::run_forever exits cleanly after passthrough without close" {
  let log = []
  let passthrough_done = @async.Queue(kind=Unbounded)
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever(allow_failure=false) <| ((request, conn) => {
        match request.path {
          "/passthrough" => {
            conn..send_response(200, "OK").end_response()
            conn.enter_passthrough_mode()
            while conn.read() is Some(chunk) {
              conn.write(chunk)
            }
            log.push("passthrough handler returned without close")
            passthrough_done.put(())
          }
          "/passthrough-immediate" => {
            conn..send_response(200, "OK").end_response()
            conn.enter_passthrough_mode()
            log.push("passthrough-immediate handler returned without close")
          }
          "/after" => conn..send_response(200, "OK").write(b"still alive")
          path => fail("unexpected path: \{path}")
        }
      })
    }
    let client1 = @http.ClientConnection("http://127.0.0.1:\{port}")
    let resp1 = client1..request(Connect, "/passthrough").end_request()
    inspect(resp1.code, content="200")
    client1.enter_passthrough_mode()
    client1.write(b"ping")
    inspect(@utf8.decode(client1.read_exactly(4)), content="ping")
    client1.close()
    passthrough_done.get()

    let client2 = @http.ClientConnection("http://127.0.0.1:\{port}")
    defer client2.close()
    let resp2 = client2
      ..request(Connect, "/passthrough-immediate")
      .end_request()
    inspect(resp2.code, content="200")
    client2.enter_passthrough_mode()
    inspect(client2.read_all(), content="b\"\"")

    let (resp3, body3) = @http.get("http://127.0.0.1:\{port}/after")
    inspect(resp3.code, content="200")
    inspect(body3.text(), content="still alive")
  }
  json_inspect(log, content=[
    "passthrough handler returned without close", "passthrough-immediate handler returned without close",
  ])
}
