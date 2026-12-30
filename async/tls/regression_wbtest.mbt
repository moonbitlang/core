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
async test "clean peer close_notify succeeds when peer closed read side (pipe)" {
  // Windows Schannel's moonbit_rt_schannel_accept omits bytes_to_write on
  // SEC_I_CONTEXT_EXPIRED, so server-initiated shutdown drops close_notify.
  guard !(@env_util.platform is Windows) else { return }
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let peer_closed = @async.Queue(kind=Unbounded)
    group.spawn_bg() <| () => {
      let server = test_server(server_read_from_client, server_write_to_client)
      @test.assert_eq(server.read_exactly(3), b"req")
      server.write(b"resp")
      server.shutdown()
      server.close()
      server_read_from_client.close()
      server_write_to_client.close()
      peer_closed.put(())
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      defer client.close()
      client.write(b"req")
      peer_closed.get()
      @test.assert_eq(client.read_all(), b"resp")
      client.shutdown()
    }
  }
}

///|
async test "clean peer close_notify succeeds when peer closed read side (memory_pipe)" {
  // Windows Schannel's moonbit_rt_schannel_accept omits bytes_to_write on
  // SEC_I_CONTEXT_EXPIRED, so server-initiated shutdown drops close_notify.
  guard !(@env_util.platform is Windows) else { return }
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @io.memory_pipe()
    let (server_read_from_client, client_write_to_server) = @io.memory_pipe()
    group.spawn_bg() <| () => {
      let server = test_server(server_read_from_client, server_write_to_client)
      // Close server's read end before sending response + close_notify so
      // client's response close_notify reliably hits @io.PipeClosed.
      server_read_from_client.close()
      server.write(b"resp")
      server.shutdown()
      server.close()
      server_write_to_client.close()
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      defer client.close()
      @test.assert_eq(client.read_all(), b"resp")
      client.shutdown()
    }
  }
}

///|
async test "clean client close_notify succeeds when client closed read side (pipe)" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    let peer_closed = @async.Queue(kind=Unbounded)
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      peer_closed.get()
      @test.assert_eq(server.read_all(), b"req")
      server.shutdown()
    }
    group.spawn_bg() <| () => {
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      client.write(b"req")
      client.shutdown()
      client.close()
      client_read_from_server.close()
      client_write_to_server.close()
      peer_closed.put(())
    }
  }
}

///|
async test "clean client close_notify succeeds when client closed read side (memory_pipe)" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @io.memory_pipe()
    let (server_read_from_client, client_write_to_server) = @io.memory_pipe()
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(
        server_read_from_client,
        server_write_to_client,
        require_shutdown=true,
      )
      defer server.close()
      // Drain any post-handshake TLS 1.3 NewSessionTicket across the unbuffered memory_pipe.
      server.write(b"!")
      @test.assert_eq(server.read_all(), b"req")
      server.shutdown()
    }
    group.spawn_bg() <| () => {
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        trust=NoVerification,
      )
      @test.assert_eq(client.read_exactly(1), b"!")
      // Close client's read end before sending request + close_notify so
      // server's response close_notify reliably hits @io.PipeClosed.
      client_read_from_server.close()
      client.write(b"req")
      client.shutdown()
      client.close()
      client_write_to_server.close()
    }
  }
}
