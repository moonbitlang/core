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
const PEM_START : Bytes = b"\n-----BEGIN "

///|
const PEM_START_NO_NL : Bytes = b"-----BEGIN "

///|
const PEM_END : Bytes = b"\n-----END "

///|
const PEM_END_NO_NL : Bytes = b"-----END "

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
  lexmatch data {
    (reb"[ \t]*\r?\n", before=line, after=rest) =>
      (line, rest, data.length() - rest.length())
    (reb"[ \t]+$", before=line) => (line, b"", data.length())
    _ => (data, b"", data.length())
  }
}

///|
/// Validates a PEM label against RFC 7468 §3:
/// `label = [ labelchar *( [ "-" / SP ] labelchar ) ]`
/// where `labelchar = %x21-2C / %x2E-7E` (printable ASCII except `'-'`).
fn is_valid_label_bytes(data : BytesView) -> Bool {
  data =~ reb"^(?:[\x21-\x2c\x2e-\x7e](?:[\- ]?[\x21-\x2c\x2e-\x7e])*)?$"
}

///|
/// Validates a `StringView` PEM label against RFC 7468 §3:
/// `label = [ labelchar *( [ "-" / SP ] labelchar ) ]`
/// where `labelchar = %x21-2C / %x2E-7E` (printable ASCII except `'-'`).
fn is_valid_label_str(label : StringView) -> Bool {
  label =~ re"^(?:[\u{21}-\u{2c}\u{2e}-\u{7e}](?:[\- ]?[\u{21}-\u{2c}\u{2e}-\u{7e}])*)?$"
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
/// 256-byte lookup table for standard Base64 decoding with RFC 7468 §3 lax
/// whitespace:
/// - `0x00..0x3F`: Base64 sextet value
/// - `0x40`: RFC 7468 §3 lax whitespace (`' '`, `'\t'`, `'\r'`, `'\n'`, `'\x0B'`, `'\x0C'`)
/// - `0x41`: padding `'='`
/// - `0xFF`: invalid byte
const BASE64_DECODE_LUT : Bytes = b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\x40\x40\x40\x40\x40\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\x40\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\x3e\xff\xff\xff\x3f\x34\x35\x36\x37\x38\x39\x3a\x3b\x3c\x3d\xff\xff\xff\x41\xff\xff\xff\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c\x0d\x0e\x0f\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\xff\xff\xff\xff\xff\xff\x1a\x1b\x1c\x1d\x1e\x1f\x20\x21\x22\x23\x24\x25\x26\x27\x28\x29\x2a\x2b\x2c\x2d\x2e\x2f\x30\x31\x32\x33\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff"

///|
const LUT_WS : Int32 = 0x40

///|
const LUT_PAD : Int32 = 0x41

///|
fn finish_decoded_bytes(
  out : FixedArray[Byte],
  len : Int32,
  max_out : Int32,
) -> Bytes {
  if len == 0 {
    b""
  } else if len == max_out {
    out.unsafe_reinterpret_as_bytes()
  } else {
    out.unsafe_reinterpret_as_bytes()[:len].to_owned()
  }
}

///|
/// Decodes a canonical padded standard Base64 payload (RFC 4648 §3.5, rejecting
/// non-zero unused pad bits) in a single pass using a 256-byte lookup table and
/// a 4-byte fast path, ignoring RFC 7468 §3 lax whitespace
/// (`' '`, `'\t'`, `'\r'`, `'\n'`, `'\x0B'`, `'\x0C'`).
fn decode_base64_body(body : BytesView) -> Bytes? {
  let len = body.length()
  if len == 0 {
    return Some(b"")
  }
  let max_out = len / 4 * 3
  let out = FixedArray::make(max_out, b'\x00')
  let lut = BASE64_DECODE_LUT
  let mut o = 0
  let mut i = 0
  let mut acc = 0
  let mut n = 0
  while i < len {
    if n == 0 && i <= len - 4 {
      let a = lut[body[i].to_int()].to_int()
      let b = lut[body[i + 1].to_int()].to_int()
      let c = lut[body[i + 2].to_int()].to_int()
      let d = lut[body[i + 3].to_int()].to_int()
      if (a | b | c | d) < 64 {
        let v = (a << 18) | (b << 12) | (c << 6) | d
        out[o] = (v >> 16).to_byte()
        out[o + 1] = ((v >> 8) & 0xFF).to_byte()
        out[o + 2] = (v & 0xFF).to_byte()
        o += 3
        i += 4
        continue
      }
    }
    let v = lut[body[i].to_int()].to_int()
    i += 1
    if v < 64 {
      acc = (acc << 6) | v
      n += 1
      if n == 4 {
        out[o] = (acc >> 16).to_byte()
        out[o + 1] = ((acc >> 8) & 0xFF).to_byte()
        out[o + 2] = (acc & 0xFF).to_byte()
        o += 3
        acc = 0
        n = 0
      }
    } else if v == LUT_WS {
      continue
    } else if v == LUT_PAD {
      if n == 2 {
        if (acc & 0x0F) != 0 {
          return None
        }
        while i < len && lut[body[i].to_int()].to_int() == LUT_WS {
          i += 1
        }
        if i >= len || lut[body[i].to_int()].to_int() != LUT_PAD {
          return None
        }
        i += 1
        out[o] = (acc >> 4).to_byte()
        o += 1
      } else if n == 3 {
        if (acc & 0x03) != 0 {
          return None
        }
        out[o] = (acc >> 10).to_byte()
        out[o + 1] = ((acc >> 2) & 0xFF).to_byte()
        o += 2
      } else {
        return None
      }
      while i < len {
        if lut[body[i].to_int()].to_int() != LUT_WS {
          return None
        }
        i += 1
      }
      return Some(finish_decoded_bytes(out, o, max_out))
    } else {
      return None
    }
  }
  if n != 0 {
    return None
  }
  Some(finish_decoded_bytes(out, o, max_out))
}

///|
/// Splits `data` at the earliest line-aligned occurrence of `prefix` (at byte 0
/// or immediately after `\n`), returning `(before_line, after_prefix)`.
fn split_line_prefix(
  data : BytesView,
  prefix_no_nl : Bytes,
  prefix_nl : Bytes,
) -> (BytesView, BytesView)? {
  if data.strip_prefix(prefix_no_nl) is Some(after) {
    Some((b"", after))
  } else if data.find(prefix_nl) is Some(i) {
    Some((data[:i + 1], data[i + prefix_nl.length():]))
  } else {
    None
  }
}

///|
fn check_nested_begin(body : BytesView) -> Unit raise Malformed {
  if split_line_prefix(body, PEM_START_NO_NL, PEM_START) is Some(_) {
    raise Malformed("encoding/pem: unexpected BEGIN boundary before END")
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
  let mut rest = match data {
    [.. b"\xEF\xBB\xBF", .. stripped] => stripped
    _ => data
  }
  for ;; {
    guard split_line_prefix(rest, PEM_START_NO_NL, PEM_START)
      is Some((_, after_begin_prefix)) else {
      return blocks
    }
    let (label_line_raw, after_label, _) = get_line(after_begin_prefix)
    guard label_line_raw is [.. label_bytes, .. b"-----"] else {
      raise Malformed("encoding/pem: invalid BEGIN boundary")
    }
    if !is_valid_label_bytes(label_bytes) {
      raise Malformed("encoding/pem: invalid PEM label")
    }
    let label = ascii_bytes_to_string(label_bytes)
    rest = after_label
    guard split_line_prefix(rest, PEM_END_NO_NL, PEM_END)
      is Some((body, after_end_prefix)) else {
      raise Malformed("encoding/pem: missing END boundary")
    }
    let (end_line_raw, after_end, _) = get_line(after_end_prefix)
    guard end_line_raw is [.. end_label, .. b"-----"] else {
      check_nested_begin(body)
      raise Malformed("encoding/pem: invalid END boundary")
    }
    if end_label != label_bytes {
      check_nested_begin(body)
      raise Malformed("encoding/pem: mismatched END boundary")
    }
    let bytes = if body.is_empty() {
      b""
    } else {
      guard decode_base64_body(body) is Some(decoded) else {
        check_nested_begin(body)
        if body =~ reb"^[^\n:]*:" {
          raise Malformed(
            "encoding/pem: PEM headers (RFC 1421) are not supported",
          )
        }
        raise Malformed("encoding/pem: invalid base64 data")
      }
      decoded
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
  ignore(write_block(out, 0, label, bytes))
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Encodes this decoded block using the same wrapping and line endings as
/// `encode`. Aborts if the output exceeds `Int32::max_value` bytes.
pub fn Block::encode(self : Block) -> Bytes {
  encode(self.label, self.bytes)
}

///|
/// Encodes a sequence of decoded blocks in order, with no separator beyond
/// each block's final newline. An empty sequence produces empty bytes.
/// Comments and whitespace outside the original blocks are not preserved.
/// Aborts if the combined output exceeds `Int32::max_value` bytes.
pub fn encode_all(blocks : ArrayView[Block]) -> Bytes {
  let mut total = 0L
  for block in blocks {
    let len = checked_encoded_length(
      block.label.length().to_int64(),
      block.bytes.length().to_int64(),
    )
    total += len.to_int64()
    if total > MAX_ENCODED_LEN {
      abort("encoding/pem: encoded bundle exceeds maximum byte length")
    }
  }
  let out = FixedArray::make(total.to_int(), b'\x00')
  let mut pos = 0
  for block in blocks {
    pos = write_block(out, pos, block.label, block.bytes)
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Writes one block with a validated label and returns the next output offset.
fn write_block(
  out : FixedArray[Byte],
  offset : Int32,
  label : StringView,
  bytes : BytesView,
) -> Int32 {
  let mut pos = write_bytes(out, offset, PEM_START_NO_NL)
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
  write_bytes(out, pos, PEM_END_OF_LINE_NL)
}
