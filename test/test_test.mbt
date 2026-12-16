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
priv enum ParsedJson {
  Null
  Bool(Bool)
  Num
  Str(String)
  Arr(Array[ParsedJson])
  Obj(Map[String, ParsedJson])
}

///|
priv struct JsonValidator {
  input : String
  mut pos : Int32
}

///|
fn JsonValidator::skip_ws(self : JsonValidator) -> Unit {
  while self.pos < self.input.length() {
    match self.input[self.pos] {
      ' ' | '\t' | '\n' | '\r' => self.pos += 1
      _ => break
    }
  }
}

///|
fn JsonValidator::expect_byte(
  self : JsonValidator,
  expected : UInt16,
) -> Unit raise {
  guard self.pos < self.input.length() && self.input[self.pos] == expected else {
    @test.fail("unexpected character at offset \{self.pos}")
  }
  self.pos += 1
}

///|
fn JsonValidator::parse_hex4(self : JsonValidator) -> Int32 raise {
  let mut val = 0
  for _ in 0..<4 {
    guard self.pos < self.input.length() else {
      @test.fail("unexpected EOF in \\uXXXX escape at offset \{self.pos}")
    }
    let c = self.input[self.pos]
    let d = match c {
      '0'..<='9' => c.to_int() - '0'.to_int()
      'a'..<='f' => c.to_int() - 'a'.to_int() + 10
      'A'..<='F' => c.to_int() - 'A'.to_int() + 10
      _ => @test.fail("invalid hex digit in \\uXXXX at offset \{self.pos}")
    }
    self.pos += 1
    val = (val << 4) | d
  }
  val
}

///|
fn JsonValidator::parse_string_with_raw(
  self : JsonValidator,
) -> (String, String) raise {
  let raw_start = self.pos
  self.expect_byte('"')
  let buf = StringBuilder()
  let mut terminated = false
  while self.pos < self.input.length() {
    let unit = self.input[self.pos]
    if unit == '"' {
      self.pos += 1
      terminated = true
      break
    } else if unit < ' ' {
      @test.fail("unescaped control character in JSON string at \{self.pos}")
    } else if unit == '\\' {
      self.pos += 1
      guard self.pos < self.input.length() else {
        @test.fail("unterminated JSON escape at offset \{self.pos}")
      }
      let esc = self.input[self.pos]
      self.pos += 1
      match esc {
        '"' => buf.write_char('"')
        '\\' => buf.write_char('\\')
        '/' => buf.write_char('/')
        'b' => buf.write_char('\b')
        'f' => buf.write_char('\f')
        'n' => buf.write_char('\n')
        'r' => buf.write_char('\r')
        't' => buf.write_char('\t')
        'u' => {
          let code = self.parse_hex4()
          if code is (0xD800..<=0xDBFF) {
            self.expect_byte('\\')
            self.expect_byte('u')
            let low = self.parse_hex4()
            guard low is (0xDC00..<=0xDFFF) else {
              @test.fail("invalid surrogate pair in JSON string")
            }
            let cp = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
            buf.write_char(cp.unsafe_to_char())
          } else if code is (0xDC00..<=0xDFFF) {
            @test.fail("unpaired low surrogate in JSON string")
          } else {
            buf.write_char(code.unsafe_to_char())
          }
        }
        _ => @test.fail("invalid JSON escape sequence at offset \{self.pos}")
      }
    } else if unit.is_leading_surrogate() {
      guard self.pos + 1 < self.input.length() &&
        self.input[self.pos + 1].is_trailing_surrogate() else {
        @test.fail("invalid UTF-16 surrogate in JSON string")
      }
      buf.write_view(self.input.exact_view(start=self.pos, end=self.pos + 2))
      self.pos += 2
    } else {
      buf.write_char(unit.unsafe_to_char())
      self.pos += 1
    }
  }
  guard terminated else { @test.fail("unterminated JSON string") }
  let raw = self.input.exact_view(start=raw_start, end=self.pos).to_owned()
  (buf.to_string(), raw)
}

