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
/// Error raised when decoding invalid Base32 input.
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
const WHITESPACE : Int32 = -3

///|
const PADDING : Int32 = -2

///|
const INVALID_CHAR : Int32 = -1

///|
/// Maps a UTF-16 code unit to its 5-bit value in the selected Base32 alphabet.
fn base32_value(code_unit : Int32, hex : Bool) -> Int32 {
  if hex {
    match code_unit {
      '0'..<='9' => code_unit - '0'
      'A'..<='V' => code_unit - 'A' + 10
      ' ' | '\n' | '\r' | '\t' => WHITESPACE
      '=' => PADDING
      _ => INVALID_CHAR
    }
  } else {
    match code_unit {
      'A'..<='Z' => code_unit - 'A'
      '2'..<='7' => code_unit - '2' + 26
      ' ' | '\n' | '\r' | '\t' => WHITESPACE
      '=' => PADDING
      _ => INVALID_CHAR
    }
  }
}

///|
/// Decodes a Base32 string (RFC 4648) into bytes.
///
/// Both padded and unpadded inputs are accepted, and padding may only appear at
/// the end with a valid RFC 4648 count (`1`, `3`, `4`, or `6` `=` characters)
/// and zero-valued unused trailing bits. When `ignore_whitespace` is true,
/// ASCII spaces, tabs, CR, and LF are ignored. When `hex` is true, the Extended
/// Hex alphabet (RFC 4648 §7, `0-9A-V`) is decoded instead of the standard
/// alphabet (RFC 4648 §6, `A-Z2-7`).
#cfg(not(any(target="native", target="wasm")))
pub fn decode(
  text : StringView,
  ignore_whitespace~ : Bool = false,
  hex~ : Bool = false,
) -> Bytes raise Malformed {
  decode_scalar(text, ignore_whitespace, hex)
}

///|
/// Decodes a Base32 string (RFC 4648) into bytes.
///
/// Both padded and unpadded inputs are accepted, and padding may only appear at
/// the end with a valid RFC 4648 count (`1`, `3`, `4`, or `6` `=` characters)
/// and zero-valued unused trailing bits. When `ignore_whitespace` is true,
/// ASCII spaces, tabs, CR, and LF are ignored. When `hex` is true, the Extended
/// Hex alphabet (RFC 4648 §7, `0-9A-V`) is decoded instead of the standard
/// alphabet (RFC 4648 §6, `A-Z2-7`).
#cfg(any(target="native", target="wasm"))
pub fn decode(
  text : StringView,
  ignore_whitespace~ : Bool = false,
  hex~ : Bool = false,
) -> Bytes raise Malformed {
  if !ignore_whitespace && decode_v128(text, hex) is Some(bytes) {
    return bytes
  }
  decode_scalar(text, ignore_whitespace, hex)
}

///|
fn count_trailing_padding(text : StringView) -> Int32 {
  let len = text.length()
  let mut pad = 0
  while pad < 8 &&
        pad < len &&
        text.unsafe_get(len - 1 - pad) == b'='.to_uint16() {
    pad += 1
  }
  pad
}

///|
fn decode_scalar(
  text : StringView,
  ignore_whitespace : Bool,
  hex : Bool,
) -> Bytes raise Malformed {
  let len = text.length()
  if len == 0 {
    return b""
  }
  let capacity = if ignore_whitespace {
    let mut data_chars = 0
    let mut has_padding = false
    for i in 0..<len {
      match base32_value(text.unsafe_get(i).to_int(), hex) {
        WHITESPACE => ()
        PADDING => has_padding = true
        INVALID_CHAR => raise Malformed("encoding/base32: invalid character")
        _ => data_chars += 1
      }
    }
    if data_chars == 0 {
      if has_padding {
        raise Malformed("encoding/base32: invalid padding")
      }
      return b""
    }
    data_chars / 8 * 5 + data_chars % 8 * 5 / 8
  } else {
    let rem = len % 8
    if rem == 0 {
      let pad = count_trailing_padding(text)
      let pad_bytes = match pad {
        0 => 0
        1 => 1
        3 => 2
        4 => 3
        6 => 4
        _ => raise Malformed("encoding/base32: invalid padding")
      }
      len / 8 * 5 - pad_bytes
    } else {
      let rem_bytes = match rem {
        2 => 1
        4 => 2
        5 => 3
        7 => 4
        _ => raise Malformed("encoding/base32: invalid length")
      }
      len / 8 * 5 + rem_bytes
    }
  }
  let out = FixedArray::make(capacity, b'\x00')
  let mut written = 0
  let mut acc = 0UL
  let mut count = 0
  let mut pad_count = 0
  let mut in_padding = false
  for i in 0..<len {
    match base32_value(text.unsafe_get(i).to_int(), hex) {
      WHITESPACE =>
        if ignore_whitespace {
          continue
        } else {
          raise Malformed("encoding/base32: invalid character")
        }
      PADDING =>
        if !in_padding {
          guard count is (2 | 4 | 5 | 7) else {
            raise Malformed("encoding/base32: invalid padding")
          }
          in_padding = true
          pad_count = 1
        } else {
          pad_count += 1
          guard count + pad_count <= 8 else {
            raise Malformed("encoding/base32: invalid padding")
          }
        }
      INVALID_CHAR => raise Malformed("encoding/base32: invalid character")
      value => {
        guard !in_padding else {
          raise Malformed("encoding/base32: invalid padding")
        }
        acc = (acc << 5) | value.to_uint64()
        count += 1
        if count == 8 {
          out[written] = ((acc >> 32) & 0xFFUL).to_byte()
          out[written + 1] = ((acc >> 24) & 0xFFUL).to_byte()
          out[written + 2] = ((acc >> 16) & 0xFFUL).to_byte()
          out[written + 3] = ((acc >> 8) & 0xFFUL).to_byte()
          out[written + 4] = (acc & 0xFFUL).to_byte()
          written += 5
          acc = 0UL
          count = 0
        }
      }
    }
  }
  if in_padding {
    guard count + pad_count == 8 else {
      raise Malformed("encoding/base32: invalid padding")
    }
  }
  match count {
    0 => ()
    2 => {
      guard (acc & 0x03UL) == 0UL else {
        raise Malformed("encoding/base32: non-zero trailing bits")
      }
      out[written] = (acc >> 2).to_byte()
      written += 1
    }
    4 => {
      guard (acc & 0x0FUL) == 0UL else {
        raise Malformed("encoding/base32: non-zero trailing bits")
      }
      out[written] = (acc >> 12).to_byte()
      out[written + 1] = ((acc >> 4) & 0xFFUL).to_byte()
      written += 2
    }
    5 => {
      guard (acc & 0x01UL) == 0UL else {
        raise Malformed("encoding/base32: non-zero trailing bits")
      }
      out[written] = (acc >> 17).to_byte()
      out[written + 1] = ((acc >> 9) & 0xFFUL).to_byte()
      out[written + 2] = ((acc >> 1) & 0xFFUL).to_byte()
      written += 3
    }
    7 => {
      guard (acc & 0x07UL) == 0UL else {
        raise Malformed("encoding/base32: non-zero trailing bits")
      }
      out[written] = (acc >> 27).to_byte()
      out[written + 1] = ((acc >> 19) & 0xFFUL).to_byte()
      out[written + 2] = ((acc >> 11) & 0xFFUL).to_byte()
      out[written + 3] = ((acc >> 3) & 0xFFUL).to_byte()
      written += 4
    }
    _ => raise Malformed("encoding/base32: invalid length")
  }
  out.unsafe_reinterpret_as_bytes()
}
