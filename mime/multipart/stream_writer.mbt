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
/// An asynchronous streaming MIME multipart writer over an `@io.BinaryWriter`
/// (such as `@http.ClientConnection`, `@http.ServerConnection`, `@fs.File`, or
/// `@io.MemoryPipeWrite`).
///
/// Streams each part's body directly from `@io.BinaryReader` in O(1) memory,
/// matching Go's `mime/multipart.Writer` wire format byte-for-byte.
struct StreamWriter[W] {
  inner : W
  boundary_bytes : Bytes
  mut part_count : Int32
  mut closed : Bool
  mut broken : Bool
}

///|
/// Creates an asynchronous streaming multipart writer over `inner` delimited
/// by `boundary`.
///
/// Validates `boundary` per RFC 2046 section 5.1.1 (`1..=70` valid ASCII bytes,
/// not ending in space). Because streamed bodies are forwarded verbatim without
/// buffering, callers should choose a boundary that will not appear in streamed
/// payloads.
pub fn[W] StreamWriter::StreamWriter(
  inner : W,
  boundary~ : StringView,
) -> StreamWriter[W] raise MultipartError {
  let boundary_bytes = validate_boundary(boundary, kind=InvalidInput)
  { inner, boundary_bytes, part_count: 0, closed: false, broken: false, }
}

///|
/// Builds the wire bytes for a part's opening delimiter, sorted headers, and
/// terminating blank line (`\r\n`).
fn build_part_preamble(
  boundary_bytes : Bytes,
  is_first : Bool,
  headers : Header,
) -> Bytes raise MultipartError {
  let b_len = boundary_bytes.length()
  let framing_cost = (if is_first { 6L } else { 8L }) + b_len.to_int64()
  let mut remaining = consume_output_budget(MAX_OUTPUT_BYTES, framing_cost)

  let hdr_index = headers.index
  let h_len = hdr_index.length()
  let keys : Array[String] = Array(capacity=h_len)
  for k, _ in hdr_index {
    keys.push(k)
  }
  if h_len == 2 {
    if keys[0].lexical_compare(keys[1]) > 0 {
      let tmp = keys[0]
      keys[0] = keys[1]
      keys[1] = tmp
    }
  } else if h_len > 2 {
    keys.sort_by(String::lexical_compare)
  }

  let part_hdrs : Array[EncodedHeader] = Array(capacity=h_len)
  for k in keys {
    let values = hdr_index[k]
    if values.is_empty() {
      continue
    }
    let (k_bytes, rem_after_k) = validate_header_name_bytes(k, remaining)
    remaining = rem_after_k
    let (v0_bytes, rem_after_v0) = validate_header_value_bytes(
      values[0],
      remaining,
    )
    remaining = rem_after_v0
    part_hdrs.push({ name: k_bytes, value: v0_bytes, })
    for vi in 1..<values.length() {
      remaining = consume_output_budget(
        remaining,
        k_bytes.length().to_int64() + 4L,
      )
      let (vi_bytes, rem_after_vi) = validate_header_value_bytes(
        values[vi],
        remaining,
      )
      remaining = rem_after_vi
      part_hdrs.push({ name: k_bytes, value: vi_bytes, })
    }
  }

  let total_len = (MAX_OUTPUT_BYTES - remaining).to_int()
  let out = FixedArray::make(total_len, b'\x00')
  let mut pos : Int32 = 0
  if !is_first {
    out[pos] = b'\r'
    out[pos + 1] = b'\n'
    pos += 2
  }
  out[pos] = b'-'
  out[pos + 1] = b'-'
  pos += 2
  out.blit_from_bytes(pos, boundary_bytes, 0, b_len)
  pos += b_len
  out[pos] = b'\r'
  out[pos + 1] = b'\n'
  pos += 2

  for hdr in part_hdrs {
    let k_len = hdr.name.length()
    out.blit_from_bytes(pos, hdr.name, 0, k_len)
    pos += k_len
    out[pos] = b':'
    out[pos + 1] = b' '
    pos += 2
    let v_len = hdr.value.length()
    if v_len > 0 {
      out.blit_from_bytes(pos, hdr.value, 0, v_len)
      pos += v_len
    }
    out[pos] = b'\r'
    out[pos + 1] = b'\n'
    pos += 2
  }
  out[pos] = b'\r'
  out[pos + 1] = b'\n'
  Bytes::from_array(out)
}

