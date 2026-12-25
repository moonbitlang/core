HTTP support for `moonbitlang/core/async`.

## Making simple HTTP request

Simple HTTP request can be made in just one line:

```moonbit check
///|
#cfg(any(target="native", target="js"))
async test {
  let (response, body) = @http.get("https://www.moonbitlang.com")
  inspect(response.code, content="200")
  assert_true(body.text().has_prefix("<!doctype html>"))
}
```

Here `body` represent collected response body of the request.
Use `.binary()` to get its raw binary content, `.text()` to decode it as UTF-8 encoded text,
or `.json()` to decode it as UTF-8 encoded JSON.

## Streaming message body

For HTTP messages with large body, collecting the whole body in memory could be a bad idea.
The `@http` package also provide convenient API for manipulating message body streamingly:

```moonbit check
///|
#cfg(any(target="native", target="js"))
async test {
  let (response, conn) = @http.get_stream("https://www.moonbitlang.com")
  defer conn.close()
  inspect(response.code, content="200")
  let body = conn.text.read_all()
  assert_true(body.has_prefix("<!doctype html>"))
}
```

Here, `@http.get_stream(url)` performs a `GET` request to URL,
and returns the response header from the server,
plus the HTTP connection assigned for this request.
The content of response body can be read from the connection through the `@io.BinaryReader` interface,
or through the `@io.TextReader` interface using the `.text` view on the connection.
The connection must be closed via `.close()` after finishing the request.

`@http.put_stream` and `@http.post_stream` work similarly, except that the response header will not be returned immediately.
`@http.put_stream` and `@http.post_stream` only returns the HTTP connection for the request.
The caller should first write the content of request body
through the `@io.BinaryWriter` interface on the connection
(or through the `@io.TextWriter` interface via `.text`).
After finishing the request body, `.end_request` should be invoked on the connection
to finish the request and obtain response header from the server.
After `.end_request`, body of response message can be read from the connection as in the `@http.get_stream` case above.

## Generic HTTP client

Share an `@http.Client` across requests to reuse HTTP connections, including
connections through a proxy. Concurrent requests can use the same client.

```moonbit check
///|
/// Fetch pages in order using a shared client.
#cfg(any(target="native", target="wasm", target="js"))
pub async fn fetch_pages(urls : Array[String]) -> Array[@http.MessageBody] {
  let client = @http.Client(max_connections_per_host=8)
  defer client.close()
  let pages = []
  for url in urls {
    let (_, body) = client.get(url)
    pages.push(body)
  }
  pages
}
```

`client.get` and other helpers that collect the body automatically return
the connection. With streaming helpers, read the full body or call
`conn.skip_response_body()`, then call `conn.close()` to return the connection.
Closing early discards the connection. Entering passthrough mode detaches
the connection immediately, so it no longer counts towards the limit.

On native and Wasm, the pool defaults to 32 connections per combination of
destination hostname, port, and proxy. This includes connections being opened,
active requests, and idle connections. Waiters receive connections in FIFO order.
Simple proxies share a pool entry when the proxy endpoint and Basic credentials
match. For a custom tunnel, reuse the same `Proxy` object to share connections.

`max_idle_connections` defaults to 100 across the client. The oldest idle
connection is evicted first. The default `idle_timeout` is 90,000 milliseconds
and `max_connection_lifetime` is 600,000 milliseconds. An active request can
finish after the lifetime expires. The client checks sockets before reuse and
does not automatically replay failed requests.

Call `client.close()` to release idle connections and stop accepting requests.
Waiting requests fail and checked-out connections stay usable until closed.

## JavaScript compatibility
All HTTP client API, including the toplevel `@http.xxx` helpers and the generic `@http.Client` type,
has browser-compatible JavaScript backend support using `fetch` API,
Notice that some feature, such as proxy and streaming request body building,
are not supported on JavaScript backend due to limitation of `fetch` API.

## Writing HTTP servers
The recommended way to create HTTP servers is `@http.Server::run_forever(..)`.
A HTTP server should first get created via `@http.Server(..)`,
after that, `server.run_forever(f)` automatically start and run the server.
The callback function `f` is used to handle HTTP requests.
It receives two parameters:

- the request to process
- a `@http.ServerConnection` that can be used to read request body or send response.

Content of the incoming request body can be read streamingly
using `@io.BinaryReader` interface (or `@io.TextReader` interface through the builtin `.text` view)
on the `@http.ServerConnection` directly.

The procedure to send a response is:
1. initiate a response and send response header via `.send_response()`
2. send response body by using the `@http.ServerConnection` as `@io.BinaryWriter`.
   Text content can be written directly via `conn.text`
   through the `@io.TextWriter` interface as well
3. (optional) complete the response via `.end_response()`.
    If `.end_response()` is not called, it will be called automatically
    after `f` returns normally.

Here's an example server that returns 404 to every request:

```moonbit check
///|
/// A simple HTTP server that return 404 for every request
#cfg(target="native")
pub async fn server(listen_addr : @socket.Addr) -> Unit {
  @http.Server(listen_addr).run_forever((request, conn) => {
    conn.send_response(404, "NotFound")
    conn.text.write("`\{request.path}` not found")
  })
}
```
