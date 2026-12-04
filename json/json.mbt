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
/// Try to get this element as a Null
#deprecated("Suggestion: `if json is Null { Some(()) } else { None }`")
pub fn Json::as_null(self : Json) -> Unit? {
  guard self is Null else { return None }
  Some(())
}

///|
/// Try to get this element as a Boolean
#deprecated("Suggestion: `if json is True { Some(true) } else if json is False { Some(false) } else { None }`")
pub fn Json::as_bool(self : Json) -> Bool? {
  match self {
    True => Some(true)
    False => Some(false)
    _ => None
  }
}

///|
/// Try to get this element as a Number
#deprecated("Suggestion: `if json is Number(n) { Some(n) } else { None }`")
pub fn Json::as_number(self : Json) -> Double? {
  guard self is Number(n, ..) else { return None }
  Some(n)
}

///|
/// Try to get this element as a String
#deprecated("Suggestion: `if json is String(s) { Some(s) } else { None }`")
pub fn Json::as_string(self : Json) -> String? {
  guard self is String(s) else { return None }
  Some(s)
}

///|
/// Try to get this element as an Array
#deprecated("Suggestion: `if json is Array(array) { Some(array) } else { None }`")
pub fn Json::as_array(self : Json) -> Array[Json]? {
  guard self is Array(arr) else { return None }
  Some(arr)
}

///|
/// Try to get this element as a Json Array and get the element at the `index` as a Json Value
#deprecated("Suggestion: `if json is Array(array) { array.get(index) } else { None }`")
pub fn Json::item(self : Json, index : Int32) -> Json? {
  if self is Array(arr) {
    arr.get(index)
  } else {
    None
  }
}

///|
/// Try to get this element as an Object
#deprecated
pub fn Json::as_object(self : Json) -> Map[String, Json]? {
  guard self is Object(obj) else { return None }
  Some(obj)
}

///|
/// Try to get this element as a Json Object and get the element with the `key` as a Json Value
#deprecated("Suggestion: `if json is Object(obj) { obj.get(key) } else { None }`")
pub fn Json::value(self : Json, key : String) -> Json? {
  if self is Object(obj) {
    obj.get(key)
  } else {
    None
  }
}

///|
#inline
fn write_indent(
  buf : StringBuilder,
  cache : Array[String],
  level : Int32,
  indent : Int32,
) -> Unit {
  // Each level is the previous one plus a single indentation unit. Building a
  // level is still O(indent * level) — concatenation copies `last` — but it
  // replaces a fresh `repeat(indent * level)` with a `repeat(indent)`, roughly
  // halving the bytes written per level. It also never computes the product
  // `indent * level`, which overflows `Int` to a negative value for a large
  // `indent` and is then rejected by `String::repeat`.
  //
  // The unit is built here rather than once per `stringify` call so that a
  // document emitting no indentation at all never allocates it: callers reach
  // this only when `indent > 0`, so `repeat` never sees a negative count.
  while cache.length() <= level {
    match cache {
      [.., last] => cache.push(last + " ".repeat(indent))
      [] => cache.push("\n")
    }
  }
  buf.write_string(cache[level])
}

///|
fn is_json_number(text : StringView) -> Bool {
  let len = text.length()
  let mut i = 0
  if i < len && text.get_char(i) is Some('-') {
    i += 1
  }
  if i >= len {
    return false
  }
  match text.get_char(i) {
    Some('0') => i += 1
    Some('1'..<='9') => {
      i += 1
      while i < len {
        match text.get_char(i) {
          Some('0'..<='9') => i += 1
          _ => break
        }
      }
    }
    _ => return false
  }
  if i < len && text.get_char(i) is Some('.') {
    i += 1
    let start = i
    while i < len {
      match text.get_char(i) {
        Some('0'..<='9') => i += 1
        _ => break
      }
    }
    if i == start {
      return false
    }
  }
  if i < len {
    match text.get_char(i) {
      Some(c) if c == 'e' || c == 'E' => {
        i += 1
        if i < len {
          match text.get_char(i) {
            Some('+' | '-') => i += 1
            _ => ()
          }
        }
        let start = i
        while i < len {
          match text.get_char(i) {
            Some('0'..<='9') => i += 1
            _ => break
          }
        }
        if i == start {
          return false
        }
      }
      _ => ()
    }
  }
  i == len
}

