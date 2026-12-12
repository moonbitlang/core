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
/// Trims `s` with `trim` and a predicate that removes `x`, and shows the
/// result next to the characters the predicate was called on, in order.
fn trim_calls(
  s : StringView,
  trim : (StringView, (Char) -> Bool) -> StringView,
) -> String {
  let seen = StringBuilder()
  let result = trim(s, c => {
    seen.write_char(c)
    c == 'x'
  })
  "\{result} | \{seen.to_string()}"
}

///|
test "trim_by calls the predicate at most once per character" {
  let both = (s : StringView, p : (Char) -> Bool) => s.trim_by(p)
  inspect(trim_calls("a", both), content="a | a")
  inspect(trim_calls("xxa", both), content="a | xxa")
  inspect(trim_calls("axx", both), content="a | axx")
  inspect(trim_calls("xxaxx", both), content="a | xxaxx")
  inspect(trim_calls("xaybx", both), content="ayb | xaxb")
  inspect(trim_calls("xx", both), content=" | xx")
  inspect(trim_calls("", both), content=" | ")
}

///|
test "trim_start_by and trim_end_by call the predicate in order" {
  let start = (s : StringView, p : (Char) -> Bool) => s.trim_start_by(p)
  let end = (s : StringView, p : (Char) -> Bool) => s.trim_end_by(p)
  inspect(trim_calls("xxaxx", start), content="axx | xxa")
  inspect(trim_calls("xxaxx", end), content="xxa | xxa")
  inspect(trim_calls("xx", start), content=" | xx")
  inspect(trim_calls("xx", end), content=" | xx")
  inspect(trim_calls("", start), content=" | ")
  inspect(trim_calls("", end), content=" | ")
}

///|
test "trim_by stays inside the view" {
  let s = "xxabxx"
  let x = (c : Char) => c == 'x'
  inspect(s[1:5].trim_by(x), content="ab")
  inspect(s[1:5].trim_by(x).start_offset(), content="2")
  inspect(s[1:5].trim_start_by(x), content="abx")
  inspect(s[1:5].trim_end_by(x), content="xab")
  inspect(s[2:4].trim_by(x), content="ab")
  inspect(s[2:4].trim_start_by(x).start_offset(), content="2")
  inspect(s[1:2].trim_by(x), content="")
  // Characters outside the view are never passed to the predicate.
  let never = (_ : Char) => fail("called outside the view")
  inspect(s[3:3].trim_by(never), content="")
  inspect(s[3:3].trim_start_by(never), content="")
  inspect(s[3:3].trim_end_by(never), content="")
  inspect("".trim_by(never), content="")
}

///|
/// Runs `f` and shows the message of the `Failure` it raises.
fn raised(f : () -> StringView raise) -> String {
  try f() catch {
    Failure(msg) => msg
    _ => "another error"
  } noraise {
    v => "no error, returned \{v}"
  }
}

///|
test "trim functions propagate the predicate's error" {
  let fail_on = (bad : Char) => {
    (c : Char) => {
      if c == bad {
        raise Failure("stop at \{bad}")
      }
      c == 'x'
    }
  }
  inspect(raised(() => "xa".trim_start_by(fail_on('a'))), content="stop at a")
  inspect(raised(() => "ax".trim_end_by(fail_on('a'))), content="stop at a")
  // In the leading pass of trim_by, and in the trailing one.
  inspect(raised(() => "xay".trim_by(fail_on('a'))), content="stop at a")
  inspect(raised(() => "xay".trim_by(fail_on('y'))), content="stop at y")
  let v = "zxayz"[1:4]
  inspect(raised(() => v.trim_by(fail_on('y'))), content="stop at y")
  inspect(raised(() => v.trim_start_by(fail_on('a'))), content="stop at a")
  inspect(raised(() => v.trim_end_by(fail_on('y'))), content="stop at y")
  // A predicate that does not raise on the characters it sees.
  inspect(
    raised(() => v.trim_by(fail_on('z'))),
    content="no error, returned ay",
  )
}