///|
fn JsonValidator::parse_number(self : JsonValidator) -> ParsedJson raise {
  if self.pos < self.input.length() && self.input[self.pos] == '-' {
    self.pos += 1
  }
  guard self.pos < self.input.length() else {
    @test.fail("invalid JSON number")
  }
  if self.input[self.pos] == '0' {
    self.pos += 1
  } else {
    guard self.input[self.pos] is ('1'..<='9') else {
      @test.fail("invalid JSON number at offset \{self.pos}")
    }
    while self.pos < self.input.length() && self.input[self.pos] is ('0'..<='9') {
      self.pos += 1
    }
  }
  if self.pos < self.input.length() && self.input[self.pos] == '.' {
    self.pos += 1
    guard self.pos < self.input.length() && self.input[self.pos] is ('0'..<='9') else {
      @test.fail("invalid fraction in JSON number")
    }
    while self.pos < self.input.length() && self.input[self.pos] is ('0'..<='9') {
      self.pos += 1
    }
  }
  if self.pos < self.input.length() &&
    (self.input[self.pos] == 'e' || self.input[self.pos] == 'E') {
    self.pos += 1
    if self.pos < self.input.length() &&
      (self.input[self.pos] == '+' || self.input[self.pos] == '-') {
      self.pos += 1
    }
    guard self.pos < self.input.length() && self.input[self.pos] is ('0'..<='9') else {
      @test.fail("invalid exponent in JSON number")
    }
    while self.pos < self.input.length() && self.input[self.pos] is ('0'..<='9') {
      self.pos += 1
    }
  }
  Num
}

///|
fn JsonValidator::parse_literal(
  self : JsonValidator,
  lit : String,
) -> Unit raise {
  let end = self.pos + lit.length()
  guard end <= self.input.length() &&
    self.input.exact_view(start=self.pos, end~) == lit else {
    @test.fail("expected \{lit} at offset \{self.pos}")
  }
  self.pos = end
}

///|
fn JsonValidator::parse_value(self : JsonValidator) -> ParsedJson raise {
  self.skip_ws()
  guard self.pos < self.input.length() else { @test.fail("unexpected EOF") }
  match self.input[self.pos] {
    '{' => {
      self.pos += 1
      self.skip_ws()
      let map : Map[String, ParsedJson] = Map([])
      if self.pos < self.input.length() && self.input[self.pos] == '}' {
        self.pos += 1
        return Obj(map)
      }
      while true {
        self.skip_ws()
        let (key, _) = self.parse_string_with_raw()
        self.skip_ws()
        self.expect_byte(':')
        let val = self.parse_value()
        map[key] = val
        self.skip_ws()
        guard self.pos < self.input.length() else {
          @test.fail("unexpected EOF in JSON object")
        }
        if self.input[self.pos] == '}' {
          self.pos += 1
          break
        }
        self.expect_byte(',')
      }
      Obj(map)
    }
    '[' => {
      self.pos += 1
      self.skip_ws()
      let arr : Array[ParsedJson] = []
      if self.pos < self.input.length() && self.input[self.pos] == ']' {
        self.pos += 1
        return Arr(arr)
      }
      while true {
        arr.push(self.parse_value())
        self.skip_ws()
        guard self.pos < self.input.length() else {
          @test.fail("unexpected EOF in JSON array")
        }
        if self.input[self.pos] == ']' {
          self.pos += 1
          break
        }
        self.expect_byte(',')
      }
      Arr(arr)
    }
    '"' => {
      let (s, _) = self.parse_string_with_raw()
      Str(s)
    }
    't' => {
      self.parse_literal("true")
      Bool(true)
    }
    'f' => {
      self.parse_literal("false")
      Bool(false)
    }
    'n' => {
      self.parse_literal("null")
      Null
    }
    '-' | '0'..<='9' => self.parse_number()
    _ => @test.fail("unexpected token at offset \{self.pos}")
  }
}

///|
fn parse_strict_rfc8259_json(s : String) -> ParsedJson raise {
  let v : JsonValidator = { input: s, pos: 0, }
  let val = v.parse_value()
  v.skip_ws()
  guard v.pos == s.length() else {
    @test.fail("trailing content at offset \{v.pos}")
  }
  val
}

