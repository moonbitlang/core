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
test "trim_by removes matching characters at both ends" {
  inspect("xxhixx".trim_by(c => c == 'x'), content="hi")
  inspect("xxhixx".trim_start_by(c => c == 'x'), content="hixx")
  inspect("xxhixx".trim_end_by(c => c == 'x'), content="xxhi")
  inspect("xxxx".trim_by(c => c == 'x'), content="")
  inspect("xxxx".trim_start_by(c => c == 'x'), content="")
  inspect("xxxx".trim_end_by(c => c == 'x'), content="")
  inspect("".trim_by(_ => true), content="")
  inspect("hello".trim_by(_ => false), content="hello")
  inspect("x x".trim_by(c => c == 'x'), content=" ")
}

///|
test "trim_by sees whole characters, not code units" {
  inspect("😀a😀".trim_by(c => c == '😀'), content="a")
  inspect("😀a😃".trim_by(c => c == '😀'), content="a😃")
  inspect("😀a😃".trim_end_by(c => c == '😃'), content="😀a")
  let seen = []
  inspect(
    "😀a".trim_start_by(c => {
      seen.push(c)
      c != 'a'
    }),
    content="a",
  )
  inspect(seen.length(), content="2")
}

///|
test "trim_by on views" {
  let s = "a\u{A0}b c\u{2029}d"
  inspect(s[1:6].trim_by(Char::is_whitespace), content="b c")
  inspect(s[1:2].trim_by(Char::is_whitespace), content="")
  // The result is a view into the same string.
  inspect(s[1:6].trim_by(Char::is_whitespace).start_offset(), content="2")
  inspect(s[1:6].trim_end_by(Char::is_whitespace).length(), content="4")
}

///|
test "trim_by with Char::is_whitespace" {
  for code in 0..<0x10000 {
    guard code.to_char() is Some(c) else { continue }
    let s = "\{c}a\{c}"
    let expected = if c.is_whitespace() { "a" } else { s }
    assert_eq(s.trim_by(Char::is_whitespace).to_owned(), expected)
  }
}

///|
test "trim_by propagates errors from the predicate" {
  let r = Ok("ab".trim_by(c => if c == 'b' { fail("stop") } else { c == 'a' })) catch {
    e => Err(e)
  }
  inspect(r is Err(_), content="true")
}
