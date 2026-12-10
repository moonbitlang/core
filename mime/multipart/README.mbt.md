# MIME Multipart

RFC 2046 / RFC 7578 MIME multipart (`multipart/form-data`) parser and encoder,
mirroring Go's `mime/multipart` wire semantics and building on
`moonbitlang/core/mime` and `moonbitlang/core/async/io`.

Following `moonbitlang/core/compress/gzip`, this package provides three layers
sharing the same `Header`, `Limits`, and `MultipartError` types:

1. **One-shot in-memory:** `parse`, `encode`, `choose_boundary`, `content_type`,
   `boundary_from_content_type`, and `Part`.
2. **Sans-IO incremental:** `Decoder` and `DecodeEvent`.
3. **Async streaming over `async/io`:** `StreamReader[R]`, `PartReader[R]`
   (implements `@io.BinaryReader`), and `StreamWriter[W]` (over
   `@io.BinaryWriter`), composable directly with `moonbitlang/core/async/http`
   and `moonbitlang/core/async/fs`.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/mime/multipart",
}
```

## One-Shot In-Memory Usage

Encode form fields and file uploads with a collision-free boundary, build the
`Content-Type` header, and parse the message back:

```mbt check
///|
test "encode and parse multipart form-data" {
  let parts : ReadOnlyArray[@multipart.Part] = [
    @multipart.Part::form_field(name="user", value="Alice"),
    @multipart.Part::form_file(
      name="avatar",
      filename="photo.png",
      content_type="image/png",
      body=b"\x89PNG\r\n\x1a\n",
    ),
  ]
  let boundary = @multipart.choose_boundary(parts)
  let ct = @multipart.content_type(boundary~)
  let encoded = @multipart.encode(parts, boundary~)

  let parsed_boundary = @multipart.boundary_from_content_type(ct)
  let parsed = @multipart.parse(encoded, boundary=parsed_boundary)
  inspect(parsed.length(), content="2")
  debug_inspect(parsed[0].form_name(), content="Some(\"user\")")
  debug_inspect(parsed[0].filename(), content="None")
  inspect(parsed[0].body, content="b\"Alice\"")
  debug_inspect(parsed[1].form_name(), content="Some(\"avatar\")")
  debug_inspect(parsed[1].filename(), content="Some(\"photo.png\")")
  debug_inspect(
    parsed[1].headers.get("content-type"),
    content="Some(\"image/png\")",
  )
  inspect(parsed[1].body, content="b\"\\x89PNG\\x0d\\x0a\\x1a\\x0a\"")
}
```

Custom MIME parts with multi-value headers can be destructured and inspected
case-insensitively through the immutable `Header` type:

```mbt check
///|
test "custom part headers and multi-value lookup" {
  let raw = b"preamble ignored\r\n--sep\r\ncontent-type: text/plain\r\nx-note: line1\r\n  line2\r\nX-Tag: first\r\nx-tag: second\r\n\r\nhello\r\n--sep--\r\nepilogue ignored"
  let parts = @multipart.parse(raw, boundary="sep")
  inspect(parts.length(), content="1")
  let { headers, body, } = parts[0]
  debug_inspect(headers.get("Content-Type"), content="Some(\"text/plain\")")
  debug_inspect(headers.get("X-Note"), content="Some(\"line1 line2\")")
  debug_inspect(headers.get("X-Tag"), content="Some(\"first\")")
  debug_inspect(
    headers.get_all("x-tag"),
    content=(
      #|<ArrayView: ["first", "second"]>
    ),
  )
  inspect(body, content="b\"hello\"")
}
```

## Streaming with `async/io` and `async/http`

`StreamReader` and `StreamWriter` stream large payloads in O(1) memory directly
over any `@io.BinaryReader` / `@io.BinaryWriter` (including
`@http.ServerConnection`, `@http.ClientConnection`, and `@fs.File`):

```moonbit no_check
// Server receiving a streamed multipart upload:
let boundary = @multipart.boundary_from_content_type(
  req.headers.get("content-type").unwrap(),
)
let reader = @multipart.StreamReader(conn, boundary~)
while reader.next_part() is Some(part) {
  if part.filename() is Some(fname) && fname != "" {
    let out = @fs.open(fname, mode=WriteOnly, create_mode=CreateOrTruncate)
    defer out.close()
    out.write_reader(part) // O(1)-memory streaming to disk
  } else {
    let value = part.read_all()
    ...
  }
}

