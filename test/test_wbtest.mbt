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
test "json_escape_string handles empty, plain, and special characters" {
  inspect(
    json_escape_string(""),
    content=(
      #|""
    ),
  )
  inspect(
    json_escape_string("plain text ' / ~ 中文 🚀"),
    content=(
      #|"plain text ' / ~ 中文 🚀"
    ),
  )
  inspect(
    json_escape_string("\"\\\b\f\n\r\t"),
    content=(
      #|"\"\\\b\f\n\r\t"
    ),
  )
  inspect(
    json_escape_string("\u{1b}[31mred\u{1b}[0m"),
    content=(
      #|"\u001b[31mred\u001b[0m"
    ),
  )
  inspect(
    json_escape_string("🚀\u{00}🎉\u{1f}中文'\\\""),
    content=(
      #|"🚀\u0000🎉\u001f中文'\\\""
    ),
  )
  // DEL (0x7f) and U+2028/U+2029 are valid unescaped characters in RFC 8259.
  assert_eq(json_escape_string("\u{7f}"), "\"\u{7f}\"")
  assert_eq(json_escape_string("\u{2028}\u{2029}"), "\"\u{2028}\u{2029}\"")
}

///|
test "json_escape_string escapes all 0x00..=0x1f control characters" {
  for i in 0..<32 {
    let s = String::make(1, i.unsafe_to_char())
    let expected = match i {
      0x08 => "\"\\b\""
      0x09 => "\"\\t\""
      0x0a => "\"\\n\""
      0x0c => "\"\\f\""
      0x0d => "\"\\r\""
      _ => "\"\\u00\{i.to_byte().to_hex()}\""
    }
    assert_eq(json_escape_string(s), expected)
  }
}
