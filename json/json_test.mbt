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
#derive(@json.ToJson)
priv struct NestedJsonValue {
  w : Int32
}

///|
test "deep access" {
  let json : Json = {
    "key": [1.0, true, null, [], { "key": "value", "value": 100.0 }],
    "int": 12345,
    "double": 123.45,
    "null": null,
    "bool": false,
    "obj": Json::empty_object(),
  }
  debug_inspect(
    if json is Object({ "null": Null, .. }) {
      Some(())
    } else {
      None
    },
    content="Some(())",
  )
  debug_inspect(
    if json is Object({ "key": Array(arr), .. }) && arr.get(2) is Some(Null) {
      Some(())
    } else {
      None
    },
    content="Some(())",
  )
  debug_inspect(
    if json is Object({ "bool": True | False as t, .. }) {
      Some(t is True)
    } else {
      None
    },
    content="Some(false)",
  )
  debug_inspect(
    if json is Object({ "key": Array(arr), .. }) &&
      arr.get(1) is Some(True | False as b) {
      Some(b is True)
    } else {
      None
    },
    content="Some(true)",
  )
  debug_inspect(
    if json is Object({ "key": Array(arr), .. }) {
      Some(arr)
    } else {
      None
    },
    content=(
      #|Some(
      #|  [
      #|    Number(1),
      #|    True,
      #|    Null,
      #|    Array([]),
      #|    Object({ "key": String("value"), "value": Number(100) }),
      #|  ],
      #|)
    ),
  )
  debug_inspect(
    if json is Object({ "key": Array(arr), .. }) &&
      arr.get(3) is Some(Array(arr)) {
      Some(arr)
    } else {
      None
    },
    content="Some([])",
  )
  debug_inspect(
    if json is Object({ "key": Array(arr), .. }) &&
      arr.get(4) is Some(Object(obj)) {
      Some(obj.to_array())
    } else {
      None
    },
    content=(
      #|Some([("key", String("value")), ("value", Number(100))])
    ),
  )
  debug_inspect(
    if json is Object({ "obj": Object(obj), .. }) {
      Some(obj)
    } else {
      None
    },
    content="Some({})",
  )
}

///|
test "stringify" {
  let json : Json = {
    "key": [1.0, true, null, [], { "key": "value", "value": 100.0 }],
    "int": 12345,
    "double": 123.45,
    "null": null,
    "bool": false,
    "obj": Json::empty_object(),
  }
  inspect(
    json.stringify(),
    content=(
      #|{"key":[1,true,null,[],{"key":"value","value":100}],"int":12345,"double":123.45,"null":null,"bool":false,"obj":{}}
    ),
  )

  // not mut once we have `try except else` syntax
  // we do come across issues like ParseError not unified with String
  let newjson = @json.parse(json.stringify())
  match json {
    { "key": [_, _, _, _, { "value": Number(i, ..), .. }, ..], .. } =>
      inspect(i, content="100")
    _ => fail("Failed to match the JSON")
  }
  @debug.assert_eq(newjson, json)
}

///|
test "stringify with custom indents" {
  let json : Json = { "a": 1 }
  inspect(
    json.stringify(indent=5),
    content=(
      #|{
      #|     "a": 1
      #|}
    ),
  )
  inspect(
    json.stringify(indent=7),
    content=(
      #|{
      #|       "a": 1
      #|}
    ),
  )
}

///|
test "stringify with replacer" {
  let json : Json = { "a": 1.0, "b": 2.0, "c": 3.0, "d": 4.0 }

  // keep
  let replacer = @json.Replacer::keep(["a", "c", "e"])
  inspect(
    json.stringify(replacer~),
    content=(
      #|{"a":1,"c":3}
    ),
  )
  // exclude
  let replacer = @json.Replacer::exclude(["b", "d"])
  inspect(
    json.stringify(replacer~),
    content=(
      #|{"a":1,"c":3}
    ),
  )
  inspect(
    json.stringify(
      replacer=Replacer((idx, value) => {
        if idx is ("b" | "d") {
          None
        } else {
          Some(value)
        }
      }),
    ),
    content=(
      #|{"a":1,"c":3}
    ),
  )
}

