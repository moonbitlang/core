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
/// Error type `Malformed`.
#visibility(change_to="abstract")
#derive(@debug.Debug)
pub suberror Malformed {
  Malformed(StringView)
}

///|
pub impl Show for Malformed with fn output(_self, logger) {
  logger <+ "encoding/base64: malformed Base64 input"
}

///|
const WRITESPACE = -3

///|
const PADDING = -2

///|
const INVALID_CHAR = -1

///|
/// Maps a code unit to its sextet in the selected alphabet. A character that
/// belongs only to the other alphabet is `INVALID_CHAR`.
fn base64_value(code_unit : Int32, url_safe : Bool) -> Int32 {
  match code_unit {
    'A'..<='Z' => code_unit - 'A'
    'a'..<='z' => code_unit - 'a' + 26
    '0'..<='9' => code_unit - '0' + 52
    '+' if !url_safe => 62
    '/' if !url_safe => 63
    '-' if url_safe => 62
    '_' if url_safe => 63
    ' ' | '\n' | '\r' | '\t' => WRITESPACE
    '=' => PADDING
    _ => INVALID_CHAR
  }
}

///|
/// Decodes a Base64 string into a byte array.
///
/// When `ignore_whitespace` is true, spaces, tabs, CR, and LF are ignored.
/// Padding may only appear at the end. Both padded and unpadded input are
/// accepted, but malformed padding raises `Malformed`.
///
/// When `url_safe` is true, the input must use the URL- and filename-safe
/// alphabet (RFC 4648 §5): `-` and `_` are accepted and `+` and `/` raise
/// `Malformed`. When it is false, the reverse holds.
#cfg(not(any(target="native", target="wasm")))
pub fn decode(
  text : StringView,
  ignore_whitespace~ : Bool = false,
  url_safe~ : Bool = false,
) -> Bytes raise Malformed {
  decode_scalar(text, ignore_whitespace, url_safe)
}

///|
/// Decodes a Base64 string into a byte array.
///
/// When `ignore_whitespace` is true, spaces, tabs, CR, and LF are ignored.
/// Padding may only appear at the end. Both padded and unpadded input are
/// accepted, but malformed padding raises `Malformed`.
///
/// When `url_safe` is true, the input must use the URL- and filename-safe
/// alphabet (RFC 4648 §5): `-` and `_` are accepted and `+` and `/` raise
/// `Malformed`. When it is false, the reverse holds.
#cfg(any(target="native", target="wasm"))
pub fn decode(
  text : StringView,
  ignore_whitespace~ : Bool = false,
  url_safe~ : Bool = false,
) -> Bytes raise Malformed {
  if !ignore_whitespace && decode_v128(text, url_safe) is Some(bytes) {
    return bytes
  }
  decode_scalar(text, ignore_whitespace, url_safe)
}

///|
fn decode_scalar(
  text : StringView,
  ignore_whitespace : Bool,
  url_safe : Bool,
) -> Bytes raise Malformed {
  let buffer = @buffer.Buffer(capacity=text.length() / 4 * 3)
  let quartet = FixedArray::make(4, 0)
  let mut count = 0
  for i, code_unit in text.code_unit_iter() {
    match base64_value(code_unit.to_int(), url_safe) {
      WRITESPACE =>
        if ignore_whitespace {
          continue
        } else {
          raise Malformed(text)
        }
      PADDING =>
        if count < 2 {
          raise Malformed(text)
        } else {
          quartet[count] = PADDING
          count += 1
          if count == 4 {
            count = 0
            // quartet[3] = PADDING
            if quartet[2] == PADDING {
              let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
              buffer.write_byte(b0)
              guard (quartet[1] & 0x0F) == 0 else { raise Malformed(text) }
            } else {
              let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
              let b1 = (((quartet[1] & 0x0F) << 4) | (quartet[2] >> 2)).to_byte()
              guard (quartet[2] & 0x03) == 0 else { raise Malformed(text) }
              buffer.write_byte(b0)
              buffer.write_byte(b1)
            }
            // check no rest
            if ignore_whitespace {
              for code_unit in text[i + 1:].code_unit_iter() {
                guard code_unit is (' ' | '\n' | '\r' | '\t') else {
                  raise Malformed(text)
                }
              }
            } else {
              guard i + 1 == text.length() else { raise Malformed(text) }
            }
            break
          }
        }
      INVALID_CHAR => raise Malformed(text)
      value => {
        quartet[count] = value
        count += 1
        if count == 4 {
          count = 0
          guard quartet[2] != PADDING else { raise Malformed(text) }
          let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
          let b1 = (((quartet[1] & 0x0F) << 4) | (quartet[2] >> 2)).to_byte()
          let b2 = (((quartet[2] & 0x03) << 6) | quartet[3]).to_byte()
          buffer.write_byte(b0)
          buffer.write_byte(b1)
          buffer.write_byte(b2)
        }
      }
    }
  }
  match count {
    1 => raise Malformed(text)
    2 => {
      let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
      guard (quartet[1] & 0x0F) == 0 else { raise Malformed(text) }
      buffer.write_byte(b0)
    }
    3 => {
      guard quartet[2] != PADDING else { raise Malformed(text) }
      let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
      let b1 = (((quartet[1] & 0x0F) << 4) | (quartet[2] >> 2)).to_byte()
      guard (quartet[2] & 0x03) == 0 else { raise Malformed(text) }
      buffer.write_byte(b0)
      buffer.write_byte(b1)
    }
    _ => ()
  }
  buffer.to_bytes()
}

///|
/// Decodes a Base64 string into a byte array, skipping invalid characters.
///
/// Spaces, tabs, CR, and LF are skipped by default. With
/// `ignore_whitespace=false`, decoding stops at the first of these characters.
/// Padding always ends decoding.
///
/// When `url_safe` is true, the URL- and filename-safe alphabet (RFC 4648 §5)
/// is decoded and `+` and `/` are skipped as invalid; when it is false, `-`
/// and `_` are skipped instead.
pub fn decode_lossy(
  text : StringView,
  ignore_whitespace~ : Bool = true,
  url_safe~ : Bool = false,
) -> Bytes {
  let buffer = @buffer.Buffer(capacity=text.length() / 4 * 3)
  let quartet = FixedArray::make(4, 0)
  let mut count = 0
  for code_unit in text.code_unit_iter() {
    match base64_value(code_unit.to_int(), url_safe) {
      WRITESPACE => if !ignore_whitespace { break }
      PADDING => break
      INVALID_CHAR => ()
      value => {
        quartet[count] = value
        count += 1
        if count == 4 {
          count = 0
          let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
          let b1 = (((quartet[1] & 0x0F) << 4) | (quartet[2] >> 2)).to_byte()
          let b2 = (((quartet[2] & 0x03) << 6) | quartet[3]).to_byte()
          buffer.write_byte(b0)
          buffer.write_byte(b1)
          buffer.write_byte(b2)
        }
      }
    }
  }
  if count == 2 {
    let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
    buffer.write_byte(b0)
  } else if count == 3 {
    let b0 = ((quartet[0] << 2) | (quartet[1] >> 4)).to_byte()
    let b1 = (((quartet[1] & 0x0F) << 4) | (quartet[2] >> 2)).to_byte()
    buffer.write_byte(b0)
    buffer.write_byte(b1)
  }
  buffer.to_bytes()
}
