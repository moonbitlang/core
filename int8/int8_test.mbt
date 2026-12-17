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
test "Int8 conversions" {
  inspect(Int8::from_int(0), content="0")
  inspect(Int8::from_int(127), content="127")
  inspect(Int8::from_int(-128), content="-128")
  inspect(Int8::from_int(128), content="-128")
  inspect(Int8::from_int(255), content="-1")
  inspect(Int8::to_int(Int8(-1)), content="-1")
  inspect(Int8::from_byte(b'\xFF'), content="-1")
  inspect(Int8(-1).to_byte(), content="b'\\xFF'")
  inspect(Int8::from_int64(128L), content="-128")
  inspect(Int8(-1).to_int64(), content="-1")
  inspect(Int8(-1).to_uint(), content="4294967295")
  inspect(Int8(-1).to_uint64(), content="18446744073709551615")
  inspect(Int8(-128).to_double(), content="-128")
}

///|
test "Int8 arithmetic" {
  inspect(Int8(100) + Int8(100), content="-56")
  inspect(Int8(-128) - Int8(1), content="127")
  inspect(Int8(-128) * Int8(-1), content="-128")
  inspect(Int8(127) / Int8(2), content="63")
  inspect(Int8(-128) % Int8(7), content="-2")
  inspect(-Int8(-128), content="-128")
}

///|
test "Int8 bitwise and shifts" {
  inspect(Int8(1) << 7, content="-128")
  inspect(Int8(1) << 8, content="1")
  inspect(Int8(-128) >> 8, content="-128")
  inspect(Int8(-1) & Int8(0x0F), content="15")
  inspect(Int8(1) | Int8(2), content="3")
  inspect(Int8(3) ^ Int8(1), content="2")
  inspect(Int8(0).lnot(), content="-1")
  inspect(Int8(1).clz(), content="7")
  inspect(Int8(8).ctz(), content="3")
  inspect(Int8(-1).popcnt(), content="8")
}

///|
test "Int8 comparison, hash and show" {
  inspect(Int8(-1) < Int8(1), content="true")
  inspect(Int8(-1).compare(Int8(-1)), content="0")
  inspect(Int8(-1).to_string(), content="-1")
  inspect(Int8(-1) == Int8(-1), content="true")
  inspect(Int8::MIN_VALUE.min(Int8::MAX_VALUE), content="-128")
  inspect(Int8::MIN_VALUE.max(Int8::MAX_VALUE), content="127")
  ignore(Int8::MIN_VALUE.clamp(min=Int8(-100), max=Int8(100)))
}
