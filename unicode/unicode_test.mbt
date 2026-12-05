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
const FNV64_OFFSET : UInt64 = 14695981039346656037UL

///|
const FNV64_PRIME : UInt64 = 1099511628211UL

///|
fn fnv64_bool(h : UInt64, b : Bool) -> UInt64 {
  (h ^ (if b { 1UL } else { 0UL })) * FNV64_PRIME
}

///|
fn fnv64_char(h : UInt64, c : Char) -> UInt64 {
  let u = c.to_uint()
  let h1 = (h ^ (u & 0xFFU).to_uint64()) * FNV64_PRIME
  let h2 = (h1 ^ ((u >> 8) & 0xFFU).to_uint64()) * FNV64_PRIME
  (h2 ^ ((u >> 16) & 0xFFU).to_uint64()) * FNV64_PRIME
}

///|
test "exhaustive parity with Go 1.26.5 across all 1,112,064 Unicode scalars" {
  let mut h_letter = FNV64_OFFSET
  let mut h_digit = FNV64_OFFSET
  let mut h_number = FNV64_OFFSET
  let mut h_space = FNV64_OFFSET
  let mut h_upper = FNV64_OFFSET
  let mut h_lower = FNV64_OFFSET
  let mut h_title = FNV64_OFFSET
  let mut h_punct = FNV64_OFFSET
  let mut h_symbol = FNV64_OFFSET
  let mut h_mark = FNV64_OFFSET
  let mut h_control = FNV64_OFFSET
  let mut h_graphic = FNV64_OFFSET
  let mut h_print = FNV64_OFFSET
  let mut h_to_upper = FNV64_OFFSET
  let mut h_to_lower = FNV64_OFFSET
  let mut h_to_title = FNV64_OFFSET
  let mut h_simple_fold = FNV64_OFFSET

  let mut n_scalars = 0
  let mut n_letter = 0
  let mut n_digit = 0
  let mut n_number = 0
  let mut n_space = 0
  let mut n_upper = 0
  let mut n_lower = 0
  let mut n_title = 0
  let mut n_punct = 0
  let mut n_symbol = 0
  let mut n_mark = 0
  let mut n_control = 0
  let mut n_graphic = 0
  let mut n_print = 0
  let mut n_to_upper = 0
  let mut n_to_lower = 0
  let mut n_to_title = 0
  let mut n_simple_fold = 0

  for code in 0..<=0x10FFFF {
    if code >= 0xD800 && code <= 0xDFFF {
      continue
    }
    n_scalars += 1
    let c = code.unsafe_to_char()

    let v_letter = @unicode.is_letter(c)
    let v_digit = @unicode.is_digit(c)
    let v_number = @unicode.is_number(c)
    let v_space = @unicode.is_space(c)
    let v_upper = @unicode.is_upper(c)
    let v_lower = @unicode.is_lower(c)
    let v_title = @unicode.is_title(c)
    let v_punct = @unicode.is_punct(c)
    let v_symbol = @unicode.is_symbol(c)
    let v_mark = @unicode.is_mark(c)
    let v_control = @unicode.is_control(c)
    let v_graphic = @unicode.is_graphic(c)
    let v_print = @unicode.is_print(c)

    // Algebraic invariants
    assert_true(!v_digit || v_number)
    assert_true(!(v_upper || v_lower || v_title) || v_letter)
    assert_true(!v_print || v_graphic)
    assert_true(!v_control || (!v_graphic && !v_print))

    if v_letter {
      n_letter += 1
    }
    if v_digit {
      n_digit += 1
    }
    if v_number {
      n_number += 1
    }
    if v_space {
      n_space += 1
    }
    if v_upper {
      n_upper += 1
    }
    if v_lower {
      n_lower += 1
    }
    if v_title {
      n_title += 1
    }
    if v_punct {
      n_punct += 1
    }
    if v_symbol {
      n_symbol += 1
    }
    if v_mark {
      n_mark += 1
    }
    if v_control {
      n_control += 1
    }
    if v_graphic {
      n_graphic += 1
    }
    if v_print {
      n_print += 1
    }

    h_letter = fnv64_bool(h_letter, v_letter)
    h_digit = fnv64_bool(h_digit, v_digit)
    h_number = fnv64_bool(h_number, v_number)
    h_space = fnv64_bool(h_space, v_space)
    h_upper = fnv64_bool(h_upper, v_upper)
    h_lower = fnv64_bool(h_lower, v_lower)
    h_title = fnv64_bool(h_title, v_title)
    h_punct = fnv64_bool(h_punct, v_punct)
    h_symbol = fnv64_bool(h_symbol, v_symbol)
    h_mark = fnv64_bool(h_mark, v_mark)
    h_control = fnv64_bool(h_control, v_control)
    h_graphic = fnv64_bool(h_graphic, v_graphic)
    h_print = fnv64_bool(h_print, v_print)

    let u = @unicode.to_upper(c)
    let l = @unicode.to_lower(c)
    let t = @unicode.to_title(c)
    let f = @unicode.simple_fold(c)

    if u != c {
      n_to_upper += 1
    }
    if l != c {
      n_to_lower += 1
    }
    if t != c {
      n_to_title += 1
    }
    if f != c {
      n_simple_fold += 1
      // Verify simple_fold forms a finite cycle back to c
      let mut cur = f
      let mut steps = 1
      while cur != c && steps < 8 {
        cur = @unicode.simple_fold(cur)
        steps += 1
      }
      assert_eq(cur, c)
    }

    h_to_upper = fnv64_char(h_to_upper, u)
    h_to_lower = fnv64_char(h_to_lower, l)
    h_to_title = fnv64_char(h_to_title, t)
    h_simple_fold = fnv64_char(h_simple_fold, f)
  }

  assert_eq(n_scalars, 1112064)

  // Golden counts and FNV-1a 64-bit hashes from Go 1.26.5 (Unicode 15.0.0)
  assert_eq(n_letter, 136104)
  assert_eq(h_letter, 0x5B08A90B2475CBC5UL)
  assert_eq(n_digit, 680)
  assert_eq(h_digit, 0x3873769427CC346DUL)
  assert_eq(n_number, 1831)
  assert_eq(h_number, 0x583135DDEDB719CAUL)
  assert_eq(n_space, 25)
  assert_eq(h_space, 0x6456EA463BE947ACUL)
  assert_eq(n_upper, 1831)
  assert_eq(h_upper, 0xD72161F109A48DC8UL)
  assert_eq(n_lower, 2233)
  assert_eq(h_lower, 0x89B2A41F0421BAF8UL)
  assert_eq(n_title, 31)
  assert_eq(h_title, 0xE5C2807C98CB7A38UL)
  assert_eq(n_punct, 842)
  assert_eq(h_punct, 0x3AEC152859074453UL)
  assert_eq(n_symbol, 7770)
  assert_eq(h_symbol, 0x30E3B7E2980600FBUL)
  assert_eq(n_mark, 2450)
  assert_eq(h_mark, 0xFBE0AAEAFCE11467UL)
  assert_eq(n_control, 65)
  assert_eq(h_control, 0x583E946EEC930772UL)
  assert_eq(n_graphic, 149014)
  assert_eq(h_graphic, 0x03A1AA058D9FBA07UL)
  assert_eq(n_print, 148998)
  assert_eq(h_print, 0x23CF2C1ED4139389UL)
  assert_eq(n_to_upper, 1450)
  assert_eq(h_to_upper, 0x4250ADCE8C4C2FA3UL)
  assert_eq(n_to_lower, 1433)
  assert_eq(h_to_lower, 0xCC3367A058B3D536UL)
  assert_eq(n_to_title, 1404)
  assert_eq(h_to_title, 0x075905851EE5B01FUL)
  assert_eq(n_simple_fold, 2878)
  assert_eq(h_simple_fold, 0xDC5FFDE9EEC90945UL)
}

