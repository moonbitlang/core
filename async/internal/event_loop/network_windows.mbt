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
#cfg(platform="windows")
fn gai_error_to_string(code : Int32) -> String {
  @errno_util.errno_to_string(code)
}

///|
#cfg(any(target="wasm", platform="windows"))
async fn IoHandle::recvfrom_windows(
  handle : IoHandle,
  buf : FixedArray[Byte],
  offset~ : Int32,
  len~ : Int32,
  addr~ : Bytes,
  context~ : String,
) -> Int32 {
  let result = IoResult::for_socket_with_addr_read(
    buf,
    offset~,
    len~,
    flags=0,
    addr~,
  )
  defer result.free()
  handle.generic_read_windows(result, context~)
}

///|
/// Receive a new UDP packet from the UDP socket `handle`.
/// The content of the packet would be written to `buf[offset:offset+len]`,
/// while the source address of the packet would be written to `addr`.
#cfg(platform="windows")
pub async fn IoHandle::recvfrom(
  handle : IoHandle,
  buf : FixedArray[Byte],
  offset~ : Int32,
  len~ : Int32,
  addr~ : Bytes,
  context~ : String,
) -> Int32 {
  @coroutine.check_cancellation()
  check_io_buf_range(buf.length(), offset, len, context)
  handle.recvfrom_windows(buf, offset~, len~, addr~, context~)
}

///|
#cfg(any(target="wasm", platform="windows"))
async fn IoHandle::sendto_windows(
  handle : IoHandle,
  buf : Bytes,
  offset~ : Int32,
  len~ : Int32,
  addr~ : Bytes,
  context~ : String,
) -> Int32 {
  let result = IoResult::for_socket_with_addr_write(
    buf,
    offset~,
    len~,
    flags=0,
    addr~,
  )
  defer result.free()
  handle.generic_write_windows(result, context~)
}

///|
/// Send a UDP packet to `addr` using the UDP socket `handle`
#cfg(platform="windows")
pub async fn IoHandle::sendto(
  handle : IoHandle,
  buf : Bytes,
  offset~ : Int32,
  len~ : Int32,
  addr~ : Bytes,
  context~ : String,
) -> Int32 {
  @coroutine.check_cancellation()
  check_io_buf_range(buf.length(), offset, len, context)
  handle.sendto_windows(buf, offset~, len~, addr~, context~)
}

///|
#cfg(platform="windows")
#borrow(sock)
extern "C" fn connect_windows(sock : @fd_util.Fd, result : IoResult) -> Int32 = "moonbit_rt_async_connect"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
#borrow(sock)
fn IoResultHandle::connect_ffi(
  sock : @fd_util.Fd,
  result : IoResultHandle,
) -> Int32 = "moonbitlang/async" "socket/connect/windows"

///|
#cfg(target="wasm")
fn connect_windows(sock : @fd_util.Fd, result : IoResult) -> Int32 {
  IoResultHandle::connect_ffi(sock, result.handle)
}

///|
#cfg(platform="windows")
#borrow(sock)
extern "C" fn setup_connected_socket_ffi(sock : @fd_util.Fd) -> Int32 = "moonbit_rt_setup_connected_socket"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
#borrow(sock)
fn setup_connected_socket_ffi(sock : @fd_util.Fd) -> Int32 = "moonbitlang/async" "socket/setup_connected_socket/windows"

///|
#cfg(any(target="wasm", platform="windows"))
async fn IoHandle::connect_windows(
  handle : IoHandle,
  addr : Bytes,
  context~ : String,
) -> Unit {
  let result = IoResult::for_connect(addr)
  defer result.free()
  if 0 == connect_windows(handle.fd, result) {
    if !@errno_util.is_nonblocking_io_error() {
      @os_error.check_errno(context)
    }
    handle.wait_write_result(result, context~)
    ignore(result.status(handle.fd, context~))
  }
  if setup_connected_socket_ffi(handle.fd) < 0 {
    @os_error.check_errno(context)
  }
}

