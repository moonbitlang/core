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
/// A decoded RFC 7468 PEM block.
///
/// The textual form is:
///
/// ```text
/// -----BEGIN <label>-----
/// <64-character wrapped Base64 body>
/// -----END <label>-----
/// ```
#derive(Eq, Hash, @debug.Debug)
pub struct Block {
  label : String
  bytes : Bytes
}

///|
/// Error raised when decoding malformed PEM data.
#derive(@debug.Debug)
suberror Malformed {
  Malformed(String)
}

///|
pub impl Show for Malformed with fn output(self, logger) {
  let Malformed(msg) = self
  logger.write_string(msg)
}

///|
const UTF8_BOM : Bytes = b"\xEF\xBB\xBF"

///|
const PEM_START : Bytes = b"\n-----BEGIN "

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
const BASE64_ALPHABET : Bytes = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

///|
const PEM_LINE_LENGTH : Int32 = 64

///|
/// Raw bytes per full 64-character Base64 PEM line (`64 / 4 * 3`).
const PEM_RAW_LINE_BYTES : Int32 = 48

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
/// RFC 7468 §3 `labelchar = %x21-2C / %x2E-7E` (printable ASCII except `'-'`).
fn is_label_char(code : Int32) -> Bool {
  code >= 0x21 && code <= 0x7E && code != 0x2D
}

///|
/// Validates a PEM label against RFC 7468 §3:
/// `label = [ labelchar *( [ "-" / SP ] labelchar ) ]`.
fn is_valid_label_bytes(data : BytesView) -> Bool {
  let len = data.length()
  if len == 0 {
    return true
  }
  let mut prev_sep = true
  for i in 0..<len {
    let b = data[i].to_int()
    if is_label_char(b) {
      prev_sep = false
    } else if (b == 0x20 || b == 0x2D) && !prev_sep {
      prev_sep = true
    } else {
      return false
    }
  }
  !prev_sep
}

///|
/// Validates a `StringView` PEM label against RFC 7468 §3:
/// `label = [ labelchar *( [ "-" / SP ] labelchar ) ]`.
fn is_valid_label_str(label : StringView) -> Bool {
  let len = label.length()
  if len == 0 {
    return true
  }
  let mut prev_sep = true
  for cu in label.code_units() {
    let c = cu.to_int()
    if is_label_char(c) {
      prev_sep = false
    } else if (c == 0x20 || c == 0x2D) && !prev_sep {
      prev_sep = true
    } else {
      return false
    }
  }
  !prev_sep
}

///|
/// Converts validated ASCII bytes (`0x20..0x7E`) into a `String`.
fn ascii_bytes_to_string(data : BytesView) -> String {
  let len = data.length()
  let buf = StringBuilder(capacity=len)
  for i in 0..<len {
    buf.write_char(data[i].to_char())
  }
  buf.to_string()
}

