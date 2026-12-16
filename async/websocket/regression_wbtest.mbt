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
priv struct MockTransport {
  in_buf : Array[Byte]
  mut in_pos : Int32
  mut in_closed : Bool
  in_cond : @async.Cond
  reader_ctrl : @io.BinaryReaderController
  writer_ctrl : @io.BinaryWriterController
  written : Array[Bytes]
  mut on_write : async (Bytes) -> Unit
}

///|
fn MockTransport::new(
  on_write~ : async (Bytes) -> Unit = _ => (),
) -> MockTransport {
  {
    in_buf: [],
    in_pos: 0,
    in_closed: false,
    in_cond: Cond(),
    reader_ctrl: BinaryReaderController(),
    writer_ctrl: BinaryWriterController(),
    written: [],
    on_write,
  }
}

///|
fn MockTransport::push_in(self : MockTransport, data : Bytes) -> Unit {
  for b in data {
    self.in_buf.push(b)
  }
  self.in_cond.broadcast()
}

///|
impl Transport for MockTransport with fn close(self) {
  self.in_closed = true
  self.in_cond.broadcast()
}

///|
impl @io.BinaryReader for MockTransport

///|
impl @io.BinaryReaderImpl for MockTransport with fn name(_self) {
  "MockTransport"
}

///|
impl @io.BinaryReaderImpl for MockTransport with fn get_controller(self) {
  self.reader_ctrl
}

///|
impl @io.BinaryReaderImpl for MockTransport with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  while self.in_pos >= self.in_buf.length() {
    if self.in_closed {
      return 0
    }
    self.in_cond.wait()
  }
  let avail = self.in_buf.length() - self.in_pos
  let n = @cmp.minimum(avail, max_len)
  for i in 0..<n {
    buf[offset + i] = self.in_buf[self.in_pos + i]
  }
  self.in_pos += n
  n
}

///|
impl @io.BinaryWriter for MockTransport

///|
impl @io.BinaryWriterImpl for MockTransport with fn name(_self) {
  "MockTransport"
}

///|
impl @io.BinaryWriterImpl for MockTransport with fn get_controller(self) {
  self.writer_ctrl
}

///|
impl @io.BinaryWriterImpl for MockTransport with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  let chunk = buf[offset:offset + len].to_owned()
  self.written.push(chunk)
  (self.on_write)(chunk)
  len
}

///|
impl @io.BinaryWriterImpl for MockTransport with fn flush_partial_data(_self) {
  ()
}

