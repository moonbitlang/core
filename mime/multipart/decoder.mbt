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
/// Event produced by `Decoder::step`.
#derive(Eq, @debug.Debug)
pub(all) enum DecodeEvent {
  /// More input bytes are needed before another event can be emitted.
  /// Retain the unconsumed tail `input[consumed:]` and append more bytes
  /// before calling `step` again (with `eof=true` at end-of-stream).
  NeedMoreInput
  /// A new multipart part has started with the parsed `Header`.
  PartStart(Header)
  /// A zero-copy chunk of the current part's raw body bytes (sliced from the
  /// `input` passed to `step`).
  Body(BytesView)
  /// The current part's body has finished.
  PartEnd
  /// The closing `--<boundary>--` delimiter has been reached.
  Done
}

///|
priv enum DecoderState {
  Preamble
  PreambleBoundaryTail(Bool)
  Headers
  BodyStart
  InBody
  BoundaryTail(Bool)
  AfterFinalPart
  Done
}

///|
/// Sans-IO incremental MIME multipart decoder (RFC 2046 / RFC 7578).
///
/// Mirrors `parse` wire semantics while allowing callers to feed arbitrary
/// chunks and process part bodies incrementally with bounded memory.
struct Decoder {
  limits : Limits
  pat_bytes : Bytes
  dash_len : Int32
  bmh_crlf : FixedArray[Int32]
  bmh_lf : FixedArray[Int32]
  mut state : DecoderState
  mut use_lf : Bool
  mut stream_offset : Int64
  mut part_count : Int32
  header_buf : Array[Byte]
  mut header_line_start : Int32
  mut header_start_offset : Int64
  mut boundary_start_offset : Int64
}

///|
/// Creates an incremental multipart `Decoder` for `boundary` with optional
/// resource `limits` (defaulting to `Limits()`).
pub fn Decoder::Decoder(
  boundary~ : StringView,
  limits? : Limits,
) -> Decoder raise MultipartError {
  let lim = limits.unwrap_or_else(fn() { Limits() })
  validate_limits(lim)
  let boundary_bytes = validate_boundary(boundary, kind=InvalidInput)
  let b_len = boundary_bytes.length()
  let pat_arr = FixedArray::make(b_len + 4, b'\x00')
  pat_arr[0] = b'\r'
  pat_arr[1] = b'\n'
  pat_arr[2] = b'-'
  pat_arr[3] = b'-'
  pat_arr.blit_from_bytes(4, boundary_bytes, 0, b_len)
  let pat_bytes = Bytes::from_array(pat_arr)
  let bmh_crlf = build_bmh_table(pat_bytes)
  let bmh_lf = build_bmh_table(pat_bytes[1:])
  {
    limits: lim,
    pat_bytes,
    dash_len: b_len + 2,
    bmh_crlf,
    bmh_lf,
    state: Preamble,
    use_lf: false,
    stream_offset: 0L,
    part_count: 0,
    header_buf: [],
    header_line_start: 0,
    header_start_offset: 0L,
    boundary_start_offset: 0L,
  }
}

///|
/// Reports whether `self` has reached the closing boundary (`Done`).
pub fn Decoder::is_finished(self : Decoder) -> Bool {
  self.state is Done
}

///|
fn offset_to_i32(off : Int64) -> Int32? {
  if off >= 0L && off <= 2147483647L {
    Some(off.to_int())
  } else {
    None
  }
}

///|
fn make_stream_error(
  kind : MultipartErrorKind,
  msg : String,
  offset : Int64,
) -> MultipartError {
  MultipartError(kind, msg, offset=offset_to_i32(offset))
}

///|
fn Decoder::advance(self : Decoder, delta : Int32) -> Unit {
  self.stream_offset += delta.to_int64()
}

///|
fn Decoder::parse_buffered_headers(
  self : Decoder,
) -> Header raise MultipartError {
  let raw = Bytes::from_array(self.header_buf)
  let (headers, _) = parse_headers(
    raw,
    0,
    self.limits.max_headers,
    self.limits.max_header_bytes.to_int64(),
  ) catch {
    MultipartError(kind, msg, offset~) => {
      let off64 = match offset {
        Some(off) => self.header_start_offset + off.to_int64()
        None => self.header_start_offset
      }
      raise MultipartError(kind, msg, offset=offset_to_i32(off64))
    }
  }
  headers
}

