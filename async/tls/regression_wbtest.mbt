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
#derive(@debug.Debug)
priv suberror SimulatedWriteError

///|
priv struct RetainingWriter {
  inner : &@io.BinaryWriter
  recorded_to_owned : Array[Bytes]
  recorded_copies : Array[Bytes]
  mut saw_full_4096 : Bool
  ctrl : @io.BinaryWriterController
}

///|
impl @io.BinaryWriter for RetainingWriter

///|
impl @io.BinaryWriterImpl for RetainingWriter with fn name(_self) {
  "RetainingWriter"
}

///|
impl @io.BinaryWriterImpl for RetainingWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for RetainingWriter with fn flush_partial_data(self) {
  @io.BinaryWriter::flush_partial_data(self.inner)
}

///|
impl @io.BinaryWriterImpl for RetainingWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  guard buf.length() > len && offset >= WRITE_BUF_PREFIX_SIZE else {
    fail("expected non-aliasing write slice from Transport::write_buf")
  }
  if len == BUFFER_SIZE {
    self.saw_full_4096 = true
  }
  let n = @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
  self.recorded_to_owned.push(buf[offset:offset + n].to_owned())
  let copy = FixedArray::make(n, b'\x00')
  copy.blit_from_bytes(0, buf, offset, n)
  self.recorded_copies.push(copy.unsafe_reinterpret_as_bytes())
  n
}

///|
priv struct GatedWriter {
  inner : &@io.BinaryWriter
  mut arm_gate : Bool
  entered : @async.Queue[Unit]
  release : @async.Queue[Unit]
  ctrl : @io.BinaryWriterController
}

///|
impl @io.BinaryWriter for GatedWriter

///|
impl @io.BinaryWriterImpl for GatedWriter with fn name(_self) {
  "GatedWriter"
}

///|
impl @io.BinaryWriterImpl for GatedWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for GatedWriter with fn flush_partial_data(self) {
  @io.BinaryWriter::flush_partial_data(self.inner)
}

///|
impl @io.BinaryWriterImpl for GatedWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if self.arm_gate {
    self.arm_gate = false
    self.entered.put(())
    self.release.get()
  }
  @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
}

///|
priv struct PartialFailingWriter {
  inner : &@io.BinaryWriter
  mut budget : Int32?
  mut fail : Bool
  mut calls_while_failing : Int32
  ctrl : @io.BinaryWriterController
}

///|
impl @io.BinaryWriter for PartialFailingWriter

///|
impl @io.BinaryWriterImpl for PartialFailingWriter with fn name(_self) {
  "PartialFailingWriter"
}

///|
impl @io.BinaryWriterImpl for PartialFailingWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for PartialFailingWriter with fn flush_partial_data(
  self,
) {
  @io.BinaryWriter::flush_partial_data(self.inner)
}

///|
impl @io.BinaryWriterImpl for PartialFailingWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if self.fail {
    self.calls_while_failing += 1
    raise SimulatedWriteError
  }
  match self.budget {
    None => @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
    Some(rem) =>
      if rem <= 0 {
        self.fail = true
        self.calls_while_failing += 1
        raise SimulatedWriteError
      } else {
        let allowed = if len > rem { rem } else { len }
        let n = @io.BinaryWriterImpl::raw_write_impl(
          self.inner,
          buf,
          offset~,
          len=allowed,
        )
        let next_rem = rem - n
        self.budget = Some(next_rem)
        if next_rem <= 0 {
          self.fail = true
        }
        n
      }
  }
}

///|
priv struct CancelStepWriter {
  inner : &@io.BinaryWriter
  mut step : Int32
  paused : @async.Queue[Unit]
  gate : @async.Queue[Unit]
  ctrl : @io.BinaryWriterController
}

///|
impl @io.BinaryWriter for CancelStepWriter

///|
impl @io.BinaryWriterImpl for CancelStepWriter with fn name(_self) {
  "CancelStepWriter"
}

