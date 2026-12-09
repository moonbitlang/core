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
/// Error type for malformed hexadecimal input.
///
/// Raised when the input has odd length or contains a character that is not
/// a hexadecimal digit.
#visibility(change_to="abstract")
#derive(@debug.Debug)
pub suberror Malformed {
  Malformed(StringView)
}

///|
pub impl Show for Malformed with fn output(_self, logger) {
  logger <+ "encoding/hex: malformed hex input"
}

///|
fn hex_value(code_unit : Int32) -> Int32 {
  match code_unit {
    '0'..<='9' => code_unit - '0'
    'a'..<='f' => code_unit - 'a' + 10
    'A'..<='F' => code_unit - 'A' + 10
    _ => -1
  }
}

///|
/// Decodes a hexadecimal string into bytes.
///
/// Both lowercase and uppercase hexadecimal characters are accepted. Raises
/// `Malformed` if the input length is odd or any character is not a
/// hexadecimal digit.
#cfg(not(any(target="native", target="wasm")))
pub fn decode(text : StringView) -> Bytes raise Malformed {
  decode_scalar(text)
}

///|
/// Decodes a hexadecimal string into bytes.
///
/// Both lowercase and uppercase hexadecimal characters are accepted. Raises
/// `Malformed` if the input length is odd or any character is not a
/// hexadecimal digit.
#cfg(any(target="native", target="wasm"))
pub fn decode(text : StringView) -> Bytes raise Malformed {
  match decode_v128(text) {
    Some(bytes) => bytes
    // Not handled by the fast path: short, odd-length, or invalid input.
    // The scalar decoder is the single source of the `Malformed` rules.
    None => decode_scalar(text)
  }
}

///|
/// Retained on every backend: the linear-memory backends reach it only from
/// the differential tests and the fast path's rejections, but it is the
/// implementation everywhere else.
fn decode_scalar(text : StringView) -> Bytes raise Malformed {
  // Fail odd lengths before allocating the output buffer.
  if text.length() % 2 != 0 {
    raise Malformed(text)
  }
  let buffer = @buffer.Buffer(capacity=text.length() / 2)
  // Walk code units directly so backends can lower `%stringview.code_units`
  // without materializing an ArrayView for pair slicing.
  let mut pending : UInt16? = None
  for cu in text.code_units() {
    match pending {
      None => pending = Some(cu)
      Some(hi) => {
        let hv = hex_value(hi.to_int())
        let lv = hex_value(cu.to_int())
        guard hv >= 0 && lv >= 0 else { raise Malformed(text) }
        buffer.write_byte(((hv << 4) | lv).to_byte())
        pending = None
      }
    }
  }
  buffer.to_bytes()
}
