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
/// A buffered writer with a fixed size buffer that wraps around a normal writer.
/// Data will be buffered,
/// instead of being comitted to the underlying writer immediately,
/// unless the buffer is full or explicit flush is requested.
/// Buffering can can improve performance for network connections etc.
/// where small writes are expensive.
///
/// Always remember to call `flush` before writing directly to the underlying writer.
/// Otherwise some data may remain uncommitted.
struct BufferedWriter[W] {
  writer : W
  buf : FixedArray[Byte]
  mut start : Int32
  mut len : Int32
  ctrl : BinaryWriterController
}

///|
/// Create a buffered writer with fixed buffer size `size`.
#alias(new, deprecated="Use `BufferedWriter(writer, size=...)` instead")
pub fn[W] BufferedWriter::BufferedWriter(
  writer : W,
  size~ : Int32 = 1024,
) -> BufferedWriter[W] {
  guard size > 0 else {
    abort("`@io.BufferedWriter()`: buffer size must be positive")
  }
  guard size <= @int.MAX_VALUE - BUFFER_PREFIX_SIZE else {
    abort("`@io.BufferedWriter()`: buffer size too large")
  }
  {
    writer,
    // Keep prefix padding outside every exposed view so `BytesView::to_owned()`
    // never reuses the mutable buffer when `len == capacity`.
    buf: FixedArray::make(size + BUFFER_PREFIX_SIZE, 0),
    start: BUFFER_PREFIX_SIZE,
    len: 0,
    ctrl: BinaryWriterController(),
  }
}

///|
/// Return the internal buffer size of a buffered writer.
pub fn[W] BufferedWriter::capacity(self : BufferedWriter[W]) -> Int32 {
  self.buf.length() - BUFFER_PREFIX_SIZE
}

///|
/// Flush all remaining buffered data and commit them to the underlying writer.
/// The underlying writer itself will not be flushed if it is also buffered.
/// This operation should be used to ensure data integrity.
/// If the purpose is timely delivery of partial data, use `flush_partial_data()` instead.
pub async fn[W : BinaryWriter] BufferedWriter::flush(
  self : BufferedWriter[W],
) -> Unit {
  if self.len > 0 {
    let bytes = self.buf.unsafe_reinterpret_as_bytes()
    while self.len > 0 {
      let progress = BinaryWriterImpl::raw_write_impl(
        self.writer,
        bytes,
        offset=self.start,
        len=self.len,
      ) catch {
        err =>
          raise WriterError::TransportError(
            err,
            context=BinaryWriterImpl::name(self.writer),
          )
      }
      guard progress > 0 && progress <= self.len else {
        abort("`@io.BufferedWriter::flush()`: invalid write progress")
      }
      self.start += progress
      self.len -= progress
    }
    self.start = BUFFER_PREFIX_SIZE
  }
}

///|
pub impl[W : BinaryWriter] BinaryWriter for BufferedWriter[W]

///|
impl[W : BinaryWriter] BinaryWriterImpl for BufferedWriter[W] with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  let capacity = self.capacity()
  if self.len >= capacity {
    self.flush()
  }
  let write_len = @cmp.minimum(len, capacity - self.len)
  if write_len > self.buf.length() - self.start - self.len {
    self.buf.blit_to(
      self.buf,
      src_offset=self.start,
      dst_offset=BUFFER_PREFIX_SIZE,
      len=self.len,
    )
    self.start = BUFFER_PREFIX_SIZE
  }
  self.buf.blit_from_bytes(self.start + self.len, buf, offset, write_len)
  self.len += write_len
  write_len
}

///|
impl[W : BinaryWriter] BinaryWriterImpl for BufferedWriter[W] with fn name(
  _self,
) {
  "@io.BufferedWriter"
}

///|
impl[W : BinaryWriter] BinaryWriterImpl for BufferedWriter[W] with fn get_controller(
  self,
) {
  self.ctrl
}

///|
impl[W : BinaryWriter] BinaryWriterImpl for BufferedWriter[W] with fn flush_partial_data(
  self,
) {
  self.flush()
  BinaryWriter::flush_partial_data(self.writer)
}

///|
pub extend BufferedWriter with BinaryWriter::{
  write,
  write_reader,
  flush_partial_data,
}
