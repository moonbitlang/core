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
#cfg(target="js")
async test "responses with null Web API bodies are empty readable streams" {
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let port = test_server(group, log)
    let client = @http.ClientConnection("http://127.0.0.1:\{port}")
    defer client.close()
    let requests : ReadOnlyArray[(@http.RequestMethod, _, _)] = [
      (Get, "/no-content", 204),
      (Get, "/reset-content", 205),
      (Get, "/not-modified", 304),
      (Head, "/head", 200),
    ]
    for request in requests {
      let (meth, path, expected_status) = request
      client.request(meth, path)
      let response = client.end_request()
      assert_eq(response.code, expected_status)
      assert_eq(client.text.read_all(), "")
    }
  }
}

///|
#cfg(target="js")
#external
priv type UnconsumedStreamServer

///|
#cfg(target="js")
extern "js" fn UnconsumedStreamServer::create() -> @js_async.Promise[
  UnconsumedStreamServer,
] =
  #| () => {
  #|   const http = require('node:http')
  #|   let closedCount = 0
  #|   let streamClosed = false
  #|   let resolveStreamClosed = null
  #|   let streamClosedPromise = new Promise((resolve) => {
  #|     resolveStreamClosed = resolve
  #|   })
  #|   const server = http.createServer((req, res) => {
  #|     if (req.url === '/stream-open') {
  #|       streamClosed = false
  #|       streamClosedPromise = new Promise((resolve) => {
  #|         resolveStreamClosed = resolve
  #|       })
  #|       res.statusCode = 200
  #|       res.write('part1\n')
  #|       res.on('close', () => {
  #|         closedCount += 1
  #|         streamClosed = true
  #|         resolveStreamClosed()
  #|       })
  #|       return
  #|     }
  #|     if (req.url === '/check') {
  #|       const done = () => {
  #|         res.statusCode = 200
  #|         res.end(`closedCount=${closedCount}`)
  #|       }
  #|       if (streamClosed) {
  #|         done()
  #|       } else {
  #|         Promise.race([
  #|           streamClosedPromise,
  #|           new Promise((r) => setTimeout(r, 500)),
  #|         ]).then(done)
  #|       }
  #|       return
  #|     }
  #|     res.statusCode = 404
  #|     res.end('not found')
  #|   })
  #|   server.listen(0, '127.0.0.1')
  #|   return new Promise((resolve) => {
  #|     server.on('listening', () => resolve(server))
  #|   })
  #| }

///|
#cfg(target="js")
extern "js" fn UnconsumedStreamServer::port(
  server : UnconsumedStreamServer,
) -> Int32 =
  #| (server) => server.address().port

///|
#cfg(target="js")
extern "js" fn UnconsumedStreamServer::close(
  server : UnconsumedStreamServer,
) -> Unit =
  #| (server) => {
  #|   server.close()
  #|   server.closeAllConnections()
  #| }

///|
#cfg(target="js")
async test "end_request closes unconsumed prior response stream on JS" {
  let server = UnconsumedStreamServer::create().wait()
  defer server.close()
  let port = server.port()
  let client = @http.ClientConnection("http://127.0.0.1:\{port}")
  defer client.close()
  // Case 1: partially read response stream before next request
  client.request(Get, "/stream-open")
  let resp1 = client.end_request()
  assert_eq(resp1.code, 200)
  assert_true(client.read() is Some(_))
  client.request(Get, "/check")
  let resp2 = client.end_request()
  assert_eq(resp2.code, 200)
  assert_eq(client.text.read_all(), "closedCount=1")
  // Case 2: completely unread response stream before next request
  client.request(Get, "/stream-open")
  let resp3 = client.end_request()
  assert_eq(resp3.code, 200)
  client.request(Get, "/check")
  let resp4 = client.end_request()
  assert_eq(resp4.code, 200)
  assert_eq(client.text.read_all(), "closedCount=2")
}

///|
#cfg(not(target="js"))
let is_js : Bool = false

///|
#cfg(target="js")
let is_js : Bool = true

