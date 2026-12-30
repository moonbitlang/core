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
test "resolve_ws_url" {
  fn resolve_owned(url : StringView) -> (String, String, String) raise {
    let (proto, host, path) = resolve_ws_url(url)
    (proto, host.to_owned(), path)
  }

  @debug.debug_inspect(
    resolve_owned("ws://example.com"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat"),
    content=(
      #|("http", "example.com", "/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat?token=abc"),
    content=(
      #|("http", "example.com", "/chat?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?token=abc"),
    content=(
      #|("http", "example.com", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?next=/chat"),
    content=(
      #|("http", "example.com", "/?next=/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("wss://127.0.0.1:8080?next=/chat"),
    content=(
      #|("https", "127.0.0.1:8080", "/?next=/chat")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://[::1]:8080?token=abc"),
    content=(
      #|("http", "[::1]:8080", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com#frag"),
    content=(
      #|("http", "example.com", "/")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com?token=abc#frag"),
    content=(
      #|("http", "example.com", "/?token=abc")
    ),
  )
  @debug.debug_inspect(
    resolve_owned("ws://example.com/chat#frag"),
    content=(
      #|("http", "example.com", "/chat")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("example.com/chat")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("example.com?next=ws://other")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("://example.com")),
    content=(
      #|InvalidHandshake("Invalid URL: missing protocol")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("http://example.com")),
    content=(
      #|InvalidHandshake("Invalid protocol: http")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws://")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws:///chat")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
  @debug.debug_inspect(
    @test.expect_error(() => resolve_owned("ws://?token=abc")),
    content=(
      #|InvalidHandshake("Invalid URL: missing host")
    ),
  )
}