///|
/// Advances the decoder using `input` (and `eof=true` when no further bytes
/// will arrive), returning `(consumed, event)`.
///
/// Callers must discard `consumed` bytes from the front of their buffer after
/// each call. When `event` is `Body(view)`, `view` borrows directly from
/// `input[:consumed]`. When `event` is `NeedMoreInput`, callers must keep
/// `input[consumed:]` and append more bytes before the next call.
pub fn Decoder::step(
  self : Decoder,
  input : BytesView,
  eof~ : Bool = false,
) -> (Int32, DecodeEvent) raise MultipartError {
  let dash_boundary = self.pat_bytes[2:]
  let lf_dash_boundary = self.pat_bytes[1:]
  let dash_len = self.dash_len
  let lf_dash_len = dash_len + 1
  let total_len = input.length()
  let mut pos : Int32 = 0

  while true {
    let rem = input[pos:]
    let len = rem.length()
    match self.state {
      Done => return (pos, Done)
      AfterFinalPart => {
        self.state = Done
        return (pos, Done)
      }
      Preamble => {
        // Check for boundary at stream offset 0 without a preceding newline.
        if self.stream_offset == 0L {
          if len < dash_len {
            if dash_boundary.has_prefix(rem) {
              if eof {
                raise make_stream_error(
                  UnexpectedEof,
                  "multipart: unexpected EOF before first boundary",
                  self.stream_offset + len.to_int64(),
                )
              }
              return (pos, NeedMoreInput)
            }
          } else if rem.has_prefix(dash_boundary) {
            if len == dash_len {
              if eof {
                raise make_stream_error(
                  UnexpectedEof,
                  "multipart: unexpected EOF before first boundary",
                  self.stream_offset + len.to_int64(),
                )
              }
              return (pos, NeedMoreInput)
            }
            let c0 = rem[dash_len]
            if c0 == b'-' {
              if len == dash_len + 1 {
                if !eof {
                  return (pos, NeedMoreInput)
                }
              } else if rem[dash_len + 1] == b'-' {
                pos += dash_len + 2
                self.advance(dash_len + 2)
                self.state = PreambleBoundaryTail(true)
                continue
              }
            } else if c0 == b' ' || c0 == b'\t' {
              pos += dash_len + 1
              self.advance(dash_len + 1)
              self.state = PreambleBoundaryTail(false)
              continue
            } else if c0 == b'\n' {
              pos += dash_len + 1
              self.advance(dash_len + 1)
              self.use_lf = true
              self.header_start_offset = self.stream_offset
              self.state = Headers
              continue
            } else if c0 == b'\r' {
              if len == dash_len + 1 {
                if !eof {
                  return (pos, NeedMoreInput)
                }
              } else if rem[dash_len + 1] == b'\n' {
                pos += dash_len + 2
                self.advance(dash_len + 2)
                self.use_lf = false
                self.header_start_offset = self.stream_offset
                self.state = Headers
                continue
              }
            }
            // Not a valid boundary at offset 0; advance past `--boundary` so
            // `stream_offset > 0` and scan for `\n--boundary` normally.
            pos += dash_len
            self.advance(dash_len)
            continue
          }
        }

        // Scan preamble for `\n--boundary`.
        match rem.find(lf_dash_boundary) {
          None => {
            if eof {
              raise make_stream_error(
                UnexpectedEof,
                "multipart: unexpected EOF before first boundary",
                self.stream_offset + len.to_int64(),
              )
            }
            let keep = lf_dash_len - 1
            if len > keep {
              let safe = len - keep
              pos += safe
              self.advance(safe)
            }
            return (pos, NeedMoreInput)
          }
          Some(rel) => {
            let cand_after = rel + lf_dash_len
            if len == cand_after {
              if eof {
                raise make_stream_error(
                  UnexpectedEof,
                  "multipart: unexpected EOF before first boundary",
                  self.stream_offset + len.to_int64(),
                )
              }
              if rel > 0 {
                pos += rel
                self.advance(rel)
              }
              return (pos, NeedMoreInput)
            }
            let c0 = rem[cand_after]
            if c0 == b'-' {
              if len == cand_after + 1 {
                if !eof {
                  if rel > 0 {
                    pos += rel
                    self.advance(rel)
                  }
                  return (pos, NeedMoreInput)
                }
              } else if rem[cand_after + 1] == b'-' {
                pos += cand_after + 2
                self.advance(cand_after + 2)
                self.state = PreambleBoundaryTail(true)
                continue
              }
            } else if c0 == b' ' || c0 == b'\t' {
              pos += cand_after + 1
              self.advance(cand_after + 1)
              self.state = PreambleBoundaryTail(false)
              continue
            } else if c0 == b'\n' {
              pos += cand_after + 1
              self.advance(cand_after + 1)
              self.use_lf = true
              self.header_start_offset = self.stream_offset
              self.state = Headers
              continue
            } else if c0 == b'\r' {
              if len == cand_after + 1 {
                if !eof {
                  if rel > 0 {
                    pos += rel
                    self.advance(rel)
                  }
                  return (pos, NeedMoreInput)
                }
              } else if rem[cand_after + 1] == b'\n' {
                pos += cand_after + 2
                self.advance(cand_after + 2)
                self.use_lf = false
                self.header_start_offset = self.stream_offset
                self.state = Headers
                continue
              }
            }
            // False-positive boundary in preamble; advance past `--boundary`
            // without consuming `c0` (which could be `\n` starting a real one).
            pos += cand_after
            self.advance(cand_after)
            continue
          }
        }
      }
      PreambleBoundaryTail(is_final) => {
        let j = skip_lwsp(rem, 0)
        if j == len {
          if j > 0 {
            pos += j
            self.advance(j)
          }
          if eof {
            if is_final {
              self.state = Done
              return (pos, Done)
            }
            raise make_stream_error(
              UnexpectedEof,
              "multipart: unexpected EOF before first boundary",
              self.stream_offset,
            )
          }
          return (pos, NeedMoreInput)
        }
        let c = rem[j]
        if c == b'\n' {
          pos += j + 1
          self.advance(j + 1)
          if is_final {
            self.state = Done
            return (pos, Done)
          }
          self.use_lf = true
          self.header_start_offset = self.stream_offset
          self.state = Headers
          continue
        }
        if c == b'\r' {
          if j + 1 >= len {
            if j > 0 {
              pos += j
              self.advance(j)
            }
            if eof {
              raise make_stream_error(
                UnexpectedEof,
                "multipart: unexpected EOF before first boundary",
                self.stream_offset + (len - j).to_int64(),
              )
            }
            return (pos, NeedMoreInput)
          }
          if rem[j + 1] == b'\n' {
            pos += j + 2
            self.advance(j + 2)
            if is_final {
              self.state = Done
              return (pos, Done)
            }
            self.use_lf = false
            self.header_start_offset = self.stream_offset
            self.state = Headers
            continue
          }
        }
        // Not a valid boundary line (non-LWSP garbage after boundary in preamble).
        // Do not consume `rem[j]` if it could be part of a following `\n--boundary`
        // (already ruled out `b'\n'` above, so advancing past `j` is safe).
        pos += j + 1
        self.advance(j + 1)
        self.state = Preamble
        continue
      }
      Headers => {
        if self.part_count >= self.limits.max_parts {
          raise make_stream_error(
            LimitExceeded,
            "multipart: too many parts (limit: \{self.limits.max_parts})",
            self.header_start_offset,
          )
        }
        let max_hdr_bytes = self.limits.max_header_bytes.to_int64()
        let mut hpos : Int32 = 0
        while hpos < len {
          let lf = find_lf(rem, hpos)
          if lf < 0 {
            let chunk_len = len - hpos
            // Fail fast on leading whitespace on the very first header line.
            if self.header_buf.is_empty() &&
              (rem[hpos] == b' ' || rem[hpos] == b'\t') {
              raise make_stream_error(
                Malformed,
                "multipart: malformed MIME header initial line: leading whitespace",
                self.header_start_offset,
              )
            }
            if self.header_buf.length().to_int64() + chunk_len.to_int64() >
              max_hdr_bytes + 2L {
              raise make_stream_error(
                LimitExceeded,
                "multipart: part headers too large",
                self.header_start_offset + self.header_line_start.to_int64(),
              )
            }
            for i in hpos..<len {
              self.header_buf.push(rem[i])
            }
            pos += chunk_len
            self.advance(chunk_len)
            hpos = len
            break
          }
          let seg_len = lf + 1 - hpos
          let prev_len = self.header_buf.length() - self.header_line_start
          let is_blank = (
              prev_len == 0 &&
              (seg_len == 1 || (seg_len == 2 && rem[hpos] == b'\r'))
            ) ||
            (
              prev_len == 1 &&
              self.header_buf[self.header_line_start] == b'\r' &&
              seg_len == 1
            )
          if !is_blank {
            if self.header_buf.is_empty() &&
              (rem[hpos] == b' ' || rem[hpos] == b'\t') {
              raise make_stream_error(
                Malformed,
                "multipart: malformed MIME header initial line: leading whitespace",
                self.header_start_offset,
              )
            }
            if self.header_buf.length().to_int64() + seg_len.to_int64() >
              max_hdr_bytes {
              raise make_stream_error(
                LimitExceeded,
                "multipart: part headers too large",
                self.header_start_offset + self.header_line_start.to_int64(),
              )
            }
          }
          for i in hpos..<=lf {
            self.header_buf.push(rem[i])
          }
          pos += seg_len
          self.advance(seg_len)
          hpos = lf + 1
          if is_blank {
            let headers = self.parse_buffered_headers()
            self.header_buf.clear()
            self.header_line_start = 0
            self.part_count += 1
            self.state = BodyStart
            return (pos, PartStart(headers))
          }
          self.header_line_start = self.header_buf.length()
        }
        if eof {
          if !self.header_buf.is_empty() &&
            (self.header_buf[0] == b' ' || self.header_buf[0] == b'\t') {
            raise make_stream_error(
              Malformed,
              "multipart: malformed MIME header initial line: leading whitespace",
              self.header_start_offset,
            )
          }
          // Parse any complete leading lines first so malformed header lines
          // before EOF report Malformed if applicable, otherwise UnexpectedEof.
          let _ = self.parse_buffered_headers()
          raise make_stream_error(
            UnexpectedEof,
            "multipart: unexpected EOF in part headers",
            self.stream_offset,
          )
        }
        return (pos, NeedMoreInput)
      }
      BodyStart => {
        if len < dash_len {
          if dash_boundary.has_prefix(rem) {
            if eof {
              raise make_stream_error(
                UnexpectedEof,
                "multipart: unexpected EOF: missing closing boundary",
                self.stream_offset + len.to_int64(),
              )
            }
            return (pos, NeedMoreInput)
          }
          self.state = InBody
          continue
        }
        if rem.has_prefix(dash_boundary) {
          if len == dash_len && !eof {
            return (pos, NeedMoreInput)
          }
          if len == dash_len + 1 && rem[dash_len] == b'-' && !eof {
            return (pos, NeedMoreInput)
          }
          if stops_part_body(rem, dash_len) {
            self.boundary_start_offset = self.stream_offset
            if len - dash_len >= 2 &&
              rem[dash_len] == b'-' &&
              rem[dash_len + 1] == b'-' {
              pos += dash_len + 2
              self.advance(dash_len + 2)
              self.state = BoundaryTail(true)
            } else {
              pos += dash_len
              self.advance(dash_len)
              self.state = BoundaryTail(false)
            }
            continue
          }
          // Starts with `--boundary` followed by non-delimiter byte (e.g. `--boundaryFAKE`).
          self.state = InBody
          let body_chunk = input[pos:pos + dash_len]
          pos += dash_len
          self.advance(dash_len)
          return (pos, Body(body_chunk))
        }
        self.state = InBody
        continue
      }
      InBody => {
        let nl_len : Int32 = if self.use_lf { 1 } else { 2 }
        let nl_pat_offset : Int32 = if self.use_lf { 1 } else { 0 }
        let nl_pat_len = dash_len + nl_len
        let match_pos = if len >= 512 {
          let shift = if self.use_lf { self.bmh_lf } else { self.bmh_crlf }
          find_bmh(rem, 0, self.pat_bytes, nl_pat_offset, nl_pat_len, shift)
        } else {
          let pat_view = self.pat_bytes[nl_pat_offset:]
          match rem.find(pat_view) {
            None => -1
            Some(rel) => rel
          }
        }
        if match_pos < 0 {
          if eof {
            raise make_stream_error(
              UnexpectedEof,
              "multipart: unexpected EOF: missing closing boundary",
              self.stream_offset + len.to_int64(),
            )
          }
          let keep = nl_pat_len - 1
          if len > keep {
            let safe = len - keep
            let body_chunk = input[pos:pos + safe]
            pos += safe
            self.advance(safe)
            return (pos, Body(body_chunk))
          }
          return (pos, NeedMoreInput)
        }
        if match_pos > 0 {
          let body_chunk = input[pos:pos + match_pos]
          pos += match_pos
          self.advance(match_pos)
          return (pos, Body(body_chunk))
        }
        // `rem` starts with `nl + "--" + boundary`.
        let after = nl_pat_len
        if len <= after && !eof {
          return (pos, NeedMoreInput)
        }
        if len == after + 1 && rem[after] == b'-' && !eof {
          return (pos, NeedMoreInput)
        }
        if stops_part_body(rem, after) {
          self.boundary_start_offset = self.stream_offset + nl_len.to_int64()
          if len - after >= 2 && rem[after] == b'-' && rem[after + 1] == b'-' {
            pos += after + 2
            self.advance(after + 2)
            self.state = BoundaryTail(true)
          } else {
            pos += after
            self.advance(after)
            self.state = BoundaryTail(false)
          }
          continue
        }
        // False-positive boundary inside body (e.g. `\r\n--boundaryFAKE`);
        // `rem[after]` is neither CR nor LF so emitting `after + 1` bytes is safe.
        let emit_len = after + 1
        let body_chunk = input[pos:pos + emit_len]
        pos += emit_len
        self.advance(emit_len)
        return (pos, Body(body_chunk))
      }
      BoundaryTail(is_final) => {
        let j = skip_lwsp(rem, 0)
        if j == len {
          if j > 0 {
            pos += j
            self.advance(j)
          }
          if eof {
            if is_final {
              self.state = AfterFinalPart
              return (pos, PartEnd)
            }
            raise make_stream_error(
              UnexpectedEof,
              "multipart: unexpected EOF in boundary delimiter line",
              self.boundary_start_offset,
            )
          }
          return (pos, NeedMoreInput)
        }
        if self.use_lf {
          if rem[j] == b'\n' {
            pos += j + 1
            self.advance(j + 1)
            if is_final {
              self.state = AfterFinalPart
            } else {
              self.header_start_offset = self.stream_offset
              self.state = Headers
            }
            return (pos, PartEnd)
          }
          raise make_stream_error(
            Malformed,
            "multipart: invalid boundary delimiter line",
            self.boundary_start_offset,
          )
        } else {
          if rem[j] == b'\r' {
            if j + 1 >= len {
              if j > 0 {
                pos += j
                self.advance(j)
              }
              if !eof {
                return (pos, NeedMoreInput)
              }
              if is_final {
                raise make_stream_error(
                  Malformed,
                  "multipart: invalid boundary delimiter line",
                  self.boundary_start_offset,
                )
              }
              raise make_stream_error(
                UnexpectedEof,
                "multipart: unexpected EOF in boundary delimiter line",
                self.boundary_start_offset,
              )
            }
            if rem[j + 1] == b'\n' {
              pos += j + 2
              self.advance(j + 2)
              if is_final {
                self.state = AfterFinalPart
              } else {
                self.header_start_offset = self.stream_offset
                self.state = Headers
              }
              return (pos, PartEnd)
            }
          }
          raise make_stream_error(
            Malformed,
            "multipart: invalid boundary delimiter line",
            self.boundary_start_offset,
          )
        }
      }
    }
    if pos > total_len {
      panic()
    }
  }
  (pos, Done)
}
