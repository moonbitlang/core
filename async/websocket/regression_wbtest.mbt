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
async test "ping lost-wakeup race when PONG arrives before transport write returns" {
  @async.with_task_group() <| group => {
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    transport.on_write = frame => {
      if (frame[0] & 0x0f) == b'\x09' {
        assert_false(ws.pings.is_empty())
        let len = (frame[1] & 0x7f).to_int()
        let payload = frame[2:2 + len]
        let pong = FixedArray::make(6 + len, b'\x00')
        pong[0] = 0x8a
        pong[1] = 0x80 | len.to_byte()
        pong.blit_from_bytes(6, payload.to_owned(), 0, len)
        transport.push_in(pong.unsafe_reinterpret_as_bytes())
        // Wait until the reader processes the PONG frame BEFORE `transport.write` returns.
        while !ws.pings.is_empty() {
          @async.pause()
        }
        assert_true(ws.pings.is_empty())
      }
    }
    group.spawn_bg(no_wait=true) <| () => {
      ignore(ws.recv()) catch {
        _ => ()
      }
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
    let transport = MockTransport::new()
    let ws = Conn::new(transport, 4096, mask=None)
    defer ws.close()
    ws.write_lock.acquire()
    let ping_err = group.spawn(() => {
      @test.expect_error_async(() => ws.ping(msg=b"blocked"))
    })
    // Ensure ping task enters write_lock.acquire() before closing.
    @async.pause()
    let closer = group.spawn(() => ws.send_close(code=GoingAway, reason="bye"))
    ws.write_lock.release()
    closer.wait()
    @debug.debug_inspect(
      ping_err.wait(),
      content=(
        #|ConnectionClosed(GoingAway, Some("bye"))
      ),
    )
    assert_true(ws.pings.is_empty())
    // Only the Close frame was written; no PING leaked.
    @test.assert_eq(transport.written.length(), 1)
    @test.assert_eq(transport.written[0][0], b'\x88')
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
