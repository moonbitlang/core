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
test "defensive bounds on non-scalar code points and empty tables" {
  // Empty table guards
  let empty16 : ReadOnlyArray[UInt16] = []
  let empty32 : ReadOnlyArray[UInt32] = []
  assert_false(in_r16(empty16, 0x0100))
  assert_false(in_r32(empty32, 0x10000U))

  // Surrogates and out-of-range code points tested directly via integer helpers
  // (avoids calling Int32::unsafe_to_char on non-scalar values).
  let non_scalars : ReadOnlyArray[UInt32] = [
    0xD800U, 0xDBFFU, 0xDC00U, 0xDFFFU, 0x110000U, 0xFFFFFFFFU,
  ]
  for code in non_scalars {
    assert_false(in_range(letter_r16, letter_r32, code))
    assert_false(in_range(digit_r16, digit_r32, code))
    assert_false(in_range(number_r16, number_r32, code))
    assert_false(in_range(upper_r16, upper_r32, code))
    assert_false(in_range(lower_r16, lower_r32, code))
    assert_false(in_range(punct_r16, punct_r32, code))
    assert_false(in_range(symbol_r16, symbol_r32, code))
    assert_false(in_range(mark_r16, mark_r32, code))
    assert_false(is_zs_non_latin(code))
    assert_false(is_print_non_latin(code))
    assert_true(lookup_case_index(code.reinterpret_as_int()) == -1)
    if code <= 0xFFFFU {
      assert_true(lookup_orbit(code.to_uint16()) == -1)
    }
  }
}
