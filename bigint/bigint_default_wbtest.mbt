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

// White-box tests for the default 32-bit-limb implementation.

///|
priv struct MyBigInt(BigInt)

///|
impl Show for MyBigInt with fn output(self, logger) {
  logger <+
    "{limbs : \{@debug.Repr(self.limbs[:self.len])}, sign : \{@debug.Repr(self.sign)}, len : \{self.len} }"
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
  for i in 0..<a.len {
    guard a.limbs[i].to_uint64() < RADIX else {
      fail(
        "invariant forall 0 <= i < len. 0 <= limbs[i] < radix is broken: a.limbs[\{i}] = \{a.limbs[i]}",
      )
    }
  }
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
  // 2^63 spans two 32-bit limbs; shifting right by 2 * RADIX_BIT_LEN bits
  // (64) drops both limbs to 0. Built as a BigInt because 2^63 overflows the
  // UInt64 product RADIX * RADIX (= 2^64, wraps to 0) and Int64's range.
  let a = BigInt(1) << 63
  let b = a >> (RADIX_BIT_LEN * 2)
  check_invariant(b)
  inspect(b, content="0")
}

///|
test "mul_single_limb boundaries" {
  // 1-limb x 1-limb with maximal carry-out: (2^32 - 1)^2
  let max_limb = BigInt(4294967295)
  let p = max_limb * max_limb
  check_invariant(p)
  inspect(p, content="18446744065119617025")
  // all-max limbs: (2^96 - 1) * (2^32 - 1), carry grows len to n + 1
  let a = (BigInt(1) << 96) - BigInt(1)
  let p = a * max_limb
  check_invariant(p)
  inspect(p, content="340282366841710300949110269833929293825")
  // commuted operand order takes the same fast path
  let p = max_limb * a
  check_invariant(p)
  inspect(p, content="340282366841710300949110269833929293825")
  // no carry-out: len stays at self.len, the spare limb beyond len stays zero
  let p = (BigInt(1) << 64) * BigInt(2)
  check_invariant(p)
  inspect(p, content="36893488147419103232")
  // the dispatch applies the sign on top of the magnitude-only helper
  inspect(a * -max_limb, content="-340282366841710300949110269833929293825")
  inspect(-a * max_limb, content="-340282366841710300949110269833929293825")
  inspect(-a * -max_limb, content="340282366841710300949110269833929293825")
  // fast path agrees with the general routine on the same magnitudes
  let fast = a.mul_single_limb(UInt(4294967295))
  check_invariant(fast)
  @test.assert_eq(fast, a.grade_school_mul(max_limb))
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
      #|{limbs : <ArrayView: [1, 2147483648]>, sign : Negative, len : 2 }
    ),
  ) // Int64.min_value - 1
  inspect(
    MyBigInt(BigInt(-9223372036854775810)),
    content=(
      #|{limbs : <ArrayView: [2, 2147483648]>, sign : Negative, len : 2 }
    ),
  ) // Int64.min_value - 2
}

///|
/// `BigInt::from_octets` reads each tail limb with a single `u32be` bits
/// pattern, which agrees with the shift-accumulate loop it replaced only when a
/// limb is exactly four bytes wide. Pin the constant here so narrowing it fails
/// this test instead of silently mis-decoding octets.
///
/// Deliberately `assert_eq` rather than `inspect`: a snapshot would be rewritten
/// by `moon test --update`, which would silently retire this guard at exactly
/// the moment it is supposed to fire.
test "from_octets assumes 32-bit limbs" {
  @test.assert_eq(RADIX_BIT_LEN, 32)
}

///|
test "decimal_limb_capacity holds every decimal input" {
  // An input of `len` digits is less than 10^len, which needs at most
  // ceil(len * log2(10)) bits. 3.321928095 > log2(10) = 3.32192809488...,
  // so the integer bound below is an upper bound of that bit count.
  for len in 1..<=200000 {
    let needed = (len.to_int64() * Int64(3321928095) + Int64(999999999)) /
      Int64(1000000000)
    let capacity = decimal_limb_capacity(len).to_int64() *
      RADIX_BIT_LEN.to_int64()
    assert_true(capacity >= needed, msg="len = \{len}")
  }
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
test "octets_byte_length avoids Int32 overflow" {
  @test.assert_eq(octets_byte_length(1, UInt(1)), Int64(1))
  @test.assert_eq(octets_byte_length(1, UInt(0xff)), Int64(1))
  @test.assert_eq(octets_byte_length(1, UInt(0x100)), Int64(2))
  @test.assert_eq(octets_byte_length(1, UInt(0x8000_0000)), Int64(4))
  // 2^31 - 8 bits = 268,435,455 bytes
  @test.assert_eq(
    octets_byte_length(67_108_864, UInt(0x0080_0000)),
    Int64(268_435_455),
  )
  // 2^31 - 7 bits = 268,435,456 bytes
  @test.assert_eq(
    octets_byte_length(67_108_864, UInt(0x0100_0000)),
    Int64(268_435_456),
  )
  // 2^31 bits = 268,435,456 bytes
  @test.assert_eq(
    octets_byte_length(67_108_864, UInt(0x8000_0000)),
    Int64(268_435_456),
  )
  // 2^31 + 1 bits = 268,435,457 bytes
  @test.assert_eq(octets_byte_length(67_108_865, UInt(1)), Int64(268_435_457))
  // Int32::max_value bytes boundary
  @test.assert_eq(
    octets_byte_length(536_870_912, UInt(0x0080_0000)),
    Int64(2_147_483_647),
  )
  @test.assert_eq(
    octets_byte_length(536_870_912, UInt(0x0100_0000)),
    Int64(2_147_483_648),
  )
}

///|
test "from_octets_limbs_len avoids Int32 overflow" {
  @test.assert_eq(from_octets_limbs_len(1), 1)
  @test.assert_eq(from_octets_limbs_len(4), 1)
  @test.assert_eq(from_octets_limbs_len(5), 2)
  // 2^28 - 1 bytes: last length where len * 8 fits in Int32
  @test.assert_eq(from_octets_limbs_len(268_435_455), 67_108_864)
  // 2^28 bytes: len * 8 would overflow Int32 to Int32::min_value
  @test.assert_eq(from_octets_limbs_len(268_435_456), 67_108_864)
  @test.assert_eq(from_octets_limbs_len(268_435_457), 67_108_865)
  @test.assert_eq(from_octets_limbs_len(2_147_483_647), 536_870_912)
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
