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
let min_19digit_int : UInt64 = 100_0000_0000_0000_0000UL

///|
priv struct Number {
  exponent : Int64
  mantissa : UInt64
  negative : Bool
  many_digits : Bool
}

///|
// A value return avoids allocating a result tuple on native/Wasm backends.
#valtype
priv struct ParsedDigits {
  rest : StringView
  mantissa : UInt64
  digits : Int32
}

///|
// A direct scalar scan is faster for short fractions and separators on JS.
// Keep this small loop local to avoid adding a call on the scanning hot path.
#cfg(target="js")
fn parse_digits(s : StringView, x : UInt64) -> ParsedDigits {
  let data = s.data()
  let start = s.start_offset()
  let end = start + s.length()
  let mut index = start
  let mut mantissa = x
  let mut digits = 0
  while index < end {
    let ch = data.unsafe_get(index).to_int()
    let digit = (ch - '0').reinterpret_as_uint()
    if digit <= 9U {
      mantissa = mantissa * 10UL + digit.to_uint64()
      digits += 1
    } else if ch != '_' {
      break
    }
    index += 1
  }
  { rest: data.unsafe_view(start=index, end~), mantissa, digits, }
}

///|
// The caller must ensure that at least four code units remain at index.
// Returns -1 if any of the four code units is not an ASCII digit.
// Adapts fast_float's SWAR digit check to 16-bit UTF-16 lanes:
// https://github.com/fastfloat/fast_float/blob/main/include/fast_float/ascii_number.h
#cfg(not(target="js"))
#inline
fn try_parse_4digits(data : String, index : Int32) -> Int32 {
  // Keep all 16 bits of each UTF-16 code unit when validating the pairs.
  // UInt32 packing keeps the SWAR arithmetic within 32 bits.
  let first = data.unsafe_get(index).to_uint() |
    (data.unsafe_get(index + 1).to_uint() << 16)
  let second = data.unsafe_get(index + 2).to_uint() |
    (data.unsafe_get(index + 3).to_uint() << 16)
  let first_digits = first - 0x00300030U
  let second_digits = second - 0x00300030U
  // Per lane, 0x7FC6 = 0x8000 - ('9' + 1), and 0x0030 = '0'.
  // Valid lanes neither carry into nor borrow from the next lane, so the
  // first invalid lane always sets a high bit, including for non-ASCII units.
  guard (
      (
        (first + 0x7FC67FC6U) |
        first_digits |
        (second + 0x7FC67FC6U) |
        second_digits
      ) &
      0x80008000U
    ) ==
    0U else {
    return -1
  }
  // The high lane of each wrapping product holds d0*10 + d1; the combined
  // value is at most 9999.
  let first_value = (first_digits * 0x000A0001U) >> 16
  let second_value = (second_digits * 0x000A0001U) >> 16
  (first_value * 100U + second_value).reinterpret_as_int()
}

///|
/// Returns the remaining slice, the parsed number, and the number of digits parsed.
#cfg(not(target="js"))
fn parse_digits(s : StringView, x : UInt64) -> ParsedDigits {
  // Keep short mantissas off the batch-probing path, and small enough to inline.
  if s.length() < 8 {
    parse_digits_short(s, x)
  } else {
    parse_digits_batched(s, x)
  }
}

///|
// The caller provides fewer than eight code units, hence at most seven digits.
#cfg(not(target="js"))
fn parse_digits_short(s : StringView, x : UInt64) -> ParsedDigits {
  let data = s.data()
  let start = s.start_offset()
  let end = start + s.length()
  let mut index = start
  let mut digits = 0
  // Accumulate in UInt32 before a single UInt64 merge.
  let mut short_value = 0U
  while index < end {
    let ch = data.unsafe_get(index).to_int()
    let digit = (ch - '0').reinterpret_as_uint()
    if digit <= 9U {
      short_value = short_value * 10U + digit
      digits += 1
    } else if ch != '_' {
      break
    }
    index += 1
  }
  {
    rest: data.unsafe_view(start=index, end~),
    mantissa: append_short_digits(x, short_value, digits),
    digits,
  }
}

///|
#cfg(not(target="js"))
#inline
fn append_short_digits(
  x : UInt64,
  short_value : UInt32,
  digits : Int32,
) -> UInt64 {
  if digits == 0 {
    x
  } else {
    let value = short_value.to_uint64()
    if x == 0UL {
      value
    } else {
      x * int_pow10[digits] + value
    }
  }
}

///|
// Two 4-digit SWAR blocks form one 8-digit accumulator update, followed by a
// scalar tail, as in Rust's dec2flt parser:
// https://github.com/rust-lang/rust/blob/1.83.0/library/core/src/num/dec2flt/parse.rs
#cfg(not(target="js"))
fn parse_digits_batched(s : StringView, x : UInt64) -> ParsedDigits {
  let data = s.data()
  let start = s.start_offset()
  let end = start + s.length()
  let mut index = start
  let mut x = x
  while end - index >= 4 {
    let first = try_parse_4digits(data, index)
    guard first >= 0 else { break }
    if end - index >= 8 {
      let second = try_parse_4digits(data, index + 4)
      if second >= 0 {
        x = x * 100000000UL + (first * 10000 + second).to_uint64()
        index += 8
        continue
      }
    }
    x = x * 10000UL + first.to_uint64()
    index += 4
    break
  }
  // After the first separator or short block, finish without probing again.
  let mut digits = index - start
  while index < end {
    let ch = data.unsafe_get(index).to_int()
    let digit = (ch - '0').reinterpret_as_uint()
    if digit <= 9U {
      x = x * 10UL + digit.to_uint64()
      digits += 1
    } else if ch != '_' {
      break
    }
    index += 1
  }
  { rest: data.unsafe_view(start=index, end~), mantissa: x, digits, }
}