///|
/// Internal stack frame used by iterative stringify to avoid recursion
priv enum WriteFrame {
  Array(Array[Json], mut i~ : Int32) // (arr, index)
  Object(Iter[(String, Json)], mut first~ : Bool) // (kvs, first)
}

///|
/// A Replacer provides a way to filter and transform JSON object properties during stringification.
/// 
/// Replacers contain a function that takes a property key and value, and returns:
/// - `Some(value)` to include the property in the output (possibly transformed)
/// - `None` to exclude the property from the output
/// 
/// Only applies to object properties, not array elements.
struct Replacer {
  f : (String, Json) -> Json?
}

///|
/// Create a new Replacer with a custom function.
///
/// The function receives `(key, value)` pairs and should return:
/// - `Some(transformed_value)` to include the property
/// - `None` to exclude the property
///
/// ## Example
///
/// ```mbt check
/// test {
///   // Transform numbers and exclude sensitive fields
///   ignore(
///     @json.Replacer((key, value) => {
///       match key {
///         "password" | "secret" => None // exclude sensitive fields
///         _ =>
///           match value {
///             Number(n, ..) => Some(Json::number(n * 2.0)) // double all numbers
///             _ => Some(value) // keep other values as-is
///           }
///       }
///     }),
///   )
/// }
/// ```
#alias(new, deprecated="Use `Replacer()` instead")
pub fn Replacer::Replacer(f : (String, Json) -> Json?) -> Replacer {
  { f, }
}

///|
/// Create a Replacer that only keeps the specified property keys.
/// All other properties will be excluded from the output.
/// 
/// ## Example
/// 
/// ```mbt check
/// test {
///   let replacer = @json.Replacer::keep(["name", "age", "email"])
///   let json : Json = {
///     "name": "Alice",
///     "age": 30.0,
///     "email": "alice@example.com",
///     "password": "secret",
///   }
///   ignore(json.stringify(replacer~)) // {"name":"Alice","age":30,"email":"alice@example.com"}
/// }
/// ```
pub fn Replacer::keep(array : ArrayView[StringView]) -> Replacer {
  { f: (idx, value) => if array.contains(idx) { Some(value) } else { None }, }
}

///|
/// Create a Replacer that excludes the specified property keys.
/// All other properties will be included in the output.
///
/// ## Example
///
/// ```mbt check
/// test {
///   let replacer = @json.Replacer::exclude(["password", "secret", "private"])
///   let json : Json = {
///     "name": "Alice",
///     "age": 30.0,
///     "password": "secret",
///     "email": "alice@example.com",
///   }
///   ignore(json.stringify(replacer~)) // {"name":"Alice","age":30,"email":"alice@example.com"}
/// }
/// ```
pub fn Replacer::exclude(array : ArrayView[StringView]) -> Replacer {
  { f: (idx, value) => if array.contains(idx) { None } else { Some(value) }, }
}

