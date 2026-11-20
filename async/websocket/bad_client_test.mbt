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
async test "bad client" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let server_result_queue = @async.Queue(kind=Unbounded)
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        let result = @test.expect_error_async <| () => {
          let result = ws.recv().text.read_all()
          ws.send_text(result)
          result
        }
        server_result_queue.put(result)
        // delay closing of the TCP connection,
        // so that the client has enough time to react to the CLOSE frame
        @async.sleep(50)
      })
    }
    async fn test_bad_frames(frames : Array[Bytes]) {
      let http_client = @http.ClientConnection("http://127.0.0.1:\{port}")
      defer http_client.close()
      let ws_client = @websocket.from_http_client(http_client, "/")
      defer ws_client.close()
      @async.with_task_group() <| group => {
        group.spawn_bg() <| () => {
          for frame in frames {
            http_client.write(frame)
          }
        }
        ignore(ws_client.recv().text.read_all())
      }
    }

    async fn test_bad_frame(frame) {
      test_bad_frames([frame])
    }

    // non-zero reserved bits
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0xc1, 0x00])),
      content=(
        #|ConnectionClosed(MissingExtension, Some("Reserved bits are not zero"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Reserved bits are not zero")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0xa1, 0x00])),
      content=(
        #|ConnectionClosed(MissingExtension, Some("Reserved bits are not zero"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Reserved bits are not zero")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x91, 0x00])),
      content=(
        #|ConnectionClosed(MissingExtension, Some("Reserved bits are not zero"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Reserved bits are not zero")
      ),
    )

    // Invalid Close codes and malformed payloads must not be echoed.
    let invalid_close : Array[(Bytes, String)] = [
      ([0x88, 0x82, 0, 0, 0, 0, 0x03, 0xed], "Invalid close code 1005"),
      ([0x88, 0x82, 0, 0, 0, 0, 0x03, 0xee], "Invalid close code 1006"),
      ([0x88, 0x82, 0, 0, 0, 0, 0x03, 0xf7], "Invalid close code 1015"),
      ([0x88, 0x82, 0, 0, 0, 0, 0x03, 0xe7], "Invalid close code 999"),
      ([0x88, 0x81, 0, 0, 0, 0, 0x03], "Close frame payload of length 1"),
    ]
    for pair in invalid_close {
      let (frame, expected_reason) = pair
      let reply = @test.expect_error_async(() => test_bad_frame(frame))
      guard reply is @websocket.ConnectionClosed(ProtocolError, Some(reason)) else {
        fail(@debug.to_string(reply))
      }
      assert_eq(reason, expected_reason)
      let err = server_result_queue.get()
      guard err is @websocket.ProtocolError(reason) else {
        fail(@debug.to_string(err))
      }
      assert_eq(reason, expected_reason)
    }

    // invalid OP code
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x8b, 0x00])),
      content=(
        #|ConnectionClosed(ProtocolError, Some("Invalid OP code 11"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x8f, 0x00])),
      content=(
        #|ConnectionClosed(ProtocolError, Some("Invalid OP code 15"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Invalid OP code 15")
      ),
    )

    // A server requires a mask on incoming client frames.
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x81, 0x02, b'a', b'b'])),
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("Frames from a client must be masked"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content="ProtocolError(\"Frames from a client must be masked\")",
    )

    // invalid fragmentation

    // CONTINUATION frame outside a message
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x80, 0x80, 0, 0, 0, 0])),
      content=(
        #|ConnectionClosed(ProtocolError, Some("Unexpected continuation frame"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Unexpected continuation frame")
      ),
    )

    // new message inside a fragmented one
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frames([[0x01, 0x80, 0, 0, 0, 0], [0x81, 0x80, 0, 0, 0, 0]])
      },
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("New message within a fragmented message"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|TransportError(
        #|  ProtocolError("New message within a fragmented message"),
        #|  context="@websocket.Conn",
        #|)
      ),
    )

    // new fragmented message inside another fragmented one
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frames([[0x01, 0x80, 0, 0, 0, 0], [0x01, 0x80, 0, 0, 0, 0]])
      },
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("New message within a fragmented message"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|TransportError(
        #|  ProtocolError("New message within a fragmented message"),
        #|  context="@websocket.Conn",
        #|)
      ),
    )

    // non-FIN control packets
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x08, 0x00])),
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("Control frames must not be fragmented"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frames must not be fragmented")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x09, 0x00])),
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("Control frames must not be fragmented"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frames must not be fragmented")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => test_bad_frame([0x0a, 0x00])),
      content=(
        #|ConnectionClosed(
        #|  ProtocolError,
        #|  Some("Control frames must not be fragmented"),
        #|)
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frames must not be fragmented")
      ),
    )
    fn u16_to_bytes(len : UInt16) -> Bytes {
      let result = FixedArray::make(2, b'\x00')
      result.unsafe_write_uint16_be(0, len)
      result.unsafe_reinterpret_as_bytes()
    }

    // too-long control packets
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frame([0x88, 126, ..u16_to_bytes(128)])
      },
      content=(
        #|ConnectionClosed(MessageTooBig, Some("Control frame too long"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frame too long")
      ),
    )
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frame([0x89, 126, ..u16_to_bytes(128)])
      },
      content=(
        #|ConnectionClosed(MessageTooBig, Some("Control frame too long"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frame too long")
      ),
    )
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frame([0x8a, 126, ..u16_to_bytes(128)])
      },
      content=(
        #|ConnectionClosed(MessageTooBig, Some("Control frame too long"))
      ),
    )
    debug_inspect(
      server_result_queue.get(),
      content=(
        #|ProtocolError("Control frame too long")
      ),
    )

    // invalid frame length
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frame([0x81, 126, ..u16_to_bytes(125)])
      },
      content=(
        #|ConnectionClosed(ProtocolError, Some("Invalid payload length format"))
      ),
    )
    debug_inspect(
      @test.expect_error_async <| () => {
        test_bad_frame([
          0x81, 127, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        ])
      },
      content=(
        #|ConnectionClosed(ProtocolError, Some("Invalid payload length format"))
      ),
    )
  }
}

///|
async test "client rejects masked server frames" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let peer = group.spawn() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let ws = @websocket.from_http_server(conn.read_request(), conn)
      defer ws.close()
      // A masked text frame "ab" (all-zero mask).
      conn.write([0x81, 0x82, 0, 0, 0, 0, b'a', b'b'])
      debug_inspect(
        @test.expect_error_async(() => ws.recv()),
        content=(
          #|ConnectionClosed(
          #|  ProtocolError,
          #|  Some("Frames from a server must not be masked"),
          #|)
        ),
      )
    }
    let client = @websocket.connect("ws://127.0.0.1:\{port}")
    defer client.close()
    debug_inspect(
      @test.expect_error_async(() => client.recv().read_all()),
      content=(
        #|ProtocolError("Frames from a server must not be masked")
      ),
    )
    peer.wait()
  }
}
