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
test "write_iter with trailing" {
  let builder = StringBuilder()
  let logger : &Logger = builder
  let arr : Array[Int32] = [1, 2]
  logger.write_iter(arr.iter(), prefix="[", suffix="]", sep=",", trailing=true)
  inspect(builder.to_string(), content="[1,2,]")
}

///|
#derive(Hash, Eq, Debug)
priv struct Data {
  x : Array[Int32]
  y : FixedArray[Int32]
}

///|
test "hash_data" {
  let data = Data::{ x: [1, 2, 3], y: [4, 5, 6], }
  let map = Map([])
  map[data] = 1
  debug_inspect(
    map,
    content=(
      #|{ { x: [1, 2, 3], y: <FixedArray: [4, 5, 6]> }: 1 }
    ),
  )
}

///|
struct TestLogger {
  mut output : String
}

///|
#derive(Eq)
priv struct Pair {
  left : Int32
  right : Int32
}

///|
struct Wrapper {
  value : Int32
}

///|
impl Eq for Wrapper with fn equal(self, other) {
  self.value == other.value
}

///|
impl Logger for TestLogger with fn write_view(self, value) {
  self.output += value.to_owned()
}

///|
test "Eq helpers" {
  inspect(Eq::not_equal(1, 2), content="true")
  inspect(Eq::equal(3, 3), content="true")
  let a : Pair = { left: 1, right: 2, }
  let b : Pair = { left: 1, right: 3, }
  inspect(Eq::not_equal(a, b), content="true")
}

///|
test "Eq::equal on custom impl" {
  let a = Wrapper::{ value: 1, }
  let b = Wrapper::{ value: 2, }
  inspect(Eq::equal(a, b), content="false")
}

///|
test "Logger defaults" {
  let logger = TestLogger::{ output: "", }
  Logger::write_string(logger, "hi")
  Logger::write_char(logger, '!')
  inspect(logger.output, content="hi!")
}

///|
test "Logger::write_substring valid ranges" {
  let sb = StringBuilder()
  sb.write_substring("hello", 1, 3)
  sb.write_substring("hello", 0, 0)
  sb.write_substring("hello", 5, 0)
  sb.write_substring("ab😀cd", 2, 2)
  inspect(sb.to_string(), content="ell😀")
  let logger = TestLogger::{ output: "", }
  let sink : &Logger = logger
  sink.write_substring("xxab😀cdyy", 2, 6)
  inspect(logger.output, content="ab😀cd")
}

///|
test "panic Logger::write_substring rejects negative start and MIN_VALUE len overflow" {
  let sb = StringBuilder()
  sb.write_substring("hello", -2, -2147483648)
}

///|
test "panic Logger::write_substring rejects positive len overflow" {
  let sb = StringBuilder()
  sb.write_substring("hello", 1, 2147483647)
}

///|
test "panic Logger::write_substring rejects start past length" {
  let sb = StringBuilder()
  sb.write_substring("hello", 2147483647, 1)
}

///|
test "panic Logger::write_substring rejects negative start" {
  let sb = StringBuilder()
  sb.write_substring("hello", -1, 3)
}

///|
test "panic Logger::write_substring rejects negative len" {
  let sb = StringBuilder()
  sb.write_substring("hello", 0, -1)
}

///|
test "panic Logger::write_substring rejects range past end" {
  let sb = StringBuilder()
  sb.write_substring("hello", 0, 6)
}

///|
test "panic Logger::write_substring rejects end split surrogate pair" {
  let sb = StringBuilder()
  sb.write_substring("ab😀cd", 0, 3)
}

///|
test "panic Logger::write_substring rejects start inside surrogate pair" {
  let sb = StringBuilder()
  sb.write_substring("ab😀cd", 3, 3)
}

///|
test "StringView replace_all and case conversions preserve view slices" {
  let v = "zzab😀cdab😀yy"[2:12]
  inspect(v.replace_all(old="ab", new="XY"), content="XY😀cdXY😀")
  inspect(v.replace_all(old="cd", new="!"), content="ab😀!ab😀")
  inspect("zzab😀CDab"[:10][2:].to_lower(), content="ab😀cdab")
  inspect("zzab😀CDab"[:10][2:].to_upper(), content="AB😀CDAB")
}
