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
/// Subtracts `cost` from `remaining`, raising `MultipartError` (`LimitExceeded`)
/// if the output budget would be exceeded.
fn consume_output_budget(
  remaining : Int64,
  cost : Int64,
) -> Int64 raise MultipartError {
  if cost < 0L || cost > remaining {
    raise make_error(
      LimitExceeded,
      "multipart: output exceeds maximum Bytes length",
    )
  }
  remaining - cost
}

///|
/// Validates a MIME header field name for encoding (non-empty RFC 7230 token),
/// charges its byte length against `remaining`, and returns `(name_bytes, next_remaining)`.
fn validate_header_name_bytes(
  name : String,
  remaining : Int64,
) -> (Bytes, Int64) raise MultipartError {
  let len = name.length()
  if len == 0 {
    raise make_error(InvalidInput, "multipart: invalid empty header name")
  }
  // `Name: ` + `\r\n` adds 4 framing bytes per header line.
  let next_remaining = consume_output_budget(remaining, len.to_int64() + 4L)
  let out = FixedArray::make(len, b'\x00')
  for i in 0..<len {
    let cu = name.unsafe_get(i)
    if cu > 0x7F {
      raise make_error(InvalidInput, "multipart: invalid header name character")
    }
    let b = cu.to_byte()
    if !is_valid_header_field_byte(b) {
      raise make_error(InvalidInput, "multipart: invalid header name character")
    }
    out[i] = b
  }
  (Bytes::from_array(out), next_remaining)
}

///|
/// Validates a MIME header value for encoding (rejecting CR, LF, NUL, and other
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
        raise make_error(
          InvalidInput,
          "multipart: invalid header value character",
        )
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
        raise make_error(
          InvalidInput,
          "multipart: invalid unpaired UTF-16 surrogate in header value",
        )
      } else if cu >= 0xDC00 && cu <= 0xDFFF {
        raise make_error(
          InvalidInput,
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
      raise make_error(
        InvalidInput,
        "multipart: invalid header value character",
      )
    }
  }
  (bytes, next_remaining)
}

///|
/// Reports whether `body` contains a delimiter sequence that would terminate a
/// part early under RFC 2046 CRLF or LF parsing (`--<boundary>` at offset 0 or
/// `\n--<boundary>` anywhere in `body`, followed by a delimiter-stopping byte).
fn body_collides_with_boundary(
  body : BytesView,
  lf_dash_pat : Bytes,
  dash_boundary : BytesView,
  bmh_shift : FixedArray[Int32]?,
) -> Bool {
  let dash_len = dash_boundary.length()
  if body.length() < dash_len {
    return false
  }
  if body.has_prefix(dash_boundary) && stops_part_body(body, dash_len) {
    return true
  }
  let pat_len = lf_dash_pat.length()
  if body.length() < pat_len {
    return false
  }
  let lf_dash_view = lf_dash_pat[:]
  let mut search_pos : Int32 = 0
  while search_pos <= body.length() - pat_len {
    let match_pos = match bmh_shift {
      Some(shift) => find_bmh(body, search_pos, lf_dash_pat, 0, pat_len, shift)
      None =>
        match body[search_pos:].find(lf_dash_view) {
          None => -1
          Some(rel) => search_pos + rel
        }
    }
    if match_pos < 0 {
      return false
    }
    let after = match_pos + pat_len
    if stops_part_body(body, after) {
      return true
    }
    search_pos = after + 1
  }
  false
}

///|
/// Reports whether any part body in `parts` collides with `boundary_bytes`.
fn parts_collide_with_boundary(
  parts : ArrayView[Part],
  boundary_bytes : Bytes,
) -> Bool {
  let b_len = boundary_bytes.length()
  let mut total_body_bytes : Int64 = 0L
  for part in parts {
    total_body_bytes += part.body.length().to_int64()
  }
  if total_body_bytes < (b_len + 2).to_int64() {
    return false
  }
  let pat_arr = FixedArray::make(b_len + 3, b'\x00')
  pat_arr[0] = b'\n'
  pat_arr[1] = b'-'
  pat_arr[2] = b'-'
  pat_arr.blit_from_bytes(3, boundary_bytes, 0, b_len)
  let lf_dash_pat = Bytes::from_array(pat_arr)
  let dash_boundary = lf_dash_pat[1:]
  let bmh_shift : FixedArray[Int32]? = if total_body_bytes >= 512L {
    Some(build_bmh_table(lf_dash_pat))
  } else {
    None
  }
  for part in parts {
    if body_collides_with_boundary(
        part.body,
        lf_dash_pat,
        dash_boundary,
        bmh_shift,
      ) {
      return true
    }
  }
  false
}

///|
/// Formats a `UInt64` counter as 8+ lowercase hex characters.
fn format_hex_u64(n : UInt64) -> String {
  let hex = b"0123456789abcdef"
  let digits : Array[Byte] = []
  let mut x = n
  for _ in 0..<8 {
    digits.push(hex[(x & 0xFUL).to_int()])
    x = x >> 4
  }
  while x > 0UL {
    digits.push(hex[(x & 0xFUL).to_int()])
    x = x >> 4
  }
  let len = digits.length()
  let buf = StringBuilder(capacity=len)
  for i in 0..<len {
    buf.write_char(digits[len - 1 - i].to_int().unsafe_to_char())
  }
  buf.to_string()
}

///|
/// Deterministically chooses a valid RFC 2046 boundary that is guaranteed not
/// to collide with any part body in `parts`.
///
/// The returned boundary is always a valid RFC 2045 token and RFC 2046
/// boundary (1–70 ASCII characters, no spaces), so it can be passed directly
/// to `encode` and `content_type`.
pub fn choose_boundary(parts : ArrayView[Part]) -> String {
  let prefix = "----MoonBitFormBoundary"
  let mut counter : UInt64 = 0UL
  while true {
    let cand = "\{prefix}\{format_hex_u64(counter)}"
    let cand_bytes = FixedArray::make(cand.length(), b'\x00')
    for i in 0..<cand.length() {
      cand_bytes[i] = cand.unsafe_get(i).to_byte()
    }
    if !parts_collide_with_boundary(parts, Bytes::from_array(cand_bytes)) {
      return cand
    }
    counter += 1UL
  }
  prefix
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
/// `bchars`, not ending in space), rejects invalid header names or header
/// values containing CR, LF, NUL, other ASCII control characters, or unpaired
/// UTF-16 surrogates (`InvalidInput`), and verifies that no part body contains
/// a delimiter sequence matching `boundary` (`BoundaryCollision`). Use
/// `choose_boundary(parts)` to deterministically select a collision-free
/// boundary and `content_type(boundary~)` to format the matching `Content-Type`
/// header.
///
/// Headers within each part are written in lexicographically sorted key order
/// with CRLF (`\r\n`) line endings, matching Go's `mime/multipart.Writer`. When
/// `parts` is empty, writes `"--<boundary>--\r\n"`.
pub fn encode(
  parts : ArrayView[Part],
  boundary~ : StringView,
) -> Bytes raise MultipartError {
  let boundary_bytes = validate_boundary(boundary, kind=InvalidInput)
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

  if parts_collide_with_boundary(parts, boundary_bytes) {
    raise make_error(
      BoundaryCollision,
      "multipart: part body contains boundary delimiter",
    )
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

    let hdr_index = part.headers.index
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
