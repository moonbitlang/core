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
priv struct MyBigInt(BigInt)

///|
impl Show for MyBigInt with fn output(self, logger) {
  let sign = match self.sign {
    Positive => "Positive"
    Negative => "Negative"
  }
  logger <+
    "{limbs : \{@debug.Repr(self.limbs[:self.len])}, sign : \{sign}, len : \{self.len} }"
}

///|
test "debug_string" {
  let buf = StringBuilder()
  let v : Array[MyBigInt] = [0, 1, 2, 3, 4, -0, -1, -2, -3]
  (buf as &Logger).write_iter(v.iter(), sep="\n", prefix="", suffix="")
  // Logger::writer_iter()
  // trait logger has no method write_iter
  // precise:
  // (dyn Logger)::write_iter(buf,..)
  //  Logger::trait_method()
  inspect(
    buf,
    content=(
      #|{limbs : <ArrayView: [0]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [1]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [2]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [3]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [4]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [0]>, sign : Positive, len : 1 }
      #|{limbs : <ArrayView: [1]>, sign : Negative, len : 1 }
      #|{limbs : <ArrayView: [2]>, sign : Negative, len : 1 }
      #|{limbs : <ArrayView: [3]>, sign : Negative, len : 1 }
    ),
  )
}

///|
fn check_invariant(a : BigInt) -> Unit raise {
  guard a.len > 0 else { fail("invariant len > 0 is broken: len = \{a.len}") }
  if a.limbs.iter().take(a.len).any(x => x > 0) {
    guard a.limbs[a.len - 1] > 0 else {
      fail(
        "invariant (exists 0 <= i < len. limbs[i] > 0) => limbs[len-1] > 0 is broken",
      )
    }
  } else {
    guard a.len == 1 && a.limbs[0] == 0 else {
      fail(
        "invariant (forall 0 <= i < len. limbs[i] == 0) => limbs[0] == 0 and len == 1 is broken: len = \{a.len}, limbs = \{@debug.Repr(a.limbs)}",
      )
    }
  }
  guard a.limbs.iter().drop(a.len).all(x => x == 0) else {
    fail(
      "invariant forall len <= i < limbs.length(). limbs[i] == 0 is broken: len = \{a.len}, limbs = \{@debug.Repr(a.limbs)}",
    )
  }
}

///|
test "shr" {
  let a = BigInt::from_int64(Int64(1234567890123456789))
  let b = a >> 1
  check_invariant(b)
  inspect(b, content="617283945061728394")
  let c = a >> 64
  check_invariant(c)
  inspect(c, content="0")
  // 2^127 spans two UInt64 limbs; shifting by two complete limbs drops it.
  let a = BigInt(1) << 127
  let b = a >> (RADIX_BIT_LEN * 2)
  check_invariant(b)
  inspect(b, content="0")
}

///|
test "mul_single_limb boundaries" {
  // One-limb by one-limb with maximal carry-out: (2^64 - 1)^2.
  let max_limb = BigInt(18446744073709551615)
  let p = max_limb * max_limb
  check_invariant(p)
  @test.assert_eq(p, (BigInt(1) << 128) - (BigInt(1) << 65) + BigInt(1))
  // Three all-max limbs times one max limb; carry grows len to n + 1.
  let a = (BigInt(1) << 192) - BigInt(1)
  let expected = (BigInt(1) << 256) -
    (BigInt(1) << 192) -
    (BigInt(1) << 64) +
    BigInt(1)
  let p = a * max_limb
  check_invariant(p)
  @test.assert_eq(p, expected)
  // commuted operand order takes the same fast path
  let p = max_limb * a
  check_invariant(p)
  @test.assert_eq(p, expected)
  // no carry-out: len stays at self.len, the spare limb beyond len stays zero
  let p = (BigInt(1) << 128) * BigInt(2)
  check_invariant(p)
  @test.assert_eq(p, BigInt(1) << 129)
  // the dispatch applies the sign on top of the magnitude-only helper
  @test.assert_eq(a * -max_limb, -expected)
  @test.assert_eq(-a * max_limb, -expected)
  @test.assert_eq(-a * -max_limb, expected)
  // fast path agrees with the general routine on the same magnitudes
  let fast = a.mul_single_limb(UInt64(0xffff_ffff_ffff_ffff))
  check_invariant(fast)
  @test.assert_eq(fast, a.grade_school_mul(max_limb))
}

///|
test "multiplication around the wide Karatsuba threshold" {
  let cases : Array[(Int32, Int32)] = [
    (63, 63), // schoolbook on both sides of the last pre-threshold case
    (63, 64), // asymmetric input still dispatches on the shorter operand
    (64, 64), // first exact Karatsuba case
    (64, 65), // Karatsuba with one high tail limb
    (65, 65),
  ]
  for case in cases {
    let (limbs_a, limbs_b) = case
    let bits_a = limbs_a * RADIX_BIT_LEN
    let bits_b = limbs_b * RADIX_BIT_LEN
    let a = (BigInt(1) << bits_a) - BigInt(1)
    let b = (BigInt(1) << bits_b) - BigInt(1)
    let expected = (BigInt(1) << (bits_a + bits_b)) -
      (BigInt(1) << bits_a) -
      (BigInt(1) << bits_b) +
      BigInt(1)
    @test.assert_eq(a.len, limbs_a)
    @test.assert_eq(b.len, limbs_b)
    let product = a * b
    check_invariant(product)
    @test.assert_eq(product, expected)
  }
}

///|
test "add coverage for max(self_len, other_len)" {
  let a = BigInt(123456789)
  let b = BigInt(987654321)
  let result = a + b
  inspect(a.len, content="1")
  inspect(b.len, content="1")
  inspect(result.len, content="1")
}

