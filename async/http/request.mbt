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
/// Supported HTTP protocols
#derive(Eq, Hash)
priv enum Protocol {
  Http
  Https
}

///|
/// The default port of a HTTP protocol
#cfg(any(target="native", target="wasm"))
fn Protocol::default_port(p : Protocol) -> UInt16 {
  match p {
    Http => 80
    Https => 443
  }
}

///|
fn resolve_url(uri : StringView) -> (Protocol, String, StringView) raise {
  let (protocol, uri) = lexmatch uri {
    (re"^http://", after=rest) => (Http, rest)
    (re"^https://", after=rest) => (Https, rest)
    _ => {
      guard uri.before("://") is Some(scheme) else { raise InvalidFormat }
      raise UnsupportedProtocol(scheme.to_owned())
    }
  }
  let uri = match uri.find_code_unit('#') {
    Some(i) => uri[:i]
    None => uri
  }
  let (host, path) : (StringView, StringView) = match
    uri.find_by(c => c is ('/' | '?')) {
    Some(i) => {
      let (host, rest) = uri.split_at(i)
      if rest is ['/', ..] {
        (host, rest)
      } else {
        (host, "/\{rest}")
      }
    }
    None => (uri, "/")
  }
  guard !host.is_empty() else { raise InvalidFormat }
  (protocol, host.to_owned(), path)
}

///|
#cfg(any(target="native", target="wasm"))
fn resolve_host(
  host : StringView,
  protocol~ : Protocol,
) -> (StringView, UInt16) raise {
  if host =~ (
      re"^" +
      (re".*" as host) +
      re":" +
      (re"[0-9]+" as port_str) +
      re"$"
    ) {
    let port = @string.parse_int(port_str) catch { _ => raise InvalidFormat }
    guard port is (1..<65536) else { raise InvalidFormat }
    (host, port.to_uint16())
  } else {
    (host, protocol.default_port())
  }
}

///|
/// Perform a generic HTTP request to `uri`. Return the connection assigned for this request.
/// The caller should first write request body to the connection through the `@io.BinaryWriter` interface
/// (or through the `@io.TextWriter` interface using the builtin `.text` view),
/// then call `.end_request()` to finish the request and obtain server response,
/// and finally read response message body through the `@io.BinaryReader` interface
/// (or through the `@io.TextReader` interface using the builtin `.text` view) on the connection.
/// 
/// The returned connection must be closed after finishing the request.
///
/// For requests with short message body,
/// `@http.request_binary`/`@http.request_text`/`@http.request_json` can be used to
/// automatically collect request/response body.
///
/// For common request methods, `@http.get`, `@http.post` etc. can be used instead.
pub async fn request_stream(
  meth : RequestMethod,
  uri : StringView,
  headers~ : Headers = {},
  proxy? : Proxy,
) -> ClientConnection {
  let (protocol, host, path) = resolve_url(uri)
  let client = ClientConnection::connect(host, protocol~, proxy?)
  errdefer client.close()
  client.request(meth, path, extra_headers=headers)
  client
}

///|
/// Perform a single HTTP request to `uri` with binary request body.
/// Supported protocols are `http://` and `https://`.
/// The HTTP response message and the whole response body will be returned.
///
/// `proxy`, if present, specifies the proxy to use for this request.
/// See `@http.ClientConnection(..)` for more details.
/// `proxy` is not supported on JavaScript backend.
///
/// See `ClientConnection::request` for more details.
pub async fn request_binary(
  meth : RequestMethod,
  uri : StringView,
  body : BytesView,
  headers~ : Headers = {},
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  let conn = request_stream(meth, uri, headers~, proxy?)
  defer conn.close()
  let response = conn..write(body).end_request()
  (response, conn.read_all())
}

///|
/// Perform a single HTTP request to `uri` with UTF-8 encoded request body.
/// Supported protocols are `http://` and `https://`.
/// The HTTP response message and the whole response body will be returned.
///
/// `proxy`, if present, specifies the proxy to use for this request.
/// See `@http.ClientConnection(..)` for more details.
/// `proxy` is not supported on JavaScript backend.
///
/// See `ClientConnection::request` for more details.
pub async fn request_text(
  meth : RequestMethod,
  uri : StringView,
  body : StringView,
  headers~ : Headers = {},
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  let conn = request_stream(meth, uri, headers~, proxy?)
  defer conn.close()
  conn.text.write(body)
  let response = conn.end_request()
  (response, conn.read_all())
}

