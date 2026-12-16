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
async test "pipe as raw fd" {
  let log = []
  let (r, w) = @fd_util.pipe(
    read_end_is_async=false,
    write_end_is_async=false,
    context="pipe as raw fd",
  )
  assert_true(@event_loop.kind_of_fd(r, context="kind_of_fd") is Pipe)
  assert_true(@event_loop.kind_of_fd(w, context="kind_of_fd") is Pipe)
  @async.with_task_group <| group => {
    group.spawn_bg() <| () => {
      let r = @raw_fd.RawFd(r)
      defer r.close()
      let buf = FixedArray::make(1024, b'\x00')
      for ;; {
        let n = r.read_into_once(buf.mut_view())
        guard n > 0 else { break }
        @async.sleep(50)
        let data = buf.unsafe_reinterpret_as_bytes()[:n]
        log.push("read() => \{@utf8.decode(data).escape()}")
      }
    }
    group.spawn_bg() <| () => {
      let w = @raw_fd.RawFd(w)
      defer w.close()
      for data in [b"abcd", b"1234", b"ABCD"] {
        @async.sleep(200)
        for written = 0; written < data.length(); {
          let n = w.write_once(data[written:])
          continue written + n
        }
        log.push("write(\{@utf8.decode(data).escape()})")
      }
    }
  }
  json_inspect(log, content=[
    "write(\"abcd\")", "read() => \"abcd\"", "write(\"1234\")", "read() => \"1234\"",
    "write(\"ABCD\")", "read() => \"ABCD\"",
  ])
}

///|
async test "pipe as raw fd stream" {
  let log = []
  let (r, w) = @fd_util.pipe(
    read_end_is_async=false,
    write_end_is_async=false,
    context="pipe as raw fd",
  )
  assert_true(@event_loop.kind_of_fd(r, context="kind_of_fd") is Pipe)
  assert_true(@event_loop.kind_of_fd(w, context="kind_of_fd") is Pipe)
  @async.with_task_group <| group => {
    group.spawn_bg() <| () => {
      let r = @raw_fd.RawFdStream(r)
      defer r.close()
      while r.read() is Some(data) {
        @async.sleep(50)
        log.push("read() => \{@utf8.decode(data).escape()}")
      }
    }
    group.spawn_bg() <| () => {
      let w = @raw_fd.RawFdStream(w)
      defer w.close()
      for data in [b"abcd", b"1234", b"ABCD"] {
        @async.sleep(200)
        w.write(data)
        log.push("write(\{@utf8.decode(data).escape()})")
      }
    }
  }
  json_inspect(log, content=[
    "write(\"abcd\")", "read() => \"abcd\"", "write(\"1234\")", "read() => \"1234\"",
    "write(\"ABCD\")", "read() => \"ABCD\"",
  ])
}

///|
async test "file as raw fd" {
  let truth = @fs.read_binary("LICENSE")
  let (io, _) = @event_loop.open(
    "LICENSE",
    0,
    parent=@fd_util.invalid_fd,
    create=0,
    append=false,
    sync=0,
    mode=0,
    context="file as raw fd test",
  )
  let fd = io.fd()
  io.detach_from_event_loop()
  let file = @raw_fd.RawFd(fd)
  defer file.close()
  assert_true(@event_loop.kind_of_fd(fd, context="kind_of_fd") is Regular)
  let buf = FixedArray::make(truth.length() + 1, b'\x00')
  let len = for n = 0; n < buf.length(); {
    let delta = file.read_into_once(buf.mut_view(start=n))
    guard delta > 0 else { break n }
    continue n + delta
  } nobreak {
    raise Failure::Failure("too many data")
  }
  assert_eq(len, truth.length())
  let raw_fd_result = buf.unsafe_reinterpret_as_bytes()[:len]
  assert_eq(truth[:], raw_fd_result)
}

