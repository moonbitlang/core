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
/// A decoded or encodable PEM block.
///
/// The encoded form is:
///
/// ```text
/// -----BEGIN <block_type>-----
/// <optional single-line Key: Value headers>
///
/// <64-character wrapped Base64 body>
/// -----END <block_type>-----
/// ```
#derive(Eq, @debug.Debug)
pub(all) struct Block {
  block_type : String
  headers : Map[String, String]
  bytes : Bytes
}

///|
/// Error raised when encoding an invalid PEM block.
#derive(@debug.Debug)
suberror PemError {
  PemError(String)
}

///|
pub impl Show for PemError with fn output(self, logger) {
  let PemError(msg) = self
  logger.write_string(msg)
}

///|
const PEM_START_NO_NL : Bytes = b"-----BEGIN "

///|
const PEM_END : Bytes = b"\n-----END "

///|
const PEM_END_NO_NL : Bytes = b"-----END "

///|
const PEM_END_OF_LINE : Bytes = b"-----"

///|
const PEM_END_OF_LINE_NL : Bytes = b"-----\n"

///|
const COLON : Bytes = b":"

///|
const PROC_TYPE : String = "Proc-Type"

///|
const PEM_LINE_LENGTH : Int32 = 64

///|
/// Bounded Base64 chunk size in raw bytes (multiple of 48 bytes = 64 Base64
/// chars = 1 full PEM line, so each full chunk encodes to 1024 complete lines;
/// the final chunk may be shorter).
const BASE64_CHUNK_BYTES : Int32 = 49152

///|
/// Corresponding Base64 character count per chunk (`49152 / 3 * 4`).
const BASE64_CHUNK_CHARS : Int32 = 65536

///|
const MAX_ENCODED_LEN : Int64 = 0x7FFF_FFFFL

///|
/// Splits off the first `\r\n` or `\n` delimited line from `data`.
///
/// The returned line excludes the line terminator and any trailing ASCII spaces
/// or tabs (`' '` and `'\t'`). Returns `(line, rest, consumed)` where
/// `consumed` is the number of bytes removed from the start of `data`.
fn get_line(data : BytesView) -> (BytesView, BytesView, Int32) {
  let len = data.length()
  let mut line_end = len
  let mut next_start = len
  for i in 0..<len {
    if data[i] == b'\n' {
      next_start = i + 1
      line_end = if i > 0 && data[i - 1] == b'\r' { i - 1 } else { i }
      break
    }
  }
  while line_end > 0 &&
        (data[line_end - 1] == b' ' || data[line_end - 1] == b'\t') {
    line_end -= 1
  }
  (data[:line_end], data[next_start:], next_start)
}

///|
fn is_ascii_space(b : Byte) -> Bool {
  b == b' ' ||
  b == b'\t' ||
  b == b'\n' ||
  b == b'\r' ||
  b == b'\x0B' ||
  b == b'\x0C'
}

///|
/// Trims leading and trailing ASCII whitespace (`' '`, `'\t'`, `'\n'`, `'\r'`,
/// `'\v'`, `'\f'`).
fn trim_ascii_space(data : BytesView) -> BytesView {
  let mut start = 0
  let mut end = data.length()
  while start < end && is_ascii_space(data[start]) {
    start += 1
  }
  while end > start && is_ascii_space(data[end - 1]) {
    end -= 1
  }
  data[start:end]
}

