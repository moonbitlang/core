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
fn bytes_reader(data : BytesView) -> @io.MemoryReader {
  MemoryReader(w => w.write(data))
}

///|
/// Drives `Decoder` on `wire` fed in fixed `chunk_size`-byte increments,
/// returning all decoded `(Header, Bytes)` parts.
fn decode_chunked(
  wire : Bytes,
  boundary~ : StringView,
  chunk_size : Int32,
  limits? : @multipart.Limits,
) -> Array[(@multipart.Header, Bytes)] raise @multipart.MultipartError {
  let dec = @multipart.Decoder(boundary~, limits?)
  let out : Array[(@multipart.Header, Bytes)] = []
  let mut cur_header : @multipart.Header? = None
  let cur_body : Array[Byte] = []
  let buf : Array[Byte] = []
  let mut src_pos : Int32 = 0
  let total = wire.length()
  while true {
    let eof = src_pos >= total
    let view = Bytes::from_array(buf)
    let (consumed, ev) = dec.step(view, eof~)
    if consumed > 0 {
      let remaining = buf.length() - consumed
      for i in 0..<remaining {
        buf[i] = buf[consumed + i]
      }
      buf.truncate(remaining)
    }
    match ev {
      NeedMoreInput => {
        if src_pos >= total {
          abort("Decoder returned NeedMoreInput at EOF")
        }
        let take = if total - src_pos < chunk_size {
          total - src_pos
        } else {
          chunk_size
        }
        for i in 0..<take {
          buf.push(wire[src_pos + i])
        }
        src_pos += take
      }
      PartStart(hdr) => {
        cur_header = Some(hdr)
        cur_body.clear()
      }
      Body(chunk) =>
        for i in 0..<chunk.length() {
          cur_body.push(chunk[i])
        }
      PartEnd => {
        let hdr = cur_header.unwrap()
        out.push((hdr, Bytes::from_array(cur_body)))
        cur_header = None
        cur_body.clear()
      }
      Done => break
    }
  }
  if !dec.is_finished() {
    abort("Decoder did not finish")
  }
  out
}

///|
test "differential: Decoder matches parse across chunk sizes 1..full" {
  let big_payload = FixedArray::make(2048, b'a')
  big_payload[500] = b'\r'
  big_payload[501] = b'\n'
  big_payload[502] = b'-'
  big_payload[503] = b'-'
  big_payload[515] = b'b'
  let big_bytes = Bytes::from_array(big_payload)
  let big_wire = @multipart.encode(
    [
      @multipart.Part::form_file(name="big", filename="big.bin", body=big_bytes),
      @multipart.Part::form_field(name="tail", value="done"),
    ],
    boundary="aaaaaaaaaaaa",
  )

  let corpus : ReadOnlyArray[(String, Bytes)] = [
    // Zero-part messages
    ("abc", b"--abc--\r\n"),
    ("abc", b"--abc--\n"),
    ("abc", b"--abc--"),
    ("abc", b"--abc-- \t"),
    ("abc", b"preamble\r\n--abc--\r\n"),
    // Empty parts & App Engine style consecutive empty parts
    ("abc", b"--abc\r\nFoo: bar\r\n\r\n--abc--"),
    ("abc", b"--abc\r\nFoo: bar\r\n\r\n\r\n--abc--"),
    ("abc", b"--abc\r\nFoo: bar\r\n\r\n\r\n\r\n--abc--"),
    ("abc", b"--abc\r\nFoo: 1\r\n\r\n--abc\r\nFoo: 2\r\n\r\n--abc-- \t"),
    // Preamble false positives, transport padding, folded & repeated headers
    (
      "MyBoundary", b"\r\n--MyBoundaryFAKE\r\n--MyBoundary bogus\r\n--MyBoundary   \t \r\nHeader1: value1\r\nX-Fold: a\r\n  b\r\nX-Dup: v1\r\nx-dup: v2\r\n\r\nMy value\r\nThe end.\r\n--MyBoundary\r\n\r\nno headers\r\n--MyBoundary-- \t\r\n\r\nepilogue",
    ),
    // LF-only mode
    (
      "MyBoundary", b"\npreamble\n--MyBoundary \t\nHeader1: value1\n\nMy value\nThe end.\n--MyBoundary\n\nempty headers\n--MyBoundary--\n\nepilogue",
    ),
    // Fake boundaries & nested boundaries
    ("sep", b"--sep\r\nFoo: bar\r\n\r\n--sepFAKE\r\n--sep--"),
    ("sep", b"--sep\r\n\r\nhello\r\n--sep-\r\n--sep--"),
    (
      "foo", b"--foo\r\nContent-Type: multipart/alternative; boundary=\"foo-bar\"\r\n\r\n--foo-bar\r\n\r\nBody\r\n--foo-bar--\r\n--foo--",
    ),
    (
      "foo", b"--foo\r\nContent-Type: multipart/alternative; boundary=\"foo--\"\r\n\r\n--foo--\r\n\r\nBody\r\n--foo--",
    ),
    // Large BMH payload
    ("aaaaaaaaaaaa", big_wire),
  ]

  let chunk_sizes : ReadOnlyArray[Int32] = [1, 2, 3, 5, 7, 13, 64, 4096]
  for tc in corpus {
    let (boundary, wire) = tc
    let expected = @multipart.parse(wire, boundary~)
    for cs in chunk_sizes {
      let got = decode_chunked(wire, boundary~, cs)
      assert_eq(got.length(), expected.length())
      for i in 0..<expected.length() {
        assert_eq(got[i].0, expected[i].headers)
        assert_eq(got[i].1, expected[i].body.to_owned())
      }
    }
  }
}