///|
/// Connect to an AF_UNIX stream socket asynchronously on Windows.
#cfg(all(target="native", platform="windows"))
pub async fn IoHandle::connect_unix_stream(
  handle : IoHandle,
  addr : Bytes,
  context~ : String,
) -> Unit {
  let job = Job::unix_connect(handle.fd, addr)
  defer job.free()
  ignore(perform_job_in_worker(job, context~, cancellable=true))
}

///|
/// Accept an AF_UNIX connection on Windows without relying on AcceptEx.
#cfg(all(target="native", platform="windows"))
pub async fn IoHandle::accept_unix_stream(
  handle : IoHandle,
  context~ : String,
) -> IoHandle {
  guard! handle.read is Idle
  handle.read = Submitted
  defer {
    handle.read = Idle
  }
  let job = Job::unix_accept(handle.fd)
  defer job.free()
  ignore(perform_job_in_worker(job, context~, cancellable=true))
  let accepted = job.unix_accept_result()
  IoHandle::from_fd(accepted, kind=Socket)
}

///|
/// Connect to remote peer at `addr` asynchronously on a TCP Socket
#cfg(platform="windows")
pub async fn IoHandle::connect(
  handle : IoHandle,
  addr : Bytes,
  context~ : String,
) -> Unit {
  @coroutine.check_cancellation()
  handle.connect_windows(addr, context~)
}

///|
#cfg(platform="windows")
#borrow(server_sock, conn_sock)
extern "C" fn accept_windows_ffi(
  server_sock : @fd_util.Fd,
  conn_sock : @fd_util.Fd,
  result : IoResult,
) -> Int32 = "moonbit_rt_async_accept"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
#borrow(server_sock, conn_sock)
fn IoResultHandle::accept_ffi(
  server_sock : @fd_util.Fd,
  conn_sock : @fd_util.Fd,
  result : IoResultHandle,
) -> Int32 = "moonbitlang/async" "socket/accept/windows"

///|
#cfg(target="wasm")
fn accept_windows_ffi(
  server_sock : @fd_util.Fd,
  conn_sock : @fd_util.Fd,
  result : IoResult,
) -> Int32 {
  IoResultHandle::accept_ffi(server_sock, conn_sock, result.handle)
}

///|
#cfg(platform="windows")
#borrow(listen_sock, accept_sock)
extern "C" fn setup_accepted_socket_ffi(
  listen_sock : @fd_util.Fd,
  accept_sock : @fd_util.Fd,
) -> Int32 = "moonbit_rt_setup_accepted_socket"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
#borrow(listen_sock, accept_sock)
fn setup_accepted_socket_ffi(
  listen_sock : @fd_util.Fd,
  accept_sock : @fd_util.Fd,
) -> Int32 = "moonbitlang/async" "socket/setup_accepted_socket/windows"

///|
/// Accept a new connection from a TCP server socket on Windows.
/// On Windows, `AcceptEx` requires the caller to provide a bound connection socket.
#cfg(any(target="wasm", platform="windows"))
pub async fn IoHandle::accept_windows(
  handle : IoHandle,
  conn_sock : IoHandle,
  addr : Bytes,
  context~ : String,
) -> Unit {
  @coroutine.check_cancellation()
  let result = IoResult::for_accept(addr.length())
  defer result.free()
  if 0 == accept_windows_ffi(handle.fd, conn_sock.fd, result) {
    if !@errno_util.is_nonblocking_io_error() {
      @os_error.check_errno(context)
    }
    handle.wait_read_result(result, context~)
    ignore(result.status(handle.fd, context~))
  }
  result.get_accept_peer_addr(addr)
  if setup_accepted_socket_ffi(handle.fd, conn_sock.fd) < 0 {
    @os_error.check_errno(context)
  }
}
