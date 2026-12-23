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
fn check_invariant(_a : BigInt) -> Unit raise {
  assert_true(true)
}

///|
test "BigInt::to_uint" {
  @test.assert_eq(
    BigInt::from_int64(Int64(-1)).to_uint(),
    (-1).reinterpret_as_uint(),
  )
}

///|
test "BigInt::to_int64" {
  @test.assert_eq(BigInt::from_int64(-1).to_int64(), Int64(-1))
}

///|
test "BigInt::bit_length" {
  inspect(BigInt(0).bit_length(), content="0")
  inspect(BigInt(1).bit_length(), content="1")
  inspect(BigInt(-1).bit_length(), content="0")
  inspect(BigInt(16).bit_length(), content="5")
  inspect(BigInt(-16).bit_length(), content="4")
  inspect(BigInt(42).bit_length(), content="6")
  inspect(BigInt(-42).bit_length(), content="6")
  inspect(BigInt(1024).bit_length(), content="11")
  inspect(BigInt(10000000).bit_length(), content="24")
  inspect((BigInt(1) << 31).bit_length(), content="32")
  inspect((BigInt(1) << 63).bit_length(), content="64")
}

///|
test "BigInt::ctz" {
  inspect(BigInt(0).ctz(), content="0")
  inspect(BigInt(1).ctz(), content="0")
  inspect(BigInt(8).ctz(), content="3") // 1000
  inspect(BigInt(12).ctz(), content="2") // 1100
  inspect(BigInt(174056).ctz(), content="3") // 101010011111101000
  inspect((BigInt(1) << 31).ctz(), content="31")
  inspect((BigInt(1) << 63).ctz(), content="63")
}