///|
test "stringify with replace recursively" {
  let json : Json = {
    "a": 1.0,
    "b": { "a": 2.0, "b": 3.0 },
    "c": [{ "a": 4.0, "b": 5.0 }, { "a": 6.0, "b": 7.0 }],
  }
  // keep
  let replacer = @json.Replacer::keep(["a"])
  inspect(
    json.stringify(replacer~),
    content=(
      #|{"a":1}
    ),
  )
  // exclude
  let replacer = @json.Replacer::exclude(["b"])
  inspect(
    json.stringify(replacer~),
    content=(
      #|{"a":1,"c":[{"a":4},{"a":6}]}
    ),
  )
  inspect(
    json.stringify(
      replacer=Replacer((idx, value) => {
        match idx {
          "b" => None
          _ => Some(value)
        }
      }),
    ),
    content=(
      #|{"a":1,"c":[{"a":4},{"a":6}]}
    ),
  )
}

///|
let json : Json = {
  "\b": "\"hello\"",
  "\n": "\n\r\t\u{0C}",
  "\\": "/",
  "\u001F": "\u{0001}",
  "actual": "\u{0000}",
  "escape": "\u{0000}",
  "actual": "a,\"b\",c",
}

///|
test "stringify escape 1 " {
  inspect(
    json.stringify(),
    content=(
      #|{"\b":"\"hello\"","\n":"\n\r\t\f","\\":"/","\u001f":"\u0001","actual":"a,\"b\",c","escape":"\u0000"}
    ),
  )
}

///|
test "stringify escape 2" {
  inspect(
    json.stringify(escape_slash=true),
    content=(
      #|{"\b":"\"hello\"","\n":"\n\r\t\f","\\":"\/","\u001f":"\u0001","actual":"a,\"b\",c","escape":"\u0000"}
    ),
  )
}

///|
test "stringify escape 3" {
  inspect(
    json.stringify(escape_slash=false, indent=2),
    content=(
      #|{
      #|  "\b": "\"hello\"",
      #|  "\n": "\n\r\t\f",
      #|  "\\": "/",
      #|  "\u001f": "\u0001",
      #|  "actual": "a,\"b\",c",
      #|  "escape": "\u0000"
      #|}
    ),
  )
}

///|
test "stringify escape 4" {
  inspect(
    json.stringify(escape_slash=false),
    content=(
      #|{"\b":"\"hello\"","\n":"\n\r\t\f","\\":"/","\u001f":"\u0001","actual":"a,\"b\",c","escape":"\u0000"}
    ),
  )
}

///|
test "stringify escape round trip" {
  let newjson = @json.parse(json.stringify())
  @debug.assert_eq(newjson, json)
}

///|
test "string from and to json round trip" {
  let greeting =
    #|
    #|     (\(\
    #|     ( -.-)
    #|     o_(")(")
    #|     __  __     ____         __  ___                  ____  _ __
    #|    / / / /__  / / /___     /  |/  /___  ____  ____  / __ )(_) /_
    #|   / /_/ / _ \/ / / __ \   / /|_/ / __ \/ __ \/ __ \/ __  / / __/
    #|  / __  /  __/ / / /_/ /  / /  / / /_/ / /_/ / / / / /_/ / / /_
    #| /_/ /_/\___/_/_/\____/  /_/  /_/\____/\____/_/ /_/_____/_/\__/
    #|
  assert_eq(@json.from_json(Json(greeting)), greeting)
}

///|
test "escape" {
  let s = "http://example.com/"
  inspect(
    Json(s).stringify(escape_slash=true),
    content=(
      #|"http:\/\/example.com\/"
    ),
  )
  inspect(
    Json(s).stringify(),
    content=(
      #|"http://example.com/"
    ),
  )
}

///|
test "stringify number" {
  let nums : Array[Json] = [
    0.0,
    -0.0,
    1.0,
    12345,
    123.45,
    9223372036854775807,
    9223372036854775808,
    999999999999223372036854775808,
    Json(@double.min_value),
    Json(@double.max_value),
    Json(@double.not_a_number),
    Json(@double.infinity),
    Json(@double.neg_infinity),
  ]
  inspect(nums[0].stringify(), content="0")
  inspect(nums[1].stringify(), content="0")
  inspect(nums[2].stringify(), content="1")
  inspect(nums[3].stringify(), content="12345")
  inspect(nums[4].stringify(), content="123.45")
  inspect(nums[5].stringify(), content="9223372036854776000")
  inspect(nums[6].stringify(), content="9223372036854776000")
  inspect(nums[7].stringify(), content="9.999999999992234e+29")
  inspect(nums[8].stringify(), content="-1.7976931348623157e+308")
  inspect(nums[9].stringify(), content="1.7976931348623157e+308")
  inspect(
    nums[10].stringify(),
    content=(
      #|"NaN"
    ),
  )
  inspect(
    nums[11].stringify(),
    content=(
      #|"Infinity"
    ),
  )
  inspect(
    nums[12].stringify(),
    content=(
      #|"-Infinity"
    ),
  )
  let err : Array[String] = []
  for json in nums {
    let json = @json.parse(json.stringify()) catch {
      e => {
        err.push(e.to_string())
        continue
      }
    }
    match json {
      Number(_, repr~) as newjson =>
        if repr is Some(_) {
          assert_eq(newjson.stringify(), json.stringify())
        } else {
          @debug.assert_eq(newjson, json)
        }
      newjson => @debug.assert_eq(newjson, json)
    }
  }
  debug_inspect(err, content="[]")
}

