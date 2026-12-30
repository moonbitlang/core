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
async test "MemoryPipeRead blocked cancellation safety" {
  let (r, w) = @io.memory_pipe()
  @async.with_task_group <| group => {
    let reader = group.spawn() <| () => {
      defer r.close()
      debug_inspect(
        r.read(),
        content=(
          #|Some(<Bytes: [0x61, 0x62, 0x63, 0x64]>)
        ),
      )
    }
    defer w.close()
    @async.pause()
    reader.cancel()
    w.write(b"abcd")
    // `reader` should succeed here
    reader.wait()
  }
}

///|
async test "MemoryPipeWrite blocked cancellation safety" {
  let (r, w) = @io.memory_pipe()
  @async.with_task_group <| group => {
    let writer = group.spawn() <| () => {
      defer w.close()
      w.write(b"abcd")
    }
    defer r.close()
    @async.pause()
    writer.cancel()
    debug_inspect(
      r.read(),
      content=(
        #|Some(<Bytes: [0x61, 0x62, 0x63, 0x64]>)
      ),
    )
    // `reader` should succeed here
    writer.wait()
  }
}

///|
async test "MemoryPipeRead immediate cancellation safety" {
  let (r, w) = @io.memory_pipe()
  @async.with_task_group <| group => {
    let reader = group.spawn() <| () => {
      defer r.close()
      debug_inspect(
        r.read(),
        content=(
          #|Some(<Bytes: [0x61, 0x62, 0x63, 0x64]>)
        ),
      )
    }
    defer w.close()
    w.write(b"abcd")
    reader.cancel()
    // `reader` should succeed here
    reader.wait()
  }
}

///|
async test "MemoryPipeWrite immediate cancellation safety" {
  let (r, w) = @io.memory_pipe()
  @async.with_task_group <| group => {
    let writer = group.spawn() <| () => {
      defer w.close()
      w.write(b"abcd")
    }
    defer r.close()
    debug_inspect(
      r.read(),
      content=(
        #|Some(<Bytes: [0x61, 0x62, 0x63, 0x64]>)
      ),
    )
    writer.cancel()
    // `reader` should succeed here
    writer.wait()
  }
}

///|
async test "MemoryPipeRead::close wakes blocked reader and post-close read raises PipeClosed" {
  @async.with_task_group <| group => {
    let (r, w) = @io.memory_pipe()
    defer w.close()
    let reader = group.spawn() <| () => {
      try r.read() catch {
        err =>
          debug_inspect(
            err,
            content=(
              #|TransportError(PipeClosed, context="@io.MemoryPipeRead")
            ),
          )
      } noraise {
        _ => fail("expected PipeClosed when blocked reader is closed")
      }
    }
    @async.pause()
    r.close()
    reader.wait()
    try r.read() catch {
      err =>
        debug_inspect(
          err,
          content=(
            #|TransportError(PipeClosed, context="@io.MemoryPipeRead")
          ),
        )
    } noraise {
      _ => fail("expected PipeClosed on post-close read")
    }
  }
}

///|
async test "MemoryPipeWrite::close wakes blocked writer and post-close write raises PipeClosed" {
  @async.with_task_group <| group => {
    let (r, w) = @io.memory_pipe()
    defer r.close()
    let writer = group.spawn() <| () => {
      try w.write(b"abcd") catch {
        err =>
          debug_inspect(
            err,
            content=(
              #|TransportError(PipeClosed, context="@io.MemoryPipeWrite")
            ),
          )
      } noraise {
        _ => fail("expected PipeClosed when blocked writer is closed")
      }
    }
    @async.pause()
    w.close()
    writer.wait()
    try w.write(b"efgh") catch {
      err =>
        debug_inspect(
          err,
          content=(
            #|TransportError(PipeClosed, context="@io.MemoryPipeWrite")
          ),
        )
    } noraise {
      _ => fail("expected PipeClosed on post-close write")
    }
  }
}

///|
async test "MemoryPipeWrite same-tick cancel after transfer and close succeeds" {
  @async.with_task_group <| group => {
    let (r, w) = @io.memory_pipe()
    defer r.close()
    let writer = group.spawn() <| () => {
      w.write(b"abcd")
      b"ok"
    }
    @async.pause()
    let reader = group.spawn(() => r.read())
    group.spawn_bg() <| () => {
      w.close()
      writer.cancel()
    }
    debug_inspect(
      reader.wait(),
      content=(
        #|Some(<Bytes: [0x61, 0x62, 0x63, 0x64]>)
      ),
    )
    inspect(@utf8.decode(writer.wait()), content="ok")
  }
}
