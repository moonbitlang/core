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
  inspect(Int128::MAX_VALUE.to_double() > 1.0e38, content="true")
  inspect(Int128::from_double(1000.5).to_int(), content="1000")
}

///|
test "Int128 arithmetic and bitwise" {
  let a : Int128 = 170141183460469231731687303715884105727
  inspect(a + 1, content="-170141183460469231731687303715884105728")
  inspect(Int128(-1) >> 1, content="-1")
  inspect(Int128(1) << 127, content="-170141183460469231731687303715884105728")
  inspect(Int128(0x0F).to_string(), content="15")
  inspect(
    Int128::MIN_VALUE.to_string(),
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
    Int128::MIN_VALUE.min(Int128::MAX_VALUE),
    content="-170141183460469231731687303715884105728",
  )
  inspect(
    Int128::MIN_VALUE.max(Int128::MAX_VALUE),
    content="170141183460469231731687303715884105727",
  )
  ignore(Int128(5).clamp(min=Int128(0), max=Int128(10)))
}