///|
test "stringify non-finite number" {
  // A directly constructed `Number` can hold a value JSON has no syntax for.
  // It is written the way `Double::to_json` encodes one, so the output stays
  // valid JSON and `Double::from_json` reads it back.
  let nan = Json::number(@double.not_a_number)
  let inf = Json::number(@double.infinity)
  let neg_inf = Json::number(@double.neg_infinity)
  inspect(
    nan.stringify(),
    content=(
      #|"NaN"
    ),
  )
  inspect(
    inf.stringify(),
    content=(
      #|"Infinity"
    ),
  )
  inspect(
    neg_inf.stringify(),
    content=(
      #|"-Infinity"
    ),
  )
  inspect(
    Json([nan, inf, neg_inf]).stringify(),
    content=(
      #|["NaN","Infinity","-Infinity"]
    ),
  )
  let back : Double = @json.from_json(@json.parse(inf.stringify()))
  inspect(back == @double.infinity, content="true")
  let back : Double = @json.from_json(@json.parse(neg_inf.stringify()))
  inspect(back == @double.neg_infinity, content="true")
  let back : Double = @json.from_json(@json.parse(nan.stringify()))
  inspect(back.is_nan(), content="true")
  // `repr` still takes precedence over the double it accompanies.
  inspect(
    Json::number(@double.infinity, repr="1e999999999").stringify(),
    content="1e999999999",
  )
}

///|
test "stringify non-finite number with replacer and indent" {
  let json : Json = { "number": 0, "tail": [1, 2] }
  let mut calls = 0
  let replacer = @json.Replacer((key, value) => {
    calls += 1
    Some(if key == "number" { Json::number(@double.infinity) } else { value })
  })
  inspect(
    json.stringify(indent=2, replacer~),
    content=(
      #|{
      #|  "number": "Infinity",
      #|  "tail": [
      #|    1,
      #|    2
      #|  ]
      #|}
    ),
  )
  inspect(calls, content="2")
}

///|
test "stringify with indent" {
  let json : Json = {
    "key": [1.0, true, null, [], { "key": "value", "value": 100.0 }],
    "int": 12345,
    "double": 123.45,
    "null": null,
    "bool": false,
    "obj": Json::empty_object(),
  }
  inspect(
    json.stringify(indent=0),
    content=(
      #|{"key":[1,true,null,[],{"key":"value","value":100}],"int":12345,"double":123.45,"null":null,"bool":false,"obj":{}}
    ),
  )
  inspect(
    json.stringify(indent=1),
    content=(
      #|{
      #| "key": [
      #|  1,
      #|  true,
      #|  null,
      #|  [],
      #|  {
      #|   "key": "value",
      #|   "value": 100
      #|  }
      #| ],
      #| "int": 12345,
      #| "double": 123.45,
      #| "null": null,
      #| "bool": false,
      #| "obj": {}
      #|}
    ),
  )
  inspect(
    json.stringify(indent=2),
    content=(
      #|{
      #|  "key": [
      #|    1,
      #|    true,
      #|    null,
      #|    [],
      #|    {
      #|      "key": "value",
      #|      "value": 100
      #|    }
      #|  ],
      #|  "int": 12345,
      #|  "double": 123.45,
      #|  "null": null,
      #|  "bool": false,
      #|  "obj": {}
      #|}
    ),
  )
  inspect(
    json.stringify(indent=4),
    content=(
      #|{
      #|    "key": [
      #|        1,
      #|        true,
      #|        null,
      #|        [],
      #|        {
      #|            "key": "value",
      #|            "value": 100
      #|        }
      #|    ],
      #|    "int": 12345,
      #|    "double": 123.45,
      #|    "null": null,
      #|    "bool": false,
      #|    "obj": {}
      #|}
    ),
  )
}

///|
test "nested json" {
  let u : Int32 = 3
  let h = NestedJsonValue::{ w: 3, }
  let v : Json = {
    "nestedmap": {
      "key1": u, // auto to json
      "a": h,
      "key2": "value2",
      "key3": { "subkey1": u, "subkey2": h, "subkey3": [1, 2, 3] },
    },
  }
  @json.json_inspect(v, content={
    "nestedmap": {
      "key1": 3,
      "a": { "w": 3 },
      "key2": "value2",
      "key3": { "subkey1": 3, "subkey2": { "w": 3 }, "subkey3": [1, 2, 3] },
    },
  })
}

