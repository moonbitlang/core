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
fn unix_addr(path : StringView) -> Bytes raise InvalidAddr {
  let path_bytes = @utf8.encode(path)
  guard !path_bytes.is_empty() else { raise InvalidAddr }
  let addr_size = @event_loop.unix_addr_size(path_bytes.length())
  guard addr_size > 0 else { raise InvalidAddr }
  let addr = Bytes::make(addr_size, 0)
  guard @event_loop.init_unix_addr(addr, path_bytes) == 0 else {
    raise InvalidAddr
  }
  addr
}

///|
fn make_unix_socket(context~ : String) -> @fd_util.Fd raise {
  let sock = @event_loop.make_unix_stream_socket()
  if !@fd_util.fd_is_valid(sock) {
    @os_error.check_errno(context)
  }
  sock
}

///|
/// A bidirectional byte stream connected to a local AF_UNIX endpoint.
///
/// This type is available on native Linux, macOS, and supported Windows
/// systems. It does not expose ancillary messages or descriptor passing.
struct UnixStream {
  io : @event_loop.IoHandle
  reader_ctrl : @io.BinaryReaderController
  writer_ctrl : @io.BinaryWriterController
}

///|
fn UnixStream::from_io(io : @event_loop.IoHandle) -> UnixStream {
  {
    io,
    reader_ctrl: BinaryReaderController(),
    writer_ctrl: BinaryWriterController(),
  }
}

///|
/// Open a connection to a pathname AF_UNIX stream socket.
///
/// On Windows, AF_UNIX requires Windows 10 version 1803 or later and the path
/// is a UTF-8 Windows filesystem path. WebAssembly targets are not supported.
pub async fn UnixStream::connect(path : StringView) -> UnixStream {
  let context = "@socket.UnixStream::connect()"
  let addr = unix_addr(path)
  let sock = make_unix_socket(context~)
  let io = @event_loop.IoHandle::from_fd(sock, kind=Socket)
  errdefer io.close()
  io.connect_unix_stream(addr, context~)
  UnixStream::from_io(io)
}

///|
/// Close a local stream connection and release its socket.
pub fn UnixStream::close(self : UnixStream) -> Unit {
  self.io.close()
}

///|
/// Get the underlying file descriptor or Windows socket handle.
pub fn UnixStream::fd(self : UnixStream) -> @fd_util.Fd {
  self.io.fd()
}

///|
/// A listener accepting connections from a pathname AF_UNIX stream socket.
struct UnixListener {
  io : @event_loop.IoHandle
}

///|
/// Bind and listen on a pathname AF_UNIX stream socket.
///
/// Closing the listener closes the socket but leaves its filesystem entry in
/// place. Remove a stale entry explicitly before binding the same path again.
/// On Windows, AF_UNIX requires Windows 10 version 1803 or later and the path
/// is a UTF-8 Windows filesystem path. WebAssembly targets are not supported.
pub async fn UnixListener::bind(path : StringView) -> UnixListener {
  let context = "@socket.UnixListener::bind()"
  let addr = unix_addr(path)
  let sock = make_unix_socket(context~)
  let io = @event_loop.IoHandle::from_fd(sock, kind=Socket, read_only=true)
  errdefer io.close()
  io.bind(addr, context~)
  if listen_ffi(sock) != 0 {
    @os_error.check_errno(context)
  }
  { io, }
}

///|
/// Accept the next connection on this listener.
///
/// Wait for at most one connection at a time on each listener.
pub async fn UnixListener::accept(self : UnixListener) -> UnixStream {
  let context = "@socket.UnixListener::accept()"
  UnixStream::from_io(self.io.accept_unix_stream(context~))
}

///|
/// Close the listening socket. Its filesystem entry is not removed.
pub fn UnixListener::close(self : UnixListener) -> Unit {
  self.io.close()
}

///|
/// Get the underlying file descriptor or Windows socket handle.
pub fn UnixListener::fd(self : UnixListener) -> @fd_util.Fd {
  self.io.fd()
}

///|
pub impl @io.BinaryReader for UnixStream

///|
impl @io.BinaryReaderImpl for UnixStream with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  self.io.read(
    buf,
    offset~,
    len=max_len,
    context="impl @io.BinaryReader for @socket.UnixStream",
  )
}

///|
impl @io.BinaryReaderImpl for UnixStream with fn name(_self) {
  "@socket.UnixStream"
}

///|
impl @io.BinaryReaderImpl for UnixStream with fn get_controller(self) {
  self.reader_ctrl
}

///|
pub extend UnixStream with @io.BinaryReader::{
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

///|
pub impl @io.BinaryWriter for UnixStream

///|
impl @io.BinaryWriterImpl for UnixStream with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  self.io.write(
    buf,
    offset~,
    len~,
    context="impl @io.BinaryWriter for @socket.UnixStream",
  )
}

///|
impl @io.BinaryWriterImpl for UnixStream with fn name(_self) {
  "@socket.UnixStream"
}

///|
impl @io.BinaryWriterImpl for UnixStream with fn get_controller(self) {
  self.writer_ctrl
}

///|
impl @io.BinaryWriterImpl for UnixStream with fn flush_partial_data(self) {
  ignore(self)
}

///|
pub extend UnixStream with @io.BinaryWriter::{write, write_reader}
