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
async test "ping auto-reply" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      inspect(ws.recv().text.read_all(), content="1234")
    }
    let http_client = @http.ClientConnection("http://127.0.0.1:\{port}")
    let ws_client = @websocket.from_http_client(http_client, "/")
    defer ws_client.close()
    // client frames must be masked; an all-zero mask leaves the payload as is
    let ping_frame : Bytes = [0x89, 0x84, 0, 0, 0, 0, ..b"abcd"]
    http_client.write(ping_frame)
    json_inspect(http_client.read_exactly(2).to_array(), content=[0x8a, 0x04])
    inspect(@utf8.decode(http_client.read_exactly(4)), content="abcd")
    ws_client.send_text("1234")
  }
}

///|
async test "pong ignored" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("1234")
    }
    let http_client = @http.ClientConnection("http://127.0.0.1:\{port}")
    let ws_client = @websocket.from_http_client(http_client, "/")
    defer ws_client.close()
    // client frames must be masked; an all-zero mask leaves the payload as is
    let ping_frame : Bytes = [0x89, 0x84, 0, 0, 0, 0, ..b"abcd"]
    http_client.write(ping_frame)
    ws_client.send_text("1234")
    inspect(ws_client.recv().text.read_all(), content="1234")
  }
}

///|
async test "ping auto-reply race-with-write" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    // used for synchronization
    let queue1 = @async.Queue(kind=Unbounded)
    let queue2 = @async.Queue(kind=Unbounded)
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      @async.with_task_group() <| group => {
        // currently, auto-reply is only triggered when the user is actually reading.
        group.spawn_bg(no_wait=true, () => ignore(ws.recv().drop_all()))
        ws.start_message(Text)
        ws.write(b"1234")
        queue1.put(())
        queue2.get()
        ws.end_message()
      }
    }
    let http_client = @http.ClientConnection("http://127.0.0.1:\{port}")
    let ws_client = @websocket.from_http_client(http_client, "/")
    defer ws_client.close()
    queue1.get()
    // client frames must be masked; an all-zero mask leaves the payload as is
    let ping_frame : Bytes = [0x89, 0x84, 0, 0, 0, 0, ..b"abcd"]
    // the "1234" message from the server is already buffered at this stage.
    // However, the pong message will interrupt it.
    http_client.write(ping_frame)
    @async.sleep(200)
    queue2.put(())
    // The `PONG` reply should come first
    json_inspect(http_client.read_exactly(2).to_array(), content=[0x8a, 0x04])
    inspect(@utf8.decode(http_client.read_exactly(4)), content="abcd")
    json_inspect(http_client.read_exactly(2).to_array(), content=[0x81, 0x04])
    inspect(@utf8.decode(http_client.read_exactly(4)), content="1234")
  }
}

///|
async test "close test" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    // used for synchronization
    let queue1 = @async.Queue(kind=Unbounded)
    let queue2 = @async.Queue(kind=Unbounded)
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      @async.with_task_group() <| group => {
        // currently, auto-reply is only triggered when the user is actually reading.
        group.spawn_bg() <| () => {
          debug_inspect(
            @test.expect_error_async(() => ws.recv().text.read_all()),
            content=(
              #|ConnectionClosed(Normal, Some("abcd"))
            ),
          )
        }
        ws.start_message(Text)
        ws.write(b"1234")
        queue1.put(())
        queue2.get()
        ws.end_message()
      }
    }
    let http_client = @http.ClientConnection("http://127.0.0.1:\{port}")
    let ws_client = @websocket.from_http_client(http_client, "/")
    defer ws_client.close()
    queue1.get()
    // the "1234" message from the server is already buffered at this stage.
    // However, the close message will interrupt it.
    ws_client.send_close(code=Normal, reason="abcd")
    @async.sleep(200)
    queue2.put(())
    // The `close` reply should come first
    json_inspect(http_client.read_exactly(2).to_array(), content=[0x88, 6])
    guard! http_client.read_exactly(2) is [u16be(code)]
    inspect(code, content="1000")
    inspect(@utf8.decode(http_client.read_exactly(4)), content="abcd")
  }
}

///|
async test "send ping" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("abcd")
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        ws.ping()
        ws.send_text("1234")
      }
      inspect(ws.recv().text.read_all(), content="abcd")
    }
  }
}

///|
async test "ping inside message" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("abcd")
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        ws..start_message(Text)..ping()..write(b"1234").end_message()
      }
      inspect(ws.recv().text.read_all(), content="abcd")
    }
  }
}

///|
async test "multiple ping" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let cond = @async.Cond()
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      cond.wait()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("abcd")
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        @async.with_task_group() <| inner => {
          inner.spawn_bg(() => ws.ping())
          inner.spawn_bg(() => ws.ping())
          @async.sleep(200)
          cond.signal()
        }
        ws.send_text("1234")
      }
      inspect(ws.recv().text.read_all(), content="abcd")
    }
  }
}

///|
async test "ping cancelled" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let cond = @async.Cond()
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      cond.wait()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("abcd")
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        inspect(ws.recv().text.read_all(), content="abcd")
      }
      debug_inspect(
        @async.with_timeout_opt(200, () => ws.ping(msg=b"1")),
        content="None",
      )
      cond.signal()
      ws.ping(msg=b"1")
      ws.send_text("1234")
    }
  }
}

///|
async test "duplicated ping" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let cond = @async.Cond()
    group.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let request = conn.read_request()
      let ws = @websocket.from_http_server(request, conn)
      defer ws.close()
      cond.wait()
      inspect(ws.recv().text.read_all(), content="1234")
      ws.send_text("abcd")
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        @async.with_task_group() <| inner => {
          inner.spawn_bg(() => ws.ping(msg=b"1"))
          inner.spawn_bg() <| () => {
            defer cond.signal()
            debug_inspect(
              @test.expect_error_async(() => ws.ping(msg=b"1")),
              content=(
                #|Failure("A PING request with the same payload is already pending")
              ),
            )
          }
        }
        ws.send_text("1234")
      }
      inspect(ws.recv().text.read_all(), content="abcd")
    }
  }
}

///|
async test "invalid send_close leaves the connection usable" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    group.spawn_bg() <| () => {
      let (http, _) = server.accept()
      defer http.close()
      let ws = @websocket.from_http_server(http.read_request(), http)
      defer ws.close()
      ws.send_text(ws.recv().text.read_all())
    }
    let client = @websocket.connect("ws://127.0.0.1:\{server.addr.port}")
    defer client.close()
    let codes : Array[@websocket.CloseCode] = [
      Abnormal,
      Other(1005),
      Other(1015),
      Other(999),
      Other(2000),
      Other(5000),
    ]
    for code in codes {
      assert_true(
        @test.expect_error_async(() => client.send_close(code~)) is Failure(_),
      )
    }
    let reason = "é".repeat(62) // 124 UTF-8 bytes
    assert_true(
      @test.expect_error_async(() => client.send_close(reason~)) is Failure(_),
    )
    client.send_text("still open")
    inspect(client.recv().text.read_all(), content="still open")
  }
}
