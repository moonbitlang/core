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

// shadow @json.json_inspect

///| shadow

///|
test "parse invalid decimal exponent sign" {
  debug_inspect(
    expect_parse_error("1e", "expected InvalidEof"),
    content=(
      #|InvalidEof
    ),
  )
}

///|
test "parse rejects a leading zero" {
  debug_inspect(
    expect_parse_error("01", "expected InvalidChar"),
    content=(
      #|InvalidChar({ line: 1, column: 1 }, '1')
    ),
  )
}

///|
test "parse numbers" {
  // Basic float parsing
  debug_inspect(@json.parse("123.45"), content="Number(123.45)")
  debug_inspect(@json.parse("-123.45"), content="Number(-123.45)")

  // Exponential notation
  // Note: The actual format depends on the implementation details of Double.to_string()
  let exp_plus = @json.parse("123.45e+10")
  debug_inspect(exp_plus, content="Number(1234500000000)")
  @builtin.inspect(exp_plus.stringify(), content="1234500000000")
  let exp_minus = @json.parse("123.45e-10")
  debug_inspect(exp_minus, content="Number(1.2345e-8)")
  @builtin.inspect(exp_minus.stringify(), content="1.2345e-8")
  let exp_upper_plus = @json.parse("123.45E+10")
  @builtin.inspect(exp_upper_plus.stringify(), content="1234500000000")
  let exp_upper_minus = @json.parse("123.45E-10")
  @builtin.inspect(exp_upper_minus.stringify(), content="1.2345e-8")

  // Very large number
  debug_inspect(
    @json.parse("1e999999999"),
    content=(
      #|Number(Infinity, repr=Some("1e999999999"))
    ),
  )
}

///|
test "parse negative huge exponent" {
  debug_inspect(
    @json.parse("-1e999999999"),
    content=(
      #|Number(-Infinity, repr=Some("-1e999999999"))
    ),
  )
}

///|
test "parse_number 17-19 digit mantissas" {
  let cases : FixedArray[(String, UInt64)] = [
    ("-65.613616999999977", 13857689601620889920UL),
    ("43.420273000000009", 4631307677475222056UL),
    ("-65.619720000000029", 13857690031081335640UL),
    ("43.418052999999986", 4631307365037997904UL),
    ("9.999999999999999999", 4621819117588971520UL),
  ]
  for case in cases {
    let (input, expected_bits) = case
    guard @json.parse(input) is Number(value, ..) else {
      fail("expected JSON number")
    }
    assert_eq(value.reinterpret_as_uint64(), expected_bits)
  }
}

///|
test "parse and stringify large integers" {
  // Test integers at Int boundaries
  let min_int = "-2147483648" // Int.min_value
  let parsed_min = @json.parse("\{min_int}")
  debug_inspect(parsed_min, content="Number(-2147483648)")
  @builtin.inspect(parsed_min.stringify(), content="-2147483648")
  let max_int = "2147483647" // Int.max_value
  let parsed_max = @json.parse("\{max_int}")
  debug_inspect(parsed_max, content="Number(2147483647)")
  @builtin.inspect(parsed_max.stringify(), content="2147483647")

  // Integers beyond exact double precision (±2^53) parse to the correctly
  // rounded value, with the exact source text preserved in `repr` so
  // stringify stays lossless.
  let beyond_js_safe = "9007199254740993" // 2^53 + 1, rounds to 2^53
  let parsed_beyond = @json.parse(beyond_js_safe)
  debug_inspect(
    parsed_beyond,
    content=(
      #|Number(9007199254740992, repr=Some("9007199254740993"))
    ),
  )
  @builtin.inspect(parsed_beyond.stringify(), content="9007199254740993")

  // Very large integers still within double range round to the nearest
  // double while keeping the exact text.
  let very_large = "12345678901234567890123456789"
  let parsed_large = @json.parse(very_large)
  debug_inspect(
    parsed_large,
    content=(
      #|Number(
      #|  1.2345678901234568e+28,
      #|  repr=Some("12345678901234567890123456789"),
      #|)
    ),
  )
  @builtin.inspect(
    parsed_large.stringify(),
    content="12345678901234567890123456789",
  )
}

///|
test "parse and stringify large double" {
  let very_large = "10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000003.141592653589793238462643383279"
  let parsed_large = @json.parse(very_large)
  debug_inspect(
    parsed_large,
    content=(
      #|Number(
      #|  Infinity,
      #|  repr=Some("10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000003.141592653589793238462643383279"),
      #|)
    ),
  )
}

