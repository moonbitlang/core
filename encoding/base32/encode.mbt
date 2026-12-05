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
/// The standard Base32 alphabet of RFC 4648 §6.
const BASE32_STD : Bytes = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

///|
/// The Extended Hex Base32 alphabet of RFC 4648 §7.
const BASE32_HEX : Bytes = b"0123456789ABCDEFGHIJKLMNOPQRSTUV"

///|
/// Encodes bytes into a Base32 string (RFC 4648).
///
/// When `padding` is true, the output is padded with `=` to a multiple of 8
/// characters. When `hex` is true, the Extended Hex alphabet (RFC 4648 §7,
/// `0-9A-V`) is used instead of the standard alphabet (RFC 4648 §6, `A-Z2-7`).
///
/// Aborts if the encoded output would exceed `0x3FFF_FFFF` UTF-16 code units
/// (inputs larger than 671,088,635 bytes with padding or 671,088,639 bytes
/// without padding).
#cfg(not(any(target="native", target="wasm")))
pub fn encode(
  bytes : BytesView,
  padding~ : Bool = true,
  hex~ : Bool = false,
) -> String {
  encode_scalar(bytes, padding~, hex~)
}

///|
/// Encodes bytes into a Base32 string (RFC 4648).
///
/// When `padding` is true, the output is padded with `=` to a multiple of 8
/// characters. When `hex` is true, the Extended Hex alphabet (RFC 4648 §7,
/// `0-9A-V`) is used instead of the standard alphabet (RFC 4648 §6, `A-Z2-7`).
///
/// Aborts if the encoded output would exceed `0x3FFF_FFFF` UTF-16 code units
/// (inputs larger than 671,088,635 bytes with padding or 671,088,639 bytes
/// without padding).
#cfg(any(target="native", target="wasm"))
pub fn encode(
  bytes : BytesView,
  padding~ : Bool = true,
  hex~ : Bool = false,
) -> String {
  encode_v128(bytes, padding, hex)
}

///|
/// Maximum number of UTF-16 code units whose byte length (`2 * n`) fits in
/// signed 32-bit `Int32` (`0x7FFF_FFFF / 2`), avoiding signed 32-bit overflow
/// in UTF-16 byte-count arithmetic.
const MAX_ENCODED_CHARS : Int64 = 0x3FFF_FFFFL

///|
/// Computes the encoded UTF-16 character count in 64-bit arithmetic, returning
/// `None` if `length < 0` or the resulting string exceeds `MAX_ENCODED_CHARS`.
fn encoded_char_count_checked(length : Int32, padding : Bool) -> Int32? {
  if length < 0 {
    return None
  }
  let len = length.to_int64()
  let full_groups = len / 5L
  let remainder = (len % 5L).to_int()
  let tail = if remainder == 0 {
    0L
  } else if padding {
    8L
  } else {
    match remainder {
      1 => 2L
      2 => 4L
      3 => 5L
      _ => 7L
    }
  }
  let chars = full_groups * 8L + tail
  if chars > MAX_ENCODED_CHARS {
    None
  } else {
    Some(chars.to_int())
  }
}

///|
fn require_encoded_char_count(length : Int32, padding : Bool) -> Int32 {
  match encoded_char_count_checked(length, padding) {
    Some(count) => count
    None => abort("encoding/base32: encoded length exceeds maximum String size")
  }
}

///|
/// Portable scalar encoder: used directly on non-SIMD backends, and on
/// linear-memory backends for inputs shorter than 16 bytes and differential
/// tests.
fn encode_scalar(
  bytes : BytesView,
  padding~ : Bool = true,
  hex~ : Bool = false,
) -> String {
  let length = bytes.length()
  if length == 0 {
    return ""
  }
  let char_count = require_encoded_char_count(length, padding)
  let alphabet = if hex { BASE32_HEX } else { BASE32_STD }
  let builder = StringBuilder(capacity=char_count)
  let mut i = 0
  while i + 5 <= length {
    let b0 = bytes[i].to_int()
    let b1 = bytes[i + 1].to_int()
    let b2 = bytes[i + 2].to_int()
    let b3 = bytes[i + 3].to_int()
    let b4 = bytes[i + 4].to_int()
    builder.write_char(alphabet[b0 >> 3].to_char())
    builder.write_char(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)].to_char())
    builder.write_char(alphabet[(b1 >> 1) & 0x1F].to_char())
    builder.write_char(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)].to_char())
    builder.write_char(alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)].to_char())
    builder.write_char(alphabet[(b3 >> 2) & 0x1F].to_char())
    builder.write_char(alphabet[((b3 & 0x03) << 3) | (b4 >> 5)].to_char())
    builder.write_char(alphabet[b4 & 0x1F].to_char())
    i += 5
  }
  match length - i {
    1 => {
      let b0 = bytes[i].to_int()
      builder.write_char(alphabet[b0 >> 3].to_char())
      builder.write_char(alphabet[(b0 & 0x07) << 2].to_char())
      if padding {
        builder.write_string("======")
      }
    }
    2 => {
      let b0 = bytes[i].to_int()
      let b1 = bytes[i + 1].to_int()
      builder.write_char(alphabet[b0 >> 3].to_char())
      builder.write_char(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)].to_char())
      builder.write_char(alphabet[(b1 >> 1) & 0x1F].to_char())
      builder.write_char(alphabet[(b1 & 0x01) << 4].to_char())
      if padding {
        builder.write_string("====")
      }
    }
    3 => {
      let b0 = bytes[i].to_int()
      let b1 = bytes[i + 1].to_int()
      let b2 = bytes[i + 2].to_int()
      builder.write_char(alphabet[b0 >> 3].to_char())
      builder.write_char(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)].to_char())
      builder.write_char(alphabet[(b1 >> 1) & 0x1F].to_char())
      builder.write_char(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)].to_char())
      builder.write_char(alphabet[(b2 & 0x0F) << 1].to_char())
      if padding {
        builder.write_string("===")
      }
    }
    4 => {
      let b0 = bytes[i].to_int()
      let b1 = bytes[i + 1].to_int()
      let b2 = bytes[i + 2].to_int()
      let b3 = bytes[i + 3].to_int()
      builder.write_char(alphabet[b0 >> 3].to_char())
      builder.write_char(alphabet[((b0 & 0x07) << 2) | (b1 >> 6)].to_char())
      builder.write_char(alphabet[(b1 >> 1) & 0x1F].to_char())
      builder.write_char(alphabet[((b1 & 0x01) << 4) | (b2 >> 4)].to_char())
      builder.write_char(alphabet[((b2 & 0x0F) << 1) | (b3 >> 7)].to_char())
      builder.write_char(alphabet[(b3 >> 2) & 0x1F].to_char())
      builder.write_char(alphabet[(b3 & 0x03) << 3].to_char())
      if padding {
        builder.write_char('=')
      }
    }
    _ => ()
  }
  builder.to_string()
}
