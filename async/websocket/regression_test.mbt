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
async fn read_raw_client_frame(
  conn : @http.ServerConnection,
) -> (Bool, Byte, Bytes) {
  guard! conn.read_exactly(2)
    is [u1be(fin), u3be(_), u4be(opcode), u1be(masked), u7be(len)]
  let payload_len = if len == 126 {
    guard! conn.read_exactly(2) is [u16be(n)]
    n.reinterpret_as_int()
  } else if len == 127 {
    guard! conn.read_exactly(8) is [u64be(n)]
    n.reinterpret_as_int64().to_int()
  } else {
    len.reinterpret_as_int()
  }
  let mask = if masked != 0 { Some(conn.read_exactly(4)) } else { None }
  let payload = FixedArray::from_array(
    conn.read_exactly(payload_len).to_array(),
  )
  if mask is Some(mask) {
    for i in 0..<payload_len {
      payload[i] = payload[i] ^ mask[i % 4]
    }
  }
  (fin != 0, opcode.to_byte(), payload.unsafe_reinterpret_as_bytes())
}

///|
async test "ping woken on close and send_close" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let release_server = @async.Queue(kind=Unbounded)
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        // Do not call ws.recv() here so server never auto-replies PONG.
        release_server.get()
      })
    }

    // 1. Conn::close wakes concurrent ws.ping()
    let ws1 = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws1.close()
    @async.with_timeout(2000) <| () => {
      @async.with_task_group() <| inner => {
        inner.spawn_bg(no_wait=true) <| () => {
          for ;; {
            let _ = ws1.recv() catch { _ => break }
          }
        }
        let ping_task = inner.spawn(() => {
          @test.expect_error_async(() => ws1.ping(msg=b"close-me"))
        })
        @async.sleep(50)
        ws1.close()
        debug_inspect(
          ping_task.wait(),
          content=(
            #|ConnectionClosed(Normal, None)
          ),
        )
      }
    }
    release_server.put(())

    // 2. Conn::send_close wakes concurrent ws.ping()
    let ws2 = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws2.close()
    @async.with_timeout(2000) <| () => {
      @async.with_task_group() <| inner => {
        inner.spawn_bg(no_wait=true) <| () => {
          for ;; {
            let _ = ws2.recv() catch { _ => break }
          }
        }
        let ping_task = inner.spawn(() => {
          @test.expect_error_async(() => ws2.ping(msg=b"send-close"))
        })
        @async.sleep(50)
        ws2.send_close(code=GoingAway, reason="bye")
        debug_inspect(
          ping_task.wait(),
          content=(
            #|ConnectionClosed(GoingAway, Some("bye"))
          ),
        )
      }
    }
    release_server.put(())
  }
}

///|
async test "ping woken on peer handle_close and protocol_error" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let mode_queue = @async.Queue(kind=Unbounded)
    let client_done = @async.Queue(kind=Unbounded)
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        let mode : String = mode_queue.get()
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        if mode == "close" {
          @async.sleep(50)
          ws.send_close(code=GoingAway, reason="peer bye")
          client_done.get()
        } else {
          @async.sleep(50)
          // Invalid masked server frame triggers client protocol_error()
          conn.write([0x81, 0x82, 0, 0, 0, 0, b'a', b'b'])
          client_done.get()
        }
      })
    }

    // 1. Peer sends Close while recv loop handles ConnectionClosed and breaks
    mode_queue.put("close")
    let ws1 = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws1.close()
    @async.with_timeout(2000) <| () => {
      @async.with_task_group() <| inner => {
        inner.spawn_bg() <| () => {
          for ;; {
            let _ = ws1.recv() catch {
              @websocket.ConnectionClosed(_) => break
              err => raise err
            }
          }
        }
        debug_inspect(
          @test.expect_error_async(() => ws1.ping(msg=b"peer-close")),
          content=(
            #|ConnectionClosed(GoingAway, Some("peer bye"))
          ),
        )
      }
    }
    client_done.put(())

    // 2. Peer triggers protocol_error while recv loop catches error and breaks
    mode_queue.put("proto")
    let ws2 = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws2.close()
    @async.with_timeout(2000) <| () => {
      @async.with_task_group() <| inner => {
        inner.spawn_bg() <| () => {
          for ;; {
            let _ = ws2.recv() catch {
              @websocket.ProtocolError(_) => break
              err => raise err
            }
          }
        }
        debug_inspect(
          @test.expect_error_async(() => ws2.ping(msg=b"proto-err")),
          content=(
            #|ProtocolError("Frames from a server must not be masked")
          ),
        )
      }
    }
    client_done.put(())
  }
}

