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
#cfg(not(platform="windows"))
#derive(@debug.Debug)
priv suberror SyscallReadFailed

///|
#cfg(not(platform="windows"))
priv struct SyscallFailingRead {
  inner : @pipe.PipeRead
  ctrl : @io.BinaryReaderController
  eof : Bool
  mut fail : Bool
}

///|
#cfg(not(platform="windows"))
impl @io.BinaryReader for SyscallFailingRead

///|
#cfg(not(platform="windows"))
impl @io.BinaryReaderImpl for SyscallFailingRead with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  guard !self.fail else { if self.eof { 0 } else { raise SyscallReadFailed } }
  self.inner.read_into(buf.mut_view(start=offset, end=offset + max_len))
}

///|
#cfg(not(platform="windows"))
impl @io.BinaryReaderImpl for SyscallFailingRead with fn name(_self) {
  "SyscallFailingRead"
}

///|
#cfg(not(platform="windows"))
impl @io.BinaryReaderImpl for SyscallFailingRead with fn get_controller(self) {
  self.ctrl
}

///|
#cfg(not(platform="windows"))
async test "OpenSSL multi-error queue drained by get_tls_error" {
  load_openssl()
  let ctx = SSL_CTX::client(load_default_verify_path=false)
  guard !ctx.is_null() else { fail("failed to initialize client SSL_CTX") }
  defer ctx.free()
  // Malformed DER pushes multiple errors from d2i_X509 onto the thread-local error queue.
  @test.assert_eq(ctx.add_root_certificate(b"\x30\x80\xff"), 0)
  assert_true(err_peek_error_code() != 0)
  let msg = @tls_util.get_tls_error()
  assert_true(msg.length() > 0)
  assert_true(err_peek_error_code() == 0)
  // Subsequent peer cert / channel binding queries must not observe stale queued errors.
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(server_read_from_client, server_write_to_client)
      defer server.close()
      assert_true(server.get_peer_certificate() is None)
      assert_true(server.unique_channel_binding().length() > 0)
      assert_true(server.server_endpoint_channel_binding().length() > 0)
      ignore(server.read_all())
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
      assert_true(client.get_peer_certificate() is Some(_))
      assert_true(client.unique_channel_binding().length() > 0)
      assert_true(client.server_endpoint_channel_binding().length() > 0)
      client.shutdown()
    }
  }
}

///|
#cfg(not(platform="windows"))
async test "OpenSSL unclean EOF drains error queue" {
  for tc in [(false, false), (true, false), (true, true)] {
    let (require_shutdown, partial_record) = tc
    @async.with_task_group() <| group => {
      let (client_read_from_server, server_write_to_client) = @pipe.pipe()
      let (server_read_from_client, client_write_to_server) = @pipe.pipe()
      let ready = @async.Queue(kind=Unbounded)
      group.spawn_bg() <| () => {
        defer {
          server_read_from_client.close()
          server_write_to_client.close()
        }
        let server = test_server(
          server_read_from_client, server_write_to_client,
        )
        server.close()
        if partial_record {
          ready.get()
          server_write_to_client.write(b"\x17\x03\x03\x00\x20partial")
        }
      }
      group.spawn_bg() <| () => {
        defer {
          client_read_from_server.close()
          client_write_to_server.close()
        }
        let client = Tls::client_from_pair(
          client_read_from_server,
          client_write_to_server,
          require_shutdown~,
          trust=NoVerification,
        )
        defer client.close()
        if partial_record {
          ready.put(())
        }
        if require_shutdown {
          ignore(@test.expect_error_async(() => client.read()))
        } else {
          assert_true(client.read() is None)
        }
        assert_true(err_peek_error_code() == 0)
      }
    }
    // Next connection on the same thread must not observe stale OpenSSL errors.
    @async.with_task_group() <| group => {
      let (client_read_from_server, server_write_to_client) = @pipe.pipe()
      let (server_read_from_client, client_write_to_server) = @pipe.pipe()
      group.spawn_bg() <| () => {
        defer {
          server_read_from_client.close()
          server_write_to_client.close()
        }
        let server = test_server(
          server_read_from_client, server_write_to_client,
        )
        defer server.close()
        assert_true(server.get_peer_certificate() is None)
        ignore(server.read_all())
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
        assert_true(client.get_peer_certificate() is Some(_))
        client.shutdown()
      }
    }
  }
}

///|
#cfg(not(platform="windows"))
async test "SSL_ERROR_SYSCALL propagates transport error and EOF without stale error" {
  for eof in [false, true] {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    defer {
      client_read_from_server.close()
      client_write_to_server.close()
      server_read_from_client.close()
      server_write_to_client.close()
    }
    @async.with_task_group() <| root => {
      root.spawn_bg() <| () => {
        let server = test_server(
          server_read_from_client, server_write_to_client,
        )
        defer server.close()
        ignore(server_read_from_client.read_all()) catch {
          _ => ()
        }
      }
      let reader = SyscallFailingRead::{
        inner: client_read_from_server,
        ctrl: BinaryReaderController(),
        eof,
        fail: false,
      }
      let client = Tls::client_from_pair(
        reader,
        client_write_to_server,
        trust=NoVerification,
      )
      defer client.close()
      reader.fail = true
      ignore(@test.expect_error_async(() => client.read()))
      let write_err = @test.expect_error_async(() => client.write(b"hi"))
      if eof {
        @debug.debug_inspect(
          write_err,
          content=(
            #|TransportError(UnexpectedEof, context="@tls.Tls")
          ),
        )
      } else {
        @debug.debug_inspect(
          write_err,
          content=(
            #|TransportError(
            #|  TransportError(SyscallReadFailed, context="SyscallFailingRead"),
            #|  context="@tls.Tls",
            #|)
          ),
        )
      }
      // Also exercise `handle_error(SSL_ERROR_SYSCALL)` directly with a queued OpenSSL error.
      let ctx = SSL_CTX::client(load_default_verify_path=false)
      defer ctx.free()
      ignore(ctx.add_root_certificate(b"\x30\x80\xff"))
      assert_true(err_peek_error_code() != 0)
      let syscall_err = @test.expect_error_async(() => {
        client.handle_error(SSL_ERROR_SYSCALL)
      })
      if eof {
        @debug.debug_inspect(syscall_err, content="UnexpectedEof")
      } else {
        @debug.debug_inspect(
          syscall_err,
          content=(
            #|TransportError(SyscallReadFailed, context="SyscallFailingRead")
          ),
        )
      }
      assert_true(err_peek_error_code() == 0)
      client_write_to_server.close()
    }
  }
}

///|
#cfg(not(platform="windows"))
async test "Tls::shutdown on Closed transport succeeds" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(server_read_from_client, server_write_to_client)
      server.close()
    }
    group.spawn_bg() <| () => {
      defer {
        client_read_from_server.close()
        client_write_to_server.close()
      }
      let client = Tls::client_from_pair(
        client_read_from_server,
        client_write_to_server,
        require_shutdown=false,
        trust=NoVerification,
      )
      defer client.close()
      assert_true(client.read() is None)
      client.shutdown()
    }
  }
}
