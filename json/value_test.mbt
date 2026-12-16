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
// Keep the prelude spellings in JSON examples and tests.
#warnings("-unqualified_local_using")
using @json {type Json, null}

///|
test "Json default value" {
  let j = (Default::default() : Json)
  debug_inspect(j, content="False")
}

///|
test "Json null and bool equality" {
  let n1 = Json::null()
  let n2 = Json::null()
  debug_inspect(n1 == n2, content="true")
  debug_inspect(Json(false) == Json(false), content="true")
  debug_inspect(Json::null(), content="Null")
}

///|
test "Json number equality" {
  let a = Json::number(1.5)
  let b = Json::number(1.5)
  let c = Json::number(2.0)
  debug_inspect(a == b, content="true")
  debug_inspect(a == c, content="false")
}

///|
test "Json string equality" {
  let a = Json("hi")
  let b = Json("hi")
  let c = Json("bye")
  debug_inspect(a == b, content="true")
  debug_inspect(a == c, content="false")
}

///|
test "Json array equality" {
  let a = Json::array([Json::number(1), Json("x")])
  let b = Json::array([Json::number(1), Json("x")])
  let c = Json::array([Json::number(2)])
  debug_inspect(a == b, content="true")
  debug_inspect(a == c, content="false")
}

///|
test "Json object equality" {
  let a = Json::object({ "x": Json::number(1), "y": Json("a") })
  let b = Json::object({ "x": Json::number(1), "y": Json("a") })
  let c = Json::object({ "x": Json::number(2) })
  debug_inspect(a == b, content="true")
  debug_inspect(a == c, content="false")
}

///|
test "Json equality mismatch" {
  let a = Json::null()
  let b = Json("x")
  debug_inspect(a == b, content="false")
}

///|
test "Int64 to_json" {
  let i : Int64 = 42L
  debug_inspect(Json(i), content="String(\"42\")")
}

///|
test "UInt to_json" {
  let x = 42U
  let json = Json(x)
  debug_inspect(json, content="Number(42)")
}

///|
test "double to json with positive infinity" {
  let pos_inf = 1.0 / 0.0
  debug_inspect(
    Json(pos_inf),
    content=(
      #|String("Infinity")
    ),
  )
  @json.json_inspect(pos_inf, content="Infinity")
}

///|
test "double to json with negative infinity" {
  let neg_inf = -1.0 / 0.0
  debug_inspect(
    Json(neg_inf),
    content=(
      #|String("-Infinity")
    ),
  )
  @json.json_inspect(neg_inf, content="-Infinity")
  @json.json_inspect(0.0 / 0.0, content="NaN")
}

///|
test "test_float_to_json" {
  let float : Float = 3.14
  let json_val = Json(float)
  debug_inspect(json_val, content="Number(3.140000104904175)")
}

///|
test "to_json on empty fixed array" {
  let arr : FixedArray[Int32] = FixedArray::make(0, 0)
  debug_inspect(Json(arr), content="Array([])")
}

///|
test "test map with string values" {
  let m : Map[String, Int32] = Map([])
  debug_inspect(Json(m), content="Object({})")
}

///|
test "Option::to_json with None" {
  let none : Int32? = None
  debug_inspect(Json(none), content="Null")
}

///|
test "Option::to_json with Some value" {
  let some : Int32? = Some(42)
  debug_inspect(Json(some), content="Array([Number(42)])")
}

///|
test "Result to_json with Ok value" {
  let ok : Result[Int32, String] = Ok(42)
  debug_inspect(Json(ok), content="Object({ \"Ok\": Number(42) })")
}

///|
test "Unit::to_json" {
  let r = Json(())
  debug_inspect(r, content="Null")
}

///|
test "Bool::to_json false" {
  debug_inspect(Json(false), content="False")
}

///|
test "test UInt64::to_json" {
  let num : UInt64 = (Default::default() : UInt64)
  let json = Json(num)
  debug_inspect(json, content="String(\"0\")")
}

///|
test "escape control characters" {
  let str = "abc\u{01}def" // Control character with code 1
  let json = Json(str)
  debug_inspect(
    json,
    content=(
      #|String("abc\u{01}def")
    ),
  )
}

///|
test "test carriage return and backspace" {
  let test_string = "CR\rBS\b"
  let json = Json(test_string)
  debug_inspect(
    json,
    content=(
      #|String("CR\rBS\b")
    ),
  )
}

///|
test "test form feed" {
  let test_string = "Form\u000CFeed"
  let json = Json(test_string)
  debug_inspect(
    json,
    content=(
      #|String("Form\u{0c}Feed")
    ),
  )
}

///|
test "to_json BigInt" {
  let n = BigInt(42)
  debug_inspect(Json(n), content="String(\"42\")")
}

///|
test "Result to_json with Err value" {
  let err : Result[Int32, String] = Err("error")
  debug_inspect(Json(err), content="Object({ \"Err\": String(\"error\") })")
}

///|
test "Bool::to_json true" {
  let result = Json(true)
  @test.assert_eq(result, Json(true))
}

///|
test "to_hex_digit" {
  let str = "\n\r\b\t\u{0C}\u{00}"
  guard! Json(str) is String(escaped)
  @test.assert_eq(escaped, "\n\r\b\t\u{0c}\u{00}")
}

