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
/// Error raised when parsing, constructing, or decoding a URL or query string fails.
#derive(@debug.Debug)
suberror Malformed {
  InvalidControlChar
  InvalidScheme
  MissingScheme
  InvalidUserinfo
  UserinfoWithoutHost
  PortWithoutHost
  InvalidHost
  InvalidIpLiteral
  InvalidPort
  InvalidPath
  InvalidEscape
  InvalidQuery
  InvalidFragment
  InvalidQuerySemicolon
  InvalidUtf8
}

///|
pub impl Show for Malformed with fn output(self, logger) {
  let msg = match self {
    InvalidControlChar => "net/url: invalid control character in URL"
    InvalidScheme => "net/url: invalid scheme"
    MissingScheme => "net/url: missing protocol scheme"
    InvalidUserinfo => "net/url: invalid userinfo"
    UserinfoWithoutHost => "net/url: userinfo requires a host"
    PortWithoutHost => "net/url: port requires a host"
    InvalidHost => "net/url: invalid host"
    InvalidIpLiteral => "net/url: invalid IP-literal in host"
    InvalidPort => "net/url: invalid port after host"
    InvalidPath => "net/url: invalid path"
    InvalidEscape => "net/url: invalid percent-encoding escape"
    InvalidQuery => "net/url: invalid query"
    InvalidFragment => "net/url: invalid fragment"
    InvalidQuerySemicolon => "net/url: invalid semicolon separator in query"
    InvalidUtf8 => "net/url: invalid UTF-8 in percent-encoded sequence"
  }
  logger.write_string(msg)
}
