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
const CASE_UPPER : Int32 = 0

///|
const CASE_LOWER : Int32 = 1

///|
const CASE_TITLE : Int32 = 2

///|
fn in_r16(table : ReadOnlyArray[UInt16], code : UInt16) -> Bool {
  let count = table.length() / 3
  // SAFETY: `count > 0` guarantees indices `0` and `count * 3 - 2` are within bounds.
  if count == 0 ||
    code < table.unsafe_get(0) ||
    code > table.unsafe_get(count * 3 - 2) {
    return false
  }
  for lo = 0, hi = count; lo < hi; {
    let mid = (lo + hi) >> 1
    let idx = mid * 3
    // SAFETY: `mid < count`, so `idx`, `idx + 1`, `idx + 2` are in bounds.
    let range_lo = table.unsafe_get(idx)
    let range_hi = table.unsafe_get(idx + 1)
    if code < range_lo {
      continue lo, mid
    } else if code > range_hi {
      continue mid + 1, hi
    } else {
      let stride = table.unsafe_get(idx + 2)
      return stride == 1 || (code - range_lo) % stride == 0
    }
  }
  false
}

///|
fn in_r32(table : ReadOnlyArray[UInt32], code : UInt32) -> Bool {
  let count = table.length() / 3
  // SAFETY: `count > 0` guarantees indices `0` and `count * 3 - 2` are within bounds.
  if count == 0 ||
    code < table.unsafe_get(0) ||
    code > table.unsafe_get(count * 3 - 2) {
    return false
  }
  for lo = 0, hi = count; lo < hi; {
    let mid = (lo + hi) >> 1
    let idx = mid * 3
    // SAFETY: `mid < count`, so `idx`, `idx + 1`, `idx + 2` are in bounds.
    let range_lo = table.unsafe_get(idx)
    let range_hi = table.unsafe_get(idx + 1)
    if code < range_lo {
      continue lo, mid
    } else if code > range_hi {
      continue mid + 1, hi
    } else {
      let stride = table.unsafe_get(idx + 2)
      return stride == 1U || (code - range_lo) % stride == 0U
    }
  }
  false
}

///|
#inline
fn in_range(
  r16 : ReadOnlyArray[UInt16],
  r32 : ReadOnlyArray[UInt32],
  code : UInt32,
) -> Bool {
  if code <= 0xFFFFU {
    in_r16(r16, code.to_uint16())
  } else {
    in_r32(r32, code)
  }
}

///|
#inline
fn is_zs_non_latin(code : UInt32) -> Bool {
  if code < 0x1680U || code > 0x3000U {
    false
  } else {
    code == 0x1680U ||
    (code >= 0x2000U && code <= 0x200AU) ||
    code == 0x202FU ||
    code == 0x205FU ||
    code == 0x3000U
  }
}

///|
fn is_print_non_latin(code : UInt32) -> Bool {
  in_range(letter_r16, letter_r32, code) ||
  in_range(mark_r16, mark_r32, code) ||
  in_range(number_r16, number_r32, code) ||
  in_range(punct_r16, punct_r32, code) ||
  in_range(symbol_r16, symbol_r32, code)
}

///|
fn lookup_case_index(code : Int32) -> Int32 {
  let count = case_ranges.length() / 5
  for lo = 0, hi = count; lo < hi; {
    let mid = (lo + hi) >> 1
    let idx = mid * 5
    // SAFETY: `mid < count`, so `idx` and `idx + 1` are in bounds.
    let range_lo = case_ranges.unsafe_get(idx)
    let range_hi = case_ranges.unsafe_get(idx + 1)
    if code < range_lo {
      continue lo, mid
    } else if code > range_hi {
      continue mid + 1, hi
    } else {
      return idx
    }
  }
  -1
}

///|
fn lookup_orbit(target : UInt16) -> Int32 {
  let count = case_orbit.length() >> 1
  for lo = 0, hi = count; lo < hi; {
    let mid = (lo + hi) >> 1
    // SAFETY: `mid < count`, so `mid << 1` and `(mid << 1) + 1` are in bounds.
    let from = case_orbit.unsafe_get(mid << 1)
    if from < target {
      continue mid + 1, hi
    } else if from > target {
      continue lo, mid
    } else {
      return case_orbit.unsafe_get((mid << 1) + 1).to_int()
    }
  }
  -1
}

