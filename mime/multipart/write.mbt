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
/// Maximum byte length of a serialized `Bytes` output (`Int32::MAX_VALUE`).
const MAX_OUTPUT_BYTES : Int64 = 2147483647L

///|
/// Subtracts `cost` from `remaining`, raising `MultipartError` if the output
/// budget would be exceeded.
fn consume_output_budget(
  remaining : Int64,
  cost : Int64,
) -> Int64 raise MultipartError {
  if cost < 0L || cost > remaining {
    raise MultipartError("multipart: output exceeds maximum Bytes length")
  }
  remaining - cost
}

///|
/// Validates a MIME header field name for writing (non-empty RFC 7230 token),
/// charges its byte length against `remaining`, and returns `(name_bytes, next_remaining)`.
fn validate_header_name_bytes(
  name : String,
  remaining : Int64,
) -> (Bytes, Int64) raise MultipartError {
  let len = name.length()
  if len == 0 {
    raise MultipartError("multipart: invalid empty header name")
  }
  // `Name: ` + `\r\n` adds 4 framing bytes per header line.
  let next_remaining = consume_output_budget(remaining, len.to_int64() + 4L)
  let out = FixedArray::make(len, b'\x00')
  for i in 0..<len {
    let cu = name.unsafe_get(i)
    if cu > 0x7F {
      raise MultipartError("multipart: invalid header name character")
    }
    let b = cu.to_byte()
    if !is_valid_header_field_byte(b) {
      raise MultipartError("multipart: invalid header name character")
    }
    out[i] = b
  }
  (Bytes::from_array(out), next_remaining)
}

///|
/// Validates a MIME header value for writing (rejecting CR, LF, NUL, and other
/// ASCII control characters to prevent header injection), checks its UTF-8 byte
/// length against `remaining` BEFORE allocating, and returns `(value_bytes, next_remaining)`.
fn validate_header_value_bytes(
  value : String,
  remaining : Int64,
) -> (Bytes, Int64) raise MultipartError {
  let len = value.length()
  let mut all_ascii = true
  let mut utf8_len : Int64 = 0L
  let mut i : Int32 = 0
  while i < len {
    let cu = value.unsafe_get(i)
    if cu <= 0x7F {
      if !is_valid_header_value_byte(cu.to_byte()) {
        raise MultipartError("multipart: invalid header value character")
      }
      utf8_len += 1L
      i += 1
    } else {
      all_ascii = false
      if cu <= 0x7FF {
        utf8_len += 2L
        i += 1
      } else if cu >= 0xD800 && cu <= 0xDBFF {
        if i + 1 < len {
          let low = value.unsafe_get(i + 1)
          if low >= 0xDC00 && low <= 0xDFFF {
            utf8_len += 4L
            i += 2
            continue
          }
        }
        raise MultipartError(
          "multipart: invalid unpaired UTF-16 surrogate in header value",
        )
      } else if cu >= 0xDC00 && cu <= 0xDFFF {
        raise MultipartError(
          "multipart: invalid unpaired UTF-16 surrogate in header value",
        )
      } else {
        utf8_len += 3L
        i += 1
      }
    }
  }
  let next_remaining = consume_output_budget(remaining, utf8_len)
  if all_ascii {
    let out = FixedArray::make(len, b'\x00')
    for j in 0..<len {
      out[j] = value.unsafe_get(j).to_byte()
    }
    return (Bytes::from_array(out), next_remaining)
  }
  let bytes = @utf8.encode(value)
  for j in 0..<bytes.length() {
    if !is_valid_header_value_byte(bytes[j]) {
      raise MultipartError("multipart: invalid header value character")
    }
  }
  (bytes, next_remaining)
}

///|
/// Encoded header pair `(name_bytes, value_bytes)` for deterministic writing.
priv struct EncodedHeader {
  name : Bytes
  value : Bytes
}

///|
/// Serializes `parts` into a MIME multipart body (RFC 2046 / RFC 7578)
/// delimited by `boundary`.
///
/// Validates `boundary` according to RFC 2046 section 5.1.1 (`1..=70` ASCII
/// `bchars`, not ending in space) and rejects invalid header names or header
/// values containing CR, LF, NUL, or other ASCII control characters. Because
/// part bodies are written verbatim (matching Go's `mime/multipart.Writer`),
/// callers must ensure `--<boundary>` does not occur on a line by itself or as
/// the prefix of a line inside any part body (RFC 2046 section 5.1.1).
///
/// Headers within each part are written in lexicographically sorted key order
/// with CRLF (`\r\n`) line endings, matching Go's `mime/multipart.Writer`. When
/// `parts` is empty, writes `"--<boundary>--\r\n"`.
pub fn write(
  parts : ArrayView[Part],
  boundary~ : StringView,
) -> Bytes raise MultipartError {
  let boundary_bytes = validate_boundary(boundary)
  let b_len = boundary_bytes.length()

  if parts.is_empty() {
    let out = FixedArray::make(b_len + 6, b'\x00')
    out[0] = b'-'
    out[1] = b'-'
    out.blit_from_bytes(2, boundary_bytes, 0, b_len)
    out[b_len + 2] = b'-'
    out[b_len + 3] = b'-'
    out[b_len + 4] = b'\r'
    out[b_len + 5] = b'\n'
    return Bytes::from_array(out)
  }

  let part_count = parts.length()
  let encoded_headers : Array[Array[EncodedHeader]] = Array(capacity=part_count)
  // Reserve closing delimiter ("\r\n--" + boundary + "--\r\n") upfront.
  let mut remaining = consume_output_budget(
    MAX_OUTPUT_BYTES,
    8L + b_len.to_int64(),
  )

  for p_idx in 0..<part_count {
    let part = parts[p_idx]
    // Part delimiter ("--" or "\r\n--" + boundary + "\r\n"), blank line "\r\n", and body.
    let framing_cost = (if p_idx == 0 { 6L } else { 8L }) +
      b_len.to_int64() +
      part.body.length().to_int64()
    remaining = consume_output_budget(remaining, framing_cost)

    let h_len = part.headers.length()
    let keys : Array[String] = Array(capacity=h_len)
    for k, _ in part.headers {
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
      let values = part.headers[k]
      if values.is_empty() {
        continue
      }
      let (k_bytes, rem_after_first_key) = validate_header_name_bytes(
        k, remaining,
      )
      remaining = rem_after_first_key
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
    encoded_headers.push(part_hdrs)
  }

  let total_len = (MAX_OUTPUT_BYTES - remaining).to_int()
  let out = FixedArray::make(total_len, b'\x00')
  let mut pos : Int32 = 0

  for p_idx in 0..<part_count {
    if p_idx > 0 {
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

    let part_hdrs = encoded_headers[p_idx]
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
    pos += 2

    let body = parts[p_idx].body
    let body_len = body.length()
    if body_len > 0 {
      out.blit_from_bytesview(pos, body)
      pos += body_len
    }
  }

  out[pos] = b'\r'
  out[pos + 1] = b'\n'
  out[pos + 2] = b'-'
  out[pos + 3] = b'-'
  pos += 4
  out.blit_from_bytes(pos, boundary_bytes, 0, b_len)
  pos += b_len
  out[pos] = b'-'
  out[pos + 1] = b'-'
  out[pos + 2] = b'\r'
  out[pos + 3] = b'\n'

  Bytes::from_array(out)
}
