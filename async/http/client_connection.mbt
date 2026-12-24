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
priv enum ClientTransport {
  Plain(@socket.Tcp)
  Proxied(ClientConnection)
}

///|
priv struct PhysicalConnection {
  start_time : Int64
  transport : ClientTransport
  tls : @tls.Tls?
}

///|
fn ClientTransport::streams(
  self : ClientTransport,
) -> (&@io.BinaryReader, &@io.BinaryWriter) {
  match self {
    Plain(conn) => (conn, conn)
    Proxied(proxy) => (proxy, proxy)
  }
}

///|
/// Simple HTTP client which connect to a remote host via TCP
pub struct ClientConnection {
  /// A builtin text view for reading UTF-8 encoded response body
  /// and writing UTF-8 encoded request payload directly
  text : @io.Utf8TextView
  priv reader : Reader
  priv physical : PhysicalConnection
  priv mut lease : Lease?
  priv mut closed : Bool
  priv mut reusable : Bool
  priv sender : Sender
  priv mut request_method : RequestMethod?
  /// whether automatic decompression should be enabled for current request
  priv mut auto_decompress : Bool
}

///|
/// Error raised when the proxy responded with a non-2XX response code
#derive(@debug.Debug, @json.ToJson)
pub suberror ProxyError {
  ProxyError(ResponseHeader)
}

///|
async fn ClientConnection::connect(
  host : StringView,
  headers~ : Headers = Map([]),
  protocol~ : Protocol = Https,
  proxy? : Proxy,
  trust~ : @tls.TrustedRoot = SystemRoot,
) -> ClientConnection {
  let (hostname, port) = resolve_host(host, protocol~)
  let physical = PhysicalConnection::connect(
    hostname,
    port,
    protocol,
    proxy,
    trust~,
  )
  physical.checkout(host, headers)
}

///|
async fn PhysicalConnection::connect(
  hostname : StringView,
  port : UInt16,
  protocol : Protocol,
  proxy : Proxy?,
  trust~ : @tls.TrustedRoot = SystemRoot,
) -> PhysicalConnection {
  let transport = if proxy is Some(proxy) {
    let conn = (proxy.setup)(hostname, port)
    guard !conn.closed &&
      conn.sender.mode is PassThrough &&
      conn.reader.body is PassThrough else {
      conn.close()
      raise Failure("proxy connection not properly set to passthrough mode")
    }
    Proxied(conn)
  } else {
    Plain(@socket.Tcp::connect_to_host(hostname, port~))
  }
  errdefer transport.close()
  let tls = match protocol {
    Http => None
    Https => {
      let (transport_read, transport_write) = transport.streams()
      // HTTP has its own message delimiter so TLS shutdown is unnecessary.
      // Many realworld HTTP server does not perform proper TLS shutdown.
      let tls = @tls.Tls::client_from_pair(
        transport_read,
        transport_write,
        host=hostname.to_owned(),
        trust~,
        require_shutdown=false,
      )
      Some(tls)
    }
  }
  { transport, tls, start_time: @event_loop.now(), }
}

///|
// Give each borrower its own HTTP state and text view. Old handles never
// become valid again, even if the physical connection is checked out again.
fn PhysicalConnection::checkout(
  self : PhysicalConnection,
  host : StringView,
  headers : Headers,
  lease? : Lease,
) -> ClientConnection {
  let user_agent = headers.get("User-Agent")
  let (transport_read, transport_write) = match self.tls {
    None => self.transport.streams()
    Some(tls) => (tls as &@io.BinaryReader, tls as &@io.BinaryWriter)
  }
  let reader = Reader::new(transport_read)
  let sender = Sender::client(transport_write, host~, user_agent?, headers~)
  let client = {
    text: @io.Utf8TextView::new_uninitialized(),
    physical: self,
    lease,
    closed: false,
    reusable: lease is Some(_) && !connection_token(headers, "close"),
    reader,
    sender,
    request_method: None,
    auto_decompress: false,
  }
  client.text.set_inner(client)
  client
}

