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
/// Outcome of inspecting a candidate boundary line during parsing.
priv enum BoundaryLine {
  NextPart(Int32)
  FinalBoundary
  TruncatedBoundary
  InvalidBoundary
}

///|
/// Outcome of inspecting a candidate first boundary line in the preamble.
priv enum FirstBoundary {
  StartCrlf(Int32)
  StartLf(Int32)
  EmptyMessage
  NotBoundary
}

///|
/// Skips RFC 822 LWSP (`' '` and `'\t'`) starting at `pos`.
fn skip_lwsp(data : BytesView, pos : Int32) -> Int32 {
  let len = data.length()
  let mut i = pos
  while i < len && (data[i] == b' ' || data[i] == b'\t') {
    i += 1
  }
  i
}

///|
/// Inspects a candidate first boundary line starting at `boundary_start`
/// (which already matches `dash_boundary`).
fn check_first_boundary(
  data : BytesView,
  boundary_start : Int32,
  dash_len : Int32,
) -> FirstBoundary {
  let len = data.length()
  let after = boundary_start + dash_len
  if len - after >= 2 && data[after] == b'-' && data[after + 1] == b'-' {
    let j = skip_lwsp(data, after + 2)
    if j == len ||
      data[j] == b'\n' ||
      (len - j >= 2 && data[j] == b'\r' && data[j + 1] == b'\n') {
      return EmptyMessage
    }
    return NotBoundary
  }
  let j = skip_lwsp(data, after)
  if len - j >= 2 && data[j] == b'\r' && data[j + 1] == b'\n' {
    StartCrlf(j + 2)
  } else if j < len && data[j] == b'\n' {
    StartLf(j + 1)
  } else {
    NotBoundary
  }
}

///|
/// Classifies a boundary line starting at `boundary_start` (which already
/// matches `dash_boundary`) after line-ending mode `use_lf` has been decided.
fn classify_boundary_line(
  data : BytesView,
  boundary_start : Int32,
  dash_len : Int32,
  use_lf : Bool,
) -> BoundaryLine {
  let len = data.length()
  let after = boundary_start + dash_len
  if len - after >= 2 && data[after] == b'-' && data[after + 1] == b'-' {
    let j = skip_lwsp(data, after + 2)
    if j == len {
      return FinalBoundary
    }
    if use_lf {
      if data[j] == b'\n' {
        return FinalBoundary
      }
    } else if len - j >= 2 && data[j] == b'\r' && data[j + 1] == b'\n' {
      return FinalBoundary
    }
    return InvalidBoundary
  }
  let j = skip_lwsp(data, after)
  if j == len || (!use_lf && j + 1 == len && data[j] == b'\r') {
    return TruncatedBoundary
  }
  if use_lf {
    if data[j] == b'\n' {
      return NextPart(j + 1)
    }
  } else if len - j >= 2 && data[j] == b'\r' && data[j + 1] == b'\n' {
    return NextPart(j + 2)
  }
  InvalidBoundary
}

///|
/// Finds the index of the next `'\n'` byte in `data` starting from `start`,
/// or `-1` if none exists.
fn find_lf(data : BytesView, start : Int32) -> Int32 {
  let len = data.length()
  let mut i = start
  while i < len {
    if data[i] == b'\n' {
      return i
    }
    i += 1
  }
  -1
}

///|
/// Validates and decodes a MIME header value byte slice as UTF-8.
fn decode_header_value(
  raw : BytesView,
  offset~ : Int32,
) -> String raise MultipartError {
  let len = raw.length()
  let mut all_ascii = true
  for i in 0..<len {
    let b = raw[i]
    if !is_valid_header_value_byte(b) {
      raise make_error(
        Malformed,
        "multipart: malformed header value byte",
        offset=offset + i,
      )
    }
    if b >= 0x80 {
      all_ascii = false
    }
  }
  if len == 0 {
    return ""
  }
  if all_ascii {
    let buf = StringBuilder(capacity=len)
    for i in 0..<len {
      buf.write_char(raw[i].to_int().unsafe_to_char())
    }
    return buf.to_string()
  }
  @utf8.decode(raw) catch {
    _ =>
      raise make_error(
        Malformed,
        "multipart: invalid UTF-8 in header value",
        offset~,
      )
  }
}

