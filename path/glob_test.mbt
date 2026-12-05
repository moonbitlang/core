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
priv enum ExpectedMatch {
  Ok(Bool)
  Err
}

///|
/// Go 1.26.5 `src/path/match_test.go` & `src/path/filepath/match_test.go`
/// upstream test table (all 56 cases).
let go_match_tests : Array[(String, String, ExpectedMatch)] = [
  ("abc", "abc", Ok(true)),
  ("*", "abc", Ok(true)),
  ("*c", "abc", Ok(true)),
  ("a*", "a", Ok(true)),
  ("a*", "abc", Ok(true)),
  ("a*", "ab/c", Ok(false)),
  ("a*/b", "abc/b", Ok(true)),
  ("a*/b", "a/c/b", Ok(false)),
  ("a*b*c*d*e*/f", "axbxcxdxe/f", Ok(true)),
  ("a*b*c*d*e*/f", "axbxcxdxexxx/f", Ok(true)),
  ("a*b*c*d*e*/f", "axbxcxdxe/xxx/f", Ok(false)),
  ("a*b*c*d*e*/f", "axbxcxdxexxx/fff", Ok(false)),
  ("a*b?c*x", "abxbbxdbxebxczzx", Ok(true)),
  ("a*b?c*x", "abxbbxdbxebxczzy", Ok(false)),
  ("ab[c]", "abc", Ok(true)),
  ("ab[b-d]", "abc", Ok(true)),
  ("ab[e-g]", "abc", Ok(false)),
  ("ab[^c]", "abc", Ok(false)),
  ("ab[^b-d]", "abc", Ok(false)),
  ("ab[^e-g]", "abc", Ok(true)),
  ("a\\*b", "a*b", Ok(true)),
  ("a\\*b", "ab", Ok(false)),
  ("a?b", "a☺b", Ok(true)),
  ("a[^a]b", "a☺b", Ok(true)),
  ("a???b", "a☺b", Ok(false)),
  ("a[^a][^a][^a]b", "a☺b", Ok(false)),
  ("[a-ζ]*", "α", Ok(true)),
  ("*[a-ζ]", "A", Ok(false)),
  ("a?b", "a/b", Ok(false)),
  ("a*b", "a/b", Ok(false)),
  ("[\\]a]", "]", Ok(true)),
  ("[\\-]", "-", Ok(true)),
  ("[x\\-]", "x", Ok(true)),
  ("[x\\-]", "-", Ok(true)),
  ("[x\\-]", "z", Ok(false)),
  ("[\\-x]", "x", Ok(true)),
  ("[\\-x]", "-", Ok(true)),
  ("[\\-x]", "a", Ok(false)),
  ("[]a]", "]", Err),
  ("[-]", "-", Err),
  ("[x-]", "x", Err),
  ("[x-]", "-", Err),
  ("[x-]", "z", Err),
  ("[-x]", "x", Err),
  ("[-x]", "-", Err),
  ("[-x]", "a", Err),
  ("\\", "a", Err),
  ("[a-b-c]", "a", Err),
  ("[", "a", Err),
  ("[^", "a", Err),
  ("[^bc", "a", Err),
  ("a[", "a", Err),
  ("a[", "ab", Err),
  ("a[", "x", Err),
  ("a/b[", "x", Err),
  ("*x", "xxx", Ok(true)),
]

///|
test "go 1.26.5 upstream matchTests table" {
  let is_win = @path.sep == '\\'
  for tc in go_match_tests {
    let (raw_pattern, raw_name, expected) = tc
    if is_win && raw_pattern.contains_char('\\') {
      // On Windows, `\` is the path separator and escaping is disabled.
      continue
    }
    let pattern = if is_win {
      raw_pattern.replace_all(old="/", new="\\")
    } else {
      raw_pattern
    }
    let name = if is_win {
      raw_name.replace_all(old="/", new="\\")
    } else {
      raw_name
    }
    match expected {
      Ok(want) => {
        let got = @path.match_glob(pattern~, name)
        assert_eq(got, want)
      }
      Err => {
        let raised = try {
          ignore(@path.match_glob(pattern~, name))
          false
        } catch {
          _ => true
        }
        assert_true(raised)
      }
    }
  }
}

///|
test "match_glob empty, stars, and basic patterns" {
  inspect(@path.match_glob(pattern="", ""), content="true")
  inspect(@path.match_glob(pattern="", "a"), content="false")
  inspect(@path.match_glob(pattern="*", ""), content="true")
  inspect(@path.match_glob(pattern="**", ""), content="true")
  inspect(@path.match_glob(pattern="***", "abc"), content="true")
  inspect(@path.match_glob(pattern="?", ""), content="false")
  inspect(@path.match_glob(pattern="?", "a"), content="true")
  inspect(@path.match_glob(pattern="a**b", "ab"), content="true")
  inspect(@path.match_glob(pattern="a*b*a", "aba"), content="true")
  inspect(@path.match_glob(pattern="a*b*a", "abba"), content="true")
  inspect(@path.match_glob(pattern="a*b*a", "ababa"), content="true")
  inspect(@path.match_glob(pattern="[[*]]", "*]"), content="true")
  inspect(@path.match_glob(pattern="[[*]]", "[]"), content="true")
  inspect(@path.match_glob(pattern="[[*]]", "*"), content="false")
  inspect(@path.match_glob(pattern="[a-a]", "a"), content="true")
  inspect(@path.match_glob(pattern="[a-a]", "b"), content="false")
  inspect(@path.match_glob(pattern="[^^]", "^"), content="false")
  inspect(@path.match_glob(pattern="[^^]", "a"), content="true")
  inspect(@path.match_glob(pattern="[a^b]", "^"), content="true")
  inspect(@path.match_glob(pattern="a]b", "a]b"), content="true")
  inspect(@path.match_glob(pattern="a-b", "a-b"), content="true")
  inspect(@path.match_glob(pattern="a^b", "a^b"), content="true")
}