///|
impl @io.BinaryWriterImpl for CancelStepWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for CancelStepWriter with fn flush_partial_data(self) {
  @io.BinaryWriter::flush_partial_data(self.inner)
}

///|
impl @io.BinaryWriterImpl for CancelStepWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  match self.step {
    1 => {
      self.step = 2
      let chunk = if len > 16 { 16 } else { len }
      @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len=chunk)
    }
    2 => {
      self.step = 0
      self.paused.put(())
      self.gate.get()
      @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
    }
    _ => @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
  }
}

///|
async test "4096-byte flush does not alias BytesView::to_owned" {
  let payload = Bytes::makei(16384, i => (i % 251).to_byte())
  let mut saw_full_4096 = false
  let recorded_to_owned : Array[Bytes] = []
  let recorded_copies : Array[Bytes] = []
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let writer : RetainingWriter = {
      inner: client_write_to_server,
      recorded_to_owned,
      recorded_copies,
      saw_full_4096: false,
      ctrl: BinaryWriterController(),
    }
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      let received = server.read_all()
      @test.assert_eq(received, payload)
      server.shutdown()
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        writer,
        trust=NoVerification,
      )
      defer client.close()
      client.write(payload)
      client.shutdown()
      ignore(client.read_all())
      saw_full_4096 = writer.saw_full_4096
    }
  }
  if !(@env_util.platform is Windows) {
    assert_true(saw_full_4096)
  }
  @test.assert_eq(recorded_to_owned, recorded_copies)
}

///|
async test "concurrent flush_write and read shutdown do not wipe write_buf" {
  // Windows Schannel's moonbit_rt_schannel_accept omits bytes_to_write on
  // SEC_I_CONTEXT_EXPIRED, so server-initiated half-close drops close_notify.
  guard !(@env_util.platform is Windows) else { return }
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let entered = @async.Queue(kind=Unbounded)
    let release = @async.Queue(kind=Unbounded)
    let server_sent = @async.Queue(kind=Unbounded)
    let writer : GatedWriter = {
      inner: client_write_to_server,
      arm_gate: false,
      entered,
      release,
      ctrl: BinaryWriterController(),
    }
    let server_task = group.spawn(() => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      server.write(b"from-server")
      server.shutdown()
      server_sent.put(())
      server.read_all()
    })
    let client_task = group.spawn(() => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        writer,
        trust=NoVerification,
      )
      defer client.close()
      server_sent.get()
      writer.arm_gate = true
      let mut client_received = b""
      @async.with_task_group() <| sub => {
        let write_task = sub.spawn(() => client.write(b"from-client"))
        entered.get()
        let read_task = sub.spawn(() => client.read_all())
        while !client.shutdown {
          @async.sleep(5)
        }
        release.put(())
        write_task.wait()
        client_received = read_task.wait()
      }
      client_received
    })
    @test.assert_eq(client_task.wait(), b"from-server")
    @test.assert_eq(server_task.wait(), b"from-client")
  }
}

///|
async test "concurrent flush_write and shutdown do not wipe write_buf" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let entered = @async.Queue(kind=Unbounded)
    let release = @async.Queue(kind=Unbounded)
    let server_done = @async.Queue(kind=Unbounded)
    let writer : GatedWriter = {
      inner: client_write_to_server,
      arm_gate: false,
      entered,
      release,
      ctrl: BinaryWriterController(),
    }
    let server_task = group.spawn(() => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      let data = server.read_all()
      server_done.put(())
      data
    })
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        writer,
        trust=NoVerification,
      )
      defer client.close()
      writer.arm_gate = true
      @async.with_task_group() <| sub => {
        let write_task = sub.spawn(() => client.write(b"from-client"))
        entered.get()
        let shutdown_task = sub.spawn(() => client.shutdown())
        while !client.shutdown {
          @async.sleep(5)
        }
        @async.pause()
        release.put(())
        write_task.wait()
        shutdown_task.wait()
      }
      server_done.get()
    }
    @test.assert_eq(server_task.wait(), b"from-client")
  }
}