///|
fn try_parse_19digits(
  s : StringView,
  x : UInt64,
) -> (StringView, UInt64, Int32) {
  for s = s, x = x, len = 0 {
    match s {
      // no overflows here
      ['0'..<='9' as ch, .. rest] if x < min_19digit_int =>
        continue rest,
          x * 10UL + (ch.to_int() - '0').reinterpret_as_uint().to_uint64(),
          len + 1
      ['_', .. rest] => continue rest, x, len
      s => break (s, x, len)
    }
  }
}

///|
fn parse_scientific(s : StringView) -> (StringView, Int64)? {
  let mut s = s
  let exp_num = 0L
  let mut neg_exp = false
  if s is ['+' | '-' as ch, .. rest] {
    neg_exp = ch == '-'
    s = rest
  }
  if s is ['0'..<='9', ..] {
    let (s, exp_num, _) = s.fold_digits(exp_num, (digit, exp_num : Int64) => {
      if exp_num < 0x10000L {
        10L * exp_num + digit.to_int64() // no overflows here
      } else {
        exp_num
      }
    })
    if neg_exp {
      Some((s, -exp_num))
    } else {
      Some((s, exp_num))
    }
  } else {
    None
  }
}

///|
/// Parse the number from the string, raising `Failure` if invalid.
fn parse_number(s : StringView) -> Number? raise {
  let start = s

  // handle optional +/- sign
  let (s, negative) = match s {
    ['-', .. rest] => (rest, true)
    ['+', .. rest] | rest => (rest, false)
  }
  if s.is_empty() {
    return None
  }

  // parse initial digits before dot
  let { rest: s, mantissa, digits: consumed, } = parse_digits(s, 0UL)
  let mut mantissa = mantissa
  let mut s = s
  let mut n_digits = consumed

  // handle dot with the following digits
  let mut n_after_dot = 0
  let mut exponent = 0L
  if s is ['.', .. rest] {
    s = rest
    let { rest: new_s, mantissa: new_mantissa, digits: consumed_digit, } = parse_digits(
      s, mantissa,
    )
    s = new_s
    mantissa = new_mantissa
    n_after_dot = consumed_digit
    exponent = -n_after_dot.to_int64()
  }
  n_digits += n_after_dot
  if n_digits == 0 {
    return None
  }

  // handle scientific format
  let mut exp_number = 0L
  if s is ['e' | 'E', .. rest] {
    let (new_s, exp_number_val) = match parse_scientific(rest) {
      Some(res) => res
      None => return None
    }
    s = new_s
    exp_number = exp_number_val
    exponent += exp_number
  }
  guard s is "" else { syntax_err() }

  // handle uncommon case with many digits
  if n_digits <= 19 {
    return Some({ exponent, mantissa, negative, many_digits: false, })
  }
  n_digits -= 19
  let mut many_digits = false
  for s = start {
    match s {
      ['0' | '.' as ch, .. rest] => {
        n_digits -= (ch.to_int() - 46) / 2 // '0' = b'.' + 2
        continue rest
      }
      _ => break
    }
  }
  if n_digits > 0 {
    // at this point we have more than 19 significant digits, let's try again
    many_digits = true
    mantissa = 0UL
    let s = start
    let (s, new_mantissa, consumed_digit) = try_parse_19digits(s, mantissa)
    mantissa = new_mantissa
    exponent = (if mantissa >= min_19digit_int {
      consumed_digit // big int
    } else {
      // fractional component, skip the '.'
      guard s is [_, .. s] else { return None }
      let (_, new_mantissa, consumed_digit) = try_parse_19digits(s, mantissa)
      mantissa = new_mantissa
      consumed_digit
    }).to_int64()
    exponent += exp_number
  } // add back the explicit part
  Some({ exponent, mantissa, negative, many_digits, })
}

///|
/// Parse the number from the string, raising `Failure` if invalid.
fn parse_inf_nan(rest : StringView) -> Double raise {
  let (pos, rest) = match rest {
    ['-', .. rest] => (false, rest)
    ['+', .. rest] | rest => (true, rest)
  }
  lexmatch rest with longest {
    re"^(?i:nan)$" => @double.not_a_number
    re"^(?i:inf(inity)?)$" =>
      if pos {
        @double.infinity
      } else {
        @double.neg_infinity
      }
    _ => syntax_err()
  }
}

///|
/// Returns None if the multiplication might overflow (there are some false-negative corner cases).
/// Otherwise, returns Some(m), where m = a * b.
/// WARNING: Note this function is only used internally in the strconv module,
/// the current implementation is not completely safe against overflows.
fn checked_mul(a : UInt64, b : UInt64) -> UInt64? {
  if a == 0UL || b == 0UL {
    return Some(0UL)
  }
  if a == 1UL {
    return Some(b)
  }
  if b == 1UL {
    return Some(a)
  }
  // Can only multiply by 1 or 0, which is handled above.
  if b.clz() == 0 || a.clz() == 0 {
    return None
  }
  let quotient : UInt64 = @uint64.MAX_VALUE / b
  if a > quotient {
    return None
  }
  Some(a * b)
}