///|
/// Strictly decodes `data` as UTF-8 into a `String`, returning `None` on any
/// ill-formed UTF-8 byte sequence. Uses a direct UTF-16LE widening fast path
/// when `data` is pure ASCII.
fn bytes_to_string_utf8_strict(data : BytesView) -> String? {
  let len = data.length()
  if len == 0 {
    return Some("")
  }
  let mut is_ascii = true
  for i in 0..<len {
    if data[i] >= b'\x80' {
      is_ascii = false
      break
    }
  }
  if is_ascii && len <= 0x3FFF_FFFF {
    let utf16 = FixedArray::make(len * 2, b'\x00')
    for i in 0..<len {
      utf16[i * 2] = data[i]
    }
    return Some(utf16.unsafe_reinterpret_as_bytes().to_unchecked_string())
  }
  let buf = StringBuilder(capacity=len)
  let mut i = 0
  while i < len {
    let b0 = data[i].to_int()
    if b0 < 0x80 {
      buf.write_char(b0.unsafe_to_char())
      i += 1
    } else if b0 >= 0xC2 && b0 <= 0xDF {
      if i + 1 >= len {
        return None
      }
      let b1 = data[i + 1].to_int()
      if (b1 & 0xC0) != 0x80 {
        return None
      }
      let cp = ((b0 & 0x1F) << 6) | (b1 & 0x3F)
      buf.write_char(cp.unsafe_to_char())
      i += 2
    } else if b0 >= 0xE0 && b0 <= 0xEF {
      if i + 2 >= len {
        return None
      }
      let b1 = data[i + 1].to_int()
      let b2 = data[i + 2].to_int()
      let valid_b1 = if b0 == 0xE0 {
        b1 >= 0xA0 && b1 <= 0xBF
      } else if b0 == 0xED {
        b1 >= 0x80 && b1 <= 0x9F
      } else {
        (b1 & 0xC0) == 0x80
      }
      if !valid_b1 || (b2 & 0xC0) != 0x80 {
        return None
      }
      let cp = ((b0 & 0x0F) << 12) | ((b1 & 0x3F) << 6) | (b2 & 0x3F)
      buf.write_char(cp.unsafe_to_char())
      i += 3
    } else if b0 >= 0xF0 && b0 <= 0xF4 {
      if i + 3 >= len {
        return None
      }
      let b1 = data[i + 1].to_int()
      let b2 = data[i + 2].to_int()
      let b3 = data[i + 3].to_int()
      let valid_b1 = if b0 == 0xF0 {
        b1 >= 0x90 && b1 <= 0xBF
      } else if b0 == 0xF4 {
        b1 >= 0x80 && b1 <= 0x8F
      } else {
        (b1 & 0xC0) == 0x80
      }
      if !valid_b1 || (b2 & 0xC0) != 0x80 || (b3 & 0xC0) != 0x80 {
        return None
      }
      let cp = ((b0 & 0x07) << 18) |
        ((b1 & 0x3F) << 12) |
        ((b2 & 0x3F) << 6) |
        (b3 & 0x3F)
      buf.write_char(cp.unsafe_to_char())
      i += 4
    } else {
      return None
    }
  }
  Some(buf.to_string())
}

///|
fn base64_sextet(b : Byte) -> Int32 {
  if b >= b'A' && b <= b'Z' {
    b.to_int() - b'A'.to_int()
  } else if b >= b'a' && b <= b'z' {
    b.to_int() - b'a'.to_int() + 26
  } else if b >= b'0' && b <= b'9' {
    b.to_int() - b'0'.to_int() + 52
  } else if b == b'+' {
    62
  } else if b == b'/' {
    63
  } else {
    -1
  }
}

