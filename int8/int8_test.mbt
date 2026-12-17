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
  inspect(Int8(-1).to_byte(), content="255")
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
  inspect(@int8.min_value.min(@int8.max_value), content="-128")
  inspect(@int8.min_value.max(@int8.max_value), content="127")
  inspect(@int8.min_value.clamp(min=Int8(-100), max=Int8(100)), content="-100")
}

///|
test "all signed byte representations round-trip" {
  for i in -128..<=127 {
    let x = Int8::from_int(i)
    assert_eq(x.to_int(), i)
    assert_eq(Int8::from_byte(x.to_byte()), x)
    assert_eq(Int8::from_uint64(x.to_uint64()), x)
    assert_eq(Int8::from_uint(x.to_uint()), x)
    assert_eq(x.clz(), (i & 255).clz() - 24)
    assert_eq(x.ctz(), (i | 256).ctz())
    assert_eq(x.popcnt(), (i & 255).popcnt())
    assert_eq((x << 8).to_int(), i)
    assert_eq((x >> 7).to_int(), i >> 7)
  }
}

///|
test "Int8 abs, saturation and truncation" {
  inspect(@int8.min_value.abs(), content="-128")
  inspect(Int8::from_double(-1.9), content="-1")
  inspect(Int8::from_double(128.0), content="127")
  inspect(Int8::from_double(-1.0 / 0.0), content="-128")
  inspect(Int8::from_double(0.0 / 0.0), content="0")
  inspect(Int8(-127).to_string(radix=16), content="-7f")
}

///|
test "panic Int8 division overflow" {
  ignore(@int8.min_value / Int8(-1))
}

///|
test "panic Int8 remainder overflow" {
  ignore(@int8.min_value % Int8(-1))
}

///|
#cfg(builtin_integers="true")
test "Int8 literal and constant bounds" {
  let max : Int8 = 127
  assert_eq(max, @int8.MAX_VALUE)
  assert_eq(max + 1, @int8.MIN_VALUE)
}

///|
#cfg(not(builtin_integers="true"))
test "panic Int8 constructor rejects out-of-range values" {
  ignore(Int8(128))
}
