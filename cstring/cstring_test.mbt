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
fn check_terminated_invariant(cs : @cstring.CString) -> Unit raise {
  let raw = cs.as_bytes_with_nul()
  let payload = cs.as_bytes()
  assert_eq(cs.length(), payload.length())
  assert_eq(cs.is_empty(), payload.length() == 0)
  assert_eq(raw.length(), payload.length() + 1)
  assert_eq(raw[payload.length()], b'\x00')
  for i in 0..<payload.length() {
    assert_eq(raw[i], payload[i])
    assert_true(raw[i] != b'\x00')
  }
}

///|
fn expect_bytes_error(bytes : BytesView) -> @cstring.CStringError raise {
  try @cstring.CString::from_bytes(bytes) catch {
    err => err
  } noraise {
    _ => fail("expected CStringError")
  }
}

///|
fn expect_string_error(str : StringView) -> @cstring.CStringError raise {
  try @cstring.CString::from_string(str) catch {
    err => err
  } noraise {
    _ => fail("expected CStringError")
  }
}

///|
test "empty bytes and empty string" {
  let from_empty_bytes = @cstring.CString::from_bytes(b"")
  inspect(from_empty_bytes.as_bytes_with_nul(), content="b\"\\x00\"")
  inspect(from_empty_bytes.as_bytes(), content="b\"\"")
  inspect(from_empty_bytes.length(), content="0")
  inspect(from_empty_bytes.is_empty(), content="true")
  check_terminated_invariant(from_empty_bytes)

  let from_empty_slice = @cstring.CString::from_bytes(b"A\x00B"[0:0])
  inspect(from_empty_slice == from_empty_bytes, content="true")
  inspect(from_empty_slice.as_bytes_with_nul(), content="b\"\\x00\"")

  let from_empty_string = @cstring.CString::from_string("")
  inspect(from_empty_string.as_bytes_with_nul(), content="b\"\\x00\"")
  inspect(from_empty_string.as_bytes(), content="b\"\"")
  inspect(from_empty_string.length(), content="0")
  inspect(from_empty_string.is_empty(), content="true")
  inspect(from_empty_string == from_empty_bytes, content="true")
  check_terminated_invariant(from_empty_string)

  let from_empty_str_slice = @cstring.CString::from_string("A\u{0000}B"[0:0])
  inspect(from_empty_str_slice == from_empty_string, content="true")
}

///|
test "ascii and sliced views ignore outer NULs" {
  let cs_bytes = @cstring.CString::from_bytes(b"\x00foo\x00"[1:4])
  inspect(cs_bytes.as_bytes_with_nul(), content="b\"foo\\x00\"")
  inspect(cs_bytes.as_bytes(), content="b\"foo\"")
  inspect(cs_bytes.length(), content="3")
  inspect(cs_bytes.is_empty(), content="false")
  check_terminated_invariant(cs_bytes)

  let cs_str = @cstring.CString::from_string("\u{0000}foo\u{0000}"[1:4])
  inspect(cs_str.as_bytes_with_nul(), content="b\"foo\\x00\"")
  inspect(cs_str.as_bytes(), content="b\"foo\"")
  inspect(cs_str == cs_bytes, content="true")
  check_terminated_invariant(cs_str)
}

///|
test "multibyte UTF-8 boundaries and surrogate pairs" {
  let mixed = @cstring.CString::from_string("A©中😀")
  inspect(
    mixed.as_bytes(),
    content=(
      #|b"A\xc2\xa9\xe4\xb8\xad\xf0\x9f\x98\x80"
    ),
  )
  inspect(
    mixed.as_bytes_with_nul(),
    content=(
      #|b"A\xc2\xa9\xe4\xb8\xad\xf0\x9f\x98\x80\x00"
    ),
  )
  inspect(mixed.length(), content="10")
  inspect(mixed.is_empty(), content="false")
  check_terminated_invariant(mixed)

  let sliced = @cstring.CString::from_string("ZA©中😀BY"[1:7])
  inspect(
    sliced.as_bytes(),
    content=(
      #|b"A\xc2\xa9\xe4\xb8\xad\xf0\x9f\x98\x80B"
    ),
  )
  inspect(sliced.length(), content="11")
  check_terminated_invariant(sliced)

  // Boundary code points for 1-, 2-, 3-, and 4-byte UTF-8 sequences.
  let boundaries = String::from_array([
    '\u{0001}', '\u{007F}', '\u{0080}', '\u{07FF}', '\u{0800}', '\u{D7FF}', '\u{E000}',
    '\u{FFFF}', '\u{10000}', '\u{10FFFF}',
  ])
  let cs_bounds = @cstring.CString::from_string(boundaries)
  inspect(
    cs_bounds.as_bytes(),
    content=(
      #|b"\x01\x7f\xc2\x80\xdf\xbf\xe0\xa0\x80\xed\x9f\xbf\xee\x80\x80\xef\xbf\xbf\xf0\x90\x80\x80\xf4\x8f\xbf\xbf"
    ),
  )
  inspect(cs_bounds.length(), content="26")
  check_terminated_invariant(cs_bounds)

  // Round-trip via from_bytes produces an equal CString.
  let roundtrip = @cstring.CString::from_bytes(cs_bounds.as_bytes())
  inspect(roundtrip == cs_bounds, content="true")
}

