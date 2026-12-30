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
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    ws.start_message(Text)
    // Fill write_buf completely so next write/flush tries to flush.
    ws.write(Bytes::make(4096 - MAX_HEADER_SIZE, b'z'))
    ws.write_lock.acquire()
    let flusher = group.spawn(() => {
      @test.expect_error_async(() => ws.write(b"overflow"))
    })
    // Ensure flusher enters Conn::flush() and blocks on write_lock while ws.closed is None.
    @async.pause()
    assert_true(ws.closed is None)
    let closer = group.spawn(() => ws.send_close(code=Normal, reason="closing"))
    // Ensure closer sets ws.closed and queues behind flusher on write_lock before releasing.
    @async.pause()
    assert_true(ws.closed is Some(_))
    ws.write_lock.release()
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