///|
/// Writes a part with optional `headers` and streams `body` directly from an
/// `@io.BinaryReader` in O(1) memory.
///
/// If an I/O error or cancellation occurs after writing starts, the writer is
/// marked broken so subsequent `write_*` or `close` calls fail rather than
/// sealing a truncated multipart message.
pub async fn[W : @io.BinaryWriter] StreamWriter::write_part(
  self : StreamWriter[W],
  headers? : Header,
  body~ : &@io.BinaryReader,
) -> Unit {
  if self.broken {
    raise make_error(
      InvalidInput,
      "multipart: writer is broken after previous I/O error",
    )
  }
  if self.closed {
    raise make_error(InvalidInput, "multipart: writer is already closed")
  }
  let hdrs = headers.unwrap_or_else(Header::empty)
  let preamble = build_part_preamble(
    self.boundary_bytes,
    self.part_count == 0,
    hdrs,
  )
  self.broken = true
  self.inner.write(preamble)
  self.inner.write_reader(body)
  self.part_count += 1
  self.broken = false
}

///|
/// Writes a `multipart/form-data` text field part with
/// `Content-Disposition: form-data; name="<name>"` and a UTF-8 encoded value.
pub async fn[W : @io.BinaryWriter] StreamWriter::write_field(
  self : StreamWriter[W],
  name~ : StringView,
  value~ : StringView,
) -> Unit {
  if self.broken {
    raise make_error(
      InvalidInput,
      "multipart: writer is broken after previous I/O error",
    )
  }
  if self.closed {
    raise make_error(InvalidInput, "multipart: writer is already closed")
  }
  if has_unpaired_surrogate(value) {
    raise make_error(
      InvalidInput,
      "multipart: invalid unpaired UTF-16 surrogate in field value",
    )
  }
  let part = Part::form_field(name~, value~)
  let preamble = build_part_preamble(
    self.boundary_bytes,
    self.part_count == 0,
    part.headers,
  )
  self.broken = true
  self.inner.write(preamble)
  if part.body.length() > 0 {
    self.inner.write(part.body)
  }
  self.part_count += 1
  self.broken = false
}

///|
/// Writes a `multipart/form-data` file upload part with
/// `Content-Disposition: form-data; name="<name>"; filename="<filename>"` and
/// `Content-Type` (defaulting to `"application/octet-stream"`), streaming
/// `body` directly from an `@io.BinaryReader` in O(1) memory.
pub async fn[W : @io.BinaryWriter] StreamWriter::write_file(
  self : StreamWriter[W],
  name~ : StringView,
  filename~ : StringView,
  content_type? : StringView,
  body~ : &@io.BinaryReader,
) -> Unit {
  if self.broken {
    raise make_error(
      InvalidInput,
      "multipart: writer is broken after previous I/O error",
    )
  }
  if self.closed {
    raise make_error(InvalidInput, "multipart: writer is already closed")
  }
  let part = Part::form_file(name~, filename~, content_type?, body=b"")
  let preamble = build_part_preamble(
    self.boundary_bytes,
    self.part_count == 0,
    part.headers,
  )
  self.broken = true
  self.inner.write(preamble)
  self.inner.write_reader(body)
  self.part_count += 1
  self.broken = false
}

///|
/// Finishes the multipart message by writing the closing `--<boundary>--\r\n`
/// delimiter. Calling `close` multiple times after a successful close is
/// idempotent; calling `write_*` after `close` or calling `close` after a
/// failed/cancelled write raises `MultipartError` (`InvalidInput`).
pub async fn[W : @io.BinaryWriter] StreamWriter::close(
  self : StreamWriter[W],
) -> Unit {
  if self.closed {
    return
  }
  if self.broken {
    raise make_error(
      InvalidInput,
      "multipart: writer is broken after previous I/O error",
    )
  }
  let b_len = self.boundary_bytes.length()
  let has_parts = self.part_count > 0
  let total_len = b_len + (if has_parts { 8 } else { 6 })
  let out = FixedArray::make(total_len, b'\x00')
  let mut pos : Int32 = 0
  if has_parts {
    out[pos] = b'\r'
    out[pos + 1] = b'\n'
    pos += 2
  }
  out[pos] = b'-'
  out[pos + 1] = b'-'
  pos += 2
  out.blit_from_bytes(pos, self.boundary_bytes, 0, b_len)
  pos += b_len
  out[pos] = b'-'
  out[pos + 1] = b'-'
  out[pos + 2] = b'\r'
  out[pos + 3] = b'\n'
  self.broken = true
  self.inner.write(Bytes::from_array(out))
  self.broken = false
  self.closed = true
}