///|
test "call stack overflow" {
  let depth = 50000
  let json_string = StringBuilder()
  for _ in 0..<=depth {
    json_string.write_char('[')
  }
  for _ in 0..<=depth {
    json_string.write_char(']')
  }
  let _ = @json.parse(json_string.to_string())
  let depth = 1500
  let json_string = StringBuilder()
  for _ in 0..<=depth {
    json_string.write_char('[')
  }
  for _ in 0..<=depth {
    json_string.write_char(']')
  }
  let _ = @json.parse(json_string.to_string())
  let json_string = StringBuilder()
  for _ in 0..<=depth {
    json_string <+ "{\"k\":"
  }
  json_string <+ "42"
  for _ in 0..<=depth {
    json_string.write_char('}')
  }
  let _ = @json.parse(json_string.to_string())
}

///|
test "stringify deep nested array" {
  // Build a deeply nested JSON array like [[[[[]]]]] with depth = 6000
  let depth = 6000
  let j : Json = for _ in 1..<=depth; j = ([] : Json) {
    continue [j]
  } nobreak {
    j
  }
  let s = j.stringify()
  let expected = depth * 2 + 2 // each [ and ] plus the outermost []
  assert_eq(s.length(), expected)
}

///|
test "stringify deep nested object" {
  // Build a deeply nested object like {"a":{"a":{ ... {"a":null}}}} with depth = 6000
  let depth = 6000
  let j : Json = for _ in 1..<=depth; j = (null : Json) {
    continue { "a": j }
  } nobreak {
    j
  }
  let s = j.stringify()
  let expected = depth * 6 + 4 // each {"a": } plus the outermost null
  assert_eq(s.length(), expected)
}

///|
test "transformer" {
  // custom function
  let json : Json = { "a": 1.0, "b": { "c": 2.0, "d": [3.0, 4.0] } }
  let newjson = json.transform(
    Replacer((_, value) => {
      match value {
        Number(n, ..) => Some(Json::number(n * 10))
        other => Some(other)
      }
    }),
  )
  @json.json_inspect(newjson, content={ "a": 10, "b": { "c": 20, "d": [3, 4] } })

  // keep
  let newjson2 = json.transform(@json.Replacer::keep(["a", "b", "c"]))
  @json.json_inspect(newjson2, content={ "a": 1, "b": { "c": 2 } })

  // exclude
  let newjson3 = json.transform(@json.Replacer::exclude(["a", "d"]))
  @json.json_inspect(newjson3, content={ "b": { "c": 2 } })
}

///|
test "transformer with array" {
  let json : Json = [1.0, { "a": 2.0 }, [3.0, 4.0]]
  let newjson = json.transform(
    Replacer((_, value) => {
      match value {
        Number(n, ..) => Some(Json::number(n + 1))
        other => Some(other)
      }
    }),
  )
  @json.json_inspect(newjson, content=[1, { "a": 3 }, [3, 4]])

  // keep
  let newjson2 = json.transform(@json.Replacer::keep(["a"]))
  @json.json_inspect(newjson2, content=[1, { "a": 2 }, [3, 4]])

  // exclude
  let newjson3 = json.transform(@json.Replacer::exclude(["a"]))
  @json.json_inspect(newjson3, content=[1, Json::empty_object(), [3, 4]])
  let newjson4 : Json = [{ "a": [{ "b": [{ "c": [{ "d": 1 }] }] }] }]
  @json.json_inspect(newjson4.transform(@json.Replacer::exclude(["d"])), content=[
    { "a": [{ "b": [{ "c": [Json::empty_object()] }] }] },
  ])
}

///|
// Kept for testing purposes: the `FromJson` bound is unused in the body (hence
// the suppression), but it is asserted at the call site in the test below —
// `test_json_export(42)` type-checks only because `Int` implements `FromJson`.
// Do not remove the bound or the suppression: that would silently weaken the
// test into a plain identity check.
#warnings("-unused_trait_bound")
fn[A : @json.FromJson] test_json_export(x : A) -> A {
  x
}

///|
test {
  let _ : Int32 = test_json_export(42)
}