///|
/// Perform a single HTTP request to `uri` with UTF-8 encoded JSON request body.
/// Supported protocols are `http://` and `https://`.
/// The HTTP response message and the whole response body will be returned.
///
/// `proxy`, if present, specifies the proxy to use for this request.
/// See `@http.ClientConnection(..)` for more details.
/// `proxy` is not supported on JavaScript backend.
///
/// See `ClientConnection::request` for more details.
pub async fn request_json(
  meth : RequestMethod,
  uri : StringView,
  body : @json.Json,
  headers~ : Headers = {},
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  let conn = request_stream(meth, uri, headers~, proxy?)
  defer conn.close()
  conn.text.write(body.stringify())
  let response = conn.end_request()
  (response, conn.read_all())
}

///|
/// Perform a HTTP `GET` request to `uri`.
/// Supported protocols are `http://` and `https://`.
/// The HTTP response message and the whole response body will be returned.
///
/// `proxy`, if present, specifies the proxy to use for this request.
/// See `@http.ClientConnection::new` for more details.
/// `proxy` is not supported on JavaScript backend.
///
/// See `ClientConnection::request` for more details.
pub async fn get(
  uri : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_binary(Get, uri, b"", headers~, proxy?)
}

///|
/// Similar to `get_binary`, but performs a `PUT` request instead.
pub async fn put_binary(
  uri : StringView,
  content : BytesView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_binary(Put, uri, content, headers~, proxy?)
}

///|
/// Similar to `get_text`, but performs a `PUT` request instead.
pub async fn put_text(
  uri : StringView,
  content : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_text(Put, uri, content, headers~, proxy?)
}

///|
/// Similar to `get_json`, but performs a `PUT` request instead.
pub async fn put_json(
  uri : StringView,
  content : @json.Json,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_json(Put, uri, content, headers~, proxy?)
}

///|
/// Similar to `get_binary`, but performs a `POST` request instead.
pub async fn post_binary(
  uri : StringView,
  content : BytesView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_binary(Post, uri, content, headers~, proxy?)
}

///|
/// Similar to `get_text`, but performs a `POST` request instead.
pub async fn post_text(
  uri : StringView,
  content : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_text(Post, uri, content, headers~, proxy?)
}

///|
/// Similar to `get_json`, but performs a `POST` request instead.
pub async fn post_json(
  uri : StringView,
  content : @json.Json,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, MessageBody) {
  request_json(Post, uri, content, headers~, proxy?)
}

///|
/// Performs a `GET` request to the target URL.
/// Return the response header and the connection assigned for this request.
/// Response body can be obtained by reading from the connection via the `@io.BinaryReader` interface,
/// or through the `@io.TextReader` interface using the builtin `.text` view on the connection.
/// For requests with simple, short response message,
/// `@http.get_binary`/`@http.get_text`/`@http.get_json` can be used to collect the body automatically.
///
/// The returned connection must be manually closed via `.close()`
/// after the caller no longer need to use it.
pub async fn get_stream(
  uri : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> (ResponseHeader, ClientConnection) {
  let conn = request_stream(Get, uri, headers~, proxy?)
  errdefer conn.close()
  (conn.end_request(), conn)
}

///|
/// Performs a `PUT` request to the target URL.
/// Return the connection assigned for this request.
/// Request body can be written through the `@io.BinaryWriter` interface on the connection,
/// or through the `@io.TextWriter` interface using the builtin `.text` view on the connection.
///
/// When the request body is completely written, `end_request()` should be called on the connection
/// to terminate the request and obtain response header from the server.
/// After receiving the response header,
/// response body can be obtained by reading from the connection via the `@io.BinaryReader` interface,
/// or through the `@io.TextReader` interface using the builtin `.text` view on the connection.
///
/// For requests with simple, short message body,
/// `@http.put_binary`/`@http.put_text`/`@http.put_json` can be used to collect the body automatically.
///
/// The returned connection must be manually closed via `.close()`
/// after the caller no longer need to use it.
pub async fn put_stream(
  uri : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> ClientConnection {
  request_stream(Put, uri, headers~, proxy?)
}

///|
/// Performs a `POST` request to the target URL.
/// Return the connection assigned for this request.
/// Request body can be written through the `@io.BinaryWriter` interface on the connection,
/// or through the `@io.TextWriter` interface using the builtin `.text` view on the connection.
///
/// When the request body is completely written, `end_request()` should be called on the connection
/// to terminate the request and obtain response header from the server.
/// After receiving the response header,
/// response body can be obtained by reading from the connection via the `@io.BinaryReader` interface,
/// or through the `@io.TextReader` interface using the builtin `.text` view on the connection.
///
/// For requests with simple, short message body,
/// `@http.post_binary`/`@http.post_text`/`@http.post_json` can be used to collect the body automatically.
///
/// The returned connection must be manually closed via `.close()`
/// after the caller no longer need to use it.
pub async fn post_stream(
  uri : StringView,
  headers~ : Headers = Map([]),
  proxy? : Proxy,
) -> ClientConnection {
  request_stream(Post, uri, headers~, proxy?)
}