///|
async test "file as raw fd stream" {
  let truth = @fs.read_binary("LICENSE")
  let (io, _) = @event_loop.open(
    "LICENSE",
    0,
    parent=@fd_util.invalid_fd,
    create=0,
    append=false,
    sync=0,
    mode=0,
    context="file as raw fd test",
  )
  let fd = io.fd()
  io.detach_from_event_loop()
  let file = @raw_fd.RawFdStream(fd)
  defer file.close()
  assert_true(@event_loop.kind_of_fd(fd, context="kind_of_fd") is Regular)
  let actual = file.read_all()
  assert_eq(actual.length(), truth.length())
  assert_eq(truth, actual)
}

///|
async test "socket as raw fd" {
  let log = []
  let server = @socket.UdpServer(@socket.Addr::parse("127.0.0.1:0"))
  let port = server.local_addr().port
  @async.with_task_group <| group => {
    group.spawn_bg(no_wait=true) <| () => {
      defer server.close()
      for ;; {
        let (data, addr) = server.recv(max_len=1024)
        @async.sleep(50)
        log.push("server received \{@utf8.decode(data).escape()}")
        server.send(data, addr)
      }
    }
    let sock = @raw_fd_test_util.make_udp_socket()
    guard @fd_util.fd_is_valid(sock) else {
      @os_error.check_errno("make_udp_socket()")
    }
    let client = @raw_fd.RawFd(sock)
    defer client.close()
    assert_true(@event_loop.kind_of_fd(sock, context="kind_of_fd") is Socket)
    let server_addr = @socket.Addr::parse("127.0.0.1:\{port}")
    if @raw_fd_test_util.connect(sock, server_addr) < 0 {
      @os_error.check_errno("connect()")
    }
    let buf = FixedArray::make(1024, b'\x00')
    for data in [b"abcd", b"1234", b"ABCD"] {
      @async.sleep(200)
      guard client.write_once(data) == data.length() else {
        raise Failure::Failure("UDP packet not fully sent")
      }
      let n = client.read_into_once(buf.mut_view())
      let data = buf.unsafe_reinterpret_as_bytes()[:n]
      @async.sleep(50)
      log.push("client received \{@utf8.decode(data).escape()}")
    }
  }
  json_inspect(log, content=[
    "server received \"abcd\"", "client received \"abcd\"", "server received \"1234\"",
    "client received \"1234\"", "server received \"ABCD\"", "client received \"ABCD\"",
  ])
}

///|
async test "RawFd closes fd on cancellation" {
  let async_modes = if @event_loop.platform is Windows {
    [false]
  } else {
    [false, true]
  }
  for is_async in async_modes {
    let (r, w) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=false,
      context="RawFd closes read end on cancellation",
    )
    let w_raw = @raw_fd.RawFd(w)
    defer w_raw.close()
    let mut reached_after = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let r_raw = @raw_fd.RawFd(r)
        reached_after = true
        r_raw.close()
      })
      task.cancel()
    })
    assert_false(reached_after)
    try w_raw.write_once(b"x") catch {
      @os_error.OsError(_) => ()
      err => raise err
    } noraise {
      _ => fail("expected write to fail after read end closed")
    }
    let (r2, w2) = @fd_util.pipe(
      read_end_is_async=false,
      write_end_is_async=is_async,
      context="RawFd closes write end on cancellation",
    )
    let r2_raw = @raw_fd.RawFd(r2)
    defer r2_raw.close()
    let mut reached_after_w = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let w2_raw = @raw_fd.RawFd(w2)
        reached_after_w = true
        w2_raw.close()
      })
      task.cancel()
    })
    assert_false(reached_after_w)
    let buf = FixedArray::make(4, b'\x00')
    assert_eq(r2_raw.read_into_once(buf.mut_view()), 0)
  }
}