///|
test "parse number with huge exponent" {
  // Exponent digit counts that exceed `Int` range must surface to the JSON
  // lexer as a parse failure, so the value is preserved as `Infinity` with the
  // original textual representation rather than being silently rounded.
  let huge_pos = "1e999999999999999999999999999999999999"
  debug_inspect(
    @json.parse(huge_pos),
    content=(
      #|Number(Infinity, repr=Some("1e999999999999999999999999999999999999"))
    ),
  )
  let huge_neg = "-1e999999999999999999999999999999999999"
  debug_inspect(
    @json.parse(huge_neg),
    content=(
      #|Number(
      #|  -Infinity,
      #|  repr=Some("-1e999999999999999999999999999999999999"),
      #|)
    ),
  )
  let tiny_pos = "1e-999999999999999999999999999999999999"
  debug_inspect(
    @json.parse(tiny_pos),
    content=(
      #|Number(0)
    ),
  )
  let tiny_neg = "-1e-999999999999999999999999999999999999"
  debug_inspect(
    @json.parse(tiny_neg),
    content=(
      #|Number(0)
    ),
  )
}

///|
/// Every spelling of a negative zero — including values that underflow to
/// zero — must keep the IEEE-754 sign bit. The integer spelling `-0` used to
/// lose it: the integer fast path negated an `Int64` (where `-0 == 0`)
/// before converting to `Double`.
test "parse preserves the sign of negative zero" {
  fn is_negative(text : String) -> Bool raise {
    guard @json.parse(text) is Number(n, ..) else { fail("not a number") }
    n.reinterpret_as_int64() < 0L
  }

  // Zero literals.
  assert_true(is_negative("-0"))
  assert_true(is_negative("-0.0"))
  assert_true(is_negative("-0e0"))
  assert_true(is_negative("-0.00E-7"))
  assert_false(is_negative("0"))
  assert_false(is_negative("0.0"))
  // Negative values that underflow to zero.
  assert_true(is_negative("-1e-400"))
  assert_true(is_negative("-4.9e-325"))
  assert_true(is_negative("-1e-999999999999999999999999999999999999"))
}

///|
test "invalid integer followed by non-BMP text returns an error" {
  inspect(@json.valid("9007199254740992😀"), content="false")
}

///|
test "invalid decimal followed by non-BMP text returns an error" {
  inspect(@json.valid("1.234567890123456789😀"), content="false")
}

