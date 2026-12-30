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

///|
test "pow handles multi-limb exponents without modulus and with even/odd moduli" {
  // Multi-limb exponent without modulus (spans 32-bit and 64-bit limb boundaries).
  assert_eq(@bigint.BigInt(2).pow(BigInt(64)), BigInt(1) << 64)
  assert_eq(@bigint.BigInt(2).pow(BigInt(129)), BigInt(1) << 129)
  assert_eq(@bigint.BigInt(-2).pow(BigInt(65)), -(BigInt(1) << 65))
  assert_eq(@bigint.BigInt(-2).pow(BigInt(66)), BigInt(1) << 66)
  assert_eq(
    @bigint.BigInt(3).pow((BigInt(1) << 6) + BigInt(5)),
    @bigint.BigInt(3).pow(BigInt(69)),
  )

  // Modular exponentiation with 3-limb / 4-limb exponents and both odd and even moduli.
  let e1 = (@bigint.BigInt(1) << 64) + BigInt(1)
  let e2 = (@bigint.BigInt(1) << 96) + (BigInt(1) << 33) + BigInt(7)
  let mod_odd = (@bigint.BigInt(1) << 70) + BigInt(13)
  let mod_even = (@bigint.BigInt(1) << 70) + BigInt(14)
  for base in ([@bigint.BigInt(5), BigInt(-5), BigInt(17)] : Array[_]) {
    assert_eq(
      base.pow(e1 + e2, modulus=mod_odd),
      base.pow(e1, modulus=mod_odd) * base.pow(e2, modulus=mod_odd) % mod_odd,
    )
    assert_eq(
      base.pow(e1 + e2, modulus=mod_even),
      base.pow(e1, modulus=mod_even) * base.pow(e2, modulus=mod_even) % mod_even,
    )
  }
  assert_eq(
    @bigint.BigInt(2).pow(BigInt(1) << 64, modulus=BigInt(1000000008)),
    BigInt(901455424),
  )
  assert_eq(
    @bigint.BigInt(2).pow(
      (BigInt(1) << 64) + BigInt(1),
      modulus=BigInt(1000000008),
    ),
    BigInt(802910840),
  )
}

///|
#cfg(not(target="js"))
test "pow with huge exponent overflowing bit_length" {
  let mut exp = @bigint.BigInt(0x8000_0000) << 2_147_483_616
  assert_eq(@bigint.BigInt(0).pow(exp), BigInt(0))
  assert_eq(@bigint.BigInt(1).pow(exp), BigInt(1))
  assert_eq(@bigint.BigInt(-1).pow(exp), BigInt(1))
  assert_eq(@bigint.BigInt(2).pow(exp, modulus=BigInt(1)), BigInt(0))
  assert_eq(@bigint.BigInt(2).pow(exp, modulus=BigInt(2)), BigInt(0))
  assert_eq(@bigint.BigInt(3).pow(exp, modulus=BigInt(2)), BigInt(1))
  assert_eq(@bigint.BigInt(3).pow(exp, modulus=BigInt(4)), BigInt(1))
  assert_eq(@bigint.BigInt(10).pow(exp, modulus=BigInt(11)), BigInt(1))

  exp = exp + BigInt(1)
  assert_eq(@bigint.BigInt(0).pow(exp), BigInt(0))
  assert_eq(@bigint.BigInt(1).pow(exp), BigInt(1))
  assert_eq(@bigint.BigInt(-1).pow(exp), BigInt(-1))
  assert_eq(@bigint.BigInt(3).pow(exp, modulus=BigInt(4)), BigInt(3))
  assert_eq(@bigint.BigInt(10).pow(exp, modulus=BigInt(11)), BigInt(10))
}