///|
async test "RawFdStream closes fd on cancellation" {
  let async_modes = if @event_loop.platform is Windows {
    [false]
  } else {
    [false, true]
  }
  for is_async in async_modes {
    let (r, w) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=false,
      context="RawFdStream closes read end on cancellation",
    )
    let w_raw = @raw_fd.RawFd(w)
    defer w_raw.close()
    let mut reached_after = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let r_stream = @raw_fd.RawFdStream(r)
        reached_after = true
        r_stream.close()
      })
      task.cancel()
    })
    assert_false(reached_after)
    try w_raw.write_once(b"x") catch {
      @os_error.OsError(_) => ()
      err => raise err
    } noraise {
      _ => fail("expected write to fail after stream read end closed")
    }
    let (r2, w2) = @fd_util.pipe(
      read_end_is_async=false,
      write_end_is_async=is_async,
      context="RawFdStream closes write end on cancellation",
    )
    let r2_stream = @raw_fd.RawFdStream(r2)
    defer r2_stream.close()
    let mut reached_after_w = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let w2_stream = @raw_fd.RawFdStream(w2)
        reached_after_w = true
        w2_stream.close()
      })
      task.cancel()
    })
    assert_false(reached_after_w)
    assert_true(r2_stream.read() is None)
  }
}

///|
async test "RawFd and RawFdStream handle invalid fd" {
  try @raw_fd.RawFd(@fd_util.invalid_fd) catch {
    @os_error.OsError(_, context~, ..) =>
      assert_eq(context, "@raw_fd.RawFd::new()")
    err => raise err
  } noraise {
    raw => {
      raw.close()
      fail("expected invalid fd to fail")
    }
  }
  try @raw_fd.RawFdStream(@fd_util.invalid_fd) catch {
    @os_error.OsError(_, context~, ..) =>
      assert_eq(context, "@raw_fd.RawFdStream()")
    err => raise err
  } noraise {
    stream => {
      stream.close()
      fail("expected invalid fd to fail")
    }
  }
  // Cancelled task with invalid fd must propagate cancellation, not a secondary close error.
  let mut cancel_res_raw : Bool? = Some(true)
  let mut cancel_res_stream : Bool? = Some(true)
  @async.with_task_group(group => {
    let t1 = group.spawn(() => {
      cancel_res_raw = @async.handle_cancellation(() => {
        let raw = @raw_fd.RawFd(@fd_util.invalid_fd)
        raw.close()
        true
      })
    })
    t1.cancel()
    let t2 = group.spawn(() => {
      cancel_res_stream = @async.handle_cancellation(() => {
        let stream = @raw_fd.RawFdStream(@fd_util.invalid_fd)
        stream.close()
        true
      })
    })
    t2.cancel()
  })
  assert_true(cancel_res_raw is None)
  assert_true(cancel_res_stream is None)
}

///|
test "RawFd and RawFdStream close socket on cancellation and handle already-closed fd" {
  @event_loop.with_event_loop(() => {
    // Socket cancellation checks (isolated so closed fd numbers cannot be reused concurrently)
    let sock1 = @raw_fd_test_util.make_udp_socket()
    guard @fd_util.fd_is_valid(sock1) else {
      @os_error.check_errno("make_udp_socket()")
    }
    let mut reached_sock1 = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let sock_raw = @raw_fd.RawFd(sock1)
        reached_sock1 = true
        sock_raw.close()
      })
      task.cancel()
    })
    assert_false(reached_sock1)
    try @event_loop.kind_of_fd(sock1, context="check closed socket") catch {
      @os_error.OsError(_) => ()
      err => raise err
    } noraise {
      _ => fail("expected socket fd to be closed")
    }
    let sock2 = @raw_fd_test_util.make_udp_socket()
    guard @fd_util.fd_is_valid(sock2) else {
      @os_error.check_errno("make_udp_socket()")
    }
    let mut reached_sock2 = false
    @async.with_task_group(group => {
      let task = group.spawn(() => {
        let sock_stream = @raw_fd.RawFdStream(sock2)
        reached_sock2 = true
        sock_stream.close()
      })
      task.cancel()
    })
    assert_false(reached_sock2)
    try
      @event_loop.kind_of_fd(sock2, context="check closed stream socket")
    catch {
      @os_error.OsError(_) => ()
      err => raise err
    } noraise {
      _ => fail("expected stream socket fd to be closed")
    }
    // Already-closed fd must propagate kind_of_fd failure rather than masking it.
    let (r1, w1) = @fd_util.pipe(
      read_end_is_async=false,
      write_end_is_async=false,
      context="already-closed RawFd test",
    )
    defer (try! @fd_util.close(w1, kind=Pipe, context="close w1"))
    @fd_util.close(r1, kind=Pipe, context="pre-close r1")
    try @raw_fd.RawFd(r1) catch {
      @os_error.OsError(_, context~, ..) =>
        assert_eq(context, "@raw_fd.RawFd::new()")
      err => raise err
    } noraise {
      raw => {
        raw.close()
        fail("expected already-closed fd to fail")
      }
    }
    let (r2, w2) = @fd_util.pipe(
      read_end_is_async=false,
      write_end_is_async=false,
      context="already-closed RawFdStream test",
    )
    defer (try! @fd_util.close(w2, kind=Pipe, context="close w2"))
    @fd_util.close(r2, kind=Pipe, context="pre-close r2")
    try @raw_fd.RawFdStream(r2) catch {
      @os_error.OsError(_, context~, ..) =>
        assert_eq(context, "@raw_fd.RawFdStream()")
      err => raise err
    } noraise {
      stream => {
        stream.close()
        fail("expected already-closed fd to fail")
      }
    }
    let (r3, w3) = @fd_util.pipe(
      read_end_is_async=false,
      write_end_is_async=false,
      context="cancelled already-closed RawFd test",
    )
    defer (try! @fd_util.close(w3, kind=Pipe, context="close w3"))
    @fd_util.close(r3, kind=Pipe, context="pre-close r3")
    let mut cancel_res_closed : Bool? = Some(true)
    @async.with_task_group(group => {
      let t = group.spawn(() => {
        cancel_res_closed = @async.handle_cancellation(() => {
          let raw = @raw_fd.RawFd(r3)
          raw.close()
          true
        })
      })
      t.cancel()
    })
    assert_true(cancel_res_closed is None)
  })
}

