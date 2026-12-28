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
/// TLS related error
#derive(@debug.Debug, @json.ToJson)
suberror TlsError {
  TlsError(String)
}

///|
pub impl Show for TlsError with fn to_string(self) {
  let TlsError(msg) = self
  msg
}

///|
pub extend TlsError with Show::{to_string}

///|
fn decode_pem_certificates(pem : BytesView) -> Array[Bytes] raise TlsError {
  let blocks = @pem.decode(pem) catch {
    err => raise TlsError("invalid PEM in custom root certificate file: \{err}")
  }
  let certs = []
  for block in blocks {
    if block.label == "CERTIFICATE" {
      if block.bytes.is_empty() {
        raise TlsError(
          "empty PEM certificate block in custom root certificate file",
        )
      }
      certs.push(block.bytes)
    }
  }
  guard !certs.is_empty() else {
    raise TlsError("no PEM certificate found in custom root certificate file")
  }
  certs
}

///|
/// Create a TLS client that read from write to `inner`.
/// `client` will block until TLS handshake to remote server completed.
///
/// `trust` specifies which servers are trusted and how certificate validation is performed.
/// See `TrustedRoot` for more details. The default is `SystemRoot`.
///
/// If `host` is present, it will be used to verify the peer's certificate.
///
/// If `host` is present and `sni` is `true` (`true` by default),
/// Server Name Indication (SNI) field of TLS will be set to `host`.
/// `sni=false` is currently unsupported on Windows.
///
/// If `require_shutdown` is `true` (`true` by default),
/// the TLS connection will raise an error if the peer closes the underlying transport
/// without performing normal TLS shutdown.
/// If the client is the side that initiates termination,
/// `.shutdown()` should be called so that the remote peer can reliably detect termination.
///
/// TLS shutdown is necessary to safely detect termination of the TLS stream,
/// however protocols with their own message delimiter, such as HTTP,
/// does not rely on TLS to detect stream termination.
/// In this case, TLS shutdown is not necessary.
pub async fn[Inner : @io.BinaryReader + @io.BinaryWriter] Tls::client(
  inner : Inner,
  host? : String,
  sni~ : Bool = true,
  require_shutdown~ : Bool = true,
  trust? : TrustedRoot,
) -> Tls {
  Tls::client_from_pair(inner, inner, host?, sni~, require_shutdown~, trust?)
}

///|
pub impl @io.BinaryReader for Tls

///|
pub extend Tls with @io.BinaryReader::{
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
pub impl @io.BinaryWriter for Tls

///|
impl @io.BinaryWriterImpl for Tls with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  // One application write can span several TLS records, and a single
  // record can require multiple flushes before the TLS library is done.
  let lock = self.transport.write_lock
  lock.acquire()
  defer lock.release()
  guard !self.closed && !self.shutdown else { raise @io.UnexpectedEof }
  for written = 0; written < len; {
    let n = self.write_some(buf, offset=offset + written, len=len - written)
    continue written + n
  }
  len
}

///|
impl @io.BinaryWriterImpl for Tls with fn flush_partial_data(self) {
  self.transport.write_lock.acquire()
  defer self.transport.write_lock.release()
  @io.BinaryWriter::flush_partial_data(self.transport.writer)
}

///|
pub extend Tls with @io.BinaryWriter::{write, write_reader, flush_partial_data}

///|
/// Initiate graceful TLS shutdown. Call this before `close` when initiating
/// shutdown, then read until EOF to receive any pending data and the peer's
/// reply. A read that receives the peer's close_notify replies automatically.
///
/// TLS shutdown lets the peer detect truncation. Protocols with their own
/// message delimiters, such as HTTP with Content-Length, may omit it.
///
/// Do not call `shutdown` after a TLS error. Always call `close` to release
/// resources, even after a successful shutdown.
pub async fn Tls::shutdown(self : Tls) -> Unit {
  self.transport.write_lock.acquire()
  defer self.transport.write_lock.release()
  self.shutdown_locked()
}
