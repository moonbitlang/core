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
test "parse_bigint valid" {
  inspect(@bigint.parse_bigint("12345"), content="12345")
  inspect(@bigint.parse_bigint("-12345"), content="-12345")
  inspect(@bigint.parse_bigint("101010", base=2), content="42")
  inspect(@bigint.parse_bigint("52", base=8), content="42")
  inspect(@bigint.parse_bigint("ff", base=16), content="255")
  inspect(@bigint.parse_bigint("-0"), content="0")
}

///|
test "parse_bigint StringView" {
  let input = "prefix-ffsuffix"
  inspect(
    @bigint.parse_bigint(input.exact_view(start=6, end=9), base=16),
    content="-255",
  )
}

///|
test "parse_bigint empty" {
  for base in [10, 16] {
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint("", base~))
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint sign only" {
  assert_true(
    @test.expect_error(() => @bigint.parse_bigint("-"))
    is Failure::Failure("invalid syntax"),
  )
}

///|
test "parse_bigint invalid character" {
  for case in [("12a", 10), ("123a56789", 10), ("123g56789", 16)] {
    let (input, base) = case
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint(input, base~))
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint invalid digit for radix" {
  assert_true(
    @test.expect_error(() => @bigint.parse_bigint("2", base=2))
    is Failure::Failure("invalid syntax"),
  )
}

///|
test "parse_bigint invalid base" {
  assert_true(
    @test.expect_error(() => @bigint.parse_bigint("10", base=1))
    is Failure::Failure("invalid base"),
  )
}

///|
test "parse_bigint radix 16 invalid character" {
  assert_true(
    @test.expect_error(() => @bigint.parse_bigint("g", base=16))
    is Failure::Failure("invalid syntax"),
  )
}

///|
test "parse_bigint rejects prefixes and plus sign" {
  for input in ["0x10", "0o10", "0b10", "-0x10", "+10"] {
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint(input))
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint rejects trailing whitespace" {
  for case in [("42 ", 10), ("10\t", 2), ("52\n", 8), ("ff ", 16)] {
    let (input, base) = case
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint(input, base~))
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint rejects digits in shared radix loops" {
  for
    (input, base) in [
      ("3", 3),
      ("a", 3),
      ("?", 3),
      ("10?", 3),
      ("?0", 3),
      ("1?0", 3),
      ("4", 4),
      ("?", 4),
      ("?0", 4),
      ("1?0", 4),
    ] {
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint(input, base~))
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint leading zeros and zero sign across radices" {
  for base in [2, 3, 4, 8, 10, 16, 32, 36] {
    for input in ["0", "-0", "0000", "-0000"] {
      assert_eq(@bigint.parse_bigint(input, base~), BigInt(0))
      assert_eq(@bigint.parse_bigint(input, base~).to_string(), "0")
    }
    assert_eq(@bigint.parse_bigint("00001", base~), BigInt(1))
    assert_eq(@bigint.parse_bigint("-00001", base~), BigInt(-1))
  }
}

///|
test "parse_bigint empty, sign-only, and leading-zero invalid across radices" {
  for base in [2, 3, 4, 8, 10, 16, 32, 36] {
    for input in ["", "-", "0000?", "-0000?"] {
      assert_true(
        @test.expect_error(() => @bigint.parse_bigint(input, base~))
        is Failure::Failure("invalid syntax"),
      )
    }
  }
  for base in [2, 4, 8, 16, 32] {
    for input in ["0000z", "-0000z", "0000z" + "0".repeat(1024)] {
      assert_true(
        @test.expect_error(() => @bigint.parse_bigint(input, base~))
        is Failure::Failure("invalid syntax"),
      )
    }
  }
}

///|
test "parse_bigint rejects unpaired surrogates without aborting" {
  let lead = String::from_array([(0xD800).unsafe_to_char()])
  let trail = String::from_array([(0xDC00).unsafe_to_char()])
  let inputs = [
    lead,
    trail,
    "-" + lead,
    "-" + trail,
    lead + "1",
    trail + "1",
    "1" + lead,
    "1" + trail,
    "1" + lead + "1",
    "1" + trail + "1",
    "0000" + lead,
    "0000" + trail,
    "1😀",
    "😀1",
  ]
  for base in [2, 3, 4, 8, 10, 16, 32, 36] {
    for input in inputs {
      assert_true(
        @test.expect_error(() => @bigint.parse_bigint(input, base~))
        is Failure::Failure("invalid syntax"),
      )
    }
  }
}