///|
test "Char::to_json converts char to JSON string" {
  let c = 'A'
  let json = Json(c)
  debug_inspect(json, content="String(\"A\")")
}

///|
test "Byte::to_json" {
  debug_inspect(Json(b'\x00'), content="Number(0)")
  debug_inspect(Json(b'\xff'), content="Number(255)")
  debug_inspect(Json(b'\x42'), content="Number(66)")
}

///|
test "Iter[X] to_json" {
  let v = "a b c d".split(" ")
  @json.json_inspect(v, content=["a", "b", "c", "d"])
}

///|
test "Json constructor" {
  // `Json(x)` converts any `ToJson` value; it is the constructor of `Json`,
  // re-exported by the prelude so no import is needed.
  debug_inspect(Json(42), content="Number(42)")
  debug_inspect(Json("hello"), content="String(\"hello\")")
  debug_inspect(Json(true), content="True")
  debug_inspect(Json([1, 2]), content="Array([Number(1), Number(2)])")
  debug_inspect(
    Json({ "k": 1 }),
    content=(
      #|Object({ "k": Number(1) })
    ),
  )
}

///|
test "Json constructor is idempotent" {
  let j : Json = [1, 2]
  debug_inspect(Json(j), content="Array([Number(1), Number(2)])")
}

///|
test "debug repr for json" {
  @debug.debug_inspect(Json::null(), content="Null")
  @debug.debug_inspect(Json(true), content="True")
  @debug.debug_inspect(
    Json::number(@double.infinity, repr="1e999999999"),
    content=(
      #|Number(Infinity, repr=Some("1e999999999"))
    ),
  )
  @debug.debug_inspect(
    Json::object({ "nested": Json::array([Json::number(1.0), Json::null()]) }),
    content=(
      #|Object({ "nested": Array([Number(1), Null]) })
    ),
  )
}

///|
test "Bytes::to_json escapes non-printable bytes as lowercase hex" {
  guard Json(b"\x00\x0f\x1f\x7f\x9a\xff A~\"\\") is String(s) else {
    fail("expected a JSON string")
  }
  inspect(
    s,
    content=(
      #|\x00\x0f\x1f\x7f\x9a\xff A~\x22\x5c
    ),
  )
}

///|
test "Json::equal on deep nested arrays and objects" {
  let depth = 10000
  let a1 : Json = for _ in 1..<=depth; j = (1 : Json) {
    continue [j]
  } nobreak {
    j
  }
  let a2 : Json = for _ in 1..<=depth; j = (1 : Json) {
    continue [j]
  } nobreak {
    j
  }
  let a3 : Json = for _ in 1..<=depth; j = (2 : Json) {
    continue [j]
  } nobreak {
    j
  }
  assert_true(a1 == a2)
  assert_false(a1 == a3)

  let o1 : Json = for _ in 1..<=depth; j = (1 : Json) {
    continue { "k": j }
  } nobreak {
    j
  }
  let o2 : Json = for _ in 1..<=depth; j = (1 : Json) {
    continue { "k": j }
  } nobreak {
    j
  }
  let o3 : Json = for _ in 1..<=depth; j = (2 : Json) {
    continue { "k": j }
  } nobreak {
    j
  }
  assert_true(o1 == o2)
  assert_false(o1 == o3)

  // Deep alternating array/object
  let m1 : Json = for i in 1..<=depth; j = ({ "leaf": 42 } : Json) {
    if i % 2 == 0 {
      continue { "a": j, "b": 1 }
    } else {
      continue [j, "tail"]
    }
  } nobreak {
    j
  }
  let m2 : Json = for i in 1..<=depth; j = ({ "leaf": 42 } : Json) {
    if i % 2 == 0 {
      continue { "b": 1, "a": j }
    } else {
      continue [j, "tail"]
    }
  } nobreak {
    j
  }
  let m3 : Json = for i in 1..<=depth; j = ({ "leaf": 43 } : Json) {
    if i % 2 == 0 {
      continue { "a": j, "b": 1 }
    } else {
      continue [j, "tail"]
    }
  } nobreak {
    j
  }
  assert_true(m1 == m2)
  assert_false(m1 == m3)
}

///|
test "Json::equal does not treat NaN as equal to itself" {
  let nan_json = Json::number(@double.not_a_number)
  let other_nan = Json::number(@double.not_a_number)
  assert_false(nan_json == nan_json)
  assert_false(nan_json == other_nan)
  let arr_nan = Json::array([nan_json])
  assert_false(arr_nan == arr_nan)
  let obj_nan = Json::object({ "nan": nan_json })
  assert_false(obj_nan == obj_nan)

  let depth = 10000
  let deep_arr_nan : Json = for _ in 1..<=depth; j = nan_json {
    continue [j]
  } nobreak {
    j
  }
  assert_false(deep_arr_nan == deep_arr_nan)

  let deep_obj_nan : Json = for _ in 1..<=depth; j = nan_json {
    continue { "k": j }
  } nobreak {
    j
  }
  assert_false(deep_obj_nan == deep_obj_nan)

  // Signed zero and repr semantics preserved
  assert_true(Json::number(0.0) == Json::number(-0.0))
  assert_true(Json::number(1.0, repr="1.0") == Json::number(1.0))
}
