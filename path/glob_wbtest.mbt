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
fn match_posix(
  pattern : StringView,
  name : StringView,
) -> Bool raise BadPatternError {
  match_glob_with(pattern, name, sep='/', allow_escape=true)
}

///|
fn match_win(
  pattern : StringView,
  name : StringView,
) -> Bool raise BadPatternError {
  match_glob_with(pattern, name, sep='\\', allow_escape=false)
}

///|
test "posix mode: escaping, separators, and class semantics" {
  // Escaping outside character classes
  inspect(match_posix("a\\*b", "a*b"), content="true")
  inspect(match_posix("a\\*b", "axb"), content="false")
  inspect(match_posix("a\\?b", "a?b"), content="true")
  inspect(match_posix("a\\?b", "axb"), content="false")
  inspect(match_posix("a\\[b", "a[b"), content="true")
  inspect(match_posix("a\\]b", "a]b"), content="true")
  inspect(match_posix("a\\\\b", "a\\b"), content="true")
  inspect(match_posix("a\\☺b", "a☺b"), content="true")
  inspect(match_posix("a\\☺b", "a☹b"), content="false")
  inspect(match_posix("a\\😀b", "a😀b"), content="true")
  inspect(match_posix("a\\😀b", "a😁b"), content="false")
  inspect(match_posix("\\*a", "*a"), content="true")
  inspect(match_posix("\\*a", "xa"), content="false")

  // Escaping inside character classes
  inspect(match_posix("[\\^a]", "^"), content="true")
  inspect(match_posix("[a\\-z]", "-"), content="true")
  inspect(match_posix("[a\\-z]", "b"), content="false")
  inspect(match_posix("[\\--a]", "-"), content="true")
  inspect(match_posix("[\\--a]", "0"), content="true")
  inspect(match_posix("[\\--a]", "a"), content="true")
  inspect(match_posix("[\\--\\-]", "-"), content="true")
  inspect(match_posix("[\\]]", "]"), content="true")
  inspect(match_posix("[\\\\]", "\\"), content="true")
  inspect(match_posix("[\\😀-\\😅]", "😂"), content="true")
  inspect(match_posix("[\\]]*", "]abc"), content="true")

  // Separator behavior (matching Go path.Match)
  inspect(match_posix("*", "/"), content="false")
  inspect(match_posix("*/*", "/"), content="true")
  inspect(match_posix("*/*", "a/b"), content="true")
  inspect(match_posix("*/*", "a/b/c"), content="false")
  inspect(match_posix("*a*", "a/a"), content="false")
  inspect(match_posix("*a*b", "axb/cxb"), content="false")
  inspect(match_posix("*a*b", "axbxb"), content="true")
  inspect(match_posix("?/?", "a/b"), content="true")
  inspect(match_posix("?/?", "///"), content="false")
  // Character classes may match `/` just like Go path.Match, and nonfinal
  // `*`-prefixed chunks commit to their first matching position (so `*[a/]*`
  // does not match `"a/"`).
  inspect(match_posix("[^a]", "/"), content="true")
  inspect(match_posix("[/]", "/"), content="true")
  inspect(match_posix("[.-0]", "/"), content="true")
  inspect(match_posix("*[a/]*", "a/"), content="false")

  // Trailing escapes and remainder validation raise BadPatternError
  let bad_posix : Array[(String, String)] = [
    ("\\", ""),
    ("a\\", "a"),
    ("a*b\\", "x"),
    ("[a\\", "a"),
    ("[a-\\", "a"),
    ("[a\\]", "a"),
    ("a[b\\]*", "ab"),
    ("a/b[", "x"),
    ("*a[", "b/c"),
    ("a\\😀[", "x"),
  ]
  for tc in bad_posix {
    let (pattern, name) = tc
    let raised = try {
      ignore(match_posix(pattern, name))
      false
    } catch {
      _ => true
    }
    assert_true(raised)
  }
}

///|
test "windows mode: backslash is separator, escaping disabled" {
  // Backslash separates path components and stops `*` and `?`
  inspect(match_win("a*", "ab\\c"), content="false")
  inspect(match_win("a*\\b", "abc\\b"), content="true")
  inspect(match_win("a*\\b", "a\\c\\b"), content="false")
  inspect(match_win("a?b", "a\\b"), content="false")
  inspect(match_win("a?b", "a/b"), content="true")
  inspect(match_win("a*", "ab/c"), content="true")
  inspect(match_win("*", "\\"), content="false")
  inspect(match_win("*\\*", "a\\b"), content="true")
  inspect(match_win("*\\*", "a\\b\\c"), content="false")

  // Escaping is disabled on Windows: `\` is a literal character
  inspect(match_win("a\\", "a\\"), content="true")
  inspect(match_win("\\", "\\"), content="true")
  inspect(match_win("a\\*", "a\\foo"), content="true")
  inspect(match_win("a\\*", "a*"), content="false")
  inspect(match_win("a\\b", "a\\b"), content="true")
  inspect(match_win("[\\]", "\\"), content="true")
  inspect(match_win("[\\]*", "\\foo"), content="true")
  inspect(match_win("*[a\\]*", "a\\"), content="false")
  inspect(match_win("a*b\\", "x"), content="false")

  // Syntax errors still raise BadPatternError on Windows
  let bad_win : Array[(String, String)] = [
    ("a\\b[", "x"),
    ("a*b[", "x"),
    ("[z-a]", "m"),
    ("[a-\\]", "a"),
    ("[]", "a"),
    ("[^]", "a"),
    ("[a-b-c]", "a"),
  ]
  for tc in bad_win {
    let (pattern, name) = tc
    let raised = try {
      ignore(match_win(pattern, name))
      false
    } catch {
      _ => true
    }
    assert_true(raised)
  }
}

