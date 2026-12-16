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
#warnings("-unqualified_local_using")
using @builtin {inspect}

///|
test "inspect" {
  @debug.debug_inspect(
    Some("msg"),
    content=(
      #|Some("msg")
    ),
  )
  @debug.debug_inspect(
    ["data1", "data2"],
    content=(
      #|["data1", "data2"]
    ),
  )
}

///|
fn output(f : () -> Unit raise Error) -> StringView {
  try {
    f()
    "ok"
  } catch {
    Failure::Failure(s) =>
      if s =~ (re"FAILED:", after=next) {
        "FAILED:\{next}"
      } else {
        s
      }
    e =>
      if "\{e}" =~ (re"FAILED:", after=next) {
        "FAILED:\{next}"
      } else {
        "\{e}"
      }
  }
}

///|
test "assert_eq" {
  inspect(output(() => @debug.assert_eq(1, 1)), content="ok")
  inspect(
    output(() => @debug.assert_eq(1, 2)),
    content=(
      #|FAILED: `1 != 2`
      #|diff:
      #|-1 +2
    ),
  )
  inspect(
    output(() => @debug.assert_eq("a", "b")),
    content=(
      #|FAILED: `"a" != "b"`
      #|diff:
      #|-"a" +"b"
    ),
  )
  inspect(output(() => @debug.assert_eq([1, 2, 3], [1, 2, 3])), content="ok")
  inspect(
    output(() => @debug.assert_eq([1, 2, 3], [1, 222, 3])),
    content=(
      #|FAILED: `[1, 2, 3] != [1, 222, 3]`
      #|diff:
      #|[1, -2 +222, 3]
    ),
  )
  inspect(
    output(() => @debug.assert_eq((true, "string", 123), (true, "s", 1))),
    content=(
      #|FAILED: `(true, "string", 123) != (true, "s", 1)`
      #|diff:
      #|(true, -"string" +"s", -123 +1)
    ),
  )
  inspect(
    output(() => @debug.assert_eq({ "k1": 1.0, "k2": 2 }, { "k1": 2, "k3": 5 })),
    content=(
      #|FAILED: `{ "k1": 1, "k2": 2 } != { "k1": 2, "k3": 5 }`
      #|diff:
      #|{ "k1": -1 +2, -"k2": 2 +"k3": 5 }
    ),
  )
  inspect(
    output(() => @debug.assert_eq(1, 2, msg="numbers mismatch")),
    content="FAILED: numbers mismatch",
  )
  inspect(
    output(() => @debug.assert_eq(Some(1), Some(2))),
    content=(
      #|FAILED: `Some(1) != Some(2)`
      #|diff:
      #|Some(-1 +2)
    ),
  )
  inspect(
    output(() => @debug.assert_eq(Result::Ok(1), Err("e"))),
    content=(
      #|FAILED: `Ok(1) != Err("e")`
      #|diff:
      #|-Ok(1) +Err("e")
    ),
  )
}

///|
test "assert_eq for arrays" {
  inspect(
    output(() => @debug.assert_eq([1, 2], [1, 2, 3])),
    content=(
      #|FAILED: `[1, 2] != [1, 2, 3]`
      #|diff:
      #|[1, 2, +3]
    ),
  )
  inspect(
    output(() => @debug.assert_eq([1, 2], [1, 2, 3, 4])),
    content=(
      #|FAILED: `[1, 2] != [1, 2, 3, 4]`
      #|diff:
      #|[1, 2, +3, +4]
    ),
  )
  inspect(
    output(() => @debug.assert_eq([1, 2, 3], [1, 2])),
    content=(
      #|FAILED: `[1, 2, 3] != [1, 2]`
      #|diff:
      #|[1, 2, -3]
    ),
  )
  inspect(
    output(() => @debug.assert_eq([1, 2, 3, 4], [1, 2])),
    content=(
      #|FAILED: `[1, 2, 3, 4] != [1, 2]`
      #|diff:
      #|[1, 2, -3, -4]
    ),
  )
  inspect(
    output(() => @debug.assert_eq([1, 2, 3, 4], [1, 4])),
    content=(
      #|FAILED: `[1, 2, 3, 4] != [1, 4]`
      #|diff:
      #|[1, -2 +4, -3, -4]
    ),
  )
  inspect(
    output(() => @debug.assert_eq([1, 4], [1, 2, 3, 4])),
    content=(
      #|FAILED: `[1, 4] != [1, 2, 3, 4]`
      #|diff:
      #|[1, -4 +2, +3, +4]
    ),
  )
}

///|
test "repr" {
  let v = "3"
  inspect(
    "hello \{Debug::to_repr(v)}",
    content=(
      #|hello "3"
    ),
  )
}

///|
test "repr alias: prelude-visible shortcut for @debug.to_string" {
  // `repr` is the prelude-exported alias for `@debug.to_string`. Both
  // names resolve to the same function and produce the same Debug-style
  // string. Strings render quoted (unlike Show), tuples / arrays render
  // structurally.
  assert_eq(repr("hi"), "\"hi\"")
  assert_eq(repr('a'), "'a'")
  assert_eq(repr([1, 2, 3]), "[1, 2, 3]")
  assert_eq(repr((1, "x")), "(1, \"x\")")
  // Aliases agree.
  assert_eq(repr(42), @debug.to_string(42))
  assert_eq(repr("hi"), @debug.to_string("hi"))
  assert_eq(repr([1, 2]), @debug.to_string([1, 2]))
}