///|
async test "concurrent bidirectional read and write" {
  let c2s_payload = Bytes::makei(32768, i => ((i * 3 + 1) % 251).to_byte())
  let s2c_payload = Bytes::makei(32768, i => ((i * 5 + 7) % 241).to_byte())
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      @async.with_task_group() <| sub => {
        let r_task = sub.spawn(() => server.read_exactly(c2s_payload.length()))
        let w_task = sub.spawn(() => server.write(s2c_payload))
        @test.assert_eq(r_task.wait(), c2s_payload)
        w_task.wait()
      }
      server.shutdown()
      @test.assert_eq(server.read_all(), b"")
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      defer client.close()
      @async.with_task_group() <| sub => {
        let r_task = sub.spawn(() => client.read_exactly(s2c_payload.length()))
        let w_task = sub.spawn(() => client.write(c2s_payload))
        @test.assert_eq(r_task.wait(), s2c_payload)
        w_task.wait()
      }
      client.shutdown()
      @test.assert_eq(client.read_all(), b"")
    }
  }
}

///|
async test "flush_write failure clears write_buf and sets write_error" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let writer : PartialFailingWriter = {
      inner: client_write_to_server,
      budget: None,
      fail: false,
      calls_while_failing: 0,
      ctrl: BinaryWriterController(),
    }
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(server_read_from_client, server_write_to_client)
      defer server.close()
      server.write(b"still-readable")
      ignore(server_read_from_client.read_all())
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        writer,
        trust=NoVerification,
      )
      defer client.close()
      writer.budget = Some(10)
      @debug.debug_inspect(
        @test.expect_error_async(() => client.write(Bytes::make(2000, b'x'))),
        content=(
          #|TransportError(
          #|  TransportError(SimulatedWriteError, context="PartialFailingWriter"),
          #|  context="@tls.Tls",
          #|)
        ),
      )
      @test.assert_eq(client.transport.write_buf.len, 0)
      assert_true(client.transport.write_error is Some(_))
      let calls_before = writer.calls_while_failing
      @debug.debug_inspect(
        @test.expect_error_async(() => client.write(b"more")),
        content=(
          #|TransportError(
          #|  TransportError(SimulatedWriteError, context="PartialFailingWriter"),
          #|  context="@tls.Tls",
          #|)
        ),
      )
      @test.assert_eq(writer.calls_while_failing, calls_before)
      @test.assert_eq(client.read_exactly(14), b"still-readable")
      client_write_to_server.close()
    }
  }
}

///|
async test "flush_write partial cancellation preserves unwritten tail without duplicating" {
  let payload = Bytes::make(2000, b'z')
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let paused = @async.Queue(kind=Unbounded)
    let gate = @async.Queue(kind=Unbounded)
    let writer : CancelStepWriter = {
      inner: client_write_to_server,
      step: 0,
      paused,
      gate,
      ctrl: BinaryWriterController(),
    }
    let server_task = group.spawn(() => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      let data = server.read_all()
      server.shutdown()
      data
    })
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        writer,
        trust=NoVerification,
      )
      defer client.close()
      writer.step = 1
      @async.with_task_group() <| sub => {
        let write_task = sub.spawn(() => client.write(payload))
        paused.get()
        write_task.cancel()
        try write_task.wait() catch {
          @async.WaitedTaskAlreadyCancelled => ()
          err => raise err
        } noraise {
          _ => fail("expected flush cancellation")
        }
      }
      client.write(b"tail")
      client.shutdown()
      ignore(client.read_all())
    }
    let expected = payload + b"tail"
    @test.assert_eq(server_task.wait(), expected)
  }
}

///|
priv struct SignalingReader {
  inner : &@io.BinaryReader
  mut arm : Bool
  entered : @async.Queue[Unit]
  ctrl : @io.BinaryReaderController
}

