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
async test "Unix stream round trip after cancelling an accept" {
  let dir = @fs.tmpdir(prefix="uds")
  defer @fs.remove(dir, recursive=true)
  let path = "\{dir}/s"
  let listener = @socket.UnixListener::bind(path)
  defer listener.close()

  let timed_out = @async.with_timeout_opt(20, () => listener.accept()) is None
  inspect(timed_out, content="true")

  @async.with_timeout(5000, () => {
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        let stream = listener.accept()
        defer stream.close()
        let request = stream.read_exactly(4) |> @utf8.decode
        inspect(request, content="ping")
        stream.write(b"pong")
      }
      let client = @socket.UnixStream::connect(path)
      defer client.close()
      client.write(b"ping")
      let response = client.read_exactly(4) |> @utf8.decode
      inspect(response, content="pong")
    }
  })
}

///|
async test "Unix streams reject invalid socket paths" {
  for path in ["", "a\u0000b", "a".repeat(512)] {
    let refused = try {
      let listener = @socket.UnixListener::bind(path)
      listener.close()
      false
    } catch {
      @socket.InvalidAddr => true
      err => raise err
    }
    assert_true(refused)
  }
}