///|
test "ASCII and Latin-1 classification and case mapping" {
  // ASCII basics
  inspect(@unicode.is_letter('A'), content="true")
  inspect(@unicode.is_upper('A'), content="true")
  inspect(@unicode.is_lower('a'), content="true")
  inspect(@unicode.is_digit('9'), content="true")
  inspect(@unicode.is_number('9'), content="true")
  inspect(@unicode.is_space(' '), content="true")
  inspect(@unicode.is_space('\t'), content="true")
  inspect(@unicode.is_space('\n'), content="true")
  inspect(@unicode.is_punct('!'), content="true")
  inspect(@unicode.is_symbol('$'), content="true")
  inspect(@unicode.is_control('\u{0000}'), content="true")
  inspect(@unicode.is_control('\u{007F}'), content="true")
  inspect(@unicode.is_graphic(' '), content="true")
  inspect(@unicode.is_print(' '), content="true")
  inspect(@unicode.is_graphic('\n'), content="false")
  inspect(@unicode.is_print('\n'), content="false")

  // Latin-1 special cases: ß, µ, ÿ, À, ª, º, ², ×, NEL, NBSP
  inspect(@unicode.is_lower('ß'), content="true")
  inspect(@unicode.to_upper('ß'), content="ß")
  inspect(@unicode.to_title('ß'), content="ß")
  inspect(@unicode.simple_fold('ß'), content="ẞ")
  inspect(@unicode.simple_fold('ẞ'), content="ß")

  inspect(@unicode.is_lower('µ'), content="true")
  inspect(@unicode.to_upper('µ'), content="Μ")
  inspect(@unicode.to_title('µ'), content="Μ")
  inspect(@unicode.to_lower('µ'), content="µ")

  inspect(@unicode.is_lower('ÿ'), content="true")
  inspect(@unicode.to_upper('ÿ'), content="Ÿ")
  inspect(@unicode.to_title('ÿ'), content="Ÿ")

  inspect(@unicode.is_upper('À'), content="true")
  inspect(@unicode.to_lower('À'), content="à")
  inspect(@unicode.to_upper('à'), content="À")

  // Lo letters in Latin-1: neither upper nor lower
  inspect(@unicode.is_letter('ª'), content="true")
  inspect(@unicode.is_upper('ª'), content="false")
  inspect(@unicode.is_lower('ª'), content="false")
  inspect(@unicode.is_letter('º'), content="true")
  inspect(@unicode.is_upper('º'), content="false")
  inspect(@unicode.is_lower('º'), content="false")

  // Non-decimal numbers and symbols in Latin-1
  inspect(@unicode.is_number('²'), content="true")
  inspect(@unicode.is_digit('²'), content="false")
  inspect(@unicode.is_number('½'), content="true")
  inspect(@unicode.is_digit('½'), content="false")
  inspect(@unicode.is_symbol('×'), content="true")
  inspect(@unicode.is_symbol('÷'), content="true")
  inspect(@unicode.is_punct('¡'), content="true")

  // NEL (U+0085) and NBSP (U+00A0)
  inspect(@unicode.is_control('\u{0085}'), content="true")
  inspect(@unicode.is_space('\u{0085}'), content="true")
  inspect(@unicode.is_graphic('\u{0085}'), content="false")
  inspect(@unicode.is_space('\u{00A0}'), content="true")
  inspect(@unicode.is_graphic('\u{00A0}'), content="true")
  inspect(@unicode.is_print('\u{00A0}'), content="false")
}