///|
test "match_glob supplementary Unicode characters" {
  inspect(@path.match_glob(pattern="a?b", "a😀b"), content="true")
  inspect(@path.match_glob(pattern="a??b", "a😀b"), content="false")
  inspect(@path.match_glob(pattern="a😀b", "a😀b"), content="true")
  inspect(@path.match_glob(pattern="a😀b", "a😁b"), content="false")
  inspect(@path.match_glob(pattern="*😀", "😁😀"), content="true")
  inspect(@path.match_glob(pattern="*😀", "x😀"), content="true")
  inspect(@path.match_glob(pattern="*😀", "😀"), content="true")
  inspect(@path.match_glob(pattern="*😀", "😁"), content="false")
  inspect(@path.match_glob(pattern="[😀-😅]", "😂"), content="true")
  inspect(@path.match_glob(pattern="[😀-😅]", "😈"), content="false")
  inspect(@path.match_glob(pattern="[^😀-😅]", "😈"), content="true")
  inspect(@path.match_glob(pattern="[^😀-😅]", "😂"), content="false")
  // `*` advances strictly on Unicode scalar boundaries (never splits a character)
  inspect(@path.match_glob(pattern="*??", "😀"), content="false")
  inspect(@path.match_glob(pattern="*[\u{FFFD}]", "é"), content="false")
  inspect(@path.match_glob(pattern="*[😀-😅]?", "xx😂y"), content="true")
  inspect(@path.match_glob(pattern="*[^a-z]?", "ab😂z"), content="true")
}

///|
test "match_glob non-zero StringView offsets" {
  let pat_buf = "xxx*.mbtyyy"
  let name_buf = "zzzmain.mbtwww"
  let pattern = pat_buf[3:8]
  let name = name_buf[3:11]
  inspect(@path.match_glob(pattern~, name), content="true")

  let pat_range = ">>>[b-d]?<<<"[3:9]
  let name_ok = "___c😀___"[3:6]
  let name_bad = "___a😀___"[3:6]
  inspect(@path.match_glob(pattern=pat_range, name_ok), content="true")
  inspect(@path.match_glob(pattern=pat_range, name_bad), content="false")

  let bad_pat = "ok[z-a]ok"[2:7]
  let raised = try {
    ignore(@path.match_glob(pattern=bad_pat, "a"))
    false
  } catch {
    _ => true
  }
  inspect(raised, content="true")
}

///|
test "match_glob malformed patterns and BadPatternError formatting" {
  let bad_cases : Array[(String, String)] = [
    ("[z-a]", "a"),
    ("[z-a]", "m"),
    ("[^z-a]", "m"),
    ("a[z-a]", "b"),
    ("a*[z-a]", "b"),
    ("a*b[", "x"),
    ("a*[", "x"),
    ("*a[", "b"),
    ("[]", ""),
    ("[^]", ""),
    ("[]*]", "]"),
    ("[^]*]", "]"),
    ("[a--z]", "-"),
    ("[a-b-]", "a"),
    ("[a-b", "a"),
    ("[a-", "a"),
    ("[--a]", "-"),
    ("[😀-a]", "a"),
  ]
  for tc in bad_cases {
    let (pattern, name) = tc
    let raised = try {
      ignore(@path.match_glob(pattern~, name))
      false
    } catch {
      _ => true
    }
    assert_true(raised)
  }

  // Verify BadPatternError Show / to_string and Debug formatting.
  let err_msg = try {
    ignore(@path.match_glob(pattern="[z-a]", "a"))
    ""
  } catch {
    err => {
      debug_inspect(err, content="BadPatternError(\"invalid character range\")")
      err.to_string()
    }
  }
  inspect(
    err_msg,
    content="path: syntax error in pattern: invalid character range",
  )

  let unclosed_msg = try {
    ignore(@path.match_glob(pattern="a[", "b"))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(
    unclosed_msg,
    content="path: syntax error in pattern: unterminated character class",
  )
}

///|
test "match_glob ReDoS resistance (polynomial chunked matching, no exponential backtracking)" {
  let long_a = "a".repeat(200)
  let pattern = "*a*a*a*a*a*a*a*a*a*a*a*a*a*a*a*a*b"
  inspect(@path.match_glob(pattern~, long_a), content="false")
  inspect(@path.match_glob(pattern~, long_a + "b"), content="true")
  let long_pat = "*a".repeat(50) + "*b"
  inspect(@path.match_glob(pattern=long_pat, long_a), content="false")
  inspect(@path.match_glob(pattern=long_pat, long_a + "b"), content="true")
}

///|
test "match_glob with Path values" {
  let p : @path.Path = "main.mbt"
  inspect(@path.match_glob(pattern="*.mbt", p.0), content="true")
  inspect(@path.match_glob(pattern="*.rs", p.0), content="false")
}
