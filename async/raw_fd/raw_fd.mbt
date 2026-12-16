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
/// A wrapper around a raw file descriptor that can be used to
/// perform asynchronous IO on the raw file descriptor.
/// This is useful for binding special file descriptors
/// that are not natively supported by `moonbitlang/async`.
#valtype
struct RawFd {
  io : @event_loop.IoHandle
}

///|
#cfg(not(platform="windows"))
fn close_unowned_fd(fd : @fd_util.Fd, context~ : String) -> Unit {
  if @fd_util.fd_is_valid(fd) {
    @fd_util.close(fd, kind=Unknown, context~) catch {
      _ => ()
    }
  }
}

///|
#cfg(platform="windows")
fn close_unowned_fd(fd : @fd_util.Fd, context~ : String) -> Unit {
  if @fd_util.fd_is_valid(fd) {
    // Before `kind_of_fd` succeeds we do not know whether `fd` is a `SOCKET`
    // or a kernel `HANDLE`; try `closesocket` first because `CloseHandle`
    // can succeed on IFS sockets without cleaning up Winsock state, while
    // `closesocket` rejects non-socket handles with `WSAENOTSOCK`.
    @fd_util.close(fd, kind=Socket, context~) catch {
      _ => @fd_util.close(fd, kind=Unknown, context~) catch { _ => () }
    }
  }
}

///|
/// Create a new `RawFd` object from the underlying file descriptor.
/// The ownership of the file descriptor will be transferred to this function,
/// so the file descriptor must not be used or closed directly later,
/// even if creation of `RawFd` object failed.
#cfg(not(platform="windows"))
#alias(new, deprecated)
pub async fn RawFd::RawFd(fd : @fd_util.Fd) -> RawFd {
  let context = "@raw_fd.RawFd::new()"
  let (kind, is_async) = {
    errdefer close_unowned_fd(fd, context~)
    let kind = @event_loop.kind_of_fd(fd, context~)
    let is_async = @fd_util.fd_is_nonblocking(fd, context~)
    (kind, is_async)
  }
  { io: @event_loop.IoHandle::from_fd(fd, kind~, is_async~), }
}

///|
/// Create a new `RawFd` object from the underlying file descriptor.
/// The ownership of the file descriptor will be transferred to this function,
/// so the file descriptor must not be used or closed directly later,
/// even if creation of `RawFd` object failed.
///
/// The file descriptor (`HANDLE`) MUST NOT be overlapped.
#cfg(platform="windows")
#alias(new, deprecated)
pub async fn RawFd::RawFd(fd : @fd_util.Fd) -> RawFd {
  let context = "@raw_fd.RawFd::new()"
  let kind = {
    errdefer close_unowned_fd(fd, context~)
    @event_loop.kind_of_fd(fd, context~)
  }
  { io: @event_loop.IoHandle::from_fd(fd, kind~, is_async=false), }
}

///|
/// Get the underlying file descriptor of a `RawFd` object
pub fn RawFd::fd(self : RawFd) -> @fd_util.Fd {
  self.io.fd()
}

///|
/// Close a raw file descriptor, release associated resource
pub fn RawFd::close(self : RawFd) -> Unit {
  self.io.close()
}

///|
fn MutArrayView::buf(self : MutArrayView[Byte]) -> FixedArray[Byte] = "%arrayview.buf"

///|
/// Read data from a raw fd into `dst`.
/// The number of bytes actually read will be returned,
/// note that the number may be smaller than `dst.length()`.
/// A zero return value indicates EOF.
///
/// `read_into_once` always correspond to exactly one `read` syscall.
/// This is mainly useful for object where `read` boundary is meaningful,
/// such as a UDP socket or a TUN virtual network device.
/// For object with a stream based interface, `@raw_fd.RawFdStream`
/// is more convenient to use and provides richer API.
pub async fn RawFd::read_into_once(
  self : RawFd,
  dst : MutArrayView[Byte],
) -> Int32 {
  self.io.read(
    dst.buf(),
    offset=dst.start_offset(),
    len=dst.length(),
    context="@raw_fd.RawFd::read_into_once()",
  )
}