///|
test "Greek, Cyrillic, CJK, Arabic, Devanagari, Emoji, and Title case" {
  // Greek: Σ / σ / ς
  inspect(@unicode.is_upper('Σ'), content="true")
  inspect(@unicode.is_lower('σ'), content="true")
  inspect(@unicode.is_lower('ς'), content="true")
  inspect(@unicode.to_lower('Σ'), content="σ")
  inspect(@unicode.to_upper('σ'), content="Σ")
  inspect(@unicode.to_upper('ς'), content="Σ")

  // Cyrillic
  inspect(@unicode.is_upper('Ж'), content="true")
  inspect(@unicode.to_lower('Ж'), content="ж")
  inspect(@unicode.to_upper('ё'), content="Ё")

  // CJK
  inspect(@unicode.is_letter('中'), content="true")
  inspect(@unicode.is_upper('中'), content="false")
  inspect(@unicode.is_lower('中'), content="false")
  inspect(@unicode.is_punct('。'), content="true")
  inspect(@unicode.is_space('\u{3000}'), content="true")
  inspect(@unicode.is_graphic('\u{3000}'), content="true")
  inspect(@unicode.is_print('\u{3000}'), content="false")
  inspect(@unicode.is_letter('𠀀'), content="true")

  // Arabic & Devanagari
  inspect(@unicode.is_letter('ع'), content="true")
  inspect(@unicode.is_digit('٠'), content="true")
  inspect(@unicode.is_punct('،'), content="true")
  inspect(@unicode.is_letter('अ'), content="true")
  inspect(@unicode.is_digit('०'), content="true")
  inspect(@unicode.is_mark('\u{093E}'), content="true")
  inspect(@unicode.is_mark('\u{0301}'), content="true")
  inspect(@unicode.is_print('\u{0301}'), content="true")

  // Title case digraphs and Greek polytonic
  inspect(@unicode.is_title('ǅ'), content="true")
  inspect(@unicode.is_letter('ǅ'), content="true")
  inspect(@unicode.is_upper('ǅ'), content="false")
  inspect(@unicode.is_lower('ǅ'), content="false")
  inspect(@unicode.to_title('ǆ'), content="ǅ")
  inspect(@unicode.to_upper('ǅ'), content="Ǆ")
  inspect(@unicode.to_lower('ǅ'), content="ǆ")
  inspect(@unicode.is_title('ᾈ'), content="true")
  inspect(@unicode.to_title('ᾀ'), content="ᾈ")

  // Supplementary plane: Deseret, Adlam, Emoji, Math Bold Digit
  inspect(@unicode.is_upper('𐐀'), content="true")
  inspect(@unicode.to_lower('𐐀'), content="𐐨")
  inspect(@unicode.to_upper('𐐨'), content="𐐀")
  inspect(@unicode.is_upper('𞤀'), content="true")
  inspect(@unicode.to_lower('𞤀'), content="𞤢")
  inspect(@unicode.is_digit('𝟎'), content="true")
  inspect(@unicode.is_symbol('😀'), content="true")
  inspect(@unicode.is_graphic('😀'), content="true")
  inspect(@unicode.is_print('😀'), content="true")
  inspect(@unicode.is_letter('😀'), content="false")
}