///|
/// Strips `' '`, `'\t'`, `'\r'`, and `'\n'` from `body` and decodes the
/// resulting canonical padded standard Base64 payload using `encoding/base64`.
///
/// Pre-scans `body` without allocating a payload buffer to reject invalid
/// alphabet bytes, misplaced padding, non-zero canonical pad bits, and
/// non-multiple-of-4 lengths, and to return `b""` directly for whitespace-only
/// bodies. Decodes large bodies in bounded 65536-character chunks using one
/// 128 KiB UTF-16 scratch buffer reused across chunks.
fn decode_base64_body(body : BytesView) -> Bytes? {
  let len = body.length()
  let mut char_count = 0
  let mut pad_count = 0
  let mut last_sextet = 0
  for i in 0..<len {
    let b = body[i]
    if b == b'\n' || b == b'\r' || b == b' ' || b == b'\t' {
      continue
    }
    if b == b'=' {
      let pos_in_quartet = char_count & 3
      if pad_count == 0 {
        if pos_in_quartet < 2 {
          return None
        }
        if pos_in_quartet == 2 && (last_sextet & 0x0F) != 0 {
          return None
        }
        if pos_in_quartet == 3 && (last_sextet & 0x03) != 0 {
          return None
        }
      } else if pad_count == 1 {
        if pos_in_quartet != 3 {
          return None
        }
      } else {
        return None
      }
      pad_count += 1
      char_count += 1
    } else {
      if pad_count > 0 {
        return None
      }
      let v = base64_sextet(b)
      if v < 0 {
        return None
      }
      last_sextet = v
      char_count += 1
    }
  }
  if char_count == 0 {
    return Some(b"")
  }
  if (char_count & 3) != 0 {
    return None
  }
  if char_count <= BASE64_CHUNK_CHARS {
    let utf16 = FixedArray::make(char_count * 2, b'\x00')
    let mut written = 0
    for i in 0..<len {
      let b = body[i]
      if b == b'\n' || b == b'\r' || b == b' ' || b == b'\t' {
        continue
      }
      utf16[written] = b
      written += 2
    }
    let text = utf16.unsafe_reinterpret_as_bytes().to_unchecked_string()
    let decoded = @base64.decode(text) catch { _ => return None }
    return Some(decoded)
  }
  let out_len = char_count / 4 * 3 - pad_count
  let out = FixedArray::make(out_len, b'\x00')
  let chunk_utf16 = FixedArray::make(BASE64_CHUNK_CHARS * 2, b'\x00')
  let chunk_bytes = chunk_utf16.unsafe_reinterpret_as_bytes()
  let mut out_pos = 0
  let mut written = 0
  let chunk_byte_cap = BASE64_CHUNK_CHARS * 2
  for i in 0..<len {
    let b = body[i]
    if b == b'\n' || b == b'\r' || b == b' ' || b == b'\t' {
      continue
    }
    chunk_utf16[written] = b
    written += 2
    if written == chunk_byte_cap {
      let text = chunk_bytes.to_unchecked_string(offset=0, len=written)
      let decoded = @base64.decode(text) catch { _ => return None }
      out.blit_from_bytes(out_pos, decoded, 0, decoded.length())
      out_pos += decoded.length()
      written = 0
    }
  }
  if written > 0 {
    let text = chunk_bytes.to_unchecked_string(offset=0, len=written)
    let decoded = @base64.decode(text) catch { _ => return None }
    out.blit_from_bytes(out_pos, decoded, 0, decoded.length())
  }
  Some(out.unsafe_reinterpret_as_bytes())
}