///|
test "differential: Decoder error kinds match parse across chunk sizes" {
  let cases : ReadOnlyArray[(String, Bytes, @multipart.Limits)] = [
    ("b", b"", Limits()),
    ("b", b"preamble only\r\n", Limits()),
    ("b", b"--b", Limits()),
    ("b", b"--b\r", Limits()),
    ("b", b"--b\r\nFoo: bar\r\n\r\nunterminated", Limits()),
    ("b", b"--b\r\nFoo: bar\r\n\r\nunterminated\r\n--b-", Limits()),
    ("b", b"--b\r\nFoo: bar\r\n\r\nunterminated\r\n--b", Limits()),
    ("b", b"--b\r\n\r\nhi\r\n--b--\n", Limits()),
    ("b", b"--b\n\nhi\n--b--\r\n", Limits()),
    ("b", b"--b\r\n\r\nhi\r\n--b bogus\r\n--b--", Limits()),
    ("b", b"--b\r\n\r\nhi\r\n--b--bogus\r\n--b--", Limits()),
    ("b", b"--b\r\n\r\nhi\r\n--b--\r", Limits()),
    ("b", b"--b\r\n Foo: bar\r\n\r\nhi\r\n--b--", Limits()),
    ("b", b"--b\r\nNoColonLine\r\n\r\nhi\r\n--b--", Limits()),
    ("b", b"--b\r\nFoo: bar", Limits()),
    ("b", b"--b\r\nFoo: bar\r\n cont_eof", Limits()),
    ("b", b"--b\r\n", Limits()),
    (
      "b",
      b"--b\r\nX-A: 1\r\n\r\na\r\n--b\r\nX-B: 2\r\n\r\nb\r\n--b--\r\n",
      Limits(max_parts=1),
    ),
    (
      "b",
      b"--b\r\nX-A: 1\r\nX-B: 2\r\n\r\na\r\n--b--\r\n",
      Limits(max_headers=1),
    ),
    (
      "b",
      b"--b\r\nX-Long: 01234567890123456789\r\n\r\na\r\n--b--\r\n",
      Limits(max_header_bytes=16),
    ),
  ]

  let chunk_sizes : ReadOnlyArray[Int32] = [1, 3, 7, 1024]
  for tc in cases {
    let (boundary, wire, limits) = tc
    let expected_err = match
      (Ok(@multipart.parse(wire, boundary~, limits~)) catch { e => Err(e) }) {
      Err(e) => e
      Ok(_) => fail("expected parse error")
    }
    for cs in chunk_sizes {
      let got_err = match
        (Ok(decode_chunked(wire, boundary~, cs, limits~)) catch { e => Err(e) }) {
        Err(e) => e
        Ok(_) => fail("expected Decoder error at chunk_size=\{cs}")
      }
      assert_eq(got_err.kind(), expected_err.kind())
    }
  }
}

