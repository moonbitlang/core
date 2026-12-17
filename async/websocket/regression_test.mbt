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
async test "post-close data-frame writers fail without emitting frames after Close" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let seen_opcodes = []
    let server_task = group.spawn(() => {
      defer server.close()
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
    server_task.wait()
    json_inspect(seen_opcodes, content=[8])
  }
}

///|
async test "Conn::close on fresh connection guards writers against ConnectionClosed" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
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
    let seen_opcodes = []
    let close_seen = @async.Queue(kind=Unbounded)
    let server_task = group.spawn(() => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let req = conn.read_request()
      let ws = @websocket.from_http_server(req, conn)
      defer ws.close()
      // Send a 2-byte masked server frame header so client `ws.recv()` rejects
      // the mask bit immediately with 0 unread bytes left in the TCP receive
      // buffer (avoiding a TCP RST on Windows loopback when closing).
      conn.write([0x81, 0x80])
      for ;; {
        let res = Some(read_raw_client_frame(conn)) catch { _ => None }
        match res {
          Some((_, op, _)) => {
            let op = op.to_int()
            seen_opcodes.push(op)
            if op == 8 {
              close_seen.put(())
            }
          }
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
    @async.with_timeout(2000, () => close_seen.get())
    ws.close()
    server_task.wait()
    // Any data frames must precede Close (8), and zero frames may follow Close (8).
    let close_idx = seen_opcodes.search(8)
    assert_true(close_idx is Some(_))
    guard close_idx is Some(idx) else { panic() }
    assert_eq(idx, seen_opcodes.length() - 1)
  }
}
