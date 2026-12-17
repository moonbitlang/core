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
test "Int128 conversions" {
  inspect(Int128::from_int(42), content="42")
  inspect(Int128::from_int(-42), content="-42")
  inspect(Int128::from_byte(b'\xFF'), content="255")
  inspect(Int128::from_int64(-1L), content="-1")
  inspect(Int128(-1).to_int64(), content="-1")
  inspect(@int128.max_value.to_double() > 1.0e38, content="true")
  inspect(Int128::from_double(1000.5).to_int(), content="1000")
}

///|
test "Int128 arithmetic and bitwise" {
  let a = Int128(170141183460469231731687303715884105727)
  inspect(a + Int128(1), content="-170141183460469231731687303715884105728")
  inspect(Int128(-1) >> 1, content="-1")
  inspect(Int128(1) << 127, content="-170141183460469231731687303715884105728")
  inspect(Int128(0x0F).to_string(), content="15")
  inspect(
    @int128.min_value.to_string(),
    content="-170141183460469231731687303715884105728",
  )
  inspect(Int128(1).clz(), content="127")
  inspect(Int128(-1).popcnt(), content="128")
  inspect(Int128(-1).lnot(), content="0")
}

///|
test "Int128 comparison, hash and show" {
  inspect(Int128(-1) < Int128(1), content="true")
  inspect(Int128(-1).compare(Int128(-1)), content="0")
  inspect(Int128(123).to_string(), content="123")
  inspect(Int128(-1) == Int128(-1), content="true")
  inspect(
    @int128.min_value.min(@int128.max_value),
    content="-170141183460469231731687303715884105728",
  )
  inspect(
    @int128.min_value.max(@int128.max_value),
    content="170141183460469231731687303715884105727",
  )
  inspect(Int128(15).clamp(min=Int128(0), max=Int128(10)), content="10")
}

///|
test "Int128 signed boundaries and rounding" {
  let min = @int128.min_value
  inspect(min.abs(), content="-170141183460469231731687303715884105728")
  inspect(min.to_string(radix=16), content="-80000000000000000000000000000000")
  inspect(min / Int128(3), content="-56713727820156410577229101238628035242")
  inspect(min % Int128(3), content="-2")
  inspect(Int128(-3) >> 1, content="-2")
  inspect(Int128(-1) >> 64, content="-1")
  inspect((Int128(-1) << 64).ctz(), content="64")
  inspect(Int128(0).ctz(), content="128")
  inspect(
    Int128::from_uint64(0xffff_ffff_ffff_ffffUL),
    content="18446744073709551615",
  )
  inspect(Int128::from_int8(Int8(-2)), content="-2")
  inspect(Int128(255).to_int8(), content="-1")
  inspect(Int128::from_double(-1.9), content="-1")
  inspect(
    Int128::from_double(-0x1.0p100),
    content="-1267650600228229401496703205376",
  )
  inspect(Int128::from_double(0.0 / 0.0), content="0")
  assert_eq(Int128::from_double(0x1.0p127), @int128.max_value)
  assert_eq(Int128::from_double(-1.0 / 0.0), min)
  assert_eq(Int128::from_bigint(1N << 127), min)
}

///|
test "Int128 hash includes all four 32-bit words" {
  let x = Int128(-1)
  for bit in [0, 32, 64, 96] {
    assert_true((x ^ (Int128(1) << bit)).hash() != x.hash())
  }
}

///|
test "panic Int128 division overflow" {
  ignore(@int128.min_value / Int128(-1))
}

///|
test "panic Int128 remainder overflow" {
  ignore(@int128.min_value % Int128(-1))
}

///|
#cfg(builtin_integers="true")
test "Int128 literal and constant bounds" {
  let max : Int128 = 170141183460469231731687303715884105727
  assert_eq(max, @int128.MAX_VALUE)
  assert_eq(max + 1, @int128.MIN_VALUE)
}

///|
#cfg(not(builtin_integers="true"))
test "panic Int128 constructor rejects out-of-range values" {
  ignore(Int128(170141183460469231731687303715884105728))
}
