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
// A scalar specification independent of the batched digit validation and
// conversion. Arithmetic deliberately wraps, as it does in parse_digits.
fn parse_digits_scalar(
  s : StringView,
  initial : UInt64,
) -> (StringView, UInt64, Int32) {
  let mut offset = 0
  let mut value = initial
  let mut digits = 0
  while offset < s.length() {
    let code = s[offset].to_int()
    if code >= '0' && code <= '9' {
      value = value * 10UL + (code - '0').to_uint64()
      digits += 1
    } else if code != '_' {
      break
    }
    offset += 1
  }
  (s[offset:], value, digits)
}

///|
fn observe_digits(
  s : StringView,
  initial : UInt64,
) -> (StringView, UInt64, Int32) {
  let result = parse_digits(s, initial)
  (result.rest, result.mantissa, result.digits)
}

///|
fn describe_digit_parse(s : StringView, initial : UInt64) -> String {
  let (rest, value, digits) = observe_digits(s, initial)
  "\{rest}|\{value}|\{digits}"
}

///|
test "parse_digits batches preserve remainder, digit count, and wrapping" {
  inspect(describe_digit_parse("12345678tail", 0UL), content="tail|12345678|8")
  inspect(
    describe_digit_parse("1234567_89012345_6e2", 12UL),
    content="e2|121234567890123456|16",
  )
  inspect(
    describe_digit_parse("18446744073709551615", 0UL),
    content="|18446744073709551615|20",
  )
  inspect(describe_digit_parse("18446744073709551616", 0UL), content="|0|20")
  inspect(
    describe_digit_parse("8446744073709551615", 1UL),
    content="|18446744073709551615|19",
  )
  let samples : FixedArray[String] = [
    "012345678901234567890123456789012345678901234567890123456789012345",
    "0".repeat(66),
    "9".repeat(66),
  ]
  let initials : FixedArray[UInt64] = [
    0UL, 1UL, 1234567890123456789UL, 18446744073709551615UL,
  ]
  for sample in samples {
    // This includes 7/8/9, 15/16/17, 19/20, and successive batch boundaries.
    for length in 0..<=sample.length() {
      let view = sample[:length]
      for initial in initials {
        @test.assert_eq(
          observe_digits(view, initial),
          parse_digits_scalar(view, initial),
        )
      }
    }
  }
}

///|
test "parse_digits validates every lane before consuming a batch" {
  let digits = "1234567890123456789012345"
  let separators : FixedArray[String] = [
    ".",
    "e",
    "E",
    "_",
    "__",
    "/",
    ":",
    "@",
    " ",
    "\u{0}",
    // Non-ASCII code units whose low byte resembles an ASCII digit must not
    // become digits when the UTF-16 input is packed into a machine word.
    "\u{130}",
    "\u{139}",
    "\u{230}",
    "\u{7f30}",
    "\u{802f}",
    "\u{8030}",
    "\u{8039}",
    "\u{ff30}",
    "\u{ff10}",
    "\u{661}",
    "\u{7fff}",
    "\u{8000}",
    "\u{ffff}",
    "😀",
    String::from_array([(0xd830).unsafe_to_char()]),
    String::from_array([(0xdc39).unsafe_to_char()]),
  ]
  for offset in 0..<digits.length() {
    for separator in separators {
      let source = "\{digits[:offset]}\{separator}\{digits[offset + 1:]}"
      for initial in [0UL, 18446744073709551615UL] {
        @test.assert_eq(
          observe_digits(source, initial),
          parse_digits_scalar(source, initial),
        )
      }
    }
  }
}

///|
test "parse_digits respects the bounds of offset StringViews" {
  let digits = "98765432109876543210987654321098765"
  for offset in 0..<9 {
    for length in 0..<=digits.length() {
      let prefix = "x".repeat(offset) + "🌔"
      // Valid digits outside the view expose accidental reads past its end.
      let source = "\{prefix}\{digits[:length]}99999999"
      let view = source[prefix.length():prefix.length() + length]
      @test.assert_eq(
        observe_digits(view, 17UL),
        parse_digits_scalar(view, 17UL),
      )
    }
  }
}

///|
test "parse_digits alternates separator runs and long digit batches" {
  let samples : FixedArray[String] = [
    "_".repeat(35),
    "________________1234567890123456789012345678901234567890__",
    "1234_5__6___7____8_____9123456789012345678901234567890_",
    "_1_2_3_4_5_6_7_8_9_0_12345678901234567890123456789012345678",
    "12345678____1234_________________56789012345678901234567890__",
  ]
  for sample in samples {
    // Prefixes also end immediately before, within, and after separator runs.
    for length in 0..<=sample.length() {
      for terminal in ["", ".tail", "e+2", "/123456789", "\u{130}123456789"] {
        let source = "\{sample[:length]}\{terminal}"
        for initial in [0UL, 18446744073709551615UL] {
          @test.assert_eq(
            observe_digits(source, initial),
            parse_digits_scalar(source, initial),
          )
        }
      }
    }
  }
}

