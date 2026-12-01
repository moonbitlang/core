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
/// HTTP request method
#derive(@debug.Debug, Eq, Compare, Hash, @json.ToJson)
pub(all) enum RequestMethod {
  Get
  Head
  Post
  Put
  Delete
  Connect
  Options
  Trace
  Patch
  Extension(String)
}

///|
pub impl Show for RequestMethod with fn to_string(self) {
  match self {
    Get => "GET"
    Head => "HEAD"
    Post => "POST"
    Put => "PUT"
    Delete => "DELETE"
    Connect => "CONNECT"
    Options => "OPTIONS"
    Trace => "TRACE"
    Patch => "PATCH"
    Extension(meth) => meth
  }
}

///|
pub extend RequestMethod with Show::{to_string}

///|
/// Type for HTTP headers. The names of headers are case insensitive.
///
/// The RFC requires that multiple header entries with the same name
/// should be semantically equivalent to concatenating values with comma,
/// so a `Map` with unique keys can be used to represent headers.
///
/// One important exception to the above rule is the `Set-Cookie` header,
/// which is handled specially via the `Cookie` type.
pub type Headers = Map[CaseInsensitiveString, String]

///|
/// HTTP request header
#derive(@debug.Debug, @json.ToJson)
pub struct RequestHeader {
  meth : RequestMethod
  path : String
  headers : Headers
}

///|
/// HTTP response header
#derive(@debug.Debug, @json.ToJson)
pub struct ResponseHeader {
  code : Int32
  reason : String
  headers : Headers
  /// The list of cookies specified in `Set-Cookie` headers.
  ///
  /// JS backend note: browsers forbid JS code from accessing raw cookie values,
  /// so this field is always empty on JS backend.
  cookies : Array[Cookie]
}

///|
/// A cookie value returned by a HTTP server via the `Set-Cookie` header
#derive(@debug.Debug, @json.ToJson)
pub struct Cookie {
  name : String
  value : String
  path : String?
  expires_raw : String?
  max_age : Int64?
  domain : String?
  secure : Bool
  http_only : Bool
  extensions : Array[String]
}

///|
/// Type for collected HTTP message body
struct MessageBody(Bytes)

///|
/// Return raw binary content of a HTTP message body
pub fn MessageBody::binary(self : MessageBody) -> Bytes {
  self.0
}

///|
/// Decode a HTTP message body as UTF-8 encoded text
pub fn MessageBody::text(self : MessageBody) -> String raise {
  @utf8.decode(self.0)
}

///|
/// Decode a HTTP message body as UTF-8 encoded JSON
pub fn MessageBody::json(self : MessageBody) -> @json.Json raise {
  @json.parse(@utf8.decode(self.0))
}

///|
/// Error raised when parsing a HTTP message
#cfg(any(target="native", target="wasm"))
#derive(@debug.Debug, @json.ToJson)
#non_exhaustive
pub suberror ProtocolError {
  BadMessage
  HttpVersionNotSupported(String)
  NotImplemented
}

///|
/// Error raised when an invalid URI is specified
#derive(@debug.Debug, @json.ToJson)
suberror UriParseError {
  InvalidFormat
  UnsupportedProtocol(String)
}

///|
/// Error raised when the user intent to send an invalid HTTP message,
/// for example sending with an invalid extension method name,
/// or sending a fixed-length body with incorrect amount of data.
#derive(@debug.Debug, @json.ToJson)
suberror InvalidMessage {
  InvalidMethod(String)
  InvalidRequestTarget(String)
  IncorrectBodyLength
}