///|
async test "StreamWriter and StreamReader round-trip over memory_pipe" {
  let boundary = "----MoonBitStreamPipeBoundary"
  let payload_arr = FixedArray::make(131072, b'\x00')
  for i in 0..<payload_arr.length() {
    payload_arr[i] = ((i * 73 + 19) & 0xFF).to_byte()
  }
  let big_payload = Bytes::from_array(payload_arr)

  let (r, w) = @io.memory_pipe()
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      defer w.close()
      let writer = @multipart.StreamWriter(w, boundary~)
      writer.write_field(name="title", value="Streamed Upload")
      writer.write_file(
        name="blob",
        filename="dir/sub/payload.bin",
        content_type="application/octet-stream",
        body=bytes_reader(big_payload),
      )
      writer.write_part(
        headers=Header([("X-Tag", "a"), ("X-Tag", "b")]),
        body=bytes_reader(b"custom-part-body"),
      )
      writer.close()
      // Closing a second time is idempotent.
      writer.close()
      // Writing after close raises InvalidInput.
      let after_close = Ok(writer.write_field(name="late", value="no")) catch {
        e => Err(e)
      }
      assert_true(after_close is Err(_))
    }

    defer r.close()
    let reader = @multipart.StreamReader(r, boundary~)

    // Part 0: form field
    let p0 = reader.next_part().unwrap()
    debug_inspect(p0.form_name(), content="Some(\"title\")")
    debug_inspect(p0.filename(), content="None")
    inspect(@utf8.decode(p0.read_all()), content="Streamed Upload")

    // Part 1: 128 KiB binary file read incrementally in small 1000-byte chunks
    let p1 = reader.next_part().unwrap()
    debug_inspect(p1.form_name(), content="Some(\"blob\")")
    debug_inspect(p1.filename(), content="Some(\"payload.bin\")")
    debug_inspect(
      p1.headers.raw_filename(),
      content="Some(\"dir/sub/payload.bin\")",
    )
    debug_inspect(
      p1.headers.get("Content-Type"),
      content="Some(\"application/octet-stream\")",
    )
    let received : Array[Byte] = Array(capacity=big_payload.length())
    let tmp = FixedArray::make(1000, b'\x00')
    while true {
      let n = p1.read_into(tmp.mut_view())
      if n == 0 {
        break
      }
      for i in 0..<n {
        received.push(tmp[i])
      }
    }
    assert_eq(Bytes::from_array(received), big_payload)

    // Part 2: custom multi-value headers
    let p2 = reader.next_part().unwrap()
    debug_inspect(
      p2.headers.get_all("x-tag"),
      content=(
        #|<ArrayView: ["a", "b"]>
      ),
    )
    inspect(p2.read_all(), content="b\"custom-part-body\"")

    // End of stream
    assert_true(reader.next_part() is None)
    assert_true(reader.next_part() is None)
  }
}

///|
async test "StreamReader auto-drains skipped parts and invalidates stale PartReader" {
  let boundary = "skip-sep"
  let wire = @multipart.encode(
    [
      @multipart.Part::form_field(name="skip_me", value="a".repeat(20000)),
      @multipart.Part::form_field(name="partial", value="0123456789abcdef"),
      @multipart.Part::form_field(name="keep_me", value="final-value"),
    ],
    boundary~,
  )
  let reader = @multipart.StreamReader(bytes_reader(wire), boundary~)

  // Completely skip part 0 without reading its body
  let p0 = reader.next_part().unwrap()
  debug_inspect(p0.form_name(), content="Some(\"skip_me\")")

  // Partially read part 1 (only first 4 bytes), then advance to part 2
  let p1 = reader.next_part().unwrap()
  debug_inspect(p1.form_name(), content="Some(\"partial\")")
  // Stale p0 must immediately return EOF
  inspect(p0.read_all().length(), content="0")
  inspect(p1.read_exactly(4), content="b\"0123\"")

  let p2 = reader.next_part().unwrap()
  // Stale p1 must immediately return EOF without stealing bytes from p2
  inspect(p1.read_all().length(), content="0")
  debug_inspect(p2.form_name(), content="Some(\"keep_me\")")
  inspect(p2.read_all(), content="b\"final-value\"")
  assert_true(reader.next_part() is None)
}