///|
fn utf16_string(units : ArrayView[UInt16]) -> String {
  let bytes = FixedArray::make(units.length() * 2, b'\x00')
  for i in 0..<units.length() {
    let u = units[i]
    bytes[i * 2] = (u & 0xFF).to_byte()
    bytes[i * 2 + 1] = (u >> 8).to_byte()
  }
  Bytes::from_array(bytes).to_unchecked_string()
}

///|
test "retry after star exercises escaped literals, classes, and Unicode" {
  inspect(match_posix("*\\*b", "xx*b"), content="true")
  inspect(match_posix("*\\*b", "xxab"), content="false")
  inspect(match_posix("*\\😀", "ab😀"), content="true")
  inspect(match_posix("*\\😀", "ab😁"), content="false")
  inspect(match_posix("*[\\]-a]", "xx]"), content="true")
  inspect(match_posix("*[\\--0]", "xx."), content="true")
  let bad_rev = try {
    ignore(match_posix("*[a-\\-]", "xx-"))
    false
  } catch {
    _ => true
  }
  inspect(bad_rev, content="true")
  inspect(match_posix("*[\\😀-\\😅]", "xx😂"), content="true")
  inspect(match_posix("*[^😀-😅]", "😀😈"), content="true")
  inspect(match_posix("*a?b", "xxa/b"), content="false")
  inspect(match_posix("*a?b", "xxa😀b"), content="true")
  inspect(match_win("*\\b", "xx\\b"), content="true")
  inspect(match_win("*\\b", "x\\x\\b"), content="false")
  inspect(match_win("*[a-z]\\b", "xxa\\b"), content="true")
}

///|
test "unpaired UTF-16 surrogates and view-end lookahead handled safely" {
  let lone_high = utf16_string([0xD83D])
  let lone_low = utf16_string([0xDE00])
  let pat_hi = utf16_string([0x005B, 0xD83D, 0x005D]) // "[" + 0xD83D + "]"
  let pat_lo = utf16_string([0x005B, 0xDE00, 0x005D]) // "[" + 0xDE00 + "]"
  let pat_hi_q = utf16_string([0xD83D, 0x003F]) // 0xD83D + "?"
  let pat_star_hi = utf16_string([0x002A, 0xD83D]) // "*" + 0xD83D
  let pat_star_hi_q = utf16_string([0x002A, 0xD83D, 0x003F]) // "*" + 0xD83D + "?"
  let pat_star_esc_hi = utf16_string([0x002A, 0x005C, 0xD83D]) // "*\\" + 0xD83D
  let prefix_high = utf16_string([0x0061, 0xD83D]) // "a" + 0xD83D

  // Unpaired surrogate in character class raises BadPatternError
  let bad_hi = try {
    ignore(match_posix(pat_hi, "a"))
    false
  } catch {
    _ => true
  }
  inspect(bad_hi, content="true")

  let bad_lo = try {
    ignore(match_posix(pat_lo, "a"))
    false
  } catch {
    _ => true
  }
  inspect(bad_lo, content="true")

  // Unpaired surrogate in name is matched safely by `?`, `*`, and character classes
  // (where unpaired UTF-16 surrogates decode as U+FFFD).
  inspect(match_posix("?", lone_high), content="true")
  inspect(match_posix("*", lone_high), content="true")
  inspect(match_posix("[^a]", lone_high), content="true")
  inspect(match_posix("[a-z]", lone_high), content="false")
  inspect(match_posix("[\u{FFFD}]", lone_high), content="true")
  inspect(match_posix("[\u{FFFD}]", lone_low), content="true")
  inspect(match_posix("*[\u{FFFD}]", prefix_high), content="true")
  inspect(match_posix("?", lone_low), content="true")

  // Unpaired high surrogate literal never splits a valid surrogate pair
  // (both on initial match and on retry after `*`).
  inspect(match_posix(pat_hi_q, "😀"), content="false")
  inspect(match_posix(lone_high, lone_high), content="true")
  inspect(match_posix(pat_star_hi_q, "a😀"), content="false")
  inspect(match_posix(pat_star_hi, prefix_high), content="true")
  inspect(match_posix(pat_star_esc_hi, prefix_high), content="true")
  inspect(match_posix(pat_star_hi, "a😀"), content="false")
  inspect(match_posix("*[^a]", prefix_high), content="true")

  // View ending at a high surrogate whose backing String has a low surrogate
  // immediately outside the view: lookahead must respect the view's `end`.
  let backing = "a😀"
  let view_end_hi = backing.unsafe_view(start=0, end=2) // "a" + 0xD83D
  inspect(match_posix("a?", view_end_hi), content="true")
  inspect(match_posix("a[^x]", view_end_hi), content="true")
  inspect(match_posix("a[\u{FFFD}]", view_end_hi), content="true")
  inspect(match_posix("*[\u{FFFD}]", view_end_hi), content="true")
  inspect(match_posix(prefix_high, view_end_hi), content="true")
  inspect(match_posix(pat_star_hi, view_end_hi), content="true")
  inspect(match_posix("a😀", view_end_hi), content="false")
  // Also when `pattern` itself is a view ending at a high surrogate
  let pat_view_hi = "😀".unsafe_view(start=0, end=1)
  inspect(match_posix(pat_view_hi, lone_high), content="true")
  inspect(match_posix(pat_view_hi, "😀"), content="false")
}