///|
/// Finds and decodes the next valid PEM-formatted block in `data`.
///
/// Leading preamble text before a valid `-----BEGIN <TYPE>-----` line is
/// skipped, and malformed candidate blocks are skipped to continue searching
/// for a subsequent valid block. Blocks must start at the beginning of a line
/// and end at the end of a line, using LF (`\n`) or CRLF (`\r\n`) line endings
/// (bare CR-only line endings are not recognized).
///
/// Base64 bodies must use canonical padded standard Base64 (RFC 4648 §3.5, with
/// zero unused pad bits); spaces, tabs, CR, and LF within the body are ignored.
/// Block labels and single-line `Key: Value` headers must be valid UTF-8, and
/// ASCII whitespace around header keys and values is trimmed.
///
/// Returns `Some((block, rest))` where `rest` is the remaining slice of `data`
/// immediately following the block's `-----END <TYPE>-----` line, or `None` if
/// no valid PEM block is found.
pub fn decode(data : BytesView) -> (Block, BytesView)? {
  let mut rest = data
  let mut rest_offset = 0
  let mut end_trailer_index = 0
  for ;; {
    if end_trailer_index < 0 || end_trailer_index > rest.length() {
      return None
    }
    rest = rest[end_trailer_index:]
    rest_offset += end_trailer_index
    let mut end_index = match rest.find(PEM_END) {
      None => return None
      Some(i) => i
    }
    end_trailer_index = end_index + PEM_END.length()
    // Search backward for the last line-aligned "-----BEGIN " before end_index.
    // Continuing past mid-line matches prevents a header value containing
    // "-----BEGIN " from masking its own opening delimiter.
    let mut search_end = end_index
    let mut begin_index = -1
    while search_end >= PEM_START_NO_NL.length() {
      match rest[:search_end].rev_find(PEM_START_NO_NL) {
        None => break
        Some(i) => {
          let abs_i = rest_offset + i
          if abs_i == 0 || data[abs_i - 1] == b'\n' {
            begin_index = i
            break
          }
          search_end = i
        }
      }
    }
    if begin_index < 0 {
      continue
    }
    let skip = begin_index + PEM_START_NO_NL.length()
    rest = rest[skip:]
    rest_offset += skip
    end_index -= skip
    end_trailer_index -= skip
    let (type_line_raw, after_type, type_consumed) = get_line(rest)
    rest = after_type
    rest_offset += type_consumed
    end_index -= type_consumed
    end_trailer_index -= type_consumed
    let type_line = match type_line_raw.strip_suffix(PEM_END_OF_LINE) {
      None => continue
      Some(t) => t
    }
    let block_type = match bytes_to_string_utf8_strict(type_line) {
      None => continue
      Some(s) => s
    }
    let headers : Map[String, String] = Map([])
    let mut bad_header_utf8 = false
    for ;; {
      if end_index < 0 {
        break
      }
      if rest.is_empty() {
        return None
      }
      let (line, next, consumed) = get_line(rest)
      match line.find(COLON) {
        None => break
        Some(colon_idx) => {
          let key = match
            bytes_to_string_utf8_strict(trim_ascii_space(line[:colon_idx])) {
            None => {
              bad_header_utf8 = true
              break
            }
            Some(s) => s
          }
          let val = match
            bytes_to_string_utf8_strict(trim_ascii_space(line[colon_idx + 1:])) {
            None => {
              bad_header_utf8 = true
              break
            }
            Some(s) => s
          }
          headers[key] = val
          rest = next
          rest_offset += consumed
          end_index -= consumed
          end_trailer_index -= consumed
        }
      }
    }
    if bad_header_utf8 {
      continue
    }
    // If there were headers, there must be a newline between the headers and
    // the END line, so `end_index` must be >= 0.
    if !headers.is_empty() && end_index < 0 {
      continue
    }
    let end_trailer = rest[end_trailer_index:]
    let end_trailer_len = type_line.length() + PEM_END_OF_LINE.length()
    if end_trailer.length() < end_trailer_len {
      continue
    }
    let rest_of_end_line = end_trailer[end_trailer_len:]
    let candidate_trailer = end_trailer[:end_trailer_len]
    if !candidate_trailer.has_prefix(type_line) ||
      !candidate_trailer.has_suffix(PEM_END_OF_LINE) {
      continue
    }
    // The END line must contain only trailing spaces/tabs before the newline.
    let (trailing, after_end, _) = get_line(rest_of_end_line)
    if !trailing.is_empty() {
      continue
    }
    let bytes = if end_index > 0 {
      match decode_base64_body(rest[:end_index]) {
        None => continue
        Some(decoded) => decoded
      }
    } else {
      b""
    }
    let block : Block = { block_type, headers, bytes, }
    return Some((block, after_end))
  }
}

///|
fn has_unpaired_surrogate(s : String) -> Bool {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu >= 0xD800 && cu <= 0xDBFF {
      if i + 1 >= len {
        return true
      }
      let next = s.unsafe_get(i + 1).to_int()
      if next < 0xDC00 || next > 0xDFFF {
        return true
      }
      i += 2
    } else if cu >= 0xDC00 && cu <= 0xDFFF {
      return true
    } else {
      i += 1
    }
  }
  false
}

///|
fn is_ascii_space_cu(cu : UInt16) -> Bool {
  cu == ' ' ||
  cu == '\t' ||
  cu == '\n' ||
  cu == '\r' ||
  cu == '\u{0B}' ||
  cu == '\u{0C}'
}

///|
fn has_edge_ascii_space(s : String) -> Bool {
  let len = s.length()
  len > 0 &&
  (
    is_ascii_space_cu(s.unsafe_get(0)) ||
    is_ascii_space_cu(s.unsafe_get(len - 1))
  )
}