///|
/// Convert this Json value to a String
/// - `escape_slash`: Whether to escape '/' as '\/' (default: false)
/// - `indent`: Number of spaces to indent nested structures (default: 0 = non-indented)
/// - `replacer`: An optional Replacer function to transform or filter values during stringification
/// 
/// ## Replacer
/// 
/// The replacer parameter allows you to control which object properties are included in the output
/// and optionally transform values during stringification. Only applies to object properties, not array elements.
/// 
/// ### Creating Replacers
/// 
/// 1. **Replacer(f)** - Create a custom replacer with a function `(String, Json) -> Json?`:
///    - Return `Some(value)` to include the property (possibly transformed)
///    - Return `None` to exclude the property
/// 
/// 2. **Replacer::keep(keys)** - Include only the specified property keys
/// 
/// 3. **Replacer::exclude(keys)** - Exclude the specified property keys
/// 
/// ### Examples
/// 
/// ```mbt check
/// test {
///   let json : Json = { "a": 1.0, "b": 2.0, "c": 3.0, "password": "secret" }
///
///   // Keep only specific keys
///   let keep_replacer = @json.Replacer::keep(["a", "c"])
///   ignore(json.stringify(replacer=keep_replacer)) // {"a":1,"c":3}
///
///   // Exclude sensitive keys
///   let exclude_replacer = @json.Replacer::exclude(["password"])
///   ignore(json.stringify(replacer=exclude_replacer)) // {"a":1,"b":2,"c":3}
///
///   // Custom transformation
///   let transform_replacer = @json.Replacer((_key, value) => {
///     match value {
///       Number(n, ..) => Some(Json::number(n * 10.0)) // multiply numbers by 10
///       _ => Some(value) // keep other values unchanged
///     }
///   })
///   ignore(json.stringify(replacer=transform_replacer)) // {"a":10,"b":20,"c":30,"password":"secret"}
///
///   // Filter and transform
///   let filter_replacer = @json.Replacer((key, value) => {
///     match key {
///       "password" => None // exclude password
///       _ =>
///         match value {
///           Number(n, ..) => Some(Json::number(n + 100.0)) // add 100 to numbers
///           _ => Some(value)
///         }
///     }
///   })
///   ignore(json.stringify(replacer=filter_replacer)) // {"a":101,"b":102,"c":103}
/// }
/// ```
/// 
/// ### Nested Objects
/// 
/// Replacers work recursively on nested objects:
/// 
/// ```mbt check
/// test {
///   let nested : Json = {
///     "user": { "name": "Alice", "password": "secret" },
///     "id": 123.0,
///   }
///   let safe_replacer = @json.Replacer::exclude(["password"])
///   ignore(nested.stringify(replacer=safe_replacer)) // {"user":{"name":"Alice"},"id":123}
/// }
/// ```
pub fn Json::stringify(
  self : Json,
  escape_slash~ : Bool = false,
  indent~ : Int32 = 0,
  replacer? : Replacer,
) -> String {
  let buf = StringBuilder(capacity=0)
  let indent_cache : Array[String] = []

  // Explicit stack to replace recursive calls
  let stack : Array[WriteFrame] = []
  let mut depth = 0
  for x = Some(self) {
    match x {
      Some(value) => {
        match value {
          Object(members) =>
            if members.is_empty() {
              buf <+ "{}"
            } else {
              depth += 1
              buf.write_char('{')
              // The line break before the first member is written with that
              // member: the replacer may drop every member, and then the
              // object must close as `{}`.
              // After child value printed, we resume from this frame
              stack.push(Object(members.iter(), first=true))
            }
          Array(arr) =>
            if arr.is_empty() {
              buf <+ "[]"
            } else {
              depth += 1
              buf.write_char('[')
              if indent > 0 {
                write_indent(buf, indent_cache, depth, indent)
              }
              stack.push(Array(arr, i=0))
            }
          String(s) => {
            buf.write_char('\"')
            write_escaped(buf, s, escape_slash~)
            buf.write_char('\"')
          }
          Number(n, repr~) =>
            match repr {
              Some(r) if is_json_number(r) => buf.write_string(r)
              _ =>
                if !n.is_finite() {
                  // Reuse Double's ToJson encoding and the string branch above.
                  continue Some(Json(n))
                } else {
                  buf.write_object(n)
                }
            }
          True => buf <+ "true"
          False => buf <+ "false"
          Null => buf <+ "null"
        }
        continue None
      }
      None =>
        // No current node to write; try to resume a pending container
        match stack {
          [] => break
          [.., Array(arr, i~) as frame] =>
            if i < arr.length() {
              let element = arr[i]
              frame.i = i + 1
              if i > 0 {
                buf.write_char(',')
                if indent > 0 {
                  write_indent(buf, indent_cache, depth, indent)
                }
              }
              continue Some(element)
            } else {
              depth -= 1
              ignore(stack.pop())
              if indent > 0 {
                write_indent(buf, indent_cache, depth, indent)
              }
              buf.write_char(']')
              continue None
            }
          [.., Object(iterator, first~) as frame] =>
            match iterator.next() {
              Some((k, v)) => {
                let mut v2 = v
                if replacer is Some(replacer) {
                  if (replacer.f)(k, v) is Some(v) {
                    v2 = v
                  } else {
                    continue None
                  }
                }
                if !first {
                  buf.write_char(',')
                }
                if indent > 0 {
                  write_indent(buf, indent_cache, depth, indent)
                }
                buf.write_char('\"')
                write_escaped(buf, k, escape_slash~)
                buf <+ "\":"
                if indent > 0 {
                  buf.write_char(' ')
                }
                frame.first = false
                continue Some(v2)
              }
              None => {
                depth -= 1
                ignore(stack.pop())
                if indent > 0 && !first {
                  write_indent(buf, indent_cache, depth, indent)
                }
                buf.write_char('}')
                continue None
              }
            }
        }
    }
  }
  buf.to_string()
}

