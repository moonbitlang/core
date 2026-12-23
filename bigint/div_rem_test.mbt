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
test "div_rem signed quotient and remainder" {
  let cases : Array[
    (@bigint.BigInt, @bigint.BigInt, @bigint.BigInt, @bigint.BigInt),
  ] = [
    (BigInt(0), BigInt(5), BigInt(0), BigInt(0)),
    (BigInt(0), BigInt(-5), BigInt(0), BigInt(0)),
    (BigInt(3), BigInt(5), BigInt(0), BigInt(3)),
    (BigInt(-3), BigInt(5), BigInt(0), BigInt(-3)),
    (BigInt(3), BigInt(-5), BigInt(0), BigInt(3)),
    (BigInt(-3), BigInt(-5), BigInt(0), BigInt(-3)),
    (BigInt(5), BigInt(5), BigInt(1), BigInt(0)),
    (BigInt(-5), BigInt(5), BigInt(-1), BigInt(0)),
    (BigInt(5), BigInt(-5), BigInt(-1), BigInt(0)),
    (BigInt(-5), BigInt(-5), BigInt(1), BigInt(0)),
    (BigInt(42), BigInt(1), BigInt(42), BigInt(0)),
    (BigInt(-42), BigInt(1), BigInt(-42), BigInt(0)),
    (BigInt(42), BigInt(-1), BigInt(-42), BigInt(0)),
    (BigInt(-42), BigInt(-1), BigInt(42), BigInt(0)),
    (BigInt(7), BigInt(3), BigInt(2), BigInt(1)),
    (BigInt(-7), BigInt(3), BigInt(-2), BigInt(-1)),
    (BigInt(7), BigInt(-3), BigInt(-2), BigInt(1)),
    (BigInt(-7), BigInt(-3), BigInt(2), BigInt(-1)),
    (BigInt(9), BigInt(3), BigInt(3), BigInt(0)),
    (BigInt(-9), BigInt(3), BigInt(-3), BigInt(0)),
    (BigInt(9), BigInt(-3), BigInt(-3), BigInt(0)),
    (BigInt(-9), BigInt(-3), BigInt(3), BigInt(0)),
    (
      BigInt(123456789012345678901234567890123456789),
      BigInt(9876543210987654321),
      BigInt(12499999886093750001),
      BigInt(5420524680542052468),
    ),
    (
      BigInt(-123456789012345678901234567890123456789),
      BigInt(9876543210987654321),
      BigInt(-12499999886093750001),
      BigInt(-5420524680542052468),
    ),
    (
      BigInt(123456789012345678901234567890123456789),
      BigInt(-9876543210987654321),
      BigInt(-12499999886093750001),
      BigInt(5420524680542052468),
    ),
    (
      BigInt(-123456789012345678901234567890123456789),
      BigInt(-9876543210987654321),
      BigInt(12499999886093750001),
      BigInt(-5420524680542052468),
    ),
  ]
  for row in cases {
    let (a, b, expected_q, expected_r) = row
    let (q, r) = a.div_rem(b)
    assert_eq(q, expected_q)
    assert_eq(r, expected_r)
    assert_eq(q * b + r, a)
    assert_eq(r.abs() < b.abs(), true)
    assert_eq(q, a / b)
    assert_eq(r, a % b)
  }
}

///|
test "div_rem with divisors exceeding 64 and 128 bits" {
  let p64 = @bigint.BigInt(1) << 64
  let b64p = p64 + BigInt(1)
  // (2^64 + 1) * 2^64 = 2^128 + 2^64, so the quotient is exactly 2^64.
  let exact = p64 * b64p
  @debug.debug_inspect(exact.div_rem(b64p), content="(18446744073709551616, 0)")
  @debug.debug_inspect(
    (exact + BigInt(1)).div_rem(b64p),
    content="(18446744073709551616, 1)",
  )
  @debug.debug_inspect(
    (-(exact + BigInt(1))).div_rem(b64p),
    content="(-18446744073709551616, -1)",
  )
  @debug.debug_inspect(
    (exact + BigInt(1)).div_rem(-b64p),
    content="(-18446744073709551616, 1)",
  )
  @debug.debug_inspect(
    (-(exact + BigInt(1))).div_rem(-b64p),
    content="(18446744073709551616, -1)",
  )

  // Divisor exceeding 128 bits: 2^128 + 1.
  let p128 = @bigint.BigInt(1) << 128
  let b128p = p128 + BigInt(1)
  let square = b128p * b128p
  @debug.debug_inspect(
    square.div_rem(b128p),
    content="(340282366920938463463374607431768211457, 0)",
  )
  @debug.debug_inspect(
    (square + BigInt(1)).div_rem(b128p),
    content="(340282366920938463463374607431768211457, 1)",
  )
  @debug.debug_inspect(
    (-(square + BigInt(1))).div_rem(-b128p),
    content="(340282366920938463463374607431768211457, -1)",
  )
}
