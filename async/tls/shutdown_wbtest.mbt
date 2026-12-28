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
async test "peer close connection require_shutdown=false" {
  @async.with_task_group() <| root => {
    // server
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    let addr = server.local_addr()
    root.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let server = test_server(conn, conn)
      defer server.close()
      server.write(b"1234")
      inspect(@utf8.decode(server.read_all()), content="abcd")
    }
    // client
    let conn = @socket.Tcp::connect(addr)
    defer conn.close()
    let client = Tls::client(conn, trust=NoVerification)
    defer client.close()
    // It is necessary to perform a `read` first here.
    // OpenSSL and Windows schannel will send a TLS v1.3 session ticket
    // immediately after handshake.
    //
    // If we close the connection without reading any data (i.e. a one-way connection),
    // the underlying TCP connection will be reset,
    // due to pending data in the recv buffer.
    // Read something before closing the connection solves the problem.
    inspect(@utf8.decode(client.read_exactly(4)), content="1234")
    client.write(b"abcd")
    // close the underlying connection directly
  }
}

///|
async test "peer close connection require_shutdown=true" {
  @async.with_task_group() <| root => {
    // server
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    let addr = server.local_addr()
    root.spawn_bg() <| () => {
      defer server.close()
      let conn = server.accept()
      defer conn.close()
      let server = test_server(conn, conn, require_shutdown=true)
      defer server.close()
      server.write(b"1234")
      @debug.debug_inspect(
        @test.expect_error_async(() => server.read_all()),
        content=(
          #|TransportError(UnexpectedEof, context="@tls.Tls")
        ),
      )
    }
    // client
    let conn = @socket.Tcp::connect(addr)
    defer conn.close()
    let client = Tls::client(conn, trust=NoVerification)
    defer client.close()
    // It is necessary to perform a `read` first here.
    // OpenSSL and Windows schannel will send a TLS v1.3 session ticket
    // immediately after handshake.
    //
    // If we close the connection without reading any data (i.e. a one-way connection),
    // the underlying TCP connection will be reset,
    // due to pending data in the recv buffer.
    // Read something before closing the connection solves the problem.
    inspect(@utf8.decode(client.read_exactly(4)), content="1234")
    client.write(b"abcd")
    // close the underlying connection directly
  }
}

///|
async test "automatic close_notify reply during a blocked write" {
  @async.with_task_group() <| root => {
    let (client_in, server_out) = @io.memory_pipe()
    let (server_in, client_out) = @io.memory_pipe()
    // The encrypted record needs more than two transport flushes.
    let payload = Bytes::make(2 * BUFFER_SIZE, b'x')
    root.spawn_bg() <| () => {
      defer server_in.close()
      defer server_out.close()
      let server = test_server(server_in, server_out, require_shutdown=true)
      defer server.close()
      server.write(b"ready")
      // Wait for the marker, then stop reading. The unbuffered pipe keeps
      // the payload write pending while the client receives close_notify.
      server.drop_exactly(1)
      server.shutdown()
      // With require_shutdown=true, read_all also checks for the reply.
      @test.assert_eq(server.read_all(), payload)
    }
    defer client_in.close()
    defer client_out.close()
    let client = Tls::client_from_pair(
      client_in,
      client_out,
      trust=NoVerification,
    )
    defer client.close()
    // Consume any post-handshake session tickets before starting the write.
    client.drop_exactly(5)
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        client.write(b"!")
        client.write(payload) catch {
          err => fail("client write failed with \{@debug.Repr(err)}")
        }
      }
      let eof = client.read() catch {
        err => fail("client read failed with \{@debug.Repr(err)}")
      }
      @debug.debug_inspect(eof, content="None")
    }
  }
}