///|
#inline
fn convert_case_at(idx : Int32, code : Int32, case_kind : Int32) -> Char {
  // SAFETY: `idx` is a valid entry start from `lookup_case_index`, and `case_kind` is 0, 1, or 2.
  let delta = case_ranges.unsafe_get(idx + 2 + case_kind)
  if delta == UPPER_LOWER {
    let lo = case_ranges.unsafe_get(idx)
    (lo + (((code - lo) & -2) | (case_kind & 1))).unsafe_to_char()
  } else {
    (code + delta).unsafe_to_char()
  }
}

///|
/// Reports whether `c` is a Unicode letter (General Category `L`).
pub fn is_letter(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_LMASK) != 0
  } else {
    in_range(letter_r16, letter_r32, code)
  }
}

///|
/// Reports whether `c` is a Unicode decimal digit (General Category `Nd`).
pub fn is_digit(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    code >= 0x30U && code <= 0x39U
  } else {
    in_range(digit_r16, digit_r32, code)
  }
}

///|
/// Reports whether `c` is a Unicode number (General Category `N`).
pub fn is_number(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_N) != 0
  } else {
    in_range(number_r16, number_r32, code)
  }
}

///|
/// Reports whether `c` is a space character as defined by Unicode's
/// `White_Space` property.
pub fn is_space(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_SPACE) != 0
  } else if code < 0x1680U || code > 0x3000U {
    false
  } else {
    code == 0x1680U ||
    (code >= 0x2000U && code <= 0x200AU) ||
    code == 0x2028U ||
    code == 0x2029U ||
    code == 0x202FU ||
    code == 0x205FU ||
    code == 0x3000U
  }
}

///|
/// Reports whether `c` is an upper-case letter (General Category `Lu`).
pub fn is_upper(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_LMASK) == P_LU
  } else {
    in_range(upper_r16, upper_r32, code)
  }
}

///|
/// Reports whether `c` is a lower-case letter (General Category `Ll`).
pub fn is_lower(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_LMASK) == P_LL
  } else {
    in_range(lower_r16, lower_r32, code)
  }
}

///|
/// Reports whether `c` is a title-case letter (General Category `Lt`).
pub fn is_title(c : Char) -> Bool {
  let code = c.to_uint()
  if code < 0x01C5U || code > 0x1FFCU {
    false
  } else {
    code == 0x01C5U ||
    code == 0x01C8U ||
    code == 0x01CBU ||
    code == 0x01F2U ||
    (code >= 0x1F88U && code <= 0x1F8FU) ||
    (code >= 0x1F98U && code <= 0x1F9FU) ||
    (code >= 0x1FA8U && code <= 0x1FAFU) ||
    code == 0x1FBCU ||
    code == 0x1FCCU ||
    code == 0x1FFCU
  }
}

///|
/// Reports whether `c` is a Unicode punctuation character (General Category `P`).
pub fn is_punct(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_P) != 0
  } else {
    in_range(punct_r16, punct_r32, code)
  }
}

///|
/// Reports whether `c` is a Unicode symbolic character (General Category `S`).
pub fn is_symbol(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_S) != 0
  } else {
    in_range(symbol_r16, symbol_r32, code)
  }
}

///|
/// Reports whether `c` is a Unicode mark character (General Category `M`).
pub fn is_mark(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    false
  } else {
    in_range(mark_r16, mark_r32, code)
  }
}

///|
/// Reports whether `c` is a control character (General Category `Cc`).
pub fn is_control(c : Char) -> Bool {
  let code = c.to_uint()
  code <= 0x9FU && (code <= 0x1FU || code >= 0x7FU)
}

///|
/// Reports whether `c` is defined as a Graphic character by Unicode
/// (General Categories `L`, `M`, `N`, `P`, `S`, and `Zs`).
pub fn is_graphic(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_GRAPHIC) != 0
  } else {
    is_print_non_latin(code) || is_zs_non_latin(code)
  }
}

