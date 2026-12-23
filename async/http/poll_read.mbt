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
priv enum TcpReadStatus {
  WouldBlock
  HasData
  Eof
}

///|
/// Probe for new data or EOF beyond the bytes already buffered by TCP.
/// The caller must have exclusive read access until the probe finishes.
async fn poll_read(conn : @socket.Tcp) -> TcpReadStatus nocancel {
  let ctrl = @io.BinaryReaderImpl::get_controller(conn as &@io.BinaryReader)
  let probe = @coroutine.spawn(() => {
    ignore(conn.peek_at_least(ctrl.buffered().length() + 1))
  })
  // FIFO scheduling gives the probe one read attempt. Immediate completion
  // survives cancellation, while a pending read is cancelled and joined
  // before control returns to the caller, even if the caller was cancelled.
  @coroutine.pause_nocancel()
  probe.cancel()
  try @coroutine.protect_from_cancel(() => probe.wait()) catch {
    @io.UnexpectedEof => Eof
    err => raise err
  } noraise {
    Continue => HasData
    Cancelled => WouldBlock
  }
}
