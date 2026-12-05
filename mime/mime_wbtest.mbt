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
fn[T : Eq] assert_eq(a : T, b : T) -> Unit raise {
  if a != b {
    fail("assertion failed")
  }
}

///|
fn assert_true(cond : Bool) -> Unit raise {
  if !cond {
    fail("expected true")
  }
}

///|
fn assert_false(cond : Bool) -> Unit raise {
  if cond {
    fail("expected false")
  }
}

///|
test "grammar bitmaps match RFC 2045 and RFC 2231" {
  let tspecials = "()<>@,;:\\\"/[]?="
  for c in 0..<256 {
    let cu = c.to_uint16()
    let mut expected_tspecial = false
    for j in 0..<tspecials.length() {
      if tspecials.unsafe_get(j) == cu {
        expected_tspecial = true
        break
      }
    }
    assert_eq(is_tspecial(cu), expected_tspecial)
    let expected_token = c > 0x20 && c < 0x7F && !expected_tspecial
    assert_eq(is_token_char(cu), expected_token)
    let expected_attr = expected_token && c != '*' && c != '\'' && c != '%'
    assert_eq(is_attr_char(cu), expected_attr)
  }
  assert_false(is_tspecial(0x0100))
  assert_false(is_token_char(0x0100))
  assert_false(is_attr_char(0x0100))
}

///|
test "consume_value whitebox cases" {
  let cases : ReadOnlyArray[(String, (String, String)?)] = [
    ("foo bar", Some(("foo", " bar"))),
    ("bar", Some(("bar", ""))),
    (" bar ", None),
    ("\"My value\"end", Some(("My value", "end"))),
    ("\"My value\" end", Some(("My value", " end"))),
    ("\"\\\\\" rest", Some(("\\", " rest"))),
    ("\"My \\\" value\"end", Some(("My \" value", "end"))),
    ("\"\\\" rest", None),
    ("\"C:\\dev\\go\\robots.txt\"", Some(("C:\\dev\\go\\robots.txt", ""))),
    (
      "\"C:\\新建文件夹\\中文第二次测试.mp4\"",
      Some(("C:\\新建文件夹\\中文第二次测试.mp4", "")),
    ),
  ]
  for tc in cases {
    let (input, expected) = tc
    let got = match consume_value(input, 0, input.length()) {
      None => None
      Some((val, next_pos)) =>
        Some(
          (
            val,
            input.unsafe_view(start=next_pos, end=input.length()).to_owned(),
          ),
        )
    }
    assert_eq(got, expected)
  }
}

///|
test "consume_media_param whitebox cases" {
  let cases : ReadOnlyArray[(String, (String, String, String)?)] = [
    (" ; foo=bar", Some(("foo", "bar", ""))),
    ("; foo=bar", Some(("foo", "bar", ""))),
    (";foo=bar", Some(("foo", "bar", ""))),
    (";FOO=bar", Some(("foo", "bar", ""))),
    (";foo=\"bar\"", Some(("foo", "bar", ""))),
    (";foo=\"bar\"; ", Some(("foo", "bar", "; "))),
    (";foo=\"bar\"; foo=baz", Some(("foo", "bar", "; foo=baz"))),
    (" ; boundary=----CUT;", Some(("boundary", "----CUT", ";"))),
    (
      " ; key=value;  blah=\"value\";name=\"foo\" ",
      Some(("key", "value", ";  blah=\"value\";name=\"foo\" ")),
    ),
    (
      ";  blah=\"value\";name=\"foo\" ",
      Some(("blah", "value", ";name=\"foo\" ")),
    ),
    (";name=\"foo\" ", Some(("name", "foo", " "))),
  ]
  for tc in cases {
    let (input, expected) = tc
    let got = match consume_media_param(input, 0, input.length()) {
      None => None
      Some((k, v, next_pos)) =>
        Some(
          (
            k,
            v,
            input.unsafe_view(start=next_pos, end=input.length()).to_owned(),
          ),
        )
    }
    assert_eq(got, expected)
  }
}

///|
test "needs_encoding whitebox cases" {
  assert_false(needs_encoding(""))
  assert_false(needs_encoding("ascii ~!@#$%^&*()_+"))
  assert_false(needs_encoding("tab\tok"))
  assert_true(needs_encoding("nl\n"))
  assert_true(needs_encoding("cr\r"))
  assert_true(needs_encoding("nul\u{0000}"))
  assert_true(needs_encoding("del\u{007F}"))
  assert_true(needs_encoding("utf8-ä"))
  assert_true(needs_encoding("emoji-😀"))
}
