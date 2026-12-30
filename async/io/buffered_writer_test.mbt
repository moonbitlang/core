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
async test "BufferedWriter" {
  let log = StringBuilder()
  @async.with_task_group() <| fn(root) {
    let (r, w) = @io.memory_pipe()
    root.spawn_bg() <| () => {
      defer w.close()
      let w = @io.BufferedWriter(w, size=4)
      log <+ "2 bytes written\n"
      w.write(b"ab")
      @async.sleep(20)
      log <+ "2 bytes written\n"
      w.write(b"cd")
      @async.sleep(20)
      log <+ "2 bytes written\n"
      w.write(b"ef")
      w.flush()
    }
    root.spawn_bg() <| () => {
      defer r.close()
      while r.read() is Some(data) {
        log <+ "received: \{@utf8.decode(data)}\n"
      }
    }
  }
  inspect(
    log.to_string(),
    content=(
      #|2 bytes written
      #|2 bytes written
      #|2 bytes written
      #|received: abcd
      #|received: ef
      #|
    ),
  )
}

///|
async test "BufferedWriter::write_reader" {
  let log = StringBuilder()
  @async.with_task_group() <| fn(root) {
    let (r1, w1) = @io.memory_pipe()
    let (r2, w2) = @io.memory_pipe()
    root.spawn_bg() <| () => {
      defer r2.close()
      defer w1.close()
      let w1 = @io.BufferedWriter(w1, size=6)
      w1.write_reader(r2)
      w1.flush()
    }
    root.spawn_bg() <| () => {
      defer r1.close()
      while r1.read() is Some(data) {
        let data = @utf8.decode(data)
        log <+ "received \{data}\n"
      }
    }
    root.spawn_bg() <| () => {
      defer w2.close()
      log <+ "sending 4 bytes\n"
      w2.write(b"abcd")
      @async.sleep(100)
      log <+ "sending 4 bytes\n"
      w2.write(b"efgh")
      @async.sleep(100)
      log <+ "sending 4 bytes\n"
      w2.write(b"ijkl")
    }
  }
  inspect(
    log.to_string(),
    content=(
      #|sending 4 bytes
      #|sending 4 bytes
      #|received abcdef
      #|sending 4 bytes
      #|received ghijkl
      #|
    ),
  )
}

///|
priv struct RetainingWriter {
  chunks : Array[Bytes]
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
impl @io.BinaryWriterImpl for RetainingWriter with fn flush_partial_data(_self) {
  ()
}

///|
impl @io.BinaryWriterImpl for RetainingWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  self.chunks.push(buf[offset:offset + len].to_owned())
  len
}

///|
priv struct PartialFailingWriter {
  chunks : Array[Bytes]
  mut fail_after_partial : Bool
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
  _self,
) {
  ()
}

///|
impl @io.BinaryWriterImpl for PartialFailingWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if self.fail_after_partial && self.chunks.length() > 0 {
    self.fail_after_partial = false
    raise Failure::Failure("simulated write failure")
  }
  let n = if len > 2 { 2 } else { len }
  self.chunks.push(buf[offset:offset + n].to_owned())
  n
}

///|
test "panic BufferedWriter rejects zero buffer size" {
  let (_, w) = @io.memory_pipe()
  @io.BufferedWriter(w, size=0) |> ignore
}

///|
test "panic BufferedWriter rejects negative buffer size" {
  let (_, w) = @io.memory_pipe()
  @io.BufferedWriter(w, size=-1) |> ignore
}

///|
async test "BufferedWriter full-buffer flush does not alias to_owned" {
  let inner : RetainingWriter = { chunks: [], ctrl: BinaryWriterController(), }
  let w = @io.BufferedWriter(inner, size=4)
  assert_eq(w.capacity(), 4)
  w.write(b"abcd")
  w.write(b"efgh")
  w.flush()
  w.write(b"ijkl")
  w.flush()
  json_inspect(inner.chunks.map(c => @utf8.decode(c)), content=[
    "abcd", "efgh", "ijkl",
  ])
}

///|
async test "BufferedWriter partial flush failure preserves unwritten bytes" {
  let inner : PartialFailingWriter = {
    chunks: [],
    fail_after_partial: true,
    ctrl: BinaryWriterController(),
  }
  let w = @io.BufferedWriter(inner, size=4)
  w.write(b"abcd")
  try w.flush() catch {
    err =>
      debug_inspect(
        err,
        content=(
          #|TransportError(
          #|  Failure("simulated write failure"),
          #|  context="PartialFailingWriter",
          #|)
        ),
      )
  } noraise {
    _ => fail("expected flush failure")
  }
  w.flush()
  json_inspect(inner.chunks.map(c => @utf8.decode(c)), content=["ab", "cd"])

  let inner2 : PartialFailingWriter = {
    chunks: [],
    fail_after_partial: true,
    ctrl: BinaryWriterController(),
  }
  let w2 = @io.BufferedWriter(inner2, size=4)
  w2.write(b"abcd")
  try w2.flush() catch {
    _ => ()
  } noraise {
    _ => fail("expected flush failure")
  }
  w2.write(b"ef")
  w2.write(b"gh")
  w2.flush()
  json_inspect(inner2.chunks.map(c => @utf8.decode(c)), content=[
    "ab", "cd", "ef", "gh",
  ])
}

///|
async test "BufferedWriter partial flush cancellation preserves unwritten bytes" {
  @async.with_task_group <| group => {
    let (r, w) = @io.memory_pipe()
    defer r.close()
    let bw = @io.BufferedWriter(w, size=4)
    bw.write(b"abcd")
    let flush_task = group.spawn(() => bw.flush())
    let first = FixedArray::make(2, b'\x00')
    assert_eq(r.read_into(first.mut_view()), 2)
    inspect(@utf8.decode(first.unsafe_reinterpret_as_bytes()), content="ab")
    @async.pause()
    flush_task.cancel()
    try flush_task.wait() catch {
      @async.WaitedTaskAlreadyCancelled => ()
      err => raise err
    } noraise {
      _ => fail("expected flush cancellation")
    }
    let reader_task = group.spawn(() => @utf8.decode(r.read_all()))
    bw.flush()
    w.close()
    inspect(reader_task.wait(), content="cd")
  }
}
