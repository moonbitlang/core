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
test "pow exponent bit scan edge cases" {
  assert_eq(@bigint.BigInt(0).pow(BigInt(0)), BigInt(1))
  assert_eq(@bigint.BigInt(0).pow(BigInt(5)), BigInt(0))
  assert_eq(@bigint.BigInt(-3).pow(BigInt(3)), BigInt(-27))
  assert_eq(@bigint.BigInt(-3).pow(BigInt(4)), BigInt(81))
  assert_eq(@bigint.BigInt(7).pow(BigInt(0), modulus=BigInt(1)), BigInt(0))
  assert_eq(@bigint.BigInt(7).pow(BigInt(0), modulus=BigInt(19)), BigInt(1))
  assert_eq(@bigint.BigInt(-3).pow(BigInt(3), modulus=BigInt(11)), BigInt(6))
  assert_eq(@bigint.BigInt(2).pow(BigInt(33)), BigInt(8589934592))
}

///|
test "pow scans multiple exponent limbs" {
  let exp = (@bigint.BigInt(1) << 65) + (BigInt(1) << 32) + BigInt(1)
  assert_eq(
    @bigint.BigInt(-3).pow(exp, modulus=BigInt(1000000007)),
    BigInt(47886830),
  )
  assert_eq(
    @bigint.BigInt(-3).pow(exp, modulus=BigInt(1000000008)),
    BigInt(623872701),
  )
}