///|
test "json_inspect reports locations when the check fails" {
  let msg = try @json.json_inspect(42, content=41) catch {
    InspectError(msg) => msg
  } noraise {
    _ => "no error"
  }
  inspect(msg.has_prefix("@EXPECT_FAILED {\"loc\": "), content="true")
  inspect(msg.contains("\"args_loc\": "), content="true")
  inspect(msg.contains("json_test.mbt"), content="true")
  inspect(msg.contains("\"mode\": \"json\""), content="true")
  inspect(
    msg.contains("\"expect\": \"41\", \"actual\": \"42\""),
    content="true",
  )
}

///|
test "transform deep nested array and object" {
  let depth = 10000
  let deep_arr : Json = for _ in 1..<=depth; j = ({ "x": 1, "drop": 2 } : Json) {
    continue [j]
  } nobreak {
    j
  }
  let transformed_arr = deep_arr.transform(
    Replacer((k, v) => {
      if k == "drop" {
        None
      } else if v is Number(n, ..) {
        Some(Json::number(n + 10))
      } else {
        Some(v)
      }
    }),
  )
  let leaf_arr = for _ in 1..<=depth; cur = transformed_arr {
    guard cur is Array([inner]) else { fail("expected single-element array") }
    continue inner
  } nobreak {
    cur
  }
  @json.json_inspect(leaf_arr, content={ "x": 11 })

  let deep_obj : Json = for _ in 1..<=depth; j = ({ "x": 1, "drop": 2 } : Json) {
    continue { "a": j, "drop": 99 }
  } nobreak {
    j
  }
  let transformed_obj = deep_obj.transform(
    Replacer((k, v) => {
      if k == "drop" {
        None
      } else if v is Number(n, ..) {
        Some(Json::number(n + 10))
      } else {
        Some(v)
      }
    }),
  )
  let leaf_obj = for _ in 1..<=depth; cur = transformed_obj {
    guard cur is Object(m) && m.length() == 1 && m.get("a") is Some(inner) else {
      fail("expected single-key object")
    }
    continue inner
  } nobreak {
    cur
  }
  @json.json_inspect(leaf_obj, content={ "x": 11 })

  // Deep alternating object / array nesting
  let deep_mixed : Json = for i in 1..<=depth; j = ({ "leaf": 1 } : Json) {
    if i % 2 == 0 {
      continue { "k": j, "skip": { "never": 1 } }
    } else {
      continue [j]
    }
  } nobreak {
    j
  }
  let transformed_mixed = deep_mixed.transform(
    Replacer((k, v) => {
      if k == "skip" {
        None
      } else if v is Number(n, ..) {
        Some(Json::number(n + 1))
      } else {
        Some(v)
      }
    }),
  )
  let leaf_mixed = for step in 0..<depth; cur = transformed_mixed {
    let i = depth - step
    if i % 2 == 0 {
      guard cur is Object(m) && m.length() == 1 && m.get("k") is Some(inner) else {
        fail("expected single-key object")
      }
      continue inner
    } else {
      guard cur is Array([inner]) else { fail("expected single-element array") }
      continue inner
    }
  } nobreak {
    cur
  }
  @json.json_inspect(leaf_mixed, content={ "leaf": 2 })
}

///|
test "transform preserves depth-first replacer order and fresh containers" {
  let visited : Array[String] = []
  let input : Json = {
    "a": { "a1": 1 },
    "skip": { "never": 2 },
    "b": [1, { "b1": 3 }],
    "c": 4,
  }
  let out = input.transform(
    Replacer((k, v) => {
      visited.push(k)
      match k {
        "skip" => None
        "c" => Some({ "nested": 10 })
        "nested" =>
          match v {
            Number(n, ..) => Some(Json::number(n * 2))
            _ => Some(v)
          }
        _ => Some(v)
      }
    }),
  )
  debug_inspect(
    visited,
    content="[\"a\", \"a1\", \"skip\", \"b\", \"b1\", \"c\", \"nested\"]",
  )
  @json.json_inspect(out, content={
    "a": { "a1": 1 },
    "b": [1, { "b1": 3 }],
    "c": { "nested": 20 },
  })

  // Empty containers must return fresh values rather than aliasing input
  let empty_arr_in : Array[Json] = []
  let empty_arr_json = Json::array(empty_arr_in)
  let empty_arr_out = empty_arr_json.transform(Replacer((_, v) => Some(v)))
  empty_arr_in.push(1)
  @json.json_inspect(empty_arr_out, content=[])

  let empty_obj_in : Map[String, Json] = Map([])
  let empty_obj_json = Json::object(empty_obj_in)
  let empty_obj_out = empty_obj_json.transform(Replacer((_, v) => Some(v)))
  empty_obj_in["x"] = 1
  @json.json_inspect(empty_obj_out, content=Json::empty_object())
}