///|
test "from_bytes preserves arbitrary non-UTF-8 bytes losslessly" {
  let raw_non_utf8 = @cstring.CString::from_bytes(b"\xff\xfe\x80")
  inspect(
    raw_non_utf8.as_bytes_with_nul(),
    content=(
      #|b"\xff\xfe\x80\x00"
    ),
  )
  inspect(
    raw_non_utf8.as_bytes(),
    content=(
      #|b"\xff\xfe\x80"
    ),
  )
  inspect(raw_non_utf8.length(), content="3")
  check_terminated_invariant(raw_non_utf8)

  // Every non-zero byte value 0x01..=0xFF survives losslessly.
  let all_nonzero = Bytes::makei(255, i => (i + 1).to_byte())
  let cs_all = @cstring.CString::from_bytes(all_nonzero)
  inspect(cs_all.length(), content="255")
  check_terminated_invariant(cs_all)
  for i in 0..<255 {
    assert_eq(cs_all.as_bytes()[i], (i + 1).to_byte())
  }
}

///|
test "from_bytes rejects leading, middle, and trailing interior NULs" {
  inspect(expect_bytes_error(b"\x00"), content="interior NUL byte at index 0")
  debug_inspect(expect_bytes_error(b"\x00"), content="InteriorNul(0)")
  inspect(
    expect_bytes_error(b"\x00abc"),
    content="interior NUL byte at index 0",
  )
  debug_inspect(expect_bytes_error(b"\x00abc"), content="InteriorNul(0)")
  debug_inspect(expect_bytes_error(b"A\x00B"[1:3]), content="InteriorNul(0)")
  debug_inspect(expect_bytes_error(b"AB\x00C"), content="InteriorNul(2)")
  debug_inspect(expect_bytes_error(b"ABC\x00"), content="InteriorNul(3)")
  debug_inspect(expect_bytes_error(b"a\x00b\x00c"), content="InteriorNul(1)")
  debug_inspect(
    expect_bytes_error(b"\x00\xff\x80\x00\xfe"[1:4]),
    content="InteriorNul(2)",
  )
}

///|
test "from_string rejects interior NULs with exact UTF-8 byte offsets" {
  inspect(
    expect_string_error("\u{0000}"),
    content="interior NUL byte at index 0",
  )
  debug_inspect(expect_string_error("\u{0000}"), content="InteriorNul(0)")
  inspect(
    expect_string_error("\u{0000}abc"),
    content="interior NUL byte at index 0",
  )
  debug_inspect(expect_string_error("\u{0000}abc"), content="InteriorNul(0)")
  debug_inspect(expect_string_error("A\u{0000}B"), content="InteriorNul(1)")
  debug_inspect(expect_string_error("AB\u{0000}"), content="InteriorNul(2)")

  // After 2-, 3-, and 4-byte UTF-8 prefixes, the reported index is the UTF-8 byte offset.
  debug_inspect(expect_string_error("©\u{0000}"), content="InteriorNul(2)")
  debug_inspect(expect_string_error("中\u{0000}a"), content="InteriorNul(3)")
  debug_inspect(expect_string_error("😀\u{0000}"), content="InteriorNul(4)")
  debug_inspect(
    expect_string_error("Z中\u{0000}a"[1:4]),
    content="InteriorNul(3)",
  )

  // Left-to-right precedence: U+0000 at 0 precedes lone surrogate at 1.
  let nul_then_high = String::from_array(['\u{0000}', (0xD800).unsafe_to_char()])
  debug_inspect(expect_string_error(nul_then_high), content="InteriorNul(0)")
}