///|
fn validate_block(block : Block) -> Unit raise PemError {
  for cu in block.block_type.code_units() {
    if cu == '\n' || cu == '\r' {
      raise PemError("encoding/pem: block type cannot contain newline")
    }
  }
  if block.block_type.contains("-----") {
    raise PemError("encoding/pem: block type cannot contain \"-----\"")
  }
  if has_unpaired_surrogate(block.block_type) {
    raise PemError("encoding/pem: block type cannot contain unpaired surrogate")
  }
  for k, v in block.headers {
    for cu in k.code_units() {
      if cu == ':' {
        raise PemError("encoding/pem: header key cannot contain ':'")
      }
      if cu == '\n' || cu == '\r' {
        raise PemError("encoding/pem: header key cannot contain newline")
      }
    }
    if has_edge_ascii_space(k) {
      raise PemError(
        "encoding/pem: header key cannot have leading or trailing ASCII whitespace",
      )
    }
    if k.has_prefix("-----BEGIN ") || k.has_prefix("-----END ") {
      raise PemError(
        "encoding/pem: header key cannot start with PEM boundary marker",
      )
    }
    if has_unpaired_surrogate(k) {
      raise PemError(
        "encoding/pem: header key cannot contain unpaired surrogate",
      )
    }
    for cu in v.code_units() {
      if cu == '\n' || cu == '\r' {
        raise PemError("encoding/pem: header value cannot contain newline")
      }
    }
    if has_edge_ascii_space(v) {
      raise PemError(
        "encoding/pem: header value cannot have leading or trailing ASCII whitespace",
      )
    }
    if has_unpaired_surrogate(v) {
      raise PemError(
        "encoding/pem: header value cannot contain unpaired surrogate",
      )
    }
  }
}

///|
/// Compares two well-formed UTF-16 strings in Unicode scalar value order, which
/// is identical to lexicographical UTF-8 byte order (matching Go `slices.Sort`).
fn compare_utf8_order(a : String, b : String) -> Int32 {
  let alen = a.length()
  let blen = b.length()
  let mut i = 0
  let mut j = 0
  while i < alen && j < blen {
    let mut ca = a.unsafe_get(i).to_int()
    i += 1
    if ca >= 0xD800 && ca <= 0xDBFF && i < alen {
      let low = a.unsafe_get(i).to_int()
      if low >= 0xDC00 && low <= 0xDFFF {
        ca = 0x10000 + ((ca - 0xD800) << 10) + (low - 0xDC00)
        i += 1
      }
    }
    let mut cb = b.unsafe_get(j).to_int()
    j += 1
    if cb >= 0xD800 && cb <= 0xDBFF && j < blen {
      let low = b.unsafe_get(j).to_int()
      if low >= 0xDC00 && low <= 0xDFFF {
        cb = 0x10000 + ((cb - 0xD800) << 10) + (low - 0xDC00)
        j += 1
      }
    }
    if ca != cb {
      return if ca < cb { -1 } else { 1 }
    }
  }
  if i < alen {
    1
  } else if j < blen {
    -1
  } else {
    0
  }
}

///|
fn utf8_byte_length(s : String) -> Int64 {
  let mut len = 0L
  for ch in s {
    let code = ch.to_uint()
    if code < 0x80 {
      len += 1L
    } else if code < 0x0800 {
      len += 2L
    } else if code < 0x010000 {
      len += 3L
    } else {
      len += 4L
    }
  }
  len
}

///|
fn write_utf8(out : FixedArray[Byte], offset : Int32, s : String) -> Int32 {
  let mut pos = offset
  for ch in s {
    pos += out.set_utf8_char(pos, ch)
  }
  pos
}

///|
fn write_bytes(out : FixedArray[Byte], offset : Int32, src : Bytes) -> Int32 {
  let len = src.length()
  out.blit_from_bytes(offset, src, 0, len)
  offset + len
}

///|
/// Computes the exact encoded byte length in `Int64` to check for `Int32`
/// overflow before allocating.
fn checked_encoded_length(
  type_utf8_len : Int64,
  headers : Map[String, String],
  bytes_len : Int64,
) -> Int32 raise PemError {
  let mut total = PEM_START_NO_NL.length().to_int64() +
    type_utf8_len +
    PEM_END_OF_LINE_NL.length().to_int64() +
    PEM_END_NO_NL.length().to_int64() +
    type_utf8_len +
    PEM_END_OF_LINE_NL.length().to_int64()
  if !headers.is_empty() {
    for k, v in headers {
      total += utf8_byte_length(k) + 2L + utf8_byte_length(v) + 1L
      if total > MAX_ENCODED_LEN {
        raise PemError(
          "encoding/pem: encoded block exceeds maximum byte length",
        )
      }
    }
    // Blank line separating headers from body
    total += 1L
  }
  if bytes_len > 0L {
    let b64_len = (bytes_len + 2L) / 3L * 4L
    let num_lines = (b64_len - 1L) / PEM_LINE_LENGTH.to_int64() + 1L
    total += b64_len + num_lines
  }
  if total > MAX_ENCODED_LEN {
    raise PemError("encoding/pem: encoded block exceeds maximum byte length")
  }
  total.to_int()
}

