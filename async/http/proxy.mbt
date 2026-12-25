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
/// Type for a HTTP/HTTPS proxy configuration.
/// A `Proxy` object itself merely holds proxy configuration,
/// it does not own any resource,
/// and the same `Proxy` object can be reused for multiple requests.
struct Proxy {
  setup : async (StringView, UInt16) -> ClientConnection
  key : ProxyKey
}

///|
#derive(Eq, Hash)
priv enum ProxyKey {
  Simple(
    protocol~ : Protocol,
    host~ : CaseInsensitiveString,
    proxy_authorization~ : String?,
  )
  Custom(Int64)
}

///|
let next_tunnel_id : @ref.Ref[Int64] = Ref(0)

///|
/// Create a HTTP proxy by specifying a custom tunnel setup function.
/// Reuse the same proxy object to share pooled connections through this tunnel.
/// The callback receives the target hostname and port number to connect to,
/// and should return a client connection in passthrough mode
/// (see `@http.ClientConnection::enter_passthrough_mode` for more details).
/// Usually, the callback should perform some custom handshake/authentication
/// and perform a `CONNECT` request to the proxy server,
/// and call `enter_passthrough_mode()` on success to set up a tunnel.
pub fn Proxy::custom_tunnel(
  f : async (StringView, UInt16) -> ClientConnection,
) -> Proxy {
  next_tunnel_id.val += 1
  { setup: f, key: Custom(next_tunnel_id.val), }
}

///|
/// Create a simple proxy from a proxy server URL.
/// The proxy will perform a plain `CONNECT` to the proxy server.
///
/// If `username` or `password` is present, HTTP Basic proxy authentication is
/// used. An omitted username or password is encoded as an empty string.
#cfg(any(target="native", target="wasm"))
pub fn Proxy::Proxy(
  url : StringView,
  username? : StringView,
  password? : StringView,
) -> Proxy {
  let proxy_authorization = match (username, password) {
    (None, None) => None
    (username, password) => {
      let username = username.unwrap_or("")
      let password = password.unwrap_or("")
      Some("Basic \{@base64.encode(@utf8.encode("\{username}:\{password}"))}")
    }
  }
  let proxy_path = try {
    let (protocol, host, path) = resolve_url(url)
    guard path is "/" else {
      raise Failure("proxy URL must be a plain hostname")
    }
    Ok((protocol, host))
  } catch {
    err => Err(err)
  }
  async fn setup(target : StringView, port : UInt16) {
    let (protocol, host) = proxy_path.unwrap_or_error()
    let conn = ClientConnection::connect(host, protocol~)
    errdefer conn.close()
    let extra_headers : Headers = match proxy_authorization {
      Some(value) => { "Proxy-Authorization": value }
      None => {}
    }
    let response = conn
      ..request(Connect, "\{target}:\{port}", extra_headers~)
      .end_request()
    guard response.code is (200..<300) else { raise ProxyError(response) }
    conn..skip_response_body()..enter_passthrough_mode()
  }
  let key = match proxy_path {
    Ok((protocol, host)) => Simple(protocol~, host~, proxy_authorization~)
    Err(_) => Custom(-1)
  }
  { setup, key, }
}

///|
/// Create a simple proxy from a proxy server URL.
///
/// HTTP proxies are unsupported on the JavaScript backend, so this
/// configuration has no effect there.
#cfg(target="js")
#warnings("-unused_async")
pub fn Proxy::Proxy(
  url : StringView,
  username? : StringView,
  password? : StringView,
) -> Proxy {
  ignore(url)
  ignore(username)
  ignore(password)
  async fn setup(_target : StringView, _port : UInt16) -> ClientConnection {
    abort("HTTP proxies are unsupported on the JavaScript backend")
  }
  { setup, key: Simple(protocol=Http, host="", proxy_authorization=None), }
}