///|
/// RFC 7468 §3 lax Base64 whitespace (`W = SP / HTAB / CR / LF / VT / FF`).
fn is_base64_ws(b : Byte) -> Bool {
  b == b'\n' ||
  b == b'\r' ||
  b == b' ' ||
  b == b'\t' ||
  b == b'\x0B' ||
  b == b'\x0C'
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
/// Decodes a canonical padded standard Base64 payload (RFC 4648 §3.5, rejecting
/// non-zero unused pad bits), ignoring RFC 7468 §3 lax whitespace
/// (`' '`, `'\t'`, `'\r'`, `'\n'`, `'\x0B'`, `'\x0C'`).
fn decode_base64_body(body : BytesView) -> Bytes? {
  let len = body.length()
  let mut char_count = 0
  let mut pad_count = 0
  let mut last_sextet = 0
  for i in 0..<len {
    let b = body[i]
    if is_base64_ws(b) {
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
  let out_len = char_count / 4 * 3 - pad_count
  let out = FixedArray::make(out_len, b'\x00')
  let mut out_pos = 0
  let mut acc = 0
  let mut n = 0
  for i in 0..<len {
    let b = body[i]
    if is_base64_ws(b) {
      continue
    }
    if b == b'=' {
      break
    }
    acc = (acc << 6) | base64_sextet(b)
    n += 1
    if n == 4 {
      out[out_pos] = (acc >> 16).to_byte()
      out[out_pos + 1] = ((acc >> 8) & 0xFF).to_byte()
      out[out_pos + 2] = (acc & 0xFF).to_byte()
      out_pos += 3
      acc = 0
      n = 0
    }
  }
  if n == 2 {
    out[out_pos] = (acc >> 4).to_byte()
  } else if n == 3 {
    out[out_pos] = (acc >> 10).to_byte()
    out[out_pos + 1] = ((acc >> 2) & 0xFF).to_byte()
  }
  Some(out.unsafe_reinterpret_as_bytes())
}

///|
/// Detects a legacy RFC 1421 `Key: Value` header line at the start of `body`.
fn has_legacy_header(body : BytesView) -> Bool {
  let (first_line, _, _) = get_line(body)
  first_line.find(b":") is Some(_)
}

///|
/// Finds the earliest line-aligned occurrence of `prefix` (either at byte 0 or
/// immediately after `\n`) in `data`.
fn find_line_prefix(
  data : BytesView,
  prefix_no_nl : Bytes,
  prefix_nl : Bytes,
) -> Int32? {
  if data.has_prefix(prefix_no_nl) {
    Some(0)
  } else {
    match data.find(prefix_nl) {
      None => None
      Some(i) => Some(i + 1)
    }
  }
}

///|
/// Decodes all RFC 7468 PEM blocks in `data`.
///
/// Strips an optional leading UTF-8 BOM (`\xEF\xBB\xBF`) and ignores
/// explanatory text or comments outside PEM boundaries (including stray
/// `-----END` lines outside a block, per RFC 7468 §2), returning `[]` when
/// `data` contains no PEM blocks.
///
/// Blocks must start at the beginning of a line (`-----BEGIN <label>-----`)
/// and end at the end of a line (`-----END <label>-----`), using LF (`\n`) or
/// CRLF (`\r\n`) line endings (bare CR-only line endings are not recognized).
/// Labels are validated against RFC 7468 §3 (printable ASCII except `'-'`,
/// with single spaces or hyphens allowed only between label characters).
/// Base64 bodies must use canonical padded standard Base64 (RFC 4648 §3.5, with
/// zero unused pad bits), ignoring RFC 7468 §3 lax whitespace (`' '`, `'\t'`,
/// `'\r'`, `'\n'`, `'\x0B'`, `'\x0C'`).
///
/// Raises `Malformed` on malformed or mismatched `BEGIN`/`END` boundaries,
/// invalid labels, nested `BEGIN` boundaries, legacy RFC 1421 headers, or
/// invalid Base64 payload data.
pub fn decode(data : BytesView) -> Array[Block] raise Malformed {
  let blocks : Array[Block] = []
  let mut rest = match data.strip_prefix(UTF8_BOM) {
    Some(stripped) => stripped
    None => data
  }
  for ;; {
    guard find_line_prefix(rest, PEM_START_NO_NL, PEM_START) is Some(b) else {
      return blocks
    }
    let after_begin_prefix = rest[b + PEM_START_NO_NL.length():]
    let (label_line_raw, after_label, _) = get_line(after_begin_prefix)
    guard label_line_raw.strip_suffix(PEM_END_OF_LINE) is Some(label_bytes) else {
      raise Malformed("encoding/pem: invalid BEGIN boundary")
    }
    if !is_valid_label_bytes(label_bytes) {
      raise Malformed("encoding/pem: invalid PEM label")
    }
    let label = ascii_bytes_to_string(label_bytes)
    rest = after_label
    guard find_line_prefix(rest, PEM_END_NO_NL, PEM_END) is Some(end_idx) else {
      raise Malformed("encoding/pem: missing END boundary")
    }
    let body = rest[:end_idx]
    if find_line_prefix(body, PEM_START_NO_NL, PEM_START) is Some(_) {
      raise Malformed("encoding/pem: unexpected BEGIN boundary before END")
    }
    let after_end_prefix = rest[end_idx + PEM_END_NO_NL.length():]
    let (end_line_raw, after_end, _) = get_line(after_end_prefix)
    guard end_line_raw.strip_suffix(PEM_END_OF_LINE) is Some(end_label) else {
      raise Malformed("encoding/pem: invalid END boundary")
    }
    if end_label != label_bytes {
      raise Malformed("encoding/pem: mismatched END boundary")
    }
    let bytes = if end_idx > 0 {
      guard decode_base64_body(body) is Some(decoded) else {
        if has_legacy_header(body) {
          raise Malformed(
            "encoding/pem: PEM headers (RFC 1421) are not supported",
          )
        }
        raise Malformed("encoding/pem: invalid base64 data")
      }
      decoded
    } else {
      b""
    }
    blocks.push({ label, bytes, })
    rest = after_end
  }
}

///|
fn write_bytes(out : FixedArray[Byte], offset : Int32, src : Bytes) -> Int32 {
  let len = src.length()
  out.blit_from_bytes(offset, src, 0, len)
  offset + len
}

///|
fn write_ascii_label(
  out : FixedArray[Byte],
  offset : Int32,
  label : StringView,
) -> Int32 {
  let mut pos = offset
  for cu in label.code_units() {
    out[pos] = cu.to_byte()
    pos += 1
  }
  pos
}

///|
/// Computes the exact encoded byte length in `Int64` and aborts if it exceeds
/// `Int32::max_value`.
fn checked_encoded_length(label_len : Int64, bytes_len : Int64) -> Int32 {
  let mut total = PEM_START_NO_NL.length().to_int64() +
    label_len +
    PEM_END_OF_LINE_NL.length().to_int64() +
    PEM_END_NO_NL.length().to_int64() +
    label_len +
    PEM_END_OF_LINE_NL.length().to_int64()
  if bytes_len > 0L {
    let b64_len = (bytes_len + 2L) / 3L * 4L
    let num_lines = (b64_len - 1L) / PEM_LINE_LENGTH.to_int64() + 1L
    total += b64_len + num_lines
  }
  if total > MAX_ENCODED_LEN {
    abort("encoding/pem: encoded block exceeds maximum byte length")
  }
  total.to_int()
}

///|
/// Encodes an RFC 7468 PEM block with `label` and payload `bytes`.
///
/// Writes `-----BEGIN <label>-----\n`, followed by the Base64-encoded body
/// wrapped at 64 characters per line, and `-----END <label>-----\n`. Returns
/// `Bytes` so the output pairs directly with `decode(BytesView)` and writes
/// cleanly to files and sockets.
///
/// Aborts if `label` does not conform to RFC 7468 §3 (printable ASCII except
/// `'-'`, with single spaces or hyphens allowed only between label characters)
/// or if the encoded length exceeds `Int32::max_value` bytes.
pub fn encode(label : StringView, bytes : BytesView) -> Bytes {
  if !is_valid_label_str(label) {
    abort("encoding/pem: invalid PEM label")
  }
  let total_len = checked_encoded_length(
    label.length().to_int64(),
    bytes.length().to_int64(),
  )
  let out = FixedArray::make(total_len, b'\x00')
  let mut pos = 0
  pos = write_bytes(out, pos, PEM_START_NO_NL)
  pos = write_ascii_label(out, pos, label)
  pos = write_bytes(out, pos, PEM_END_OF_LINE_NL)
  let raw_len = bytes.length()
  let mut raw_pos = 0
  while raw_pos < raw_len {
    let line_end = if raw_len - raw_pos >= PEM_RAW_LINE_BYTES {
      raw_pos + PEM_RAW_LINE_BYTES
    } else {
      raw_len
    }
    let mut i = raw_pos
    while i + 3 <= line_end {
      let b0 = bytes[i].to_int()
      let b1 = bytes[i + 1].to_int()
      let b2 = bytes[i + 2].to_int()
      out[pos] = BASE64_ALPHABET[b0 >> 2]
      out[pos + 1] = BASE64_ALPHABET[((b0 & 0x03) << 4) | (b1 >> 4)]
      out[pos + 2] = BASE64_ALPHABET[((b1 & 0x0F) << 2) | (b2 >> 6)]
      out[pos + 3] = BASE64_ALPHABET[b2 & 0x3F]
      pos += 4
      i += 3
    }
    let rem = line_end - i
    if rem == 1 {
      let b0 = bytes[i].to_int()
      out[pos] = BASE64_ALPHABET[b0 >> 2]
      out[pos + 1] = BASE64_ALPHABET[(b0 & 0x03) << 4]
      out[pos + 2] = b'='
      out[pos + 3] = b'='
      pos += 4
    } else if rem == 2 {
      let b0 = bytes[i].to_int()
      let b1 = bytes[i + 1].to_int()
      out[pos] = BASE64_ALPHABET[b0 >> 2]
      out[pos + 1] = BASE64_ALPHABET[((b0 & 0x03) << 4) | (b1 >> 4)]
      out[pos + 2] = BASE64_ALPHABET[(b1 & 0x0F) << 2]
      out[pos + 3] = b'='
      pos += 4
    }
    out[pos] = b'\n'
    pos += 1
    raw_pos = line_end
  }
  pos = write_bytes(out, pos, PEM_END_NO_NL)
  pos = write_ascii_label(out, pos, label)
  ignore(write_bytes(out, pos, PEM_END_OF_LINE_NL))
  out.unsafe_reinterpret_as_bytes()
}
