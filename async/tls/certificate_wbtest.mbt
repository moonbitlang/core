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
async test "get_peer_certificate" {
  @async.with_task_group() <| group => {
    let (client_read_from_server, server_write_to_client) = @pipe.pipe()
    let (server_read_from_client, client_write_to_server) = @pipe.pipe()
    // server
    group.spawn_bg() <| () => {
      defer {
        server_read_from_client.close()
        server_write_to_client.close()
      }
      let server = test_server(server_read_from_client, server_write_to_client)
      defer server.close()
      @debug.debug_inspect(
        server.get_peer_certificate().map(cert => cert.length()),
        content="None",
      )
    }
    // client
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
      @debug.debug_inspect(
        client.get_peer_certificate().map(cert => cert.length()),
        content=(
          #|Some(1447)
        ),
      )
      client.shutdown()
    }
  }
}

///|
test "decode_pem_certificates handles CRLF, BOM, non-UTF-8 comments, and mixed blocks" {
  // UTF-8 BOM + non-UTF-8 Latin-1 comment (\xe9) + CRLF multi-cert bundle with
  // stray END comment and a PRIVATE KEY
  let bundle = b"\xef\xbb\xbf# Root CA caf\xe9\r\n-----END COMMENT-----\r\n-----BEGIN CERTIFICATE-----\r\nY2VydDE=\r\n-----END CERTIFICATE-----\r\n-----BEGIN PRIVATE KEY-----\r\na2V5\r\n-----END PRIVATE KEY-----\r\n-----BEGIN CERTIFICATE-----\r\nY2VydDI=\r\n-----END CERTIFICATE-----\r\n"
  let certs = decode_pem_certificates(bundle)
  inspect(certs.length(), content="2")
  inspect(certs[0], content="b\"cert1\"")
  inspect(certs[1], content="b\"cert2\"")
}

///|
test "decode_pem_certificates rejects non-certificate, empty, and malformed PEM" {
  let cases : Array[(Bytes, String)] = [
    (
      b"-----BEGIN PRIVATE KEY-----\na2V5\n-----END PRIVATE KEY-----\n", "no PEM certificate found in custom root certificate file",
    ),
    (
      b"  -----BEGIN CERTIFICATE-----\nY2VydDE=\n  -----END CERTIFICATE-----\n",
      "no PEM certificate found in custom root certificate file",
    ),
    (
      b"-----BEGIN CERTIFICATE-----\n-----END CERTIFICATE-----\n", "empty PEM certificate block in custom root certificate file",
    ),
    (
      b"-----BEGIN CERTIFICATE-----\n!!!invalid!!!\n-----END CERTIFICATE-----\n",
      "invalid PEM in custom root certificate file: encoding/pem: invalid base64 data",
    ),
    (
      b"-----BEGIN CERTIFICATE-----\nY2VydDE\n-----END CERTIFICATE-----\n", "invalid PEM in custom root certificate file: encoding/pem: invalid base64 data",
    ),
    (
      b"-----BEGIN CERTIFICATE-----\nY2VydDE=\n-----END CERTIFICATE-----\n-----BEGIN ENCRYPTED KEY-----\nProc-Type: 4,ENCRYPTED\n\na2V5\n-----END ENCRYPTED KEY-----\n",
      "invalid PEM in custom root certificate file: encoding/pem: PEM headers (RFC 1421) are not supported",
    ),
  ]
  for tc in cases {
    let (input, expected) = tc
    let msg = try {
      ignore(decode_pem_certificates(input))
      "ok"
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(msg, expected)
  }
}
