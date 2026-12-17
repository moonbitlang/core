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
    UInt128::MAX_VALUE.to_string(),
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
  let max = UInt128::MAX_VALUE
  inspect(max + 1, content="0")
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
  inspect(UInt128::MIN_VALUE.min(UInt128::MAX_VALUE), content="0")
  inspect(
    UInt128::MIN_VALUE.max(UInt128::MAX_VALUE),
    content="340282366920938463463374607431768211455",
  )
  ignore(UInt128(5).clamp(min=UInt128(0), max=UInt128(10)))
}