///|
test "resolve_ws_url" {
  fn resolve_owned(url : StringView) -> (String, String, String) raise {
    let (proto, host, path) = resolve_ws_url(url)
    (proto, host.to_owned(), path)
  }

  @debug.debug_inspect(
    resolve_owned("ws://example.com"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat"),
    content=(
      #|("http", "example.com", "/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat?token=abc"),
    content=(
      #|("http", "example.com", "/chat?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?token=abc"),
    content=(
      #|("http", "example.com", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?next=/chat"),
    content=(
      #|("http", "example.com", "/?next=/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("wss://127.0.0.1:8080?next=/chat"),
    content=(
      #|("https", "127.0.0.1:8080", "/?next=/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://[::1]:8080?token=abc"),
    content=(
      #|("http", "[::1]:8080", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com#frag"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?token=abc#frag"),
    content=(
      #|("http", "example.com", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat#frag"),
    content=(
      #|("http", "example.com", "/chat")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("example.com/chat")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("example.com?next=ws://other")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("://example.com")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("http://example.com")),
    content=(
      #|InvalidHandshake("Invalid protocol: http")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws://")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws:///chat")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws://?token=abc")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
}

///|
async test "ping lost-wakeup race when PONG arrives before transport write returns" {
  @async.with_task_group() <| group => {
    let pong_handled = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x09' {
        let len = (frame[1] & 0x7f).to_int()
        let payload = frame[2:2 + len]
        let pong = FixedArray::make(6 + len, b'\x00')
        pong[0] = 0x8a
        pong[1] = 0x80 | len.to_byte()
        pong.blit_from_bytes(6, payload.to_owned(), 0, len)
        transport.push_in(pong.unsafe_reinterpret_as_bytes())
        // Wait until the reader processes the PONG frame BEFORE `transport.write` returns.
        pong_handled.get()
      }
    }
    group.spawn_bg(no_wait=true) <| () => {
      ignore(ws.recv()) catch {
        _ => ()
      }
    }
    group.spawn_bg(no_wait=true) <| () => {
      while !ws.pings.is_empty() {
        @async.pause()
      }
      pong_handled.put(())
    }
    @async.with_timeout(2000, () => ws.ping(msg=b"race"))
    assert_true(ws.pings.is_empty())
  }
}

///|
async test "duplicate ping rejected before wire write while first ping awaits write" {
  @async.with_task_group() <| group => {
    let write_started = @async.Queue(kind=Unbounded)
    let release_write = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x09' {
        write_started.put(())
        release_write.get()
      }
    }
    group.spawn_bg(no_wait=true) <| () => {
      ignore(ws.recv()) catch {
        _ => ()
      }
    }
    let first_ping = group.spawn(() => ws.ping(msg=b"dup"))
    write_started.get()
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.ping(msg=b"dup")),
      content=(
        #|Failure("A PING request with the same payload is already pending")
      ),
    )
    @test.assert_eq(transport.written.length(), 1)
    transport.push_in([0x8a, 0x83, 0, 0, 0, 0, ..b"dup"])
    release_write.put(())
    first_ping.wait()
    @test.assert_eq(transport.written.length(), 1)
    assert_true(ws.pings.is_empty())
  }
}

///|
async test "ping aborted when connection closes while awaiting write_lock" {
  @async.with_task_group() <| group => {
    let flush_started = @async.Queue(kind=Unbounded)
    let release_flush = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x01' {
        flush_started.put(())
        release_flush.get()
      }
    }
    ws.start_message(Text)
    let writer = group.spawn(() => {
      @test.expect_error_async(() => ws.write(Bytes::make(5000, b'a')))
    })
    flush_started.get()
    let ping_err = group.spawn(() => {
      @test.expect_error_async(() => ws.ping(msg=b"blocked"))
    })
    // Ensure ping task enters write_lock.acquire() before closing.
    @async.pause()
    let closer = group.spawn(() => ws.send_close(code=GoingAway, reason="bye"))
    release_flush.put(())
    closer.wait()
    @debug.debug_inspect(
      ping_err.wait(),
      content=(
        #|ConnectionClosed(GoingAway, Some("bye"))
      ),
    )
    @debug.debug_inspect(
      writer.wait(),
      content=(
        #|TransportError(
        #|  ConnectionClosed(GoingAway, Some("bye")),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    assert_true(ws.pings.is_empty())
    // Only the initial Text frame and Close frame were written; no PING leaked.
    @test.assert_eq(transport.written.length(), 2)
    @test.assert_eq(transport.written[0][0] & 0x0f, b'\x01')
    @test.assert_eq(transport.written[1][0], b'\x88')
  }
}

///|
#derive(@debug.Debug)
priv suberror SimulatedWriteError

///|
async test "ping write failure removes pending entry so retry succeeds" {
  @async.with_task_group() <| group => {
    let mut should_fail = true
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if should_fail {
        raise SimulatedWriteError
      }
      if (frame[0] & 0x0f) == b'\x09' {
        let len = (frame[1] & 0x7f).to_int()
        let pong = FixedArray::make(6 + len, b'\x00')
        pong[0] = 0x8a
        pong[1] = 0x80 | len.to_byte()
        pong.blit_from_bytes(6, frame[2:2 + len].to_owned(), 0, len)
        transport.push_in(pong.unsafe_reinterpret_as_bytes())
      }
    }
    group.spawn_bg(no_wait=true) <| () => {
      ignore(ws.recv()) catch {
        _ => ()
      }
    }
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.ping(msg=b"retry")),
      content=(
        #|TransportError(SimulatedWriteError, context="MockTransport")
      ),
    )
    assert_true(ws.pings.is_empty())
    should_fail = false
    ws.ping(msg=b"retry")
    assert_true(ws.pings.is_empty())
  }
}

///|
async test "ping cancelled or closed during transport write cleans up and does not hang" {
  @async.with_task_group() <| group => {
    let write_started = @async.Queue(kind=Unbounded)
    let release_write = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x09' {
        write_started.put(())
        release_write.get()
      }
    }
    // 1. Timeout cancellation during transport.write removes ping entry
    @debug.debug_inspect(
      @async.with_timeout_opt(20, () => ws.ping(msg=b"cancel-write")),
      content="None",
    )
    assert_true(ws.pings.is_empty())
    // Drain stale token from write_started/release_write
    ignore(write_started.try_get())

    // 2. Connection closed while transport.write is in flight aborts ping without suspending
    let ping_err = group.spawn(() => {
      @test.expect_error_async(() => ws.ping(msg=b"close-in-write"))
    })
    write_started.get()
    ws.close()
    release_write.put(())
    @debug.debug_inspect(
      @async.with_timeout(2000, () => ping_err.wait()),
      content=(
        #|ConnectionClosed(Normal, None)
      ),
    )
    assert_true(ws.pings.is_empty())
  }
}