///|
async test "duplicate ping rejected without leaking extra PING frame on wire" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let release_pong = @async.Queue(kind=Unbounded)
    let seen_opcodes = []
    let server_task = group.spawn(() => {
      let conn = server.accept()
      defer conn.close()
      let req = conn.read_request()
      let ws = @websocket.from_http_server(req, conn)
      defer ws.close()
      let (fin, op, payload) = read_raw_client_frame(conn)
      assert_true(fin)
      seen_opcodes.push(op)
      assert_eq(payload, b"same")
      release_pong.get()
      // Send unmasked server PONG frame
      let pong = FixedArray::make(2 + payload.length(), b'\x00')
      pong[0] = 0x8a
      pong[1] = payload.length().to_byte()
      pong.blit_from_bytes(2, payload, 0, payload.length())
      conn.write(pong.unsafe_reinterpret_as_bytes())
      // Next frame from client should be Close (not a duplicate PING)
      let (_, close_op, _) = read_raw_client_frame(conn)
      seen_opcodes.push(close_op)
    })
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| inner => {
      inner.spawn_bg(no_wait=true) <| () => {
        for ;; {
          let _ = ws.recv() catch { _ => break }
        }
      }
      let p1 = inner.spawn(() => ws.ping(msg=b"same"))
      @async.sleep(50)
      debug_inspect(
        @test.expect_error_async(() => ws.ping(msg=b"same")),
        content=(
          #|Failure("A PING request with the same payload is already pending")
        ),
      )
      release_pong.put(())
      p1.wait()
      ws.send_close()
    }
    server_task.wait()
    json_inspect(seen_opcodes.map(b => b.to_int()), content=[9, 8])
  }
}

///|
async test "post-close data-frame writers fail without emitting frames after Close" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let seen_opcodes = []
    let server_task = group.spawn(() => {
      let conn = server.accept()
      defer conn.close()
      let req = conn.read_request()
      let ws = @websocket.from_http_server(req, conn)
      defer ws.close()
      for ;; {
        let res = Some(read_raw_client_frame(conn)) catch { _ => None }
        match res {
          Some((_, op, _)) => seen_opcodes.push(op.to_int())
          None => break
        }
      }
    })
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    ws.send_close(code=Normal, reason="done")
    debug_inspect(
      @test.expect_error_async(() => ws.send_text("after-close")),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.send_binary(b"after-close")),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.flush_partial_data()),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    ws.start_message(Text)
    debug_inspect(
      @test.expect_error_async(() => ws.write(b"abc")),
      content=(
        #|TransportError(
        #|  ConnectionClosed(Normal, Some("done")),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.end_message()),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    ws.close()
    // Also verify post-Conn::close() calls raise ConnectionClosed instead of panicking
    debug_inspect(
      @test.expect_error_async(() => ws.send_text("after-conn-close")),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.ping(msg=b"after-close")),
      content=(
        #|ConnectionClosed(Normal, Some("done"))
      ),
    )
    server_task.wait()
    json_inspect(seen_opcodes, content=[8])
  }
}