///|
test "simple_fold equivalence cycles" {
  // K -> k -> K (U+212A Kelvin sign) -> K
  inspect(@unicode.simple_fold('K'), content="k")
  inspect(@unicode.simple_fold('k'), content="K")
  inspect(@unicode.simple_fold('K'), content="K")

  // S -> s -> ſ (U+017F long s) -> S
  inspect(@unicode.simple_fold('S'), content="s")
  inspect(@unicode.simple_fold('s'), content="ſ")
  inspect(@unicode.simple_fold('ſ'), content="S")

  // Σ -> ς -> σ -> Σ
  inspect(@unicode.simple_fold('Σ'), content="ς")
  inspect(@unicode.simple_fold('ς'), content="σ")
  inspect(@unicode.simple_fold('σ'), content="Σ")

  // Å -> å -> Å (U+212B Angstrom sign) -> Å
  inspect(@unicode.simple_fold('Å'), content="å")
  inspect(@unicode.simple_fold('å'), content="Å")
  inspect(@unicode.simple_fold('Å'), content="Å")

  // µ -> Μ -> μ -> µ
  inspect(@unicode.simple_fold('µ'), content="Μ")
  inspect(@unicode.simple_fold('Μ'), content="μ")
  inspect(@unicode.simple_fold('μ'), content="µ")

  // Ǆ -> ǅ -> ǆ -> Ǆ
  inspect(@unicode.simple_fold('Ǆ'), content="ǅ")
  inspect(@unicode.simple_fold('ǅ'), content="ǆ")
  inspect(@unicode.simple_fold('ǆ'), content="Ǆ")

  // Unmapped characters return themselves
  inspect(@unicode.simple_fold('1'), content="1")
  inspect(@unicode.simple_fold('中'), content="中")
  inspect(@unicode.simple_fold('😀'), content="😀")
}