///|
async test "StreamWriter byte-exact parity with encode (including empty message)" {
  let boundary = "parity-boundary"
  let parts : ReadOnlyArray[@multipart.Part] = [
    @multipart.Part::form_field(name="a", value="hello"),
    @multipart.Part::form_file(
      name="f",
      filename="a\"b\\c.txt",
      content_type="text/plain",
      body=b"line1\r\nline2",
    ),
  ]
  let expected = @multipart.encode(parts, boundary~)
  let (r, w) = @io.memory_pipe()
  let mut streamed = b""
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      defer w.close()
      let writer = @multipart.StreamWriter(w, boundary~)
      writer.write_field(name="a", value="hello")
      writer.write_file(
        name="f",
        filename="a\"b\\c.txt",
        content_type="text/plain",
        body=bytes_reader(b"line1\r\nline2"),
      )
      writer.close()
    }
    defer r.close()
    streamed = r.read_all()
  }
  assert_eq(streamed, expected)

  // Empty StreamWriter matches encode([], boundary~)
  let (r2, w2) = @io.memory_pipe()
  let mut empty_streamed = b""
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      defer w2.close()
      let writer = @multipart.StreamWriter(w2, boundary~)
      writer.close()
    }
    defer r2.close()
    empty_streamed = r2.read_all()
  }
  assert_eq(empty_streamed, @multipart.encode([], boundary~))
}

///|
#cfg(any(target="native", target="wasm"))
async test "end-to-end async/http streaming multipart upload and response" {
  let license_bytes = {
    let f = @fs.open("LICENSE", mode=ReadOnly)
    defer f.close()
    f.read_all()
  }
  let big_arr = FixedArray::make(65536, b'\x00')
  for i in 0..<big_arr.length() {
    big_arr[i] = ((i * 37 + 11) & 0xFF).to_byte()
  }
  let big_bytes = Bytes::from_array(big_arr)

  let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let received_summary : Array[String] = []
  let mut received_license = b""
  let mut received_big = b""

  @async.with_task_group() <| group => {
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, conn) => {
        let ct = req.headers.get("content-type").unwrap()
        let boundary = @multipart.boundary_from_content_type(ct)
        let reader = @multipart.StreamReader(conn, boundary~)
        while reader.next_part() is Some(part) {
          let fname = part.form_name().unwrap_or("")
          let file = part.filename().unwrap_or("")
          let body = part.read_all()
          received_summary.push("\{fname}:\{file}:\{body.length()}")
          if fname == "license" {
            received_license = body
          } else if fname == "binary" {
            received_big = body
          }
        }
        // Stream back a multipart/mixed response directly on ServerConnection.
        let resp_boundary = "----ServerRespBoundary"
        conn.send_response(200, "OK", extra_headers={
          "Content-Type": @multipart.content_type(
            boundary=resp_boundary,
            subtype="mixed",
          ),
        })
        let resp_writer = @multipart.StreamWriter(conn, boundary=resp_boundary)
        resp_writer.write_part(
          headers=Header([("Content-Type", "text/plain")]),
          body=bytes_reader(b"upload-ok"),
        )
        resp_writer.write_part(
          headers=Header([("Content-Type", "application/octet-stream")]),
          body=bytes_reader(b"\xde\xad\xbe\xef"),
        )
        resp_writer.close()
        conn.end_response()
      })
    }

    let client = @http.Client()
    defer client.close()
    let upload_boundary = "----HttpUploadBoundary77"
    let conn = client.request_stream(
      Post,
      "http://\{server.local_addr()}/upload",
      extra_headers={
        "Content-Type": @multipart.content_type(boundary=upload_boundary),
      },
    )
    defer conn.close()
    let writer = @multipart.StreamWriter(conn, boundary=upload_boundary)
    writer.write_field(name="note", value="hello http")
    let license_file = @fs.open("LICENSE", mode=ReadOnly)
    defer license_file.close()
    writer.write_file(
      name="license",
      filename="docs/LICENSE",
      content_type="text/plain",
      body=license_file,
    )
    writer.write_file(
      name="binary",
      filename="blob.bin",
      body=bytes_reader(big_bytes),
    )
    writer.close()

    let resp = conn.end_request()
    inspect(resp.code, content="200")
    let resp_ct = resp.headers.get("content-type").unwrap()
    let resp_boundary = @multipart.boundary_from_content_type(resp_ct)
    let resp_reader = @multipart.StreamReader(conn, boundary=resp_boundary)
    let rp0 = resp_reader.next_part().unwrap()
    debug_inspect(
      rp0.headers.get("Content-Type"),
      content="Some(\"text/plain\")",
    )
    inspect(rp0.read_all(), content="b\"upload-ok\"")
    let rp1 = resp_reader.next_part().unwrap()
    inspect(rp1.read_all(), content="b\"\\xde\\xad\\xbe\\xef\"")
    assert_true(resp_reader.next_part() is None)
  }

  assert_eq(received_license, license_bytes)
  assert_eq(received_big, big_bytes)
  debug_inspect(
    received_summary,
    content="[\"note::10\", \"license:LICENSE:\{license_bytes.length()}\", \"binary:blob.bin:65536\"]",
  )
}