///|
/// Reports whether `c` is defined as printable (General Categories `L`, `M`,
/// `N`, `P`, `S`, and ASCII space `U+0020`).
pub fn is_print(c : Char) -> Bool {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_PRINT) != 0
  } else {
    is_print_non_latin(code)
  }
}

///|
/// Maps `c` to upper case using Unicode simple (1-to-1) case mapping.
pub fn to_upper(c : Char) -> Char {
  let code = c.to_uint()
  if code <= 0x7FU {
    if code >= 0x61U && code <= 0x7AU {
      return (code - 32U).reinterpret_as_int().unsafe_to_char()
    }
    return c
  }
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    let props = latin1_props.unsafe_get(code.reinterpret_as_int())
    if (props & P_UPPER_MINUS32) != 0 {
      return (code - 32U).reinterpret_as_int().unsafe_to_char()
    }
    if (props & P_UPPER_SPECIAL) != 0 {
      return if code == 0xB5U { '\u{039C}' } else { '\u{0178}' }
    }
    return c
  }
  if code > MAX_CASE_CODE {
    return c
  }
  let code_i = code.reinterpret_as_int()
  let idx = lookup_case_index(code_i)
  if idx >= 0 {
    convert_case_at(idx, code_i, CASE_UPPER)
  } else {
    c
  }
}

///|
/// Maps `c` to lower case using Unicode simple (1-to-1) case mapping.
pub fn to_lower(c : Char) -> Char {
  let code = c.to_uint()
  if code <= 0x7FU {
    if code >= 0x41U && code <= 0x5AU {
      return (code + 32U).reinterpret_as_int().unsafe_to_char()
    }
    return c
  }
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    if (latin1_props.unsafe_get(code.reinterpret_as_int()) & P_LOWER_PLUS32) !=
      0 {
      return (code + 32U).reinterpret_as_int().unsafe_to_char()
    }
    return c
  }
  if code > MAX_CASE_CODE {
    return c
  }
  let code_i = code.reinterpret_as_int()
  let idx = lookup_case_index(code_i)
  if idx >= 0 {
    convert_case_at(idx, code_i, CASE_LOWER)
  } else {
    c
  }
}

///|
/// Maps `c` to title case using Unicode simple (1-to-1) case mapping.
pub fn to_title(c : Char) -> Char {
  let code = c.to_uint()
  if code <= 0x7FU {
    if code >= 0x61U && code <= 0x7AU {
      return (code - 32U).reinterpret_as_int().unsafe_to_char()
    }
    return c
  }
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_props` table.
    let props = latin1_props.unsafe_get(code.reinterpret_as_int())
    if (props & P_UPPER_MINUS32) != 0 {
      return (code - 32U).reinterpret_as_int().unsafe_to_char()
    }
    if (props & P_UPPER_SPECIAL) != 0 {
      return if code == 0xB5U { '\u{039C}' } else { '\u{0178}' }
    }
    return c
  }
  if code > MAX_CASE_CODE {
    return c
  }
  let code_i = code.reinterpret_as_int()
  let idx = lookup_case_index(code_i)
  if idx >= 0 {
    convert_case_at(idx, code_i, CASE_TITLE)
  } else {
    c
  }
}

///|
/// Iterates over Unicode code points equivalent to `c` under Unicode simple
/// case folding. Among the equivalent code points (including `c` itself),
/// returns the smallest code point greater than `c` if one exists, or else the
/// smallest equivalent code point.
pub fn simple_fold(c : Char) -> Char {
  let code = c.to_uint()
  if code <= 0xFFU {
    // SAFETY: `code <= 0xFFU`, within the 256-entry `latin1_fold` table.
    return latin1_fold.unsafe_get(code.reinterpret_as_int()).unsafe_to_char()
  }
  if code <= MAX_ORBIT_CODE {
    let mapped = lookup_orbit(code.to_uint16())
    if mapped >= 0 {
      return mapped.unsafe_to_char()
    }
  }
  if code > MAX_CASE_CODE {
    return c
  }
  let code_i = code.reinterpret_as_int()
  let idx = lookup_case_index(code_i)
  if idx >= 0 {
    let lower = convert_case_at(idx, code_i, CASE_LOWER)
    if lower != c {
      return lower
    }
    return convert_case_at(idx, code_i, CASE_UPPER)
  }
  c
}
