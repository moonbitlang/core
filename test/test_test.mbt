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
#warnings("-deprecated")
test " same_object call with the same object" {
  let s = "Hello"
  @test.same_object(s, s)
}

///|
#warnings("-deprecated")
test "same_object raises with different objects" {
  let a = "1"
  let b = "2"
  @test.assert_raise(() => @test.same_object(a, b))
}

///|
#warnings("-deprecated")
test "is_not called with the different objects" {
  let a = "1"
  let b = "2"
  @test.not_same_object(a, b)
}

///|
#warnings("-deprecated")
test "not_same_object raises with the same object" {
  let s = "Hello"
  @test.assert_raise(() => @test.not_same_object(s, s))
}

///|
test "Test name" {
  let t = @test.Test("sample")
  inspect(t.name(), content="sample")
}

///|
#derive(Debug)
priv suberror MyError {
  NotFound(String)
  Invalid(reason~ : String)
}

///|
fn maybe_raise(should_raise : Bool) -> Unit raise MyError {
  if should_raise {
    raise NotFound("file.txt")
  }
}

///|
fn raise_invalid() -> Unit raise MyError {
  raise Invalid(reason="bad input")
}

///|
test "assert_raise passes when the callback raises" {
  @test.assert_raise(() => maybe_raise(true))
}

///|
test "assert_raise fails when the callback does not raise" {
  try @test.assert_raise(() => maybe_raise(false)) catch {
    Failure(msg) =>
      assert_true(
        msg.has_suffix("FAILED: expected error, but no error is raised"),
      )
    err => raise err
  } noraise {
    _ => @test.fail("expected Failure from assert_raise")
  }
}

///|
test "assert_raise and expect_error failure message" {
  let msg = "FAILED: expected error, but no error is raised"
  guard @test.expect_error(() => @test.assert_raise(() => maybe_raise(false)))
    is Failure(sync_assert) else {
    @test.fail("expected Failure from assert_raise")
  }
  assert_true(sync_assert.has_suffix(msg))
  guard @test.expect_error(() => {
      let _ = @test.expect_error(() => maybe_raise(false))
    })
    is Failure(sync_expect) else {
    @test.fail("expected Failure from expect_error")
  }
  assert_true(sync_expect.has_suffix(msg))
}

///|
test "expect_error returns the raised error" {
  let err = @test.expect_error(() => maybe_raise(true))
  debug_inspect(
    err,
    content=(
      #|NotFound("file.txt")
    ),
  )
}

///|
test "expect_error result composes with guard ... is" {
  guard @test.expect_error(() => maybe_raise(true)) is NotFound(_) else {
    @test.fail("expected NotFound variant")
  }
}

///|
test "expect_error result composes with assert_true(... is ...)" {
  let err = @test.expect_error(raise_invalid)
  assert_true(err is Invalid(reason=_))
}

///|
test "expect_error fails when the callback does not raise" {
  try @test.expect_error(() => maybe_raise(false)) catch {
    Failure(msg) =>
      assert_true(
        msg.has_suffix("FAILED: expected error, but no error is raised"),
      )
    err => raise err
  } noraise {
    _ => @test.fail("expected Failure from expect_error")
  }
}

///|
fn capture_snapshot_json(
  t : @test.Test,
  filename : String,
) -> (String, String, String) raise {
  let SnapshotError(msg) = @test.expect_error(() => t.snapshot(filename~))
  guard msg.strip_prefix("@SNAPSHOT_TESTING ") is Some(json_view) else {
    @test.fail("expected @SNAPSHOT_TESTING prefix")
  }
  guard @json.parse(json_view)
    is Object(
      {
        "loc": Object({ "start_line": Number(_), .. }),
        "args_loc": Array(args),
        "expect": String(expect),
        "actual": String(actual),
        "snapshot": True,
        ..
      },
    ) else {
    @test.fail("unexpected JSON structure: \{json_view}")
  }
  assert_true(args.length() >= 1)
  (expect, actual, msg)
}

///|
test "Test::snapshot emits valid RFC 8259 JSON for control chars, escapes, and unicode" {
  let t = @test.Test("snapshot_json_test")
  let ansi_and_specials = "\u{1b}[31mred\u{1b}[0m \u{00} \b \f \r \t \" \\ ' / \u{7f} \u{2028}\u{2029} 中文 🚀"
  t.writeln(ansi_and_specials)
  let filename = "dir/\u{1b}file\u{00}\f\"\\'中文🎉.snap"
  let (expect, actual, _) = capture_snapshot_json(t, filename)
  @test.assert_eq(expect, filename)
  @test.assert_eq(actual, ansi_and_specials + "\n")
}

///|
test "Test::snapshot escapes all 0x00..=0x1f control characters as valid RFC 8259 JSON" {
  let all_controls = String::from_array(
    Array::makei(32, fn(i) { i.unsafe_to_char() }),
  )
  let t = @test.Test("all_controls")
  t.writeln(all_controls)
  let (expect, actual, raw_msg) = capture_snapshot_json(t, all_controls)
  @test.assert_eq(expect, all_controls)
  @test.assert_eq(actual, all_controls + "\n")
  guard raw_msg.after("\"expect\": ") is Some(after_expect) else {
    @test.fail("missing expect field")
  }
  guard after_expect.before(", \"snapshot\": true}") is Some(expect_and_actual) else {
    @test.fail("missing snapshot suffix")
  }
  inspect(
    expect_and_actual,
    content=(
      #|"\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\b\t\n\u000b\f\r\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f", "actual": "\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\b\t\n\u000b\f\r\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f\n"
    ),
  )
}

///|
test "Test::snapshot handles empty strings, plain strings, and escapes next to surrogate pairs" {
  let t_empty = @test.Test("empty")
  let (empty_expect, empty_actual, _) = capture_snapshot_json(t_empty, "")
  @test.assert_eq(empty_expect, "")
  @test.assert_eq(empty_actual, "")

  let t_surrogate = @test.Test("surrogate_boundary")
  let body = "🚀\u{1b}🎉\"中文\\'\b\f\n\r\t🤣"
  t_surrogate.write(body)
  let filename = "🎉\u{00}\"'\\🚀.txt"
  let (surr_expect, surr_actual, _) = capture_snapshot_json(
    t_surrogate, filename,
  )
  @test.assert_eq(surr_expect, filename)
  @test.assert_eq(surr_actual, body)

  let t_plain = @test.Test("plain")
  t_plain.write("plain ASCII and 中文 🚀 ' / ~")
  let (plain_expect, plain_actual, _) = capture_snapshot_json(
    t_plain, "plain.txt",
  )
  @test.assert_eq(plain_expect, "plain.txt")
  @test.assert_eq(plain_actual, "plain ASCII and 中文 🚀 ' / ~")
}
