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
priv enum TransportState {
  Normal
  Closed
  Error(Error)
}

///|
priv struct Transport {
  mut state : TransportState
  mut write_error : Error?
  mut write_seq : Int64
  reader : &@io.BinaryReader
  read_lock : @semaphore.Semaphore
  write_buf : @io_buffer.Buffer
  writer : &@io.BinaryWriter
  write_lock : @semaphore.Semaphore
}

///|
const BUFFER_SIZE = 4096

///|
const WRITE_BUF_PREFIX_SIZE = 8

///|
fn Transport::new(
  reader : &@io.BinaryReader,
  writer : &@io.BinaryWriter,
) -> Transport {
  let write_buf = @io_buffer.new(BUFFER_SIZE + WRITE_BUF_PREFIX_SIZE)
  write_buf.start = WRITE_BUF_PREFIX_SIZE
  {
    state: Normal,
    write_error: None,
    write_seq: 0,
    reader,
    read_lock: Semaphore(1),
    write_buf,
    writer,
    write_lock: Semaphore(1),
  }
}

///|
fn Transport::check_write(self : Transport) -> Unit raise {
  match self.state {
    Normal => ()
    Closed => raise @io.UnexpectedEof
    Error(err) => raise err
  }
  if self.write_error is Some(err) {
    raise err
  }
}

///|
fn Transport::clear_write_buf(self : Transport) -> Unit {
  self.write_buf.start = WRITE_BUF_PREFIX_SIZE
  self.write_buf.len = 0
}

///|
#warnings("-fragile_catch_all")
async fn Transport::read_more(self : Transport) -> Unit {
  self.read_lock.acquire()
  defer self.read_lock.release()
  match self.state {
    Normal => ()
    Closed => raise @io.UnexpectedEof
    Error(err) => raise err
  }
  let controller = @io.BinaryReaderImpl::get_controller(self.reader)
  let prev_len = controller.buffered().length()
  try self.reader.peek_at_least(prev_len + 1) catch {
    UnexpectedEof => self.state = Closed
    err => {
      self.state = Error(err)
      raise err
    }
  } noraise {
    _ => ()
  }
}

///|
async fn Transport::flush_write_since(self : Transport, seq : Int64) -> Unit {
  if self.write_seq != seq {
    self.flush_write()
  }
}

///|
async fn Transport::flush_write_locked(self : Transport) -> Unit {
  if self.write_error is Some(err) {
    self.clear_write_buf()
    raise err
  }
  guard self.write_buf.len > 0 else {  }
  let bytes = self.write_buf.buf.unsafe_reinterpret_as_bytes()
  defer (if self.write_buf.len == 0 {
    self.write_buf.start = WRITE_BUF_PREFIX_SIZE
  } else if self.write_buf.start > WRITE_BUF_PREFIX_SIZE {
    self.write_buf.buf.blit_to(
      self.write_buf.buf,
      src_offset=self.write_buf.start,
      dst_offset=WRITE_BUF_PREFIX_SIZE,
      len=self.write_buf.len,
    )
    self.write_buf.start = WRITE_BUF_PREFIX_SIZE
  })
  while self.write_buf.len > 0 {
    match self.state {
      Normal => ()
      Closed => {
        self.clear_write_buf()
        self.write_error = Some(@io.UnexpectedEof)
        raise @io.UnexpectedEof
      }
      Error(err) => {
        self.clear_write_buf()
        self.write_error = Some(err)
        raise err
      }
    }
    let chunk_len = self.write_buf.len
    let progress = @io.BinaryWriterImpl::raw_write_impl(
      self.writer,
      bytes,
      offset=self.write_buf.start,
      len=chunk_len,
    ) catch {
      err if @coroutine.is_being_cancelled() => raise err
      err => {
        let wrapped = @io.WriterError::TransportError(
          err,
          context=@io.BinaryWriterImpl::name(self.writer),
        )
        self.clear_write_buf()
        self.write_error = Some(wrapped)
        raise wrapped
      }
    }
    guard progress > 0 && progress <= chunk_len else {
      abort("`@tls.Transport::flush_write()`: invalid write progress")
    }
    self.write_buf.start += progress
    self.write_buf.len -= progress
  }
}

///|
async fn Transport::flush_write(self : Transport) -> Unit {
  guard self.write_buf.len > 0 else {  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  self.flush_write_locked()
}

///|
async fn Transport::flush_raw(
  self : Transport,
  buf : FixedArray[Byte],
  offset~ : Int32,
  len~ : Int32,
) -> Unit {
  guard len > 0 else {  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  if self.write_error is Some(err) {
    raise err
  }
  self.flush_write_locked()
  let bytes = buf.unsafe_reinterpret_as_bytes()
  let mut pos = offset
  let mut remaining = len
  while remaining > 0 {
    match self.state {
      Normal => ()
      Closed => {
        self.write_error = Some(@io.UnexpectedEof)
        raise @io.UnexpectedEof
      }
      Error(err) => {
        self.write_error = Some(err)
        raise err
      }
    }
    let progress = @io.BinaryWriterImpl::raw_write_impl(
      self.writer,
      bytes,
      offset=pos,
      len=remaining,
    ) catch {
      err if @coroutine.is_being_cancelled() => raise err
      err => {
        let wrapped = @io.WriterError::TransportError(
          err,
          context=@io.BinaryWriterImpl::name(self.writer),
        )
        self.write_error = Some(wrapped)
        raise wrapped
      }
    }
    guard progress > 0 && progress <= remaining else {
      abort("`@tls.Transport::flush_raw()`: invalid write progress")
    }
    pos += progress
    remaining -= progress
  }
}