///|
test "sub coverage for max(self_len, other_len)" {
  let a = BigInt(987654321)
  let b = BigInt(123456789)
  let result = a - b
  inspect(a.len, content="1")
  inspect(b.len, content="1")
  inspect(result.len, content="1")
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
test "recursive division dispatch accounts for quotient width" {
  @debug.debug_inspect(
    [
      use_recursive_division(64, 64),
      use_recursive_division(65, 64),
      use_recursive_division(66, 64),
      use_recursive_division(128, 63),
      use_recursive_division(129, 128),
      use_recursive_division(130, 128),
    ],
    content="[false, false, true, false, false, true]",
  )
}

///|
test "decimal sizing avoids Int overflow" {
  let cases : Array[Int64] = [
    Int64(0),
    Int64(1),
    Int64(4095),
    Int64(4096),
    Int64(1740261),
    Int64(1740262),
    Int64(2147483647),
    Int64(2147483648),
    Int64(2147483649),
  ]
  for bits in cases {
    let expected_hint = bits * Int64(1234) / Int64(4096) + Int64(1)
    let expected_half = (bits + Int64(1)) / Int64(2)
    @test.assert_eq(decimal_digit_hint(bits), expected_hint)
    @test.assert_eq(decimal_half_bits(bits), expected_half)
  }
}

///|
test "decimal bit length avoids Int overflow" {
  @test.assert_eq(decimal_bit_length_from_parts(0, UInt64(0)), Int64(0))
  @test.assert_eq(decimal_bit_length_from_parts(1, UInt64(1)), Int64(1))
  @test.assert_eq(
    decimal_bit_length_from_parts(33554432, UInt64(0x4000000000000000)),
    Int64(2147483647),
  )
  @test.assert_eq(
    decimal_bit_length_from_parts(33554432, UInt64(0x8000000000000000)),
    Int64(2147483648),
  )
  @test.assert_eq(
    decimal_bit_length_from_parts(33554433, UInt64(1)),
    Int64(2147483649),
  )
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

///|
test {
  inspect(
    MyBigInt(BigInt(-9223372036854775809)),
    content=(
      #|{limbs : <ArrayView: [9223372036854775809]>, sign : Negative, len : 1 }
    ),
  ) // Int64.min_value - 1
  inspect(
    MyBigInt(BigInt(-9223372036854775810)),
    content=(
      #|{limbs : <ArrayView: [9223372036854775810]>, sign : Negative, len : 1 }
    ),
  ) // Int64.min_value - 2
}

///|
test "from_int and from_int64 cache -1" {
  let a = BigInt::from_int(-1)
  let b = BigInt::from_int64(Int64(-1))
  inspect(a, content="-1")
  inspect(b, content="-1")
  assert_true(physical_equal(a.limbs, one.limbs))
  assert_true(physical_equal(b.limbs, one.limbs))
}

///|
test "octets_byte_length avoids Int32 bit_length overflow" {
  @test.assert_eq(octets_byte_length(1, UInt64(1)), Int64(1))
  @test.assert_eq(octets_byte_length(1, UInt64(0xff)), Int64(1))
  @test.assert_eq(octets_byte_length(1, UInt64(0x100)), Int64(2))
  @test.assert_eq(
    octets_byte_length(1, UInt64(0x8000_0000_0000_0000)),
    Int64(8),
  )
  // 2^31 - 8 bits = 268,435,455 bytes
  @test.assert_eq(
    octets_byte_length(33_554_432, UInt64(0x0080_0000_0000_0000)),
    Int64(268_435_455),
  )
  // 2^31 - 7 bits (bit_length + 7 overflows Int32) = 268,435,456 bytes
  @test.assert_eq(
    octets_byte_length(33_554_432, UInt64(0x0100_0000_0000_0000)),
    Int64(268_435_456),
  )
  // 2^31 bits = 268,435,456 bytes
  @test.assert_eq(
    octets_byte_length(33_554_432, UInt64(0x8000_0000_0000_0000)),
    Int64(268_435_456),
  )
  // 2^31 + 1 bits = 268,435,457 bytes
  @test.assert_eq(octets_byte_length(33_554_433, UInt64(1)), Int64(268_435_457))
  // Int32::max_value bytes boundary
  @test.assert_eq(
    octets_byte_length(268_435_456, UInt64(0x0080_0000_0000_0000)),
    Int64(2_147_483_647),
  )
  @test.assert_eq(
    octets_byte_length(268_435_456, UInt64(0x0100_0000_0000_0000)),
    Int64(2_147_483_648),
  )
}

///|
test "from_octets_limbs_len avoids Int32 overflow" {
  @test.assert_eq(from_octets_limbs_len(1), 1)
  @test.assert_eq(from_octets_limbs_len(8), 1)
  @test.assert_eq(from_octets_limbs_len(9), 2)
  @test.assert_eq(from_octets_limbs_len(268_435_455), 33_554_432)
  @test.assert_eq(from_octets_limbs_len(268_435_456), 33_554_432)
  @test.assert_eq(from_octets_limbs_len(268_435_457), 33_554_433)
  @test.assert_eq(from_octets_limbs_len(2_147_483_647), 268_435_456)
}

///|
test "radix_pow2_digit_len avoids Int32 overflow" {
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_647), 1),
    Int64(2_147_483_647),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_647), 2),
    Int64(1_073_741_824),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_647), 4),
    Int64(536_870_912),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_648), 1),
    Int64(2_147_483_648),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_648), 2),
    Int64(1_073_741_824),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_648), 4),
    Int64(536_870_912),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_648), 5),
    Int64(429_496_730),
  )
  @test.assert_eq(
    radix_pow2_digit_len(Int64(2_147_483_652), 4),
    Int64(536_870_913),
  )
}