///|
/// Create a new HTTP client by connecting to a remote host.
/// Host should be specified via `protocol://host[:port]`,
/// where `protocol` is one of `http` or `https`.
/// If `protocol` is `https`, a TLS connection will be established,
/// and the certificate of the remote peer will be verified.
///
/// If the protocol is `https`, `trust` will determine the trusted root for cert validation.
/// See `@tls.TrustedRoot` for more details.
///
/// `headers` can be used to specify persistent headers for the client,
/// i.e. all requests made from this client will share these headers.
/// The ownership of `headers` will be transferred to the new client,
/// so `headers` should not be used by the caller later.
/// The following headers must not be specified in `headers`:
///
/// - Host
/// - Content-Length, Transfer-Encoding, Accept-Encoding
///
/// `User-Agent` may be specified to override the library default.
///
/// If `proxy` is present, the connection is established through that proxy.
/// See `@http.Proxy` for details.
#alias(new, deprecated)
pub async fn ClientConnection::ClientConnection(
  uri : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
  trust? : @tls.TrustedRoot,
) -> ClientConnection {
  let (protocol, host, path) = resolve_url(uri)
  guard path is "/" else { raise InvalidFormat }
  ClientConnection::connect(host, protocol~, headers~, proxy?, trust?)
}

///|
fn ClientTransport::close(self : ClientTransport) -> Unit {
  match self {
    Plain(conn) => conn.close()
    Proxied(proxy) => proxy.close()
  }
}

///|
fn PhysicalConnection::close(self : PhysicalConnection) -> Unit {
  if self.tls is Some(tls) {
    tls.close()
  }
  self.transport.close()
}

///|
/// Return a fully consumed, persistent connection to its client pool.
/// Standalone connections, tunnels, and incomplete exchanges are closed.
/// This function is idempotent: it is safe to call `.close()` multiple times,
/// only the first `.close()` call takes effect.
pub fn ClientConnection::close(self : ClientConnection) -> Unit {
  guard !self.closed else { return }
  self.closed = true
  self.text.close()
  if self.lease is Some(lease) {
    self.lease = None
    if self.reusable &&
      self.request_method is None &&
      self.sender.mode is SendingHeader &&
      self.reader.body is Empty &&
      self.reader.ctrl.buffered().is_empty() {
      lease.release(self.physical)
      return
    }
    self.physical.close()
    lease.detach()
  } else {
    self.physical.close()
  }
}

///|
fn ClientConnection::check_open(self : ClientConnection) -> Unit raise {
  guard !self.closed else { raise Failure("HTTP connection is closed") }
}

///|
// Once an operation fails, even a subsequent successful request on the
// same handle cannot establish that the byte stream is synchronized.
fn ClientConnection::disable_reuse(self : ClientConnection) -> Unit {
  self.reusable = false
}

///|
pub impl @io.BinaryReader for ClientConnection

///|
impl @io.BinaryReaderImpl for ClientConnection with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  self.check_open()
  errdefer self.disable_reuse()
  @io.BinaryReaderImpl::raw_read_impl(self.reader, buf, offset~, max_len~)
}

///|
impl @io.BinaryReaderImpl for ClientConnection with fn name(_self) {
  "@http.ClientConnection"
}

///|
impl @io.BinaryReaderImpl for ClientConnection with fn get_controller(self) {
  @io.BinaryReaderImpl::get_controller(self.reader)
}

///|
pub extend ClientConnection with @io.BinaryReader::{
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
/// Get the trailer of current response message.
///
/// MUST be called AFTER all content of current message body has been read,
/// and BEFORE reading the next response, otherwise this method will crash immediately.
///
/// If the message is not chunk encoded, an empty header map will be returned.
pub fn ClientConnection::trailer(self : ClientConnection) -> Headers {
  self.reader.trailer.unwrap()
}

///|
/// Write data to the body of the request currently being sent.
/// All writer API must be called after `send_request`.
/// `end_request` must be called after all content of response body has been sent.
///
/// Writing to `@http.ClientConnection` MAY be buffered,
/// call `flush` manually to ensure data is delivered to the remote peer.
pub impl @io.BinaryWriter for ClientConnection

///|
impl @io.BinaryWriterImpl for ClientConnection with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  self.check_open()
  errdefer self.disable_reuse()
  guard! !(self.sender.mode is SendingHeader)
  @io.BinaryWriterImpl::raw_write_impl(self.sender, buf, offset~, len~)
}

///|
impl @io.BinaryWriterImpl for ClientConnection with fn name(_self) {
  "@http.ClientConnection"
}

///|
impl @io.BinaryWriterImpl for ClientConnection with fn get_controller(self) {
  @io.BinaryWriterImpl::get_controller(self.sender)
}

///|
impl @io.BinaryWriterImpl for ClientConnection with fn flush_partial_data(self) {
  self.check_open()
  errdefer self.disable_reuse()
  @io.BinaryWriter::flush_partial_data(self.sender)
}