///|
async test "StreamWriter rejects unpaired surrogates pre-IO and marks broken after mid-stream I/O error" {
  let lone_high = b"\x00\xd8".to_unchecked_string()
  let (r1, w1) = @io.memory_pipe()
  let mut valid_wire = b""
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      defer w1.close()
      let writer = @multipart.StreamWriter(w1, boundary="safe-b")
      // Pre-IO validation error leaves writer usable.
      let bad_val = Ok(writer.write_field(name="k", value="x" + lone_high)) catch {
        e => Err(e)
      }
      assert_true(bad_val is Err(_))
      writer.write_field(name="ok", value="still-works")
      writer.close()
    }
    defer r1.close()
    valid_wire = r1.read_all()
  }
  let parsed = @multipart.parse(valid_wire, boundary="safe-b")
  inspect(parsed.length(), content="1")
  inspect(parsed[0].body, content="b\"still-works\"")

  // Mid-stream reader failure must mark StreamWriter broken so close() does not
  // seal a truncated part into a syntactically valid message.
  let (r2, w2) = @io.memory_pipe()
  let mut broken_wire = b""
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      defer w2.close()
      let writer = @multipart.StreamWriter(w2, boundary="brk")
      let failing_body = @io.MemoryReader(pw => {
        pw.write(b"partial-data")
        fail("disk read error")
      })
      let write_res = Ok(
        writer.write_file(name="f", filename="a.bin", body=failing_body),
      ) catch {
        e => Err(e)
      }
      assert_true(write_res is Err(_))
      // Subsequent write and close must both fail instead of sealing the stream.
      let next_write = Ok(writer.write_field(name="k", value="v")) catch {
        e => Err(e)
      }
      assert_true(next_write is Err(_))
      let close_res = Ok(writer.close()) catch { e => Err(e) }
      assert_true(close_res is Err(_))
    }
    defer r2.close()
    broken_wire = r2.read_all()
  }
  // Because close() refused to write `--brk--`, receiver rejects the truncated upload!
  let recv = Ok(@multipart.parse(broken_wire, boundary="brk")) catch {
    e => Err(e)
  }
  match recv {
    Err(err) => assert_eq(err.kind(), UnexpectedEof)
    Ok(_) => fail("truncated broken stream must not parse as complete")
  }
}