///|
test "from_string rejects unpaired UTF-16 surrogates with exact code-unit index" {
  let lone_high = String::from_array(['A', (0xD800).unsafe_to_char(), 'B'])
  inspect(
    expect_string_error(lone_high),
    content="unpaired UTF-16 surrogate at code unit 1",
  )
  debug_inspect(expect_string_error(lone_high), content="InvalidUtf16(1)")

  let lone_low = String::from_array(['A', 'B', (0xDC00).unsafe_to_char()])
  debug_inspect(expect_string_error(lone_low), content="InvalidUtf16(2)")

  let leading_low = String::from_array([(0xDC00).unsafe_to_char(), 'A'])
  debug_inspect(expect_string_error(leading_low), content="InvalidUtf16(0)")

  let reversed = String::from_array([
    (0xDC00).unsafe_to_char(),
    (0xD800).unsafe_to_char(),
  ])
  debug_inspect(expect_string_error(reversed), content="InvalidUtf16(0)")

  let trailing_lone_high = String::from_array(['A', (0xDBFF).unsafe_to_char()])
  debug_inspect(
    expect_string_error(trailing_lone_high),
    content="InvalidUtf16(1)",
  )

  let double_high_then_low = String::from_array([
    (0xD800).unsafe_to_char(),
    (0xD800).unsafe_to_char(),
    (0xDC00).unsafe_to_char(),
  ])
  debug_inspect(
    expect_string_error(double_high_then_low),
    content="InvalidUtf16(0)",
  )

  // Left-to-right precedence: lone high surrogate at 0 precedes U+0000 at 1.
  let high_then_nul = String::from_array([(0xD800).unsafe_to_char(), '\u{0000}'])
  debug_inspect(expect_string_error(high_then_nul), content="InvalidUtf16(0)")

  // A valid surrogate pair occupies 2 UTF-16 code units before the lone surrogate.
  let pair_then_lone_high = "😀" +
    String::from_array([(0xD800).unsafe_to_char()])
  debug_inspect(
    expect_string_error(pair_then_lone_high),
    content="InvalidUtf16(2)",
  )

  // Sliced views report view-relative code-unit indices and ignore outer surrogates.
  let surrounded = String::from_array([
    (0xD800).unsafe_to_char(),
    'o',
    'k',
    (0xDC00).unsafe_to_char(),
  ])
  let clean_inner = @cstring.CString::from_string(surrounded[1:3])
  inspect(clean_inner.as_bytes_with_nul(), content="b\"ok\\x00\"")

  debug_inspect(expect_string_error(surrounded[1:4]), content="InvalidUtf16(2)")
}

///|
test "Eq, Compare, Hash, Show, and Debug" {
  let empty = @cstring.CString::from_string("")
  let a1 = @cstring.CString::from_string("a")
  let a2 = @cstring.CString::from_bytes(b"a")
  let b = @cstring.CString::from_string("b")
  let aa = @cstring.CString::from_string("aa")
  let hi = @cstring.CString::from_bytes(b"\xff")

  // Eq and promoted equal
  inspect(a1 == a2, content="true")
  inspect(a1.equal(a2), content="true")
  inspect(a1 != b, content="true")
  inspect(a1 == aa, content="false")

  // Compare (shortlex, matching Bytes) and promoted compare
  inspect(empty.compare(a1) < 0, content="true")
  inspect(a1.compare(a2), content="0")
  inspect(a1.compare(b) < 0, content="true")
  inspect(b.compare(aa) < 0, content="true")
  inspect(a1.compare(hi) < 0, content="true")

  // Hash consistency and Map key usage
  inspect(a1.hash() == a2.hash(), content="true")
  let map : Map[@cstring.CString, Int32] = Map([])
  map[a1] = 1
  map[b] = 2
  debug_inspect(map.get(a2), content="Some(1)")
  debug_inspect(map.get(b), content="Some(2)")
  debug_inspect(map.get(aa), content="None")

  // Debug representation
  debug_inspect(empty, content="<CString: b\"\">")
  debug_inspect(a1, content="<CString: b\"a\">")
  debug_inspect(hi, content="<CString: b\"\\xff\">")

  // CStringError Eq, Show (promoted to_string), and Debug
  let e1 = try {
    ignore(@cstring.CString::from_bytes(b"a\x00"))
    abort("unreachable")
  } catch {
    err => err
  }
  let e2 = try {
    ignore(@cstring.CString::from_string("a\u{0000}"))
    abort("unreachable")
  } catch {
    err => err
  }
  let e3 = try {
    ignore(
      @cstring.CString::from_string(
        String::from_array([(0xD800).unsafe_to_char()]),
      ),
    )
    abort("unreachable")
  } catch {
    err => err
  }
  inspect(e1 == e2, content="true")
  inspect(e1.equal(e2), content="true")
  inspect(e1 == e3, content="false")
  inspect(e1, content="interior NUL byte at index 1")
  inspect(e1.to_string(), content="interior NUL byte at index 1")
  inspect(e3, content="unpaired UTF-16 surrogate at code unit 0")
  inspect(e3.to_string(), content="unpaired UTF-16 surrogate at code unit 0")
  debug_inspect(e1, content="InteriorNul(1)")
  debug_inspect(e3, content="InvalidUtf16(0)")
}
