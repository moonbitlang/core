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

///|
test "trim_whitespace removes the ECMAScript white space set" {
  let space = "\t\n\u{0B}\u{0C}\r \u{A0}\u{1680}\u{2000}\u{2001}\u{2002}\u{2003}\u{2004}\u{2005}\u{2006}\u{2007}\u{2008}\u{2009}\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}"
  inspect(space.trim_whitespace(), content="")
  inspect((space + "a b" + space).trim_whitespace(), content="a b")
  inspect((space + "a" + space).trim_whitespace().length(), content="1")
  for c in space {
    let s = "\{c}x\{c}"
    inspect(s.trim_whitespace(), content="x")
  }
}

///|
test "trim_whitespace keeps other characters" {
  // U+0085 is White_Space in Unicode but not in ECMAScript; the zero width
  // space, joiners and U+180E are not white space in either.
  for
    c in [
      '\u{85}', '\u{200B}', '\u{200C}', '\u{200D}', '\u{180E}', '\u{2060}', 'a',
    ] {
    let s = "\{c}"
    assert_eq(s.trim_whitespace(), s)
  }
  inspect("".trim_whitespace(), content="")
  inspect("hello".trim_whitespace(), content="hello")
  inspect(
    "  hello\u{3000}world  ".trim_whitespace(),
    content="hello\u{3000}world",
  )
  inspect(" 😀 ".trim_whitespace(), content="😀")
  inspect("😀\u{3000}".trim_whitespace(), content="😀")
}

///|
test "trim_whitespace on views" {
  let s = "a\u{A0}b c\u{2029}d"
  inspect(s[1:6].trim_whitespace(), content="b c")
  inspect(s[2:3].trim_whitespace(), content="b")
  inspect(s[1:2].trim_whitespace(), content="")
  // The result is a view into the same string.
  let v = s[1:6].trim_whitespace()
  inspect(v.start_offset(), content="2")
}

///|
test "trim_whitespace agrees with Char::is_whitespace except U+0085 and U+FEFF" {
  for code in 0..<0x10000 {
    guard code.to_char() is Some(c) else { continue }
    let s = c.to_string()
    let removed = s.trim_whitespace().length() == 0
    let expected = match c {
      '\u{85}' => false
      '\u{FEFF}' => true
      _ => c.is_whitespace()
    }
    assert_eq(removed, expected)
  }
}