///|
test "debug_inspect reports locations when the check fails" {
  let msg = try @debug.debug_inspect(42, content="41") catch {
    InspectError(msg) => msg
  } noraise {
    _ => "no error"
  }
  inspect(msg.has_prefix("@EXPECT_FAILED {\"loc\": "), content="true")
  inspect(msg.contains("\"args_loc\": "), content="true")
  inspect(msg.contains("debug_test.mbt"), content="true")
  inspect(
    msg.contains("\"expect\": \"41\", \"actual\": \"42\""),
    content="true",
  )
}

///|
/// `leaf` wrapped in `depth` one-element JSON arrays.
fn nested_json(leaf : Json, depth : Int32) -> Json {
  let mut j = leaf
  for _ in 0..<depth {
    j = Json::array([j])
  }
  j
}

///|
test "debug_inspect compares deep values unpruned" {
  let a = nested_json(Json(1), 20)
  let b = nested_json(Json(2), 20)
  // `render` keeps its depth-16 default for human-facing output, so the two
  // values still render identically there...
  assert_eq(@debug.render(Repr(a)), @debug.render(Repr(b)))
  assert_true(@debug.render(Repr(a)).contains("..."))
  // ...but a snapshot check must not accept one for the other.
  let pruned_b = @debug.render(Repr(b))
  let full_b = @debug.render(Repr(b), max_depth=1000)
  for expected in [pruned_b, full_b] {
    let failed = try @debug.debug_inspect(a, content=expected) catch {
      InspectError(_) => true
    } noraise {
      _ => false
    }
    assert_true(failed)
  }
  // The full rendering of `a` is what the check compares against.
  @debug.debug_inspect(a, content=@debug.render(Repr(a), max_depth=1000))
}

///|
test "debug_inspect snapshot of a deep value shows the full structure" {
  @debug.debug_inspect(
    nested_json(Json(1), 20),
    content=(
      #|Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Number(1)])])])])])])])])])])])])])])])])])])])])
    ),
  )
}

///|
test "assert_eq failure message shows a deep difference" {
  inspect(
    output(() => {
      @debug.assert_eq(nested_json(Json(1), 20), nested_json(Json(2), 20))
    }),
    content=(
      #|FAILED: `Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Number(1)])])])])])])])])])])])])])])])])])])])]) != Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Number(2)])])])])])])])])])])])])])])])])])])])])`
      #|diff:
      #|Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Array([Number(-1 +2)])])])])])])])])])])])])])])])])])])])])
    ),
  )
}

///|
priv struct RawRepr(String)

///|
impl @debug.Debug for RawRepr with fn to_repr(self) {
  @debug.Repr::literal(self.0)
}

///|
test "debug_inspect emits valid JSON for control characters" {
  let buf = StringBuilder()
  for i in 0..<0x20 {
    buf.write_char(i.unsafe_to_char())
  }
  buf.write_string("\"\\/🤣")
  let ctrl = buf.to_string()

  let msg_want = try @debug.debug_inspect(42, content=ctrl) catch {
    InspectError(msg) => msg
  } noraise {
    _ => fail("expected InspectError")
  }
  guard msg_want.strip_prefix("@EXPECT_FAILED ") is Some(payload_want) else {
    fail("missing @EXPECT_FAILED prefix: \{msg_want}")
  }
  guard @json.parse(payload_want)
    is Object(
      {
        "loc": Object(_),
        "args_loc": Array(_),
        "expect": String(expect),
        "actual": String(actual),
        ..
      },
    ) else {
    fail("unexpected JSON structure: \{payload_want}")
  }
  assert_eq(expect, ctrl)
  assert_eq(actual, "42")

  let msg_actual = try
    @debug.debug_inspect(RawRepr(ctrl), content="expected")
  catch {
    InspectError(msg) => msg
  } noraise {
    _ => fail("expected InspectError")
  }
  guard msg_actual.strip_prefix("@EXPECT_FAILED ") is Some(payload_actual) else {
    fail("missing @EXPECT_FAILED prefix: \{msg_actual}")
  }
  guard @json.parse(payload_actual)
    is Object(
      {
        "loc": Object(_),
        "args_loc": Array(_),
        "expect": String(expect),
        "actual": String(actual),
        ..
      },
    ) else {
    fail("unexpected JSON structure: \{payload_actual}")
  }
  assert_eq(expect, "expected")
  assert_eq(actual, ctrl)
}

///|
test "assert_eq marks difference for closely-spaced doubles" {
  inspect(
    output(() => @debug.assert_eq((1.0, 1), (1.0 + 1.0e-13, 1))),
    content=(
      #|FAILED: `(1, 1) != (1.0000000000001, 1)`
      #|diff:
      #|(-1 +1.0000000000001, 1)
    ),
  )
  inspect(
    output(() => @debug.assert_eq(1.0, 1.0 + 1.0e-13)),
    content=(
      #|FAILED: `1 != 1.0000000000001`
      #|diff:
      #|-1 +1.0000000000001
    ),
  )
}