///|
#inline
fn first_escape_scalar(
  str : String,
  escape_slash : Bool,
  start : Int32,
  end : Int32,
) -> Int32 {
  for i in start..<end {
    if needs_escape_unit(str.unsafe_get(i), escape_slash) {
      return i
    }
  }
  end
}

///|
/// Whether the UTF-16 code unit `code` must be escaped in a JSON string:
/// `"`, `\`, control characters, and `/` when `escape_slash` is set.
#inline
fn needs_escape_unit(code : UInt16, escape_slash : Bool) -> Bool {
  code == '"' || code == '\\' || code < ' ' || (escape_slash && code == '/')
}

///|
#cfg(not(any(target="native", target="wasm")))
#warnings("-unused_value")
fn suppress_unused_v128_import_on_scalar_targets() -> Unit {
  ignore(@simd.i16x8_splat(0))
}

///|
#cfg(not(any(target="native", target="wasm")))
fn first_escape(str : String, escape_slash : Bool) -> Int32 {
  first_escape_scalar(str, escape_slash, 0, str.length())
}

///|
// Return the first escapable code unit, or the string length when there is none.
// Scan eight UTF-16 code units at a time on linear-memory backends, then scan
// the remaining tail one code unit at a time.
#cfg(any(target="native", target="wasm"))
fn first_escape(str : String, escape_slash : Bool) -> Int32 {
  let len = str.length()
  guard len >= 8 else { return first_escape_scalar(str, escape_slash, 0, len) }
  let control_limit = @simd.i16x8_splat(' ')
  let quote = @simd.i16x8_splat('"')
  let backslash = @simd.i16x8_splat('\\')
  let slash = @simd.i16x8_splat('/')
  let tail_start = for pos = 0; pos + 8 <= len; {
    let block = @simd.v128_load_i16x8(str, pos)
    let escaped = @simd.v128_or_(
      @simd.i16x8_lt_u(block, control_limit),
      @simd.v128_or_(
        @simd.i16x8_eq(block, quote),
        @simd.i16x8_eq(block, backslash),
      ),
    )
    let escaped = if escape_slash {
      @simd.v128_or_(escaped, @simd.i16x8_eq(block, slash))
    } else {
      escaped
    }
    if @simd.v128_any_true(escaped) {
      return pos + @simd.i16x8_bitmask(escaped).ctz()
    }
    continue pos + 8
  } nobreak {
    pos
  }
  first_escape_scalar(str, escape_slash, tail_start, len)
}

