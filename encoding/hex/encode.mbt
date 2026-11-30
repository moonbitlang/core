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
const HEX_DIGITS : Bytes = b"0123456789abcdef"

///|
/// Encodes bytes as a lowercase hexadecimal string.
///
/// The returned string has length `2 * bytes.length()`.
#cfg(not(any(target="js", target="native", target="wasm")))
pub fn encode(bytes : BytesView) -> String {
  encode_scalar(bytes)
}

///|
#cfg(target="js")
extern "js" fn has_to_hex(bytes : Bytes) -> Bool =
  #|(bytes) => typeof bytes.toHex === "function"

///|
#cfg(target="js")
extern "js" fn to_hex(bytes : Bytes, start : Int32, length : Int32) -> String =
  #|(bytes, start, length) => (length === bytes.length
  #|  ? bytes
  #|  : bytes.subarray(start, start + length)).toHex()

///|
/// Encodes bytes as a lowercase hexadecimal string.
///
/// The returned string has length `2 * bytes.length()`.
#cfg(target="js")
pub fn encode(bytes : BytesView) -> String {
  let data = bytes.data()
  if has_to_hex(data) {
    to_hex(data, bytes.start_offset(), bytes.length())
  } else {
    encode_scalar(bytes)
  }
}

///|
/// Encodes bytes as a lowercase hexadecimal string.
///
/// The returned string has length `2 * bytes.length()`.
#cfg(any(target="native", target="wasm"))
pub fn encode(bytes : BytesView) -> String {
  encode_v128(bytes)
}

///|
/// Portable fallback, also used as the reference in differential tests.
fn encode_scalar(bytes : BytesView) -> String {
  // Each input byte produces two UTF-16 code units.
  let builder = StringBuilder(capacity=2 * bytes.length())
  for byte in bytes {
    let n = byte.to_int()
    builder.write_char(HEX_DIGITS[(n >> 4) & 0x0F].to_char())
    builder.write_char(HEX_DIGITS[n & 0x0F].to_char())
  }
  builder.to_string()
}