///|
async test "RawFd and RawFdStream valid paths do not double-close" {
  let buf = FixedArray::make(4, b'\x00')
  let async_modes = if @event_loop.platform is Windows {
    [false]
  } else {
    [false, true]
  }
  for is_async in async_modes {
    let (r1, w1) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=is_async,
      context="valid RawFd 1",
    )
    let r1_raw = @raw_fd.RawFd(r1)
    defer r1_raw.close()
    let w1_raw = @raw_fd.RawFd(w1)
    defer w1_raw.close()
    assert_eq(w1_raw.write_once(b"ok"), 2)
    assert_eq(r1_raw.read_into_once(buf.mut_view()), 2)
    assert_eq(buf.unsafe_reinterpret_as_bytes()[:2], b"ok")
    r1_raw.close()
    assert_false(@fd_util.fd_is_valid(r1_raw.fd()))
    let (r2, w2) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=is_async,
      context="valid RawFd 2",
    )
    let r2_raw = @raw_fd.RawFd(r2)
    defer r2_raw.close()
    let w2_raw = @raw_fd.RawFd(w2)
    defer w2_raw.close()
    // Idempotent close after reuse must not double-close the new descriptor.
    r1_raw.close()
    assert_eq(w2_raw.write_once(b"hi"), 2)
    assert_eq(r2_raw.read_into_once(buf.mut_view()), 2)
    assert_eq(buf.unsafe_reinterpret_as_bytes()[:2], b"hi")

    let (sr1, sw1) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=is_async,
      context="valid RawFdStream 1",
    )
    let sr1_stream = @raw_fd.RawFdStream(sr1)
    defer sr1_stream.close()
    let sw1_stream = @raw_fd.RawFdStream(sw1)
    defer sw1_stream.close()
    sw1_stream.write(b"ok")
    assert_eq(sr1_stream.read_exactly(2), b"ok")
    sr1_stream.close()
    assert_false(@fd_util.fd_is_valid(sr1_stream.fd()))
    let (sr2, sw2) = @fd_util.pipe(
      read_end_is_async=is_async,
      write_end_is_async=is_async,
      context="valid RawFdStream 2",
    )
    let sr2_stream = @raw_fd.RawFdStream(sr2)
    defer sr2_stream.close()
    let sw2_stream = @raw_fd.RawFdStream(sw2)
    defer sw2_stream.close()
    sr1_stream.close()
    sw2_stream.write(b"hi")
    assert_eq(sr2_stream.read_exactly(2), b"hi")
  }
}