///|
impl @io.BinaryReader for SignalingReader

///|
impl @io.BinaryReaderImpl for SignalingReader with fn name(_self) {
  "SignalingReader"
}

///|
impl @io.BinaryReaderImpl for SignalingReader with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryReaderImpl for SignalingReader with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  if self.arm {
    self.arm = false
    self.entered.put(())
  }
  @io.BinaryReaderImpl::raw_read_impl(self.inner, buf, offset~, max_len~)
}

///|
priv struct PartialGatedWriter {
  inner : &@io.BinaryWriter
  mut arm_gate : Bool
  partial_len : Int32
  entered : @async.Queue[Unit]
  release : @async.Queue[Unit]
  ctrl : @io.BinaryWriterController
}

///|
impl @io.BinaryWriter for PartialGatedWriter

///|
impl @io.BinaryWriterImpl for PartialGatedWriter with fn name(_self) {
  "PartialGatedWriter"
}

///|
impl @io.BinaryWriterImpl for PartialGatedWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for PartialGatedWriter with fn flush_partial_data(
  self,
) {
  @io.BinaryWriter::flush_partial_data(self.inner)
}

///|
impl @io.BinaryWriterImpl for PartialGatedWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if self.arm_gate {
    self.arm_gate = false
    self.entered.put(())
    self.release.get()
    let chunk = if len > self.partial_len { self.partial_len } else { len }
    @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len=chunk)
  } else {
    @io.BinaryWriterImpl::raw_write_impl(self.inner, buf, offset~, len~)
  }
}

///|
async test "Transport::flush_write 4096-byte chunk does not alias BytesView::to_owned" {
  let chunk1 = Bytes::makei(BUFFER_SIZE, i => (i % 251).to_byte())
  let chunk2 = Bytes::make(BUFFER_SIZE, b'\xAA')
  let recorded_to_owned : Array[Bytes] = []
  let recorded_copies : Array[Bytes] = []
  let mut saw_full_4096 = false
  let mut drained = b""
  @async.with_task_group() <| group => {
    let (r, w) = @pipe.pipe()
    let writer : RetainingWriter = {
      inner: w,
      recorded_to_owned,
      recorded_copies,
      saw_full_4096: false,
      ctrl: BinaryWriterController(),
    }
    let transport = Transport::new(r, writer)
    let drain_task = group.spawn(() => {
      defer r.close()
      r.read_all()
    })
    group.spawn_bg() <| () => {
      defer w.close()
      transport.write_buf.buf.blit_from_bytes(
        transport.write_buf.start,
        chunk1,
        0,
        BUFFER_SIZE,
      )
      transport.write_buf.len = BUFFER_SIZE
      transport.flush_write()
      // Overwrite the underlying write_buf storage with new bytes after flushing.
      transport.write_buf.buf.blit_from_bytes(
        transport.write_buf.start,
        chunk2,
        0,
        BUFFER_SIZE,
      )
      transport.write_buf.len = BUFFER_SIZE
      transport.flush_write()
      saw_full_4096 = writer.saw_full_4096
    }
    drained = drain_task.wait()
  }
  assert_true(saw_full_4096)
  @test.assert_eq(drained, chunk1 + chunk2)
  @test.assert_eq(recorded_to_owned, recorded_copies)
}