///|
/// Charges `delta` bytes against `header_bytes`, raising `MultipartError`
/// (`LimitExceeded`) if `max_header_bytes` is exceeded.
fn charge_header_budget(
  header_bytes : Int64,
  delta : Int64,
  max_header_bytes : Int64,
  offset~ : Int32,
) -> Int64 raise MultipartError {
  let next = header_bytes + delta
  if next > max_header_bytes {
    raise make_error(
      LimitExceeded,
      "multipart: part headers too large",
      offset~,
    )
  }
  next
}

///|
/// Parses a part's MIME header block starting at `start`, returning
/// `(headers, body_start_offset)`.
fn parse_headers(
  data : BytesView,
  start : Int32,
  max_headers : Int32,
  max_header_bytes : Int64,
) -> (Header, Int32) raise MultipartError {
  let len = data.length()
  if start >= len {
    raise make_error(
      UnexpectedEof,
      "multipart: unexpected EOF in part headers",
      offset=start,
    )
  }
  if data[start] == b' ' || data[start] == b'\t' {
    raise make_error(
      Malformed,
      "multipart: malformed MIME header initial line: leading whitespace",
      offset=start,
    )
  }

  let entries : Array[(String, String)] = []
  let index : Map[String, Array[String]] = Map([])
  let mut pos = start
  let mut header_count : Int32 = 0
  let mut header_bytes : Int64 = 0L

  while true {
    let lf = find_lf(data, pos)
    if lf < 0 {
      raise make_error(
        UnexpectedEof,
        "multipart: unexpected EOF in part headers",
        offset=pos,
      )
    }
    let line_start = pos
    let content_end = if lf > line_start && data[lf - 1] == b'\r' {
      lf - 1
    } else {
      lf
    }
    pos = lf + 1

    // Blank line terminates the header section.
    if content_end == line_start {
      break
    }

    header_count += 1
    if header_count > max_headers {
      raise make_error(
        LimitExceeded,
        "multipart: too many headers in part",
        offset=line_start,
      )
    }
    // Charge raw header line bytes against budget before scanning/allocating.
    header_bytes = charge_header_budget(
      header_bytes,
      (pos - line_start).to_int64(),
      max_header_bytes,
      offset=line_start,
    )

    // Find the first ':' separating field name and field value.
    let mut colon = -1
    for i in line_start..<content_end {
      if data[i] == b':' {
        colon = i
        break
      }
    }
    if colon < 0 {
      raise make_error(
        Malformed,
        "multipart: malformed MIME header: missing colon",
        offset=line_start,
      )
    }

    let key = canonical_header_key_bytes(
      data[line_start:colon],
      offset=line_start,
    )

    // Trim leading and trailing SP/HTAB on the initial value segment.
    let mut v_start = colon + 1
    while v_start < content_end &&
          (data[v_start] == b' ' || data[v_start] == b'\t') {
      v_start += 1
    }
    let mut v_end = content_end
    while v_end > v_start &&
          (data[v_end - 1] == b' ' || data[v_end - 1] == b'\t') {
      v_end -= 1
    }

    // Check for RFC 5322 obs-fold continuation lines (leading SP or HTAB).
    let value = if pos < len && (data[pos] == b' ' || data[pos] == b'\t') {
      let unfolded : Array[Byte] = Array(capacity=v_end - v_start + 32)
      for i in v_start..<v_end {
        let b = data[i]
        if !is_valid_header_value_byte(b) {
          raise make_error(
            Malformed,
            "multipart: malformed header value byte",
            offset=i,
          )
        }
        unfolded.push(b)
      }
      while pos < len && (data[pos] == b' ' || data[pos] == b'\t') {
        let cont_lf = find_lf(data, pos)
        if cont_lf < 0 {
          raise make_error(
            UnexpectedEof,
            "multipart: unexpected EOF in folded header",
            offset=pos,
          )
        }
        let cont_line_start = pos
        let cont_end = if cont_lf > pos && data[cont_lf - 1] == b'\r' {
          cont_lf - 1
        } else {
          cont_lf
        }
        let next_pos = cont_lf + 1
        header_bytes = charge_header_budget(
          header_bytes,
          (next_pos - cont_line_start).to_int64(),
          max_header_bytes,
          offset=cont_line_start,
        )
        let mut c_start = pos
        while c_start < cont_end &&
              (data[c_start] == b' ' || data[c_start] == b'\t') {
          c_start += 1
        }
        let mut c_end = cont_end
        while c_end > c_start &&
              (data[c_end - 1] == b' ' || data[c_end - 1] == b'\t') {
          c_end -= 1
        }
        if c_end > c_start {
          if !unfolded.is_empty() {
            unfolded.push(b' ')
          }
          for i in c_start..<c_end {
            let b = data[i]
            if !is_valid_header_value_byte(b) {
              raise make_error(
                Malformed,
                "multipart: malformed header value byte",
                offset=i,
              )
            }
            unfolded.push(b)
          }
        }
        pos = next_pos
      }
      let raw_bytes = Bytes::from_array(unfolded)
      decode_header_value(raw_bytes, offset=v_start)
    } else {
      decode_header_value(data[v_start:v_end], offset=v_start)
    }

    match index.get(key) {
      None => index[key] = [value]
      Some(values) => values.push(value)
    }
    entries.push((key, value))
  }

  ({ entries, index, }, pos)
}