///|
pub impl @io.BinaryWriter for ClientConnection with fn write_reader(
  self,
  reader,
) {
  self.check_open()
  errdefer self.disable_reuse()
  guard! !(self.sender.mode is SendingHeader)
  self.sender.optimized_write_reader(reader) catch {
    @io.ReaderError::_ as err => raise err
    err =>
      raise @io.WriterError::TransportError(
        err,
        context="@http.ClientConnection",
      )
  }
}

///|
pub extend ClientConnection with @io.BinaryWriter::{
  write,
  write_reader,
  flush_partial_data,
}

///|
/// End the body of the request currently being sent,
/// and obtain response from the server.
/// Should be called immediately after request body is fully sent.
///
/// Only the header of the response will be received and returned,
/// the response body can be read through `ClientConnection` as an `@io.BinaryReader`,
/// or through `client.text` as an `@io.TextReader`.
///
/// If the body of the last response is still not consumed,
/// it will be discarded.
///
/// `1XX` response, except for `101 Switching Protocol`,
/// will be automatically processed and discarded,
/// and the returned response is always the final response (or `101`).
/// `on_informational_response`, if present,
/// will be invoked for every skipped `1XX` informational response.
pub async fn ClientConnection::end_request(
  self : ClientConnection,
  on_informational_response? : async (ResponseHeader) -> Unit,
) -> ResponseHeader {
  self.check_open()
  errdefer self.disable_reuse()
  self.sender.end_body()
  for ;; {
    self.reader.skip_body()
    let response = self.reader.read_response(
      request_method=self.request_method,
      auto_decompress=self.auto_decompress,
    )
    if !self.reader.persistent {
      self.reusable = false
    }
    if response.code is (100 | 102..<200) {
      if on_informational_response is Some(callback) {
        callback(response)
      }
      continue
    }
    self.request_method = None
    self.auto_decompress = false
    break response
  }
}

///|
/// Send a HTTP request to the server.
/// Only the header of the request will be sent,
/// the request body can be sent through `ClientConnection` as an `@io.BinaryWriter`,
/// or through `client.text` as an `@io.TextWriter`.
/// Once request body has been sent,
/// `end_request` must be called to complete the request and obtain response from the server.
///
/// After performing a request,
/// the next request MUST NOT be made before the request is completed via `end_request`.
///
/// In addition to headers in `ClientConnection::connect`,
/// extra HTTP headers can be passed via `extra_headers`.
/// The following headers is automatically set by `request`,
/// and must not be specified in `extra_headers`:
///
/// - Host
/// - Transfer-Encoding
///
/// If `Content-Length` is present in `extra_headers`,
/// it should be the total length of the request body.
/// The request body can still be sent incrementally,
/// but if the actual body being sent is shorter and longer than the provided length,
/// an error will be raised.
pub async fn ClientConnection::request(
  self : ClientConnection,
  meth : RequestMethod,
  path : StringView,
  extra_headers~ : Headers = Map([]),
) -> Unit {
  self.check_open()
  errdefer self.disable_reuse()
  if connection_token(extra_headers, "close") {
    self.reusable = false
  }
  self.request_method = Some(meth)
  self.auto_decompress = self.sender.send_request(meth, path, extra_headers~)
}

///|
/// Skip the body of the response currently being produced,
/// so that the next request can be made.
pub async fn ClientConnection::skip_response_body(
  self : ClientConnection,
) -> Unit {
  self.check_open()
  errdefer self.disable_reuse()
  self.reader.skip_body()
}

///|
/// Let the client enter "pass through" mode,
/// where the client serve as a TCP tunnel (maybe TLS encrypted) directly.
/// This is useful for the special `CONNECT` HTTP request and HTTP protocol upgrade.
///
/// In passthrough mode,
/// Read/write the client becomes direct read/write on the underlying connection,
/// and only its `@io.BinaryReader` and `@io.BinaryWriter` APIs may be used.
///
/// When entering pass through mode,
/// the client must be in a clean state
/// (i.e. not in the middle of sending a request).
/// Unread data from the body of the last response will be discarded.
/// The tunnel immediately stops counting towards the client's connection limit.
pub async fn ClientConnection::enter_passthrough_mode(
  self : ClientConnection,
) -> Unit {
  self.check_open()
  self.disable_reuse()
  guard! self.sender.mode is SendingHeader
  self.reader.enter_passthrough_mode()
  self.sender.enter_passthrough_mode()
  if self.lease is Some(lease) {
    self.lease = None
    lease.detach()
  }
}