// Client streaming a file upload over HTTP:
let boundary = "----MyUploadBoundary"
let conn = client.request_stream(
  Post,
  url,
  extra_headers={ "Content-Type": @multipart.content_type(boundary~) },
)
defer conn.close()
let writer = @multipart.StreamWriter(conn, boundary~)
writer.write_field(name="title", value="Archive")
let file = @fs.open("archive.tar.gz", mode=ReadOnly)
defer file.close()
writer.write_file(name="file", filename="archive.tar.gz", body=file)
writer.close()
let resp = conn.end_request()
```

## Notes and Edge Cases

- **Zero-copy raw bodies:** Both `parse` and `Decoder::step` emit raw body
  bytes without implicit `quoted-printable` decoding (matching Go's
  `Reader.NextRawPart`, not `NextPart`). Because each `Part` returned by `parse`
  borrows from the input buffer, retaining a `Part` keeps the underlying buffer
  alive; copy `part.body` if you need to retain a small slice long-term.
- **Immutable multi-value `Header`:** Header names are normalized to canonical
  MIME casing (for example, `"Content-Disposition"`, `"Content-Type"`,
  `"Foo-Bar"`), lookups (`get`, `get_all`, `contains`) are ASCII
  case-insensitive, and repeated header values are preserved in order without
  lossy joining. Header names must be valid RFC 7230 tokens, and wire header
  values must be valid UTF-8 without control characters other than HTAB
  (non-UTF-8 wire header bytes are rejected with `Malformed`). Folded
  continuation lines are unfolded cleanly.
- **Filenames and `Content-Disposition`:** `form_name()`, `filename()`, and
  `raw_filename()` parse the first `Content-Disposition` header via
  `@mime.parse_media_type` (including RFC 2231 `filename*` and continuations)
  and return `String?` so an absent parameter (`None`) is distinct from an
  explicit empty `filename=""` (`Some("")`). `filename()` strips POSIX `/`
  directory prefixes per RFC 7578 section 4.2; use `part.headers.raw_filename()`
  if you need the unmodified value, and
  `part.headers.get_all("Content-Disposition")` if you need to detect duplicate
  `Content-Disposition` headers. `Part::form_file` and `StreamWriter::write_file`
  emit plain quoted `filename="..."` (escaping `\`, `"`, `\r`, `\n`) per
  RFC 7578 section 4.2 and Go's `Writer.CreateFormFile`.
- **Boundary validation and collision safety:** All entry points enforce RFC
  2046 boundary validation (`1..=70` valid ASCII bytes, not ending in space).
  In-memory `encode` also verifies that no part body contains a delimiter
  sequence matching `boundary` (raising `BoundaryCollision`); use
  `choose_boundary(parts)` to deterministically pick a collision-free boundary
  and `content_type(boundary~)` to format the matching `Content-Type` header.
  Because `StreamWriter` forwards streamed bodies without buffering, callers
  should choose a boundary that will not occur in streamed payloads.
- **Line endings, limits, and error kinds:** `encode` and `StreamWriter` always
  emit CRLF (`\r\n`) delimiters and lexicographically sorted header keys,
  writing `"--<boundary>--\r\n"` for an empty message. `parse`, `Decoder`, and
  `StreamReader` accept both CRLF and LF-only streams (determined from the first
  opening boundary line) and optional trailing LWSP transport padding. `Limits()`
  defaults to `max_parts=1000`, `max_headers=10000`, and
  `max_header_bytes=10 MiB`, and `MultipartError` exposes `kind()`
  (`InvalidInput`, `Malformed`, `UnexpectedEof`, `LimitExceeded`,
  `BoundaryCollision`) and input byte `offset()`.