///|
/// Write data from `data` to a raw file descriptor.
/// The number of bytes actually written will be returned,
/// note that the number may be smaller than `data.length()`.
///
/// `write_once` always correspond to exactly one `write`/`WriteFile` syscall.
/// This is mainly useful for object where `write` boundary is meaningful,
/// such as a UDP socket or a TUN virtual network device.
/// For object with a stream based interface, `@raw_fd.RawFdStream`
/// is more convenient to use and provides richer API.
pub async fn RawFd::write_once(self : RawFd, data : BytesView) -> Int32 {
  let buf = data.data()
  let offset = data.start_offset()
  let len = data.length()
  self.io.write(buf, offset~, len~, context="@raw_fd.RawFd::write_once()")
}

///|
/// A wrapper around a raw file descriptor that can be used to
/// perform asynchronous stream-based IO on the raw file descriptor
/// via the `@io.BinaryReader`/`@io.BinaryWriter` interfaces.
/// This is useful for binding special file descriptors
/// that are not natively supported by `moonbitlang/async`.
struct RawFdStream {
  io : @event_loop.IoHandle
  reader_ctrl : @io.BinaryReaderController
  writer_ctrl : @io.BinaryWriterController
}

///|
/// Create a new `RawFdStream` object from the underlying file descriptor.
/// The ownership of the file descriptor will be transferred to this function,
/// so the file descriptor must not be used or closed directly later,
/// even if creation of `RawFdStream` object failed.
#cfg(not(platform="windows"))
pub async fn RawFdStream::RawFdStream(fd : @fd_util.Fd) -> RawFdStream {
  let context = "@raw_fd.RawFdStream()"
  let (kind, is_async) = {
    errdefer close_unowned_fd(fd, context~)
    let kind = @event_loop.kind_of_fd(fd, context~)
    let is_async = @fd_util.fd_is_nonblocking(fd, context~)
    (kind, is_async)
  }
  {
    io: @event_loop.IoHandle::from_fd(fd, kind~, is_async~),
    reader_ctrl: BinaryReaderController(),
    writer_ctrl: BinaryWriterController(),
  }
}

///|
/// Create a new `RawFdStream` object from the underlying file descriptor.
/// The ownership of the file descriptor will be transferred to this function,
/// so the file descriptor must not be used or closed directly later,
/// even if creation of `RawFdStream` object failed.
///
/// The file descriptor (`HANDLE`) MUST NOT be overlapped.
#cfg(platform="windows")
pub async fn RawFdStream::RawFdStream(fd : @fd_util.Fd) -> RawFdStream {
  let context = "@raw_fd.RawFdStream()"
  let kind = {
    errdefer close_unowned_fd(fd, context~)
    @event_loop.kind_of_fd(fd, context~)
  }
  {
    io: @event_loop.IoHandle::from_fd(fd, kind~, is_async=false),
    reader_ctrl: BinaryReaderController(),
    writer_ctrl: BinaryWriterController(),
  }
}

///|
/// Get the underlying file descriptor of a `RawFdStream` object
pub fn RawFdStream::fd(self : RawFdStream) -> @fd_util.Fd {
  self.io.fd()
}

///|
/// Close a raw file descriptor, release associated resource
pub fn RawFdStream::close(self : RawFdStream) -> Unit {
  self.io.close()
}

///|
pub impl @io.BinaryReader for RawFdStream

///|
impl @io.BinaryReaderImpl for RawFdStream with fn name(_self) {
  "@raw_fd.RawFdStream"
}

///|
impl @io.BinaryReaderImpl for RawFdStream with fn get_controller(self) {
  self.reader_ctrl
}

///|
impl @io.BinaryReaderImpl for RawFdStream with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  self.io.read(
    buf,
    offset~,
    len=max_len,
    context="impl @io.BinaryReader for @raw_fd.RawFdStream",
  )
}

///|
pub extend RawFdStream with @io.BinaryReader::{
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
pub impl @io.BinaryWriter for RawFdStream

///|
impl @io.BinaryWriterImpl for RawFdStream with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  self.io.write(
    buf,
    offset~,
    len~,
    context="impl @io.BinaryWriter for @raw_fd.RawFdStream",
  )
}

///|
impl @io.BinaryWriterImpl for RawFdStream with fn name(_self) {
  "@raw_fd.RawFdStream"
}

///|
impl @io.BinaryWriterImpl for RawFdStream with fn get_controller(self) {
  self.writer_ctrl
}

///|
impl @io.BinaryWriterImpl for RawFdStream with fn flush_partial_data(self) {
  ignore(self)
}

///|
pub extend RawFdStream with @io.BinaryWriter::{write, write_reader}