///|
test "parse_bigint valid across all radices 2..=36" {
  let value = @bigint.BigInt(123456789012345678901234567890)
  for base in 2..<=36 {
    let s = value.to_string(radix=base)
    assert_eq(@bigint.parse_bigint(s, base~), value)
    assert_eq(@bigint.parse_bigint(s.to_upper(), base~), value)
    assert_eq(@bigint.parse_bigint("-" + s, base~), -value)
    assert_eq(@bigint.parse_bigint("000" + s, base~), value)
    assert_eq(@bigint.parse_bigint("-000" + s, base~), -value)
  }
}

///|
test "parse_bigint sliced StringView across radices" {
  // Non-zero start_offset and end < data.length() across decimal, pow2, non-pow2.
  let dec = "xx-12345yy"
  assert_eq(
    @bigint.parse_bigint(dec.exact_view(start=2, end=8)),
    BigInt(-12345),
  )
  assert_eq(@bigint.parse_bigint(dec.exact_view(start=3, end=8)), BigInt(12345))
  let neg_zero = "ab-0cd"
  assert_eq(
    @bigint.parse_bigint(neg_zero.exact_view(start=2, end=4)),
    BigInt(0),
  )
  assert_eq(
    @bigint.parse_bigint(neg_zero.exact_view(start=2, end=4)).to_string(),
    "0",
  )
  let pow2_zeros = "zz-0000101ww"
  for base in [2, 4, 8, 16, 32] {
    assert_eq(
      @bigint.parse_bigint(pow2_zeros.exact_view(start=2, end=7), base~),
      BigInt(0),
    )
    assert_eq(
      @bigint.parse_bigint(pow2_zeros.exact_view(start=2, end=7), base~).to_string(),
      "0",
    )
    let expected = -(@bigint.BigInt::from_int32(base * base) + BigInt(1))
    assert_eq(
      @bigint.parse_bigint(pow2_zeros.exact_view(start=2, end=10), base~),
      expected,
    )
  }
  let non_pow2 = "pp-102qq"
  assert_eq(
    @bigint.parse_bigint(non_pow2.exact_view(start=2, end=6), base=3),
    BigInt(-11),
  )
  assert_eq(
    @bigint.parse_bigint(non_pow2.exact_view(start=2, end=6), base=36),
    BigInt(-1298),
  )
  // Empty slice and sign-only slice surrounded by valid digits.
  let digits = "123"
  let sign_only = "1-2"
  for base in [2, 3, 4, 8, 10, 16, 32, 36] {
    assert_true(
      @test.expect_error(() => {
        @bigint.parse_bigint(digits.exact_view(start=1, end=1), base~)
      })
      is Failure::Failure("invalid syntax"),
    )
    assert_true(
      @test.expect_error(() => {
        @bigint.parse_bigint(sign_only.exact_view(start=1, end=2), base~)
      })
      is Failure::Failure("invalid syntax"),
    )
  }
}

///|
test "parse_bigint rejects invalid prefixes, whitespace, and out-of-range bases" {
  for base in [2, 3, 8, 10, 16, 36] {
    for input in [" 10", "- 10", "+10", "--10"] {
      assert_true(
        @test.expect_error(() => @bigint.parse_bigint(input, base~))
        is Failure::Failure("invalid syntax"),
      )
    }
  }
  for
    (input, base) in [
      ("0x10", 2),
      ("0b10", 2),
      ("0o10", 2),
      ("-0b10", 2),
      ("0x10", 8),
      ("0b10", 8),
      ("0o10", 8),
      ("-0o10", 8),
      ("0x10", 16),
      ("0o10", 16),
      ("-0x10", 16),
    ] {
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint(input, base~))
      is Failure::Failure("invalid syntax"),
    )
  }
  assert_eq(@bigint.parse_bigint("0b10", base=16), BigInt(2832))
  for base in [-1, 0, 1, 37] {
    assert_true(
      @test.expect_error(() => @bigint.parse_bigint("10", base~))
      is Failure::Failure("invalid base"),
    )
  }
}
