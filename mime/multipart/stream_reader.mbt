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
const STREAM_READER_BUFFER_SIZE : Int32 = 8192

///|
/// An asynchronous streaming MIME multipart reader over an `@io.BinaryReader`
/// (such as `@http.ServerConnection`, `@http.ClientConnection`, `@fs.File`, or
/// `@io.MemoryPipeRead`), backed by the incremental `Decoder`.
struct StreamReader[R] {
  inner : R
  decoder : Decoder
  buf : FixedArray[Byte]
  mut buf_start : Int32
  mut buf_end : Int32
  mut eof : Bool
  mut active_part_id : Int32
  mut in_part : Bool
  mut done : Bool
  mut pending_start : Int32
  mut pending_end : Int32
}

///|
/// Creates an asynchronous streaming multipart reader over `inner` using
/// `boundary` and optional `limits` (defaulting to `Limits()`).
pub fn[R] StreamReader::StreamReader(
  inner : R,
  boundary~ : StringView,
  limits? : Limits,
) -> StreamReader[R] raise MultipartError {
  let decoder = Decoder(boundary~, limits?)
  {
    inner,
    decoder,
    buf: FixedArray::make(STREAM_READER_BUFFER_SIZE, b'\x00'),
    buf_start: 0,
    buf_end: 0,
    eof: false,
    active_part_id: 0,
    in_part: false,
    done: false,
    pending_start: 0,
    pending_end: 0,
  }
}

///|
/// Compacts any unread tail to index 0 and reads more bytes from `self.inner`.
/// Must only be called when `pending_start == pending_end`.
async fn[R : @io.BinaryReader] StreamReader::fill_buf(
  self : StreamReader[R],
) -> Unit {
  if self.eof {
    return
  }
  let unread = self.buf_end - self.buf_start
  if self.buf_start > 0 {
    if unread > 0 {
      self.buf.blit_to(self.buf, len=unread, src_offset=self.buf_start)
    }
    self.buf_start = 0
    self.buf_end = unread
  }
  let space = self.buf.length() - self.buf_end
  if space <= 0 {
    panic()
  }
  let n = self.inner.read_into(self.buf.mut_view(start=self.buf_end))
  if n == 0 {
    self.eof = true
  } else {
    self.buf_end += n
  }
}

///|
/// Advances to the next part in the multipart stream, returning `Some(part)`
/// or `None` when the closing `--<boundary>--` delimiter is reached.
///
/// Any unread body bytes from the previous `PartReader` are automatically
/// drained, and previously returned `PartReader` handles stop reading from the
/// underlying stream (never reading bytes belonging to subsequent parts; any
/// prefix already buffered locally via `peek` remains local to that handle).
pub async fn[R : @io.BinaryReader] StreamReader::next_part(
  self : StreamReader[R],
) -> PartReader[R]? {
  if self.done {
    return None
  }
  // Drain any unread bytes of the previous part.
  if self.in_part {
    self.pending_start = 0
    self.pending_end = 0
    while self.in_part {
      let view = self.buf.unsafe_reinterpret_as_bytes()[self.buf_start:self.buf_end]
      let (consumed, ev) = self.decoder.step(view, eof=self.eof)
      self.buf_start += consumed
      match ev {
        NeedMoreInput => self.fill_buf()
        Body(_) => ()
        PartEnd => self.in_part = false
        Done => {
          self.in_part = false
          self.done = true
          return None
        }
        PartStart(_) => panic()
      }
    }
  }
  // Advance until the next PartStart or Done.
  while true {
    let view = self.buf.unsafe_reinterpret_as_bytes()[self.buf_start:self.buf_end]
    let (consumed, ev) = self.decoder.step(view, eof=self.eof)
    self.buf_start += consumed
    match ev {
      NeedMoreInput => self.fill_buf()
      PartStart(headers) => {
        self.active_part_id += 1
        self.in_part = true
        self.pending_start = 0
        self.pending_end = 0
        return Some({
          headers,
          reader: self,
          part_id: self.active_part_id,
          ctrl: BinaryReaderController(),
        })
      }
      Done => {
        self.done = true
        return None
      }
      Body(_) | PartEnd => panic()
    }
  }
  None
}

///|
/// A streaming multipart part returned by `StreamReader::next_part`.
///
/// Exposes the part's immutable `headers` directly and implements
/// `@io.BinaryReader` to stream raw body bytes in O(1) memory (for example,
/// directly into `@fs.File::write_reader`).
pub struct PartReader[R] {
  headers : Header
  priv reader : StreamReader[R]
  priv part_id : Int32
  priv ctrl : @io.BinaryReaderController
}

///|
/// Returns the `name` parameter if this part's first `Content-Disposition`
/// header has type `"form-data"`, or `None` if absent or malformed.
pub fn[R] PartReader::form_name(self : PartReader[R]) -> String? {
  self.headers.form_name()
}

///|
/// Returns the sanitized `filename` parameter of this part's first
/// `Content-Disposition` header (stripping POSIX `/` directory prefixes per
/// RFC 7578 section 4.2), or `None` if absent or malformed.
pub fn[R] PartReader::filename(self : PartReader[R]) -> String? {
  self.headers.filename()
}

///|
pub impl[R : @io.BinaryReader] @io.BinaryReader for PartReader[R]

///|
impl[R : @io.BinaryReader] @io.BinaryReaderImpl for PartReader[R] with fn name(
  _self,
) {
  "@multipart.PartReader"
}

///|
impl[R : @io.BinaryReader] @io.BinaryReaderImpl for PartReader[R] with fn get_controller(
  self,
) {
  self.ctrl
}

///|
impl[R : @io.BinaryReader] @io.BinaryReaderImpl for PartReader[R] with fn raw_read_impl(
  self,
  dst,
  offset~,
  max_len~,
) {
  let r = self.reader
  if self.part_id != r.active_part_id || !r.in_part {
    return 0
  }
  if r.pending_start < r.pending_end {
    let avail = r.pending_end - r.pending_start
    let n = if avail < max_len { avail } else { max_len }
    r.buf.blit_to(dst, len=n, src_offset=r.pending_start, dst_offset=offset)
    r.pending_start += n
    if r.pending_start == r.pending_end {
      r.pending_start = 0
      r.pending_end = 0
    }
    return n
  }
  while true {
    let cur_start = r.buf_start
    let view = r.buf.unsafe_reinterpret_as_bytes()[cur_start:r.buf_end]
    let (consumed, ev) = r.decoder.step(view, eof=r.eof)
    r.buf_start += consumed
    match ev {
      Body(chunk) => {
        let clen = chunk.length()
        if clen == 0 {
          continue
        }
        let n = if clen < max_len { clen } else { max_len }
        let chunk_src_offset = chunk.start_offset()
        r.buf.blit_to(
          dst,
          len=n,
          src_offset=chunk_src_offset,
          dst_offset=offset,
        )
        if clen > n {
          r.pending_start = chunk_src_offset + n
          r.pending_end = chunk_src_offset + clen
        }
        return n
      }
      PartEnd => {
        r.in_part = false
        return 0
      }
      NeedMoreInput => r.fill_buf()
      Done => {
        r.in_part = false
        r.done = true
        return 0
      }
      PartStart(_) => panic()
    }
  }
  0
}

///|
pub extend PartReader with @io.BinaryReader::{
  read_into,
  read,
  read_at_least,
  peek,
  peek_at_least,
  read_exactly,
  drop_exactly,
  peek_exactly,
  read_all,
  drop_all,
  read_until,
  peek_until,
}