///|
/// Encodes a PEM `Block` into its textual byte representation.
///
/// Writes `-----BEGIN <block_type>-----\n`, followed by any headers (with
/// `Proc-Type` first per RFC 1421 §4.6.1.1 and remaining headers sorted in
/// UTF-8 lexicographical order, then a blank line), the Base64-encoded body
/// wrapped at 64 characters per line, and `-----END <block_type>-----\n`.
///
/// Raises `PemError` if `block.block_type` contains `'\r'`, `'\n'`, `"-----"`,
/// or an unpaired UTF-16 surrogate; if any header key contains `':'`, `'\r'`,
/// `'\n'`, an unpaired surrogate, leading or trailing ASCII whitespace, or
/// starts with `"-----BEGIN "` or `"-----END "`; if any header value contains
/// `'\r'`, `'\n'`, an unpaired surrogate, or leading or trailing ASCII
/// whitespace; or if the computed output length exceeds `Int32::max_value`
/// bytes (actual allocatable output size remains subject to target runtime
/// memory and array-size limits).
pub fn encode(block : Block) -> Bytes raise PemError {
  validate_block(block)
  let type_utf8_len = utf8_byte_length(block.block_type)
  let total_len = checked_encoded_length(
    type_utf8_len,
    block.headers,
    block.bytes.length().to_int64(),
  )
  let mut has_proc_type = false
  let mut proc_type_val = ""
  let sorted_keys : Array[String] = []
  if !block.headers.is_empty() {
    for k, v in block.headers {
      if k == PROC_TYPE {
        has_proc_type = true
        proc_type_val = v
      } else {
        sorted_keys.push(k)
      }
    }
    sorted_keys.sort_by(compare_utf8_order)
  }
  let out = FixedArray::make(total_len, b'\x00')
  let mut pos = 0
  pos = write_bytes(out, pos, PEM_START_NO_NL)
  pos = write_utf8(out, pos, block.block_type)
  pos = write_bytes(out, pos, PEM_END_OF_LINE_NL)
  if !block.headers.is_empty() {
    if has_proc_type {
      pos = write_utf8(out, pos, PROC_TYPE)
      out[pos] = b':'
      out[pos + 1] = b' '
      pos += 2
      pos = write_utf8(out, pos, proc_type_val)
      out[pos] = b'\n'
      pos += 1
    }
    for k in sorted_keys {
      let v = block.headers[k]
      pos = write_utf8(out, pos, k)
      out[pos] = b':'
      out[pos + 1] = b' '
      pos += 2
      pos = write_utf8(out, pos, v)
      out[pos] = b'\n'
      pos += 1
    }
    out[pos] = b'\n'
    pos += 1
  }
  // Encode payload in bounded chunks (full chunks are exact multiples of 48
  // bytes = 64 Base64 chars = 1 PEM line) so each temporary Base64 string is
  // at most 65536 chars.
  let raw_len = block.bytes.length()
  let mut raw_pos = 0
  while raw_pos < raw_len {
    let raw_chunk = if raw_len - raw_pos >= BASE64_CHUNK_BYTES {
      BASE64_CHUNK_BYTES
    } else {
      raw_len - raw_pos
    }
    let b64 = @base64.encode(block.bytes[raw_pos:raw_pos + raw_chunk])
    let b64_len = b64.length()
    let mut src = 0
    while src < b64_len {
      let line_len = if b64_len - src >= PEM_LINE_LENGTH {
        PEM_LINE_LENGTH
      } else {
        b64_len - src
      }
      for i in 0..<line_len {
        out[pos + i] = b64.unsafe_get(src + i).to_byte()
      }
      pos += line_len
      out[pos] = b'\n'
      pos += 1
      src += line_len
    }
    raw_pos += raw_chunk
  }
  pos = write_bytes(out, pos, PEM_END_NO_NL)
  pos = write_utf8(out, pos, block.block_type)
  ignore(write_bytes(out, pos, PEM_END_OF_LINE_NL))
  out.unsafe_reinterpret_as_bytes()
}
