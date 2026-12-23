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
/// Wait for the peer's write or close to reach the local socket.
async fn wait_read_status(conn : @socket.Tcp) -> TcpReadStatus {
  for ;; {
    match poll_read(conn) {
      WouldBlock => continue
      status => return status
    }
  }
}

///|
async test "poll_read probes beyond buffered bytes and preserves input" {
  @async.with_timeout(5000) <| () => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    let peer = @socket.Tcp::connect(server.local_addr())
    defer peer.close()
    let conn = server.accept()
    defer conn.close()
    inspect(poll_read(conn) is WouldBlock, content="true")
    peer.write(b"a")
    inspect(wait_read_status(conn) is HasData, content="true")
    inspect(poll_read(conn) is WouldBlock, content="true")
    peer.write(b"bc")
    inspect(wait_read_status(conn) is HasData, content="true")
    inspect(conn.peek_exactly(3).to_owned(), content="b\"abc\"")
    conn.drop_exactly(1)
    peer.close()
    inspect(wait_read_status(conn) is Eof, content="true")
    inspect(conn.read_exactly(2), content="b\"bc\"")
    inspect(poll_read(conn) is Eof, content="true")
  }
}

///|
async test "poll_read propagates socket errors" {
  let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  defer server.close()
  let peer = @socket.Tcp::connect(server.local_addr())
  defer peer.close()
  let conn = server.accept()
  conn.close()
  let err = @test.expect_error_async(() => poll_read(conn))
  inspect(err is @io.ReaderError::TransportError(_), content="true")
}
