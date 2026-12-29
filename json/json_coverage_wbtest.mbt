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
/// Whether parsing `s` raises a `ParseError`. The match is exhaustive over the
/// `ParseError` variants rather than a catch-all, so an unexpected error type
/// would fail to compile instead of being silently swallowed.
fn parse_raises(s : String) -> Bool {
  try {
    parse(s) |> ignore
    false
  } catch {
    InvalidChar(_, _)
    | InvalidEof
    | InvalidNumber(_, _)
    | InvalidIdentEscape(_)
    | DuplicateKey(_, _)
    | DepthLimitExceeded => true
  }
}

///|
test "invalid leading-minus inputs are rejected" {
  // '-' followed by a non-digit
  inspect(parse_raises("-x"), content="true")
  // '-' at end of input
  inspect(parse_raises("-"), content="true")
}

///|
test "unterminated string escape raises an error" {
  // a backslash at end of input has no escaped character to read
  inspect(parse_raises("\"\\"), content="true")
}

///|
fn parse_depth_outcome(s : String, max_nesting_depth : Int32) -> String {
  try {
    parse(s, max_nesting_depth~) |> ignore
    "parsed"
  } catch {
    DepthLimitExceeded => "depth_limit"
    _ => "other_error"
  }
}

///|
test "explicit max_nesting_depth enforces exact array and object depth limits" {
  // Scalars have depth 0 and succeed even when limit <= 0.
  inspect(parse_depth_outcome("0", 0), content="parsed")
  inspect(parse_depth_outcome("\"ok\"", -1), content="parsed")
  // Single containers have depth 1.
  inspect(parse_depth_outcome("[]", 0), content="depth_limit")
  inspect(parse_depth_outcome("{}", 0), content="depth_limit")
  inspect(parse_depth_outcome("[]", -1), content="depth_limit")
  inspect(parse_depth_outcome("[]", 1), content="parsed")
  inspect(parse_depth_outcome("{}", 1), content="parsed")
  inspect(parse_depth_outcome("[[]]", 1), content="depth_limit")
  inspect(parse_depth_outcome("{\"a\":{}}", 1), content="depth_limit")
  // Cover limits below, at, and above the recursive-to-heap-stack switch (128).
  for limit in [24, 32, 64, 128, 200] {
    let ok_arr = "[".repeat(limit) + "0" + "]".repeat(limit)
    let bad_arr = "[".repeat(limit + 1) + "0" + "]".repeat(limit + 1)
    let bad_empty_arr = "[".repeat(limit + 1) + "]".repeat(limit + 1)
    let ok_obj = "{\"k\":".repeat(limit) + "0" + "}".repeat(limit)
    let bad_obj = "{\"k\":".repeat(limit + 1) + "0" + "}".repeat(limit + 1)
    let bad_empty_obj = "{\"k\":".repeat(limit) + "{}" + "}".repeat(limit)
    @test.assert_eq(parse_depth_outcome(ok_arr, limit), "parsed")
    @test.assert_eq(parse_depth_outcome(bad_arr, limit), "depth_limit")
    @test.assert_eq(parse_depth_outcome(bad_empty_arr, limit), "depth_limit")
    @test.assert_eq(parse_depth_outcome(ok_obj, limit), "parsed")
    @test.assert_eq(parse_depth_outcome(bad_obj, limit), "depth_limit")
    @test.assert_eq(parse_depth_outcome(bad_empty_obj, limit), "depth_limit")
  }
}

///|
test "explicit max_nesting_depth restores budget across siblings on heap stack" {
  // Depth 130 crosses into stack_safe_parse (threshold 128); sibling containers
  // at depth 132 must each see the restored depth budget when earlier siblings close.
  let prefix = "[".repeat(130)
  let suffix = "]".repeat(130)
  let siblings_ok = prefix + "[[0],[1],{\"a\":2},{\"b\":3}]" + suffix
  let siblings_bad = prefix + "[[0],[1],[[2]]]" + suffix
  inspect(parse_depth_outcome(siblings_ok, 132), content="parsed")
  inspect(parse_depth_outcome(siblings_bad, 132), content="depth_limit")
}