///|
/// Reports whether the byte(s) immediately following `--boundary` at `after`
/// indicate a boundary delimiter or closing boundary (matching Go's
/// `matchAfterPrefix` stopping condition).
fn stops_part_body(data : BytesView, after : Int32) -> Bool {
  let len = data.length()
  if after >= len {
    return true
  }
  let c = data[after]
  c == b' ' ||
  c == b'\t' ||
  c == b'\r' ||
  c == b'\n' ||
  (c == b'-' && len - after >= 2 && data[after + 1] == b'-')
}

///|
/// Builds a 256-entry Boyer-Moore-Horspool bad-character shift table for `pat`
/// (which has length `m >= 1`).
fn build_bmh_table(pat : BytesView) -> FixedArray[Int32] {
  let m = pat.length()
  let shift = FixedArray::make(256, m)
  let last = m - 1
  for j in 0..<last {
    shift[pat[j].to_int()] = last - j
  }
  shift
}

///|
/// Searches `data[start:]` for `pat_bytes[pat_offset:pat_offset+pat_len]` using
/// Boyer-Moore-Horspool with precomputed `shift` table. Returns the match index
/// relative to `data`, or `-1`.
fn find_bmh(
  data : BytesView,
  start : Int32,
  pat_bytes : Bytes,
  pat_offset : Int32,
  pat_len : Int32,
  shift : FixedArray[Int32],
) -> Int32 {
  let data_len = data.length()
  if pat_len == 0 {
    return start
  }
  if start < 0 || data_len - start < pat_len {
    return -1
  }
  let raw = data.data()
  let base = data.start_offset()
  let last_idx = pat_len - 1
  let last_byte = pat_bytes[pat_offset + last_idx]
  let last_shift = shift[last_byte.to_int()]
  let first_byte = pat_bytes[pat_offset]
  let end = base + data_len
  // Invariant: `base + start <= i < end <= raw.length() <= Int32::MAX_VALUE`.
  let mut i = base + start + last_idx
  while true {
    let c = raw[i]
    let step = if c == last_byte {
      let cand = i - last_idx
      if raw[cand] == first_byte &&
        raw.unsafe_range_equal(
          start=cand,
          pat_bytes,
          other_start=pat_offset,
          len=last_idx,
        ) {
        return cand - base
      }
      last_shift
    } else {
      shift[c.to_int()]
    }
    // Guard against Int32 overflow when advancing near the end of a large buffer.
    if end - i <= step {
      return -1
    }
    i += step
  }
  -1
}