///|
fn write_escaped(
  buf : StringBuilder,
  str : String,
  escape_slash~ : Bool,
) -> Unit {
  let first = first_escape(str, escape_slash)
  if first == str.length() {
    buf.write_string(str)
    return
  }
  // Copy each run of code units that need no escaping with one
  // `write_view`, and write the escapes in between. Escaped code units are
  // ASCII, so every run boundary sits next to an ASCII unit and never inside
  // a surrogate pair of a (valid UTF-16) string.
  let mut run_start = 0
  for i in first..<str.length() {
    let code = str.unsafe_get(i)
    if needs_escape_unit(code, escape_slash) {
      buf.write_view(str.exact_view(start=run_start, end=i))
      write_escape(buf, code)
      run_start = i + 1
    }
  }
  buf.write_view(str.exact_view(start=run_start))
}

///|
/// Writes the JSON escape sequence for `code`, a code unit for which
/// `needs_escape_unit` holds.
fn write_escape(buf : StringBuilder, code : UInt16) -> Unit {
  match code {
    '"' => buf <+ "\\\""
    '\\' => buf <+ "\\\\"
    '/' => buf <+ "\\/"
    '\n' => buf <+ "\\n"
    '\r' => buf <+ "\\r"
    '\b' => buf <+ "\\b"
    '\t' => buf <+ "\\t"
    0x0C => buf <+ "\\f"
    _ => buf <+ "\\u00\{code.to_byte().to_hex()}"
  }
}

///|
/// Transform a JSON value by applying a replacer recursively to all object properties.
/// 
/// Unlike `stringify(replacer~)` which only affects the string output, `transform()` 
/// returns a new JSON value with properties filtered and transformed according to the replacer.
/// 
/// This is useful when you want to create a modified JSON structure that can be further 
/// processed, rather than just converting to a string.
/// 
/// ## Example
/// 
/// ```mbt check
/// test {
///   let json : Json = {
///     "user": { "name": "Alice", "password": "secret", "age": 30.0 },
///     "id": 123.0,
///   }
///
///   // Remove sensitive data and double numeric values  
///   ignore(
///     json.transform(
///       Replacer((key, value) => {
///         match key {
///           "password" => None // exclude password fields
///           _ =>
///             match value {
///               Number(n, ..) => Some(Json::number(n * 2.0)) // double numbers
///               _ => Some(value) // keep other values
///             }
///         }
///       }),
///     ),
///   )
///   // Result: { "user": { "name": "Alice", "age": 60 }, "id": 246 }
/// }
/// ```
/// 
/// ## Behavior
/// 
/// - Recursively applies the replacer to all nested objects
/// - Arrays are rebuilt element by element, so objects nested inside an array are
///   transformed as well (the replacer itself is only applied to object members)
/// - All other values (strings, numbers, booleans, null) are returned unchanged
/// - The original JSON value is not modified; a new value is returned
pub fn Json::transform(self : Self, replacer : Replacer) -> Json {
  match self {
    Object(members) =>
      members
      .iter()
      .filter_map(pair => {
        let (k, v) = pair
        if (replacer.f)(k, v) is Some(v2) {
          Some((k, v2.transform(replacer)))
        } else {
          None
        }
      })
      |> Map::from_iter()
      |> Object
    Array(members) => Array(members.map(m => m.transform(replacer)))
    value => value
  }
}

///|
/// Inspect JSON value with snapshot-friendly formatting.
#callsite(autofill(args_loc, loc))
pub fn json_inspect(
  obj : &ToJson,
  content? : Json,
  loc~ : SourceLoc,
  args_loc~ : ArgsLoc,
) -> Unit raise InspectError {
  let actual = obj.to_json().stringify(escape_slash=false)
  let want = match content {
    Some(x) | (None with x = Json("")) => x.stringify(escape_slash=false)
  }
  if actual != want {
    // Only a failing check needs the locations; formatting them is most of
    // the cost of a passing call.
    let loc = loc.to_json_string()
    let args_loc = args_loc.to_json()
    raise InspectError(
      (
        $|@EXPECT_FAILED {"loc": \{loc}, "args_loc": \{args_loc}, "expect": \{want.escape()}, "actual": \{actual.escape()}, "mode": "json"}
      ),
    )
  }
}
