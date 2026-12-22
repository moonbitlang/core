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
async test "Conn::connect query-without-slash and invalid URL errors" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    let paths = []
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        paths.push(req.path)
        let ws = @websocket.from_http_server(req, conn)
        defer ws.close()
        let msg = ws.recv()
        ws.send_text(msg.text.read_all())
      })
    }

    let ws1 = @websocket.connect("ws://127.0.0.1:\{port}?token=abc")
    defer ws1.close()
    ws1.send_text("hello1")
    inspect(ws1.recv().text.read_all(), content="hello1")
    ws1.send_close()

    let ws2 = @websocket.connect("ws://127.0.0.1:\{port}?next=/chat")
    defer ws2.close()
    ws2.send_text("hello2")
    inspect(ws2.recv().text.read_all(), content="hello2")
    ws2.send_close()

    json_inspect(paths, content=["/?token=abc", "/?next=/chat"])

    debug_inspect(
      @test.expect_error_async(() => @websocket.connect("127.0.0.1:\{port}/ws")),
      content=(
        #|InvalidHandshake("Invalid URL: missing protocol")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => {
        @websocket.connect("http://127.0.0.1:\{port}/ws")
      }),
      content=(
        #|InvalidHandshake("Invalid protocol: http")
      ),
    )
    debug_inspect(
      @test.expect_error_async(() => @websocket.connect("ws:///ws")),
      content=(
        #|InvalidHandshake("Invalid URL: missing host")
      ),
    )
  }
}