///|
/// Parses a MIME multipart message (RFC 2046 / RFC 7578) from `data` using
/// `boundary`.
///
/// Any preamble before the first `--<boundary>` line and any epilogue after
/// the closing `--<boundary>--` line are ignored. Both CRLF (`\r\n`) and LF
/// (`\n`) line endings are supported, determined by the first opening boundary
/// line (an initial `--<boundary>--` ending with CRLF, LF, or EOF parses as an
/// empty zero-part message).
///
/// Returned `Part` bodies are zero-copy `BytesView` slices into `data` (raw
/// bytes without implicit `quoted-printable` decoding, matching Go's
/// `Reader.NextRawPart`). Holding a parsed `Part` retains `data` until the
/// `Part` is dropped; copy `part.body()` if you need to keep only a small slice
/// long-term.
///
/// Header names must be valid RFC 7230 tokens and are normalized to canonical
/// MIME casing; header values must be valid UTF-8 without control characters
/// other than HTAB (non-UTF-8 wire header bytes are rejected with `Malformed`);
/// folded continuation lines are unfolded; and repeated header lines are
/// preserved in order on `Header`.
///
/// `limits` defaults to `Limits()` (`max_parts=1000`, `max_headers=10000`,
/// `max_header_bytes=10 MiB`). Raises `MultipartError` with a classified
/// `MultipartErrorKind` and optional input byte `offset`.
pub fn parse(
  data : BytesView,
  boundary~ : StringView,
  limits? : Limits,
) -> Array[Part] raise MultipartError {
  let lim = limits.unwrap_or_else(fn() { Limits() })
  validate_limits(lim)
  let boundary_bytes = validate_boundary(boundary, kind=InvalidInput)
  let b_len = boundary_bytes.length()

  // Build "\r\n--" + boundary once; slice views for "\n--boundary" and "--boundary".
  let pat_arr = FixedArray::make(b_len + 4, b'\x00')
  pat_arr[0] = b'\r'
  pat_arr[1] = b'\n'
  pat_arr[2] = b'-'
  pat_arr[3] = b'-'
  pat_arr.blit_from_bytes(4, boundary_bytes, 0, b_len)
  let pat_bytes = Bytes::from_array(pat_arr)
  let crlf_dash_boundary = pat_bytes[:]
  let lf_dash_boundary = pat_bytes[1:]
  let dash_boundary = pat_bytes[2:]
  let dash_len = b_len + 2

  // Step 1: Skip preamble and locate the first boundary delimiter line.
  let mut pos : Int32 = -1
  let mut use_lf = false

  if data.has_prefix(dash_boundary) {
    match check_first_boundary(data, 0, dash_len) {
      StartCrlf(next_pos) => {
        pos = next_pos
        use_lf = false
      }
      StartLf(next_pos) => {
        pos = next_pos
        use_lf = true
      }
      EmptyMessage => return []
      NotBoundary => ()
    }
  }

  if pos < 0 {
    let mut search_pos : Int32 = 0
    while search_pos < data.length() {
      match data[search_pos:].find(lf_dash_boundary) {
        None =>
          raise make_error(
            UnexpectedEof,
            "multipart: unexpected EOF before first boundary",
            offset=data.length(),
          )
        Some(rel) => {
          let cand_start = search_pos + rel + 1
          match check_first_boundary(data, cand_start, dash_len) {
            StartCrlf(next_pos) => {
              pos = next_pos
              use_lf = false
              break
            }
            StartLf(next_pos) => {
              pos = next_pos
              use_lf = true
              break
            }
            EmptyMessage => return []
            NotBoundary => search_pos = cand_start + dash_len
          }
        }
      }
    }
    if pos < 0 {
      raise make_error(
        UnexpectedEof,
        "multipart: unexpected EOF before first boundary",
        offset=data.length(),
      )
    }
  }

  let nl_dash_boundary = if use_lf {
    lf_dash_boundary
  } else {
    crlf_dash_boundary
  }
  let nl_len : Int32 = if use_lf { 1 } else { 2 }
  let nl_pat_offset : Int32 = if use_lf { 1 } else { 0 }
  let nl_pat_len = nl_dash_boundary.length()
  let bmh_shift : FixedArray[Int32]? = if data.length() >= 512 {
    Some(build_bmh_table(nl_dash_boundary))
  } else {
    None
  }
  let max_header_bytes = lim.max_header_bytes.to_int64()

  // Step 2 & 3: Parse each part's headers and raw body until `--boundary--`.
  let parts : Array[Part] = []
  while true {
    if parts.length() >= lim.max_parts {
      raise make_error(
        LimitExceeded,
        "multipart: too many parts (limit: \{lim.max_parts})",
        offset=pos,
      )
    }

    let (headers, body_start) = parse_headers(
      data,
      pos,
      lim.max_headers,
      max_header_bytes,
    )

    // Special case: empty body immediately followed by `--boundary` without a
    // preceding CRLF/LF (matches RFC 2046 / Go's scanUntilBoundary at total==0).
    let mut search_pos = body_start
    if data[body_start:].has_prefix(dash_boundary) {
      let after = body_start + dash_len
      if stops_part_body(data, after) {
        match classify_boundary_line(data, body_start, dash_len, use_lf) {
          NextPart(next_pos) => {
            parts.push({ headers, body: data[body_start:body_start], })
            pos = next_pos
            continue
          }
          FinalBoundary => {
            parts.push({ headers, body: data[body_start:body_start], })
            return parts
          }
          TruncatedBoundary =>
            raise make_error(
              UnexpectedEof,
              "multipart: unexpected EOF in boundary delimiter line",
              offset=body_start,
            )
          InvalidBoundary =>
            raise make_error(
              Malformed,
              "multipart: invalid boundary delimiter line",
              offset=body_start,
            )
        }
      }
      search_pos = after
    }

    // General case: scan for `nl + "--" + boundary`.
    let mut found_next = false
    while true {
      let match_pos = match bmh_shift {
        Some(shift) =>
          find_bmh(
            data, search_pos, pat_bytes, nl_pat_offset, nl_pat_len, shift,
          )
        None =>
          match data[search_pos:].find(nl_dash_boundary) {
            None => -1
            Some(rel) => search_pos + rel
          }
      }
      if match_pos < 0 {
        raise make_error(
          UnexpectedEof,
          "multipart: unexpected EOF: missing closing boundary",
          offset=data.length(),
        )
      }
      let boundary_start = match_pos + nl_len
      let after = boundary_start + dash_len
      if stops_part_body(data, after) {
        match classify_boundary_line(data, boundary_start, dash_len, use_lf) {
          NextPart(next_pos) => {
            parts.push({ headers, body: data[body_start:match_pos], })
            pos = next_pos
            found_next = true
            break
          }
          FinalBoundary => {
            parts.push({ headers, body: data[body_start:match_pos], })
            return parts
          }
          TruncatedBoundary =>
            raise make_error(
              UnexpectedEof,
              "multipart: unexpected EOF in boundary delimiter line",
              offset=boundary_start,
            )
          InvalidBoundary =>
            raise make_error(
              Malformed,
              "multipart: invalid boundary delimiter line",
              offset=boundary_start,
            )
        }
      }
      // Not a real boundary (e.g. `--boundaryFAKE` or `--boundary-alt`);
      // `data[after]` is neither CR nor LF, so skipping past it is safe.
      search_pos = after + 1
    }
    if !found_next {
      break
    }
  }
  parts
}
