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
test "UInt128 conversions" {
  inspect(UInt128::from_int(42), content="42")
  inspect(UInt128::from_byte(b'\xFF'), content="255")
  inspect(UInt128::from_uint64(1UL), content="1")
  inspect(
    @uint128.max_value.to_string(),
    content="340282366920938463463374607431768211455",
  )
  inspect(UInt128::from_int(-1).to_uint64(), content="18446744073709551615")
  inspect(UInt128::from_double(1000.5).to_int(), content="1000")
  inspect(
    UInt128::reinterpret_from_int128(Int128(-1)).to_string(),
    content="340282366920938463463374607431768211455",
  )
}

///|
test "UInt128 arithmetic and bitwise" {
  let max = @uint128.max_value
  inspect(max + UInt128(1), content="0")
  inspect(max / UInt128(10), content="34028236692093846346337460743176821145")
  inspect(max % UInt128(10), content="5")
  inspect(UInt128(1) << 127, content="170141183460469231731687303715884105728")
  inspect(UInt128(1) << 127 >> 127, content="1")
  inspect(max.clz(), content="0")
  inspect(UInt128(0).lnot(), content="340282366920938463463374607431768211455")
}

///|
test "UInt128 comparison, hash and show" {
  inspect(UInt128(1) < UInt128(2), content="true")
  inspect(UInt128(2).compare(UInt128(2)), content="0")
  inspect(UInt128(123).to_string(), content="123")
  inspect(UInt128(2) == UInt128(2), content="true")
  inspect(@uint128.min_value.min(@uint128.max_value), content="0")
  inspect(
    @uint128.min_value.max(@uint128.max_value),
    content="340282366920938463463374607431768211455",
  )
  inspect(UInt128(15).clamp(min=UInt128(0), max=UInt128(10)), content="10")
}

///|
test "UInt128 carries, borrows, and full-width division" {
  let high = UInt128(1) << 64
  let low = UInt128::from_uint64(0xffff_ffff_ffff_ffffUL)
  let max = @uint128.max_value
  assert_eq(low + UInt128(1), high)
  assert_eq(high - UInt128(1), low)
  assert_eq((high + UInt128(1)) * low, max)
  assert_eq(max / low, high + UInt128(1))
  assert_eq(max % low, UInt128(0))
  assert_eq(high << 128, high)
  inspect(high >> 64, content="1")
  inspect(high.popcnt(), content="1")
  inspect(high.ctz(), content="64")
  inspect(UInt128(0).clz(), content="128")
  inspect(UInt128(0).ctz(), content="128")
  inspect(max.to_string(radix=16), content="ffffffffffffffffffffffffffffffff")
  inspect(max.reinterpret_as_int128(), content="-1")
  inspect(max.to_int8(), content="-1")
  assert_eq(UInt128::from_int8(Int8(-1)), max)
  assert_eq(UInt128::from_bigint(-1N), max)
  assert_eq(UInt128::from_bigint(1N << 128), UInt128(0))
}

///|
test "UInt128 floating-point conversion and full-width hash" {
  inspect(UInt128::from_double(-1.0), content="0")
  inspect(UInt128::from_double(0.0 / 0.0), content="0")
  assert_eq(UInt128::from_double(1.0 / 0.0), @uint128.max_value)
  assert_eq(UInt128::from_double(0x1.0p128), @uint128.max_value)
  assert_eq(
    UInt128::from_double(0x1.0000000000001p64),
    (UInt128(1) << 64) + UInt128(4096),
  )
  assert_eq(@uint128.max_value.to_double(), 0x1.0p128)
  for bit in [0, 32, 64, 96] {
    assert_true((UInt128(1) << bit).hash() != UInt128(0).hash())
  }
}

///|
test "panic UInt128 division by zero" {
  ignore(UInt128(1) / UInt128(0))
}

///|
#cfg(builtin_integers="true")
test "UInt128 literal and constant bounds" {
  let max : UInt128 = 340282366920938463463374607431768211455
  assert_eq(max, @uint128.MAX_VALUE)
  assert_eq(max + 1, @uint128.MIN_VALUE)
}

///|
#cfg(not(builtin_integers="true"))
test "panic UInt128 constructor rejects out-of-range values" {
  ignore(UInt128(-1))
}