///|
fn capture_snapshot_json(
  t : @test.Test,
  filename : String,
) -> (Map[String, ParsedJson], String) raise {
  let SnapshotError(msg) = @test.expect_error(() => t.snapshot(filename~))
  guard msg.strip_prefix("@SNAPSHOT_TESTING ") is Some(json_view) else {
    @test.fail("expected @SNAPSHOT_TESTING prefix")
  }
  guard parse_strict_rfc8259_json(json_view.to_owned()) is Obj(fields) else {
    @test.fail("expected JSON object")
  }
  (fields, msg)
}

///|
test "Test::snapshot emits valid RFC 8259 JSON for control chars, escapes, and unicode" {
  let t = @test.Test("snapshot_json_test")
  let ansi_and_specials = "\u{1b}[31mred\u{1b}[0m \u{00} \b \f \r \t \" \\ ' / \u{7f} \u{2028}\u{2029} 中文 🚀"
  t.writeln(ansi_and_specials)
  let filename = "dir/\u{1b}file\u{00}\f\"\\'中文🎉.snap"
  let (fields, _) = capture_snapshot_json(t, filename)
  guard fields.get("loc") is Some(Obj(loc_fields)) else {
    @test.fail("missing loc object")
  }
  assert_true(loc_fields.get("start_line") is Some(Num))
  guard fields.get("args_loc") is Some(Arr(args)) else {
    @test.fail("missing args_loc array")
  }
  assert_true(args.length() >= 1)
  assert_true(parse_strict_rfc8259_json("null") is Null)
  assert_true(fields.get("snapshot") is Some(Bool(true)))
  guard fields.get("expect") is Some(Str(actual_expect)) else {
    @test.fail("missing expect string")
  }
  guard fields.get("actual") is Some(Str(actual_body)) else {
    @test.fail("missing actual string")
  }
  @test.assert_eq(actual_expect, filename)
  @test.assert_eq(actual_body, ansi_and_specials + "\n")
}

///|
test "Test::snapshot escapes all 0x00..=0x1f control characters as valid RFC 8259 JSON" {
  let all_controls = String::from_array(
    Array::makei(32, fn(i) { i.unsafe_to_char() }),
  )
  let t = @test.Test("all_controls")
  t.writeln(all_controls)
  let (fields, raw_msg) = capture_snapshot_json(t, all_controls)
  guard fields.get("expect") is Some(Str(expect_val)) else {
    @test.fail("missing expect")
  }
  guard fields.get("actual") is Some(Str(actual_val)) else {
    @test.fail("missing actual")
  }
  @test.assert_eq(expect_val, all_controls)
  @test.assert_eq(actual_val, all_controls + "\n")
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
  let (empty_fields, _) = capture_snapshot_json(t_empty, "")
  guard empty_fields.get("expect") is Some(Str(empty_expect)) else {
    @test.fail("missing expect")
  }
  guard empty_fields.get("actual") is Some(Str(empty_actual)) else {
    @test.fail("missing actual")
  }
  @test.assert_eq(empty_expect, "")
  @test.assert_eq(empty_actual, "")

  let t_surrogate = @test.Test("surrogate_boundary")
  let body = "🚀\u{1b}🎉\"中文\\'\b\f\n\r\t🤣"
  t_surrogate.write(body)
  let filename = "🎉\u{00}\"'\\🚀.txt"
  let (surr_fields, _) = capture_snapshot_json(t_surrogate, filename)
  guard surr_fields.get("expect") is Some(Str(surr_expect)) else {
    @test.fail("missing expect")
  }
  guard surr_fields.get("actual") is Some(Str(surr_actual)) else {
    @test.fail("missing actual")
  }
  @test.assert_eq(surr_expect, filename)
  @test.assert_eq(surr_actual, body)

  let t_plain = @test.Test("plain")
  t_plain.write("plain ASCII and 中文 🚀 ' / ~")
  let (plain_fields, _) = capture_snapshot_json(t_plain, "plain.txt")
  guard plain_fields.get("expect") is Some(Str(plain_expect)) else {
    @test.fail("missing expect")
  }
  guard plain_fields.get("actual") is Some(Str(plain_actual)) else {
    @test.fail("missing actual")
  }
  @test.assert_eq(plain_expect, "plain.txt")
  @test.assert_eq(plain_actual, "plain ASCII and 中文 🚀 ' / ~")
}