///|
async test "Conn::close on fresh connection guards writers against ConnectionClosed" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        ignore(@test.expect_error_async(() => ws.recv()))
      })
    }
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    ws.close()
    debug_inspect(
      @test.expect_error_async(() => ws.send_text("closed")),
      content=(
        #|ConnectionClosed(Normal, None)
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.send_binary(b"closed")),
      content=(
        #|ConnectionClosed(Normal, None)
      ),
    )
    ws.start_message(Binary)
    debug_inspect(
      @test.expect_error_async(() => ws.write(b"x")),
      content=(
        #|TransportError(
        #|  ConnectionClosed(Normal, None),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => ws.end_message()),
      content=(
        #|ConnectionClosed(Normal, None)
      ),
    )
  }
}

///|
async test "concurrent writer vs protocol_error over TCP emits no frames after Close" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let seen_opcodes = []
    let server_task = group.spawn(() => {
      let conn = server.accept()
      defer conn.close()
      let req = conn.read_request()
      let ws = @websocket.from_http_server(req, conn)
      defer ws.close()
      // Send a masked server frame to trigger client protocol_error()
      conn.write([0x81, 0x82, 0, 0, 0, 0, b'a', b'b'])
      for ;; {
        let res = Some(read_raw_client_frame(conn)) catch { _ => None }
        match res {
          Some((_, op, _)) => seen_opcodes.push(op.to_int())
          None => break
        }
      }
    })
    let ws = @websocket.connect("ws://127.0.0.1:\{port}")
    defer ws.close()
    @async.with_task_group() <| inner => {
      inner.spawn_bg() <| () => {
        debug_inspect(
          @test.expect_error_async(() => ws.recv()),
          content=(
            #|ProtocolError("Frames from a server must not be masked")
          ),
        )
      }
      ws.start_message(Text)
      let writer_err = @test.expect_error_async(() => {
        for _ in 0..<20 {
          ws.write(Bytes::make(2000, b'a'))
          @async.sleep(10)
        }
        ws.end_message()
      })
      let is_proto_err = match writer_err {
        @websocket.WebSocketError::ProtocolError(_) => true
        @io.WriterError::TransportError(
          @websocket.WebSocketError::ProtocolError(_),
          ..
        ) => true
        _ => false
      }
      assert_true(is_proto_err)
    }
    ws.close()
    server_task.wait()
    // Any data frames must precede Close (8), and zero frames may follow Close (8).
    let close_idx = seen_opcodes.search(8)
    assert_true(close_idx is Some(_))
    guard close_idx is Some(idx) else { panic() }
    assert_eq(idx, seen_opcodes.length() - 1)
  }
}

///|
async test "Conn::connect query-without-slash and invalid URL errors" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    defer server.close()
    let paths = []
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        paths.push(req.path)
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        let msg = ws.recv()
        ws.send_text(msg.text.read_all())
      })
    }

    let ws1 = @websocket.connect("ws://127.0.0.1:\{port}?token=abc")
    defer ws1.close()
    ws1.send_text("hello1")
    inspect(ws1.recv().text.read_all(), content="hello1")
    ws1.send_close()

    let ws2 = @websocket.connect("ws://127.0.0.1:\{port}?next=/chat")
    defer ws2.close()
    ws2.send_text("hello2")
    inspect(ws2.recv().text.read_all(), content="hello2")
    ws2.send_close()

    json_inspect(paths, content=["/?token=abc", "/?next=/chat"])

    debug_inspect(
      @test.expect_error_async(() => @websocket.connect("127.0.0.1:\{port}/ws")),
      content=(
        #|InvalidHandshake("Invalid URL: missing protocol")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => {
        @websocket.connect("http://127.0.0.1:\{port}/ws")
      }),
      content=(
        #|InvalidHandshake("Invalid protocol: http")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => @websocket.connect("ws:///ws")),
      content=(
        #|InvalidHandshake("Invalid URL: missing host")
      ),
    )
  }
}