///|
async test "Transport::flush_raw skips write_lock when empty and preserves order without aliasing" {
  let recorded_to_owned : Array[Bytes] = []
  let recorded_copies : Array[Bytes] = []
  let mut drained = b""
  @async.with_task_group() <| group => {
    let (r, w) = @pipe.pipe()
    let writer : RetainingWriter = {
      inner: w,
      recorded_to_owned,
      recorded_copies,
      saw_full_4096: false,
      ctrl: BinaryWriterController(),
    }
    let transport = Transport::new(r, writer)
    let drain_task = group.spawn(() => {
      defer r.close()
      r.read_all()
    })
    group.spawn_bg() <| () => {
      defer w.close()
      // Hold write_lock and confirm flush_raw(len=0) returns immediately without deadlocking.
      transport.write_lock.acquire()
      let raw = FixedArray::make(BUFFER_SIZE + WRITE_BUF_PREFIX_SIZE, b'\x00')
      transport.flush_raw(raw, offset=WRITE_BUF_PREFIX_SIZE, len=0)
      transport.write_lock.release()
      // Queue pending bytes in write_buf, then call flush_raw: write_buf must drain first.
      transport.write_buf.buf.blit_from_bytes(
        transport.write_buf.start,
        b"first:",
        0,
        6,
      )
      transport.write_buf.len = 6
      raw.blit_from_bytes(WRITE_BUF_PREFIX_SIZE, b"second", 0, 6)
      transport.flush_raw(raw, offset=WRITE_BUF_PREFIX_SIZE, len=6)
      // Overwrite raw buffer after flush_raw to verify RetainingWriter non-aliasing.
      raw.blit_from_bytes(WRITE_BUF_PREFIX_SIZE, b"XXXXXX", 0, 6)
    }
    drained = drain_task.wait()
  }
  @test.assert_eq(drained, b"first:second")
  @test.assert_eq(recorded_to_owned, recorded_copies)
}

///|
async test "read started before blocked write returns peer data without waiting on write_lock" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let read_entered = @async.Queue(kind=Unbounded)
    let write_entered = @async.Queue(kind=Unbounded)
    let write_release = @async.Queue(kind=Unbounded)
    let server_handshaked = @async.Queue(kind=Unbounded)
    let server_send = @async.Queue(kind=Unbounded)
    let reader : SignalingReader = {
      inner: client_read_from_server,
      arm: false,
      entered: read_entered,
      ctrl: BinaryReaderController(),
    }
    let writer : GatedWriter = {
      inner: client_write_to_server,
      arm_gate: false,
      entered: write_entered,
      release: write_release,
      ctrl: BinaryWriterController(),
    }
    let server_task = group.spawn(() => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      // Drain any post-handshake TLS 1.3 NewSessionTicket before arming SignalingReader.
      server.write(b"!")
      server_handshaked.put(())
      server_send.get()
      server.write(b"from-server")
      let data = server.read_all()
      server.shutdown()
      data
    })
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(reader, writer, trust=NoVerification)
      defer client.close()
      server_handshaked.get()
      @test.assert_eq(client.read_exactly(1), b"!")
      @async.with_task_group() <| sub => {
        reader.arm = true
        let read_task = sub.spawn(() => client.read_exactly(11))
        read_entered.get()
        @async.pause()
        writer.arm_gate = true
        let write_task = sub.spawn(() => client.write(b"from-client"))
        write_entered.get()
        server_send.put(())
        // Read must complete while write_task still holds write_lock in GatedWriter.
        @test.assert_eq(read_task.wait(), b"from-server")
        write_release.put(())
        write_task.wait()
      }
      client.shutdown()
      ignore(client.read_all())
    }
    @test.assert_eq(server_task.wait(), b"from-client")
  }
}

///|
async test "concurrent bidirectional read and write (>128 KiB)" {
  let c2s_payload = Bytes::makei(262144, i => ((i * 3 + 1) % 251).to_byte())
  let s2c_payload = Bytes::makei(262144, i => ((i * 5 + 7) % 241).to_byte())
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      @async.with_task_group() <| sub => {
        let r_task = sub.spawn(() => server.read_exactly(c2s_payload.length()))
        @async.pause()
        let w_task = sub.spawn(() => server.write(s2c_payload))
        @test.assert_eq(r_task.wait(), c2s_payload)
        w_task.wait()
      }
      server.shutdown()
      @test.assert_eq(server.read_all(), b"")
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      defer client.close()
      @async.with_task_group() <| sub => {
        let r_task = sub.spawn(() => client.read_exactly(s2c_payload.length()))
        @async.pause()
        let w_task = sub.spawn(() => client.write(c2s_payload))
        @test.assert_eq(r_task.wait(), s2c_payload)
        w_task.wait()
      }
      client.shutdown()
      @test.assert_eq(client.read_all(), b"")
    }
  }
}

