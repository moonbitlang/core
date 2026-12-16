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
fn parse_inspect_failure_json(
  actual : String,
  expect : String,
) -> (String, String, Json) raise {
  let msg = try {
    inspect(actual, content=expect)
    abort("expected InspectError")
  } catch {
    InspectError(msg) => msg
  }
  guard msg.strip_prefix("@EXPECT_FAILED ") is Some(json_view) else {
    abort("expected @EXPECT_FAILED prefix")
  }
  let parsed = @json.parse(json_view)
  guard parsed is Object(fields) else {
    abort("expected JSON object in InspectError")
  }
  guard fields.get("expect") is Some(String(decoded_expect)) else {
    abort("missing string expect field")
  }
  guard fields.get("actual") is Some(String(decoded_actual)) else {
    abort("missing string actual field")
  }
  guard fields.get("loc") is Some(Object(_)) else {
    abort("missing loc object")
  }
  guard fields.get("args_loc") is Some(Array(_)) else {
    abort("missing args_loc array")
  }
  (decoded_actual, decoded_expect, parsed)
}

///|
test "inspect emits valid RFC 8259 JSON for control characters and special escapes" {
  let actual = "\u{1b}[31mred\u{1b}[0m \u{00} \b \f \n \r \t \" \\ ' / \u{7f} \u{2028}\u{2029} 中文 🚀"
  let expect = "expected \u{00}\u{0c}\u{1b}\"\\"
  let (decoded_actual, decoded_expect, _) = parse_inspect_failure_json(
    actual, expect,
  )
  assert_eq(decoded_actual, actual)
  assert_eq(decoded_expect, expect)
}

///|
test "inspect emits valid RFC 8259 JSON for all 0x00..=0x1f control characters" {
  let all_controls = String::from_array(
    Array::makei(32, fn(i) { i.unsafe_to_char() }),
  )
  let (decoded_actual, decoded_expect, _) = parse_inspect_failure_json(
    all_controls, "x",
  )
  assert_eq(decoded_actual, all_controls)
  assert_eq(decoded_expect, "x")
}