///|
async test "concurrent writer in flush vs protocol_error avoids buffer clobber and orphaned continuation" {
  @async.with_task_group() <| group => {
    let flush_started = @async.Queue(kind=Unbounded)
    let release_flush = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x01' {
        flush_started.put(())
        release_flush.get()
      }
    }
    let reader = group.spawn(() => @test.expect_error_async(() => ws.recv()))
    ws.start_message(Text)
    let writer = group.spawn(() => {
      @test.expect_error_async(() => ws.write(Bytes::make(5000, b'x')))
    })
    flush_started.get()
    // Trigger protocol_error while frame 1 is suspended inside transport.write.
    transport.push_in([0x8b, 0x80, 0, 0, 0, 0])
    @async.pause()
    release_flush.put(())
    @debug.debug_inspect(
      reader.wait(),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @debug.debug_inspect(
      writer.wait(),
      content=(
        #|TransportError(
        #|  ProtocolError("Invalid OP code 11"),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    // Exactly two frames written: Text (fin=false) and Close (fin=true).
    // No clobbered payload and no Continuation frame after Close.
    @test.assert_eq(transport.written.length(), 2)
    @test.assert_eq(transport.written[0][0], b'\x01')
    @test.assert_eq(transport.written[1][0], b'\x88')
    let frame1 = transport.written[0]
    let payload1 = frame1[4:]
    assert_true(payload1.iter().all(b => b == b'x'))
  }
}

///|
async test "buffered partial message is not emitted after protocol_error" {
  @async.with_task_group() <| group => {
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    ws.start_message(Text)
    ws.write(b"partial")
    let reader = group.spawn(() => @test.expect_error_async(() => ws.recv()))
    transport.push_in([0x8b, 0x80, 0, 0, 0, 0])
    @debug.debug_inspect(
      reader.wait(),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.flush_partial_data()),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.write(b"more")),
      content=(
        #|TransportError(
        #|  ProtocolError("Invalid OP code 11"),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.end_message()),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.send_text("after")),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @debug.debug_inspect(
      @test.expect_error_async(() => ws.send_binary(b"after")),
      content=(
        #|ProtocolError("Invalid OP code 11")
      ),
    )
    @test.assert_eq(transport.written.length(), 1)
    @test.assert_eq(transport.written[0][0], b'\x88')
  }
}

///|
async test "flush blocked on write_lock aborts when send_close closes connection" {
  @async.with_task_group() <| group => {
    let close_started = @async.Queue(kind=Unbounded)
    let release_close = @async.Queue(kind=Unbounded)
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    ws.start_message(Text)
    // Fill write_buf completely so next write/flush tries to flush.
    ws.write(Bytes::make(4096 - MAX_HEADER_SIZE, b'z'))
    transport.on_write = frame => {
      if frame[0] == b'\x88' {
        close_started.put(())
        release_close.get()
      }
    }
    let closer = group.spawn(() => ws.send_close(code=Normal, reason="closing"))
    close_started.get()
    let flusher = group.spawn(() => {
      @test.expect_error_async(() => ws.write(b"overflow"))
    })
    @async.pause()
    release_close.put(())
    closer.wait()
    @debug.debug_inspect(
      flusher.wait(),
      content=(
        #|TransportError(
        #|  ConnectionClosed(Normal, Some("closing")),
        #|  context="@websocket.Conn",
        #|)
      ),
    )
    @test.assert_eq(transport.written.length(), 1)
    @test.assert_eq(transport.written[0][0], b'\x88')
  }
}
