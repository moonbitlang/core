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
fn mutex_is_shared(a : @async.Mutex, b : @async.Mutex) -> Bool {
  guard a.try_acquire() else { abort("expected unlocked mutex") }
  defer a.release()
  if b.try_acquire() {
    b.release()
    false
  } else {
    true
  }
}

///|
fn open_test_pipe() -> (@event_loop.IoHandle, @event_loop.IoHandle) raise {
  let (r_fd, w_fd) = @fd_util.pipe(
    read_end_is_async=true,
    write_end_is_async=false,
    context="stdio_wbtest",
  )
  let r_io = {
    errdefer @fd_util.close(w_fd, kind=Pipe, context="stdio_wbtest")
    @event_loop.IoHandle::from_fd(r_fd, kind=Pipe)
  }
  let w_io = {
    errdefer r_io.close()
    @event_loop.IoHandle::from_fd(w_fd, kind=Pipe, is_async=false)
  }
  (r_io, w_io)
}

///|
async test "resolve_stderr_lock shares lock iff IoHandle is shared" {
  let (r_io, w_io) = open_test_pipe()
  defer r_io.close()
  defer w_io.close()
  let out_lock = @async.Mutex()
  let err_lock = @async.Mutex()

  let same = resolve_stderr_lock(
    Ok(w_io),
    Ok(w_io),
    stdout_lock=out_lock,
    stderr_lock=err_lock,
  )
  assert_true(mutex_is_shared(same, out_lock))
  assert_false(mutex_is_shared(same, err_lock))

  let distinct = resolve_stderr_lock(
    Ok(w_io),
    Ok(r_io),
    stdout_lock=out_lock,
    stderr_lock=err_lock,
  )
  assert_true(mutex_is_shared(distinct, err_lock))
  assert_false(mutex_is_shared(distinct, out_lock))

  let out_err = resolve_stderr_lock(
    Err(Failure("no stdout")),
    Ok(w_io),
    stdout_lock=out_lock,
    stderr_lock=err_lock,
  )
  assert_true(mutex_is_shared(out_err, err_lock))

  let err_err = resolve_stderr_lock(
    Ok(w_io),
    Err(Failure("no stderr")),
    stdout_lock=out_lock,
    stderr_lock=err_lock,
  )
  assert_true(mutex_is_shared(err_err, err_lock))

  let both_err = resolve_stderr_lock(
    Err(Failure("no stdout")),
    Err(Failure("no stderr")),
    stdout_lock=out_lock,
    stderr_lock=err_lock,
  )
  assert_true(mutex_is_shared(both_err, err_lock))

  assert_true(mutex_is_shared(stdout.lock, @runtime_internal.stdout_lock))
  let share_stdio_handle = match (@event_loop.stdout, @event_loop.stderr) {
    (Ok(out_io), Ok(err_io)) => physical_equal(out_io, err_io)
    _ => false
  }
  @test.assert_eq(mutex_is_shared(stdout.lock, stderr.lock), share_stdio_handle)
  if !share_stdio_handle {
    assert_true(mutex_is_shared(stderr.lock, @runtime_internal.stderr_lock))
  }
}

///|
async test "concurrent writes to Outputs sharing one IoHandle serialize cleanly" {
  let (r_io, w_io) = open_test_pipe()
  let reader : Input = {
    text: @io.Utf8Reader::new_uninitialized(),
    io: Ok(r_io),
    ctrl: BinaryReaderController(),
  }
  let out1_lock = @async.Mutex()
  let out2_lock = resolve_stderr_lock(
    Ok(w_io),
    Ok(w_io),
    stdout_lock=out1_lock,
    stderr_lock=Mutex(),
  )
  let out1 = Output::new(Ok(w_io), out1_lock)
  let out2 = Output::new(Ok(w_io), out2_lock)
  out1.text.set_inner(out1)
  defer out1.text.close()
  out2.text.set_inner(out2)
  defer out2.text.close()

  let mut received = b""
  @async.with_task_group <| group => {
    defer r_io.close()
    let read_task = group.spawn(() => reader.read_all())
    {
      defer w_io.close()
      @async.with_task_group <| writers => {
        writers.spawn_bg() <| () => {
          for _ in 0..<100 {
            out1.write(b"a")
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<100 {
            out1.text.write("b")
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<100 {
            out2.write(b"c")
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<100 {
            out2.text.write("d")
          }
        }
      }
    }
    received = read_task.wait()
  }

  @test.assert_eq(received.length(), 400)
  let mut count_a = 0
  let mut count_b = 0
  let mut count_c = 0
  let mut count_d = 0
  for byte in received {
    match byte {
      b'a' => count_a += 1
      b'b' => count_b += 1
      b'c' => count_c += 1
      b'd' => count_d += 1
      _ => fail("unexpected byte \{byte}")
    }
  }
  @test.assert_eq(count_a, 100)
  @test.assert_eq(count_b, 100)
  @test.assert_eq(count_c, 100)
  @test.assert_eq(count_d, 100)
}

///|
async test "concurrent chunked writes to Outputs sharing one IoHandle do not corrupt" {
  let (r_io, w_io) = open_test_pipe()
  let reader : Input = {
    text: @io.Utf8Reader::new_uninitialized(),
    io: Ok(r_io),
    ctrl: BinaryReaderController(),
  }
  let out1_lock = @async.Mutex()
  let out2_lock = resolve_stderr_lock(
    Ok(w_io),
    Ok(w_io),
    stdout_lock=out1_lock,
    stderr_lock=Mutex(),
  )
  let out1 = Output::new(Ok(w_io), out1_lock)
  let out2 = Output::new(Ok(w_io), out2_lock)

  let chunk_x = Bytes::make(2048, b'x')
  let chunk_y = Bytes::make(2048, b'y')
  let chunk_z = Bytes::make(2048, b'z')
  let chunk_w = Bytes::make(2048, b'w')
  let rounds = 16

  let mut received = b""
  @async.with_task_group <| group => {
    defer r_io.close()
    let read_task = group.spawn(() => reader.read_all())
    {
      defer w_io.close()
      @async.with_task_group <| writers => {
        writers.spawn_bg() <| () => {
          for _ in 0..<rounds {
            out1.write(chunk_x)
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<rounds {
            out1.write(chunk_y)
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<rounds {
            out2.write(chunk_z)
          }
        }
        writers.spawn_bg() <| () => {
          for _ in 0..<rounds {
            out2.write(chunk_w)
          }
        }
      }
    }
    received = read_task.wait()
  }

  let expected_each = rounds * 2048
  @test.assert_eq(received.length(), expected_each * 4)
  let mut count_x = 0
  let mut count_y = 0
  let mut count_z = 0
  let mut count_w = 0
  for byte in received {
    match byte {
      b'x' => count_x += 1
      b'y' => count_y += 1
      b'z' => count_z += 1
      b'w' => count_w += 1
      _ => fail("unexpected byte \{byte}")
    }
  }
  @test.assert_eq(count_x, expected_each)
  @test.assert_eq(count_y, expected_each)
  @test.assert_eq(count_z, expected_each)
  @test.assert_eq(count_w, expected_each)
}