///|
async test "require_shutdown=false unclean EOF succeeds while concurrent write is blocked" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let read_entered = @async.Queue(kind=Unbounded)
    let write_entered = @async.Queue(kind=Unbounded)
    let write_release = @async.Queue(kind=Unbounded)
    let server_handshaked = @async.Queue(kind=Unbounded)
    let server_close_write = @async.Queue(kind=Unbounded)
    let reader : SignalingReader = {
      inner: client_read_from_server,
      arm: false,
      entered: read_entered,
      ctrl: BinaryReaderController(),
    }
    let writer : GatedWriter = {
      inner: client_write_to_server,
      arm_gate: false,
      entered: write_entered,
      release: write_release,
      ctrl: BinaryWriterController(),
    }
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(server_read_from_client, server_write_to_client)
      // Drain any post-handshake TLS 1.3 NewSessionTicket before arming SignalingReader.
      server.write(b"!")
      server_handshaked.put(())
      server_close_write.get()
      // Unclean EOF: close TLS handle and write pipe without close_notify,
      // while draining server_read_from_client so client's write unblocks cleanly.
      server.close()
      server_write_to_client.close()
      ignore(server_read_from_client.read_all())
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        reader,
        writer,
        require_shutdown=false,
        trust=NoVerification,
      )
      defer client.close()
      server_handshaked.get()
      @test.assert_eq(client.read_exactly(1), b"!")
      @async.with_task_group() <| sub => {
        reader.arm = true
        let read_task = sub.spawn(() => client.read())
        read_entered.get()
        @async.pause()
        writer.arm_gate = true
        let write_task = sub.spawn(() => client.write(b"from-client"))
        write_entered.get()
        server_close_write.put(())
        // Read must see clean EOF (None) without blocking on write_lock or raising UnexpectedEof.
        @test.assert_eq(read_task.wait(), None)
        write_release.put(())
        write_task.wait()
      }
    }
  }
}

///|
async test "queued flush_write waiter receives error when Closed or Error clears write_buf" {
  for use_closed in [true, false] {
    @async.with_task_group() <| group => {
      let (r, w) = @pipe.pipe()
      defer {
        r.close()
        w.close()
      }
      let entered = @async.Queue(kind=Unbounded)
      let release = @async.Queue(kind=Unbounded)
      let t2_started = @async.Queue(kind=Unbounded)
      let writer : PartialGatedWriter = {
        inner: w,
        arm_gate: true,
        partial_len: 4,
        entered,
        release,
        ctrl: BinaryWriterController(),
      }
      let transport = Transport::new(r, writer)
      transport.write_buf.buf.blit_from_bytes(
        transport.write_buf.start,
        b"0123456789",
        0,
        10,
      )
      transport.write_buf.len = 10
      let t1 = group.spawn(allow_failure=true, () => transport.flush_write())
      entered.get()
      let t2 = group.spawn(allow_failure=true, () => {
        t2_started.put(())
        transport.flush_write()
      })
      t2_started.get()
      @async.pause()
      transport.state = if use_closed {
        Closed
      } else {
        Error(SimulatedWriteError)
      }
      release.put(())
      let err1 = @test.expect_error_async(() => t1.wait())
      let err2 = @test.expect_error_async(() => t2.wait())
      if use_closed {
        @debug.debug_inspect(err1, content="UnexpectedEof")
        @debug.debug_inspect(err2, content="UnexpectedEof")
      } else {
        @debug.debug_inspect(err1, content="SimulatedWriteError")
        @debug.debug_inspect(err2, content="SimulatedWriteError")
      }
    }
  }
}