///|
test "parse number with leading fractional zeros and huge exponent" {
  let huge_pos_frac = "0." + "0".repeat(99999) + "1e1000000"
  guard @json.parse(huge_pos_frac) is Number(v, repr=Some(r)) else {
    fail("expected Number(Infinity, repr=Some(...))")
  }
  assert_true(v == @double.infinity)
  assert_eq(r, huge_pos_frac)

  let huge_neg_frac = "-0." + "0".repeat(99999) + "1e1000000"
  guard @json.parse(huge_neg_frac) is Number(v, repr=Some(r)) else {
    fail("expected Number(-Infinity, repr=Some(...))")
  }
  assert_true(v == @double.neg_infinity)
  assert_eq(r, huge_neg_frac)

  let zero_pos = "0." + "0".repeat(99999) + "0e1000000"
  guard @json.parse(zero_pos) is Number(v, repr=None) else {
    fail("expected Number(0, repr=None)")
  }
  assert_eq(v.reinterpret_as_int64(), 0L)

  let zero_neg = "-0." + "0".repeat(99999) + "0e1000000"
  guard @json.parse(zero_neg) is Number(v, repr=None) else {
    fail("expected Number(-0.0, repr=None)")
  }
  assert_true(v == 0.0 && v.reinterpret_as_int64() < 0L)

  let tiny_pos_frac = "0." + "0".repeat(99999) + "1e-1000000"
  guard @json.parse(tiny_pos_frac) is Number(v, repr=None) else {
    fail("expected Number(0, repr=None)")
  }
  assert_eq(v.reinterpret_as_int64(), 0L)

  let tiny_neg_frac = "-0." + "0".repeat(99999) + "1e-1000000"
  guard @json.parse(tiny_neg_frac) is Number(v, repr=None) else {
    fail("expected Number(-0.0, repr=None)")
  }
  assert_true(v == 0.0 && v.reinterpret_as_int64() < 0L)

  // Exact cancellation within Double range
  let exact_one = "0." + "0".repeat(99999) + "1e100000"
  debug_inspect(@json.parse(exact_one), content="Number(1)")

  // >19 significant digits + huge exponent
  let many_sig_huge = "0." + "0".repeat(99999) + "12345678901234567890e1000000"
  guard @json.parse(many_sig_huge) is Number(v, repr=Some(r)) else {
    fail("expected Number(Infinity, repr=Some(...)) for >19 sig digits")
  }
  assert_true(v == @double.infinity)
  assert_eq(r, many_sig_huge)

  // >19 significant digits + strconv 0x10000L exponent cap cancellation
  let many_sig_cancel = "0." +
    "0".repeat(999999) +
    "12345678901234567890e9999999"
  guard @json.parse(many_sig_cancel) is Number(v, repr=Some(r)) else {
    fail("expected Number(Infinity, repr=Some(...)) for 999999 zeros")
  }
  assert_true(v == @double.infinity)
  assert_eq(r, many_sig_cancel)

  // Saturated explicit exponent (positive/negative, zero/nonzero mantissa, >19 sig digits)
  for
    s in [
      "0." + "0".repeat(99999) + "1e17592186044416",
      "0." + "0".repeat(99999) + "1e1000000000000000000",
      "1" + "0".repeat(99999) + "e1000000000000000000",
      "0." + "0".repeat(99999) + "12345678901234567890e1000000000000000000",
    ] {
    guard @json.parse(s) is Number(v, repr=Some(r)) else {
      fail("expected positive overflow for \{s.length()}-char literal")
    }
    assert_true(v == @double.infinity)
    assert_eq(r, s)
  }
  for
    s in [
      "-0." + "0".repeat(99999) + "1e17592186044416",
      "-0." + "0".repeat(99999) + "1e1000000000000000000",
      "-1" + "0".repeat(99999) + "e1000000000000000000",
      "-0." + "0".repeat(99999) + "12345678901234567890e1000000000000000000",
    ] {
    guard @json.parse(s) is Number(v, repr=Some(r)) else {
      fail("expected negative overflow for \{s.length()}-char literal")
    }
    assert_true(v == @double.neg_infinity)
    assert_eq(r, s)
  }
  for
    s in [
      "0." + "0".repeat(99999) + "1e99675",
      "0." + "0".repeat(99999) + "1e-1000000000000000000",
      "1" + "0".repeat(99999) + "e-1000000",
      "1" + "0".repeat(99999) + "e-1000000000000000000",
      "0." + "0".repeat(99999) + "0e1000000000000000000",
      "0." + "0".repeat(99999) + "0e-1000000000000000000",
    ] {
    guard @json.parse(s) is Number(v, repr=None) else {
      fail("expected +0.0 with repr=None")
    }
    assert_eq(v.reinterpret_as_int64(), 0L)
  }
  for
    s in [
      "-0." + "0".repeat(99999) + "1e99675",
      "-0." + "0".repeat(99999) + "1e-1000000000000000000",
      "-1" + "0".repeat(99999) + "e-1000000",
      "-1" + "0".repeat(99999) + "e-1000000000000000000",
      "-0." + "0".repeat(99999) + "0e1000000000000000000",
      "-0." + "0".repeat(99999) + "0e-1000000000000000000",
      "-0." + "0".repeat(99999) + "12345678901234567890e-1000000000000000000",
    ] {
    guard @json.parse(s) is Number(v, repr=None) else {
      fail("expected -0.0 with repr=None")
    }
    assert_true(v == 0.0 && v.reinterpret_as_int64() < 0L)
  }

  // Exact cancellation at Double subnormal & max boundaries
  let min_subnormal = "0." + "0".repeat(99999) + "5e99676"
  guard @json.parse(min_subnormal) is Number(v, repr=None) else {
    fail("expected subnormal 5e-324")
  }
  assert_eq(v.reinterpret_as_uint64(), 1UL)

  let max_pow10 = "0." + "0".repeat(99999) + "1e100308"
  guard @json.parse(max_pow10) is Number(v, repr=None) else {
    fail("expected finite 1e308")
  }
  assert_eq(v, 1.0e308)

  let over_pow10 = "0." + "0".repeat(99999) + "1e100309"
  guard @json.parse(over_pow10) is Number(v, repr=Some(r)) else {
    fail("expected Infinity at 1e309")
  }
  assert_true(v == @double.infinity)
  assert_eq(r, over_pow10)

  // preserve_number_repr=true retains literal text across zero, underflow, overflow
  for s in [huge_pos_frac, tiny_neg_frac, zero_neg] {
    guard @json.parse(s, preserve_number_repr=true) is Number(_, repr=Some(r)) else {
      fail("expected preserved repr")
    }
    assert_eq(r, s)
  }
}