///|
test "parse_double batched integer and fractional mantissas" {
  let cases : FixedArray[(String, Double)] = [
    ("1234567", 1234567.0),
    ("12345678", 12345678.0),
    ("123456789", 123456789.0),
    ("123456789012345", 123456789012345.0),
    ("1234567890123456", 1234567890123456.0),
    ("12345678901234567", 12345678901234567.0),
    ("1234567890123456789", 1234567890123456789.0),
    ("18446744073709551615", 18446744073709551615.0),
    ("18446744073709551616", 18446744073709551616.0),
    ("18446744073709551617", 18446744073709551617.0),
    ("123456789012345678901234", 123456789012345678901234.0),
    ("0000000000000000000012345678", 12345678.0),
    ("12345678.90123456", 12345678.90123456),
    ("1234567.890123456", 1234567.890123456),
    ("123456789.01234567", 123456789.01234567),
    ("0.123456789012345678901234", 0.123456789012345678901234),
    ("0.000000000000000000001234567890123456789", 1.234567890123456789e-21),
    (
      "12345678_90123456.78901234_56789012e-8", 12345678.901234567890123456789012,
    ),
    ("1_23456789_0123456.7_89012345", 1234567890123456.789012345),
    ("-12345678.90123456e-8", -0.1234567890123456),
    ("+123456789012345678901234e-24", 0.123456789012345678901234),
    ("-00000000.00000000e20", -0.0),
    ("2.2250738585072014e-308", 2.2250738585072014e-308),
    ("4.9406564584124654e-324", 5.0e-324),
  ]
  for (source, expected) in cases {
    @test.assert_eq(
      parse_double(source).reinterpret_as_uint64(),
      expected.reinterpret_as_uint64(),
    )
    let embedded = "🌔prefix\{source}99999999"
    let view = embedded[8:8 + source.length()]
    @test.assert_eq(
      parse_double(view).reinterpret_as_uint64(),
      expected.reinterpret_as_uint64(),
    )
  }
}

///|
test "parse_double rejects non-ASCII mantissa digits in each batch lane" {
  let digits = "1234567890123456"
  for offset in 0..<digits.length() {
    for invalid in ["/", ":", "\u{130}", "\u{139}", "\u{ff10}", "😀"] {
      let source = "\{digits[:offset]}\{invalid}\{digits[offset + 1:]}"
      assert_true(
        @test.expect_error(() => parse_double(source))
        is Failure("invalid syntax"),
      )
    }
  }
}

///|
test "parse_double batches preserve the last digit at rounding midpoints" {
  // The exact midpoints are 1 + 2^-53 and 1 + 3*2^-53. Their immediate
  // decimal neighbors differ only after several complete digit batches.
  let cases : FixedArray[(String, UInt64)] = [
    (
      "100000000000000011102230246251565404236316680908203124", 0x3ff0000000000000UL,
    ),
    (
      "100000000000000011102230246251565404236316680908203125", 0x3ff0000000000000UL,
    ),
    (
      "100000000000000011102230246251565404236316680908203126", 0x3ff0000000000001UL,
    ),
    (
      "100000000000000033306690738754696212708950042724609374", 0x3ff0000000000001UL,
    ),
    (
      "100000000000000033306690738754696212708950042724609375", 0x3ff0000000000002UL,
    ),
    (
      "100000000000000033306690738754696212708950042724609376", 0x3ff0000000000002UL,
    ),
  ]
  for (digits, expected_bits) in cases {
    let sources : FixedArray[String] = [
      "\{digits}e-53",
      "\{digits[:1]}.\{digits[1:]}",
      "00000000\{digits}e-53",
    ]
    for source in sources {
      @test.assert_eq(
        parse_double(source).reinterpret_as_uint64(),
        expected_bits,
      )
      // Separators interrupt batches near both the eight-digit and the
      // nineteen-significant-digit boundaries, without changing the value.
      for offset in [7, 8, 9, 15, 16, 17, 19, 20, 21, 47, 48, 49] {
        let separated = "\{source[:offset]}_\{source[offset:]}"
        @test.assert_eq(
          parse_double(separated).reinterpret_as_uint64(),
          expected_bits,
        )
      }
    }
  }
}