///|
async test "request streaming" {
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let port = test_server(group, log)
    async fn fetch_response(client : @http.ClientConnection) {
      while client.text.read() is Some(data) {
        log <+ "client received: \{data}"
      }
    }

    {
      log <+ "client sending GET request\n"
      let (response, client) = @http.get_stream(
        "http://127.0.0.1:\{port}/get-streaming",
      )
      defer client.close()
      inspect(response.code, content="200")
      fetch_response(client)
    }
    {
      log <+ "client sending PUT request\n"
      let client = @http.put_stream("http://127.0.0.1:\{port}/put-streaming")
      defer client.close()
      @async.sleep(100)
      log <+ "client: sending PUT data part 1\n"
      client..write(b"PUT data part 1\n").flush_partial_data()
      @async.sleep(300)
      log <+ "client: sending PUT data part 2\n"
      client.write(b"PUT data part 2\n")
      let response = client.end_request()
      inspect(response.code, content="200")
      fetch_response(client)
    }
    {
      log <+ "client sending POST request\n"
      let client = @http.post_stream("http://127.0.0.1:\{port}/post-streaming")
      defer client.close()
      @async.sleep(100)
      log <+ "client: sending POST data part 1\n"
      client..write(b"POST data part 1\n").flush_partial_data()
      @async.sleep(300)
      log <+ "client: sending POST data part 2\n"
      client.write(b"POST data part 2\n")
      let response = client.end_request()
      inspect(response.code, content="200")
      fetch_response(client)
    }
    // give some time for the client to close,
    // so that the port occupied by the server can be reused immediately.
    @async.sleep(200)
  }
  if is_js {
    // On JS backend, streaming request body is not supported,
    // so we can only buffer the whole request body before sending.
    // This will result is different evaluation order behavior here.
    inspect(
      log,
      content=(
        #|client sending GET request
        #|server received request: GET /get-streaming
        #|server: sending GET response part 1
        #|client received: GET response part 1
        #|server: sending GET response part 2
        #|client received: GET response part 2
        #|client sending PUT request
        #|client: sending PUT data part 1
        #|client: sending PUT data part 2
        #|server received request: PUT /put-streaming
        #|server received: PUT data part 1
        #|PUT data part 2
        #|server: sending PUT response part 1
        #|client received: PUT response part 1
        #|server: sending PUT response part 2
        #|client received: PUT response part 2
        #|client sending POST request
        #|client: sending POST data part 1
        #|client: sending POST data part 2
        #|server received request: POST /post-streaming
        #|server received: POST data part 1
        #|POST data part 2
        #|server: sending POST response part 1
        #|client received: POST response part 1
        #|server: sending POST response part 2
        #|client received: POST response part 2
        #|
      ),
    )
  } else {
    inspect(
      log,
      content=(
        #|client sending GET request
        #|server received request: GET /get-streaming
        #|server: sending GET response part 1
        #|client received: GET response part 1
        #|server: sending GET response part 2
        #|client received: GET response part 2
        #|client sending PUT request
        #|client: sending PUT data part 1
        #|server received request: PUT /put-streaming
        #|server received: PUT data part 1
        #|client: sending PUT data part 2
        #|server received: PUT data part 2
        #|server: sending PUT response part 1
        #|client received: PUT response part 1
        #|server: sending PUT response part 2
        #|client received: PUT response part 2
        #|client sending POST request
        #|client: sending POST data part 1
        #|server received request: POST /post-streaming
        #|server received: POST data part 1
        #|client: sending POST data part 2
        #|server received: POST data part 2
        #|server: sending POST response part 1
        #|client received: POST response part 1
        #|server: sending POST response part 2
        #|client received: POST response part 2
        #|
      ),
    )
  }
}

///|
async test "multiple request" {
  let client = @http.ClientConnection("https://www.moonbitlang.com")
  defer client.close()
  let response1 = client..request(Get, "/").end_request()
  inspect(response1.code, content="200")
  assert_true(client.text.read_all().has_prefix("<!doctype html>"))
  let response2 = client..request(Get, "/download").end_request()
  inspect(response2.code, content="200")
  assert_true(client.text.read_all().has_prefix("<!doctype html>"))
}

///|
#cfg(any(target="native", target="wasm"))
async test "user agent" {
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    let port = server.local_addr().port
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((request, conn) => {
        let meth = @debug.to_string(request.meth).to_upper()
        log <+ "server received request: \{meth} \{request.path}\n"
        let ua = request.headers.get("user-agent").unwrap_or("none")
        log <+ "User-Agent: \{ua}\n"
        conn.send_response(200, "OK")
      })
    }
    {
      let (response, client) = @http.get_stream("http://127.0.0.1:\{port}")
      defer client.close()
      inspect(response.code, content="200")
    }
    let (response, client) = @http.get_stream("http://127.0.0.1:\{port}", headers={
      "User-Agent": "my-custom-UA/4.2",
    })
    defer client.close()
    inspect(response.code, content="200")
  }
  inspect(
    log.to_string(),
    content=(
      #|server received request: GET /
      #|User-Agent: moonbit-http-client/1.1
      #|server received request: GET /
      #|User-Agent: my-custom-UA/4.2
      #|
    ),
  )
}

///|
#cfg(any(target="native", target="wasm"))
async test "1XX response" {
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let port = test_server(group, log)
    let client = @http.ClientConnection("http://127.0.0.1:\{port}")
    defer client.close()
    let response = client
      ..request(Get, "/informational")
      .end_request(on_informational_response=response => {
        log <+
          "got informational response: \{response.code} \{response.reason}\n"
        log <+ "\{Repr(response.headers)}\n"
      })
    log <+ "got final response: \{response.code} \{response.reason}\n"
    log <+ "\{Repr(response.headers)}\n"
  }
  inspect(
    log,
    content=(
      #|got informational response: 100 CONTINUE
      #|{ "Info": "round1" }
      #|got informational response: 100 CONTINUE
      #|{ "Info": "round2" }
      #|got final response: 200 OK
      #|{ "Content-Length": "0" }
      #|
    ),
  )
}
