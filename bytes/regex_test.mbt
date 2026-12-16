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
fn content(pattern : String, input : Bytes) -> Bytes? {
  let re = try! @bytes.BytesRegex(pattern)
  re.execute(input).map(m => m.content().to_owned())
}

///|
test "BytesRegex: any byte" {
  debug_inspect(
    content("a.c", b"a\xffc"),
    content=(
      #|Some(<Bytes: [0x61, 0xff, 0x63]>)
    ),
  )
  debug_inspect(
    content("a.c", b"a\x00c"),
    content=(
      #|Some(<Bytes: [0x61, 0x00, 0x63]>)
    ),
  )
  debug_inspect(
    content("a.c", b"a\nc"),
    content=(
      #|Some(<Bytes: [0x61, 0x0a, 0x63]>)
    ),
  )
  debug_inspect(
    content("^.{3}$", b"\xe2\x82\xac"),
    content=(
      #|Some(<Bytes: [0xe2, 0x82, 0xac]>)
    ),
  )
}

///|
test "BytesRegex: byte escapes and high bytes in classes" {
  debug_inspect(
    content("[\\x80-\\xbf]+", b"a\xe2\x82\xacb"),
    content=(
      #|Some(<Bytes: [0x82, 0xac]>)
    ),
  )
  debug_inspect(
    content("[^a]", b"a\x80"),
    content=(
      #|Some(<Bytes: [0x80]>)
    ),
  )
  debug_inspect(
    content("[^[:word:]]", b"ab\xe9"),
    content=(
      #|Some(<Bytes: [0xe9]>)
    ),
  )
  debug_inspect(content("[^\\x00-\\x7f]+", b"abc"), content="None")
  // Input need not be UTF-8.
  debug_inspect(
    content("\\xff\\xfe", b"\x00\xff\xfe"),
    content=(
      #|Some(<Bytes: [0xff, 0xfe]>)
    ),
  )
}

///|
test "BytesRegex: ASCII-only case folding and word boundaries" {
  // `\xc9` and `\xe9` are `É` and `é` in Latin-1, but only ASCII folds.
  debug_inspect(content("(?i:\\xc9)", b"\xe9"), content="None")
  debug_inspect(
    content("(?i:abc)", b"xAbC"),
    content=(
      #|Some(<Bytes: [0x41, 0x62, 0x43]>)
    ),
  )
  // A byte above `0x7F` is not a word byte.
  debug_inspect(
    content("a\\b", b"a\xe9"),
    content=(
      #|Some(<Bytes: [0x61]>)
    ),
  )
  debug_inspect(
    content("\\b\\xe9", b"a\xe9"),
    content=(
      #|Some(<Bytes: [0xe9]>)
    ),
  )
  debug_inspect(
    content("\\B\\xe9", b"\xe9\xe9"),
    content=(
      #|Some(<Bytes: [0xe9]>)
    ),
  )
}

///|
test "BytesRegex: last_index keeps anchors and look-behind" {
  let re = @bytes.BytesRegex("\\bb")
  debug_inspect(re.execute(b"ab", last_index=1) is Some(_), content="false")
  debug_inspect(re.execute(b" b", last_index=1) is Some(_), content="true")
  let re = @bytes.BytesRegex("^b")
  debug_inspect(re.execute(b"ab", last_index=1) is Some(_), content="false")
}

///|
test "BytesRegex: groups are views of the searched view" {
  let data = b"xx key=\xffvalue yy"
  let input = data[3:]
  let re = @bytes.BytesRegex("(?<key>[[:alpha:]]+)=(?<value>[^ ]*)|(z)")
  guard re.execute(input) is Some(m) else { fail("expected a match") }
  debug_inspect(
    m.before().to_owned(),
    content=(
      #|<Bytes: []>
    ),
  )
  debug_inspect(
    m.content().to_owned(),
    content=(
      #|<Bytes: [0x6b, 0x65, 0x79, 0x3d, 0xff, 0x76, 0x61, 0x6c, 0x75, 0x65]>
    ),
  )
  debug_inspect(
    m.after().to_owned(),
    content=(
      #|<Bytes: [0x20, 0x79, 0x79]>
    ),
  )
  debug_inspect(
    m.named_group("key").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: [0x6b, 0x65, 0x79]>)
    ),
  )
  debug_inspect(
    m.named_group("value").map(g => g.start_offset() - input.start_offset()),
    content="Some(4)",
  )
  debug_inspect(m.group(3), content="None")
  debug_inspect(m.group(4), content="None")
  debug_inspect(m.named_group("missing"), content="None")
}

///|
test "BytesRegex: pattern errors" {
  let cases = [
    "caf\u{e9}", "\\u00e9", "[\\u{e9}]", "\\x4", "a{3,1}", "(a", "[z-a]",
  ]
  let errors = cases.map(pattern => {
    try @bytes.BytesRegex(pattern) catch {
      e => "\{e}"
    } noraise {
      _ => "ok"
    }
  })
  debug_inspect(
    errors,
    content=(
      #|[
      #|  "ParserError at position 3: Non-ASCII characters are not allowed in a bytes pattern, use \\xHH for a byte",
      #|  "ParserError at position 0: Unicode escape sequences are not allowed in a bytes pattern, use \\xHH for a byte",
      #|  "ParserError at position 1: Unicode escape sequences are not allowed in a bytes pattern, use \\xHH for a byte",
      #|  "ParserError at position 0: Invalid escape sequence",
      #|  "ParserError at position 1: Invalid quantifier",
      #|  "ParserError at position 0: Unclosed group",
      #|  "ParserError at position 1: Invalid character class range",
      #|]
    ),
  )
}

///|
test "BytesRegex: Debug" {
  debug_inspect(
    @bytes.BytesRegex("a|\\xff"),
    content=(
      #|<BytesRegex:
      #|  Alternation(<ReadOnlyArray: [Char([(97, 97)]), Char([(255, 255)])]>)>
    ),
  )
}

///|
test "a match stays valid after the next search" {
  let regex = @bytes.BytesRegex::BytesRegex("(a)|(b)")
  guard regex.execute(b"xa") is Some(first) else { fail("expected a match") }
  guard regex.execute(b"b") is Some(second) else { fail("expected a match") }
  inspect(first.group(1) is Some(_), content="true")
  inspect(first.group(2) is Some(_), content="false")
  inspect(second.group(1) is Some(_), content="false")
  inspect(second.group(2) is Some(_), content="true")
}

///|
test "internal_search reuses its offsets" {
  let regex = @bytes.BytesRegex::BytesRegex("(a)|(b)")
  guard regex.internal_search(b"xa") is Some(offsets) else {
    fail("expected a match")
  }
  debug_inspect(offsets, content="<FixedArray: [1, 2, 1, 2, -1, -1]>")
  guard regex.internal_search(b"b") is Some(next) else {
    fail("expected a match")
  }
  assert_true(physical_equal(offsets, next))
  debug_inspect(offsets, content="<FixedArray: [0, 1, -1, -1, 0, 1]>")
  assert_true(regex.internal_search(b"c") is None)
}

///|
test "BytesRegex: deep alternation and sequence combinators" {
  // Deep left-nested alternation via repeated `|` (all-unanchored, last-unanchored, all-anchored).
  let mut alt_re = @bytes.BytesRegex("b0x")
  let mut anchored_alt_re = @bytes.BytesRegex("^a0$")
  for i in 1..<6000 {
    alt_re = alt_re | BytesRegex("b\{i}x")
    anchored_alt_re = anchored_alt_re | BytesRegex("^a\{i}$")
  }
  guard alt_re.execute(b"xx b5999x yy") is Some(m1) else {
    fail("expected match in deep unanchored alternation")
  }
  debug_inspect(
    m1.content().to_owned(),
    content=(
      #|<Bytes: [0x62, 0x35, 0x39, 0x39, 0x39, 0x78]>
    ),
  )
  guard anchored_alt_re.execute(b"a5999") is Some(m2) else {
    fail("expected match in deep anchored alternation")
  }
  debug_inspect(
    m2.content().to_owned(),
    content=(
      #|<Bytes: [0x61, 0x35, 0x39, 0x39, 0x39]>
    ),
  )
  assert_true(anchored_alt_re.execute(b"xa5999") is None)
  let tail_unanchored_re = anchored_alt_re | BytesRegex("tail")
  guard tail_unanchored_re.execute(b"xx tail yy") is Some(m_tail) else {
    fail("expected unanchored match when only last branch is unanchored")
  }
  debug_inspect(
    m_tail.content().to_owned(),
    content=(
      #|<Bytes: [0x74, 0x61, 0x69, 0x6c]>
    ),
  )

  // 50,000-branch `|` chain exceeds native 8MB stack when recursive.
  let branch_a = @bytes.BytesRegex("^a$")
  let mut deep_50k = branch_a
  for _ in 0..<50000 {
    deep_50k = deep_50k | branch_a
  }
  deep_50k = deep_50k | BytesRegex("^target$")
  guard deep_50k.execute(b"target") is Some(m_50k) else {
    fail("expected match in 50k alternation")
  }
  debug_inspect(
    m_50k.content().to_owned(),
    content=(
      #|<Bytes: [0x74, 0x61, 0x72, 0x67, 0x65, 0x74]>
    ),
  )
  assert_true(deep_50k.execute(b"xtarget") is None)

  // Deep `+` sequence chain.
  let mut seq_re = @bytes.BytesRegex("a")
  for _ in 1..<5000 {
    seq_re = seq_re + BytesRegex("a")
  }
  let input_5000 = Bytes::make(5000, b'a')
  guard seq_re.execute(input_5000) is Some(m3) else {
    fail("expected match in deep sequence")
  }
  assert_eq(m3.content().length(), 5000)
  assert_true(seq_re.execute(Bytes::make(4999, b'a')) is None)

  // Deep alternating `+` and `|` combinators.
  let mut mixed_re = @bytes.BytesRegex("a")
  for _ in 0..<5000 {
    mixed_re = (mixed_re + BytesRegex("x")) | BytesRegex("y")
  }
  guard mixed_re.execute(b"yx") is Some(m4) else {
    fail("expected match in deep mixed alternation/sequence")
  }
  debug_inspect(
    m4.content().to_owned(),
    content=(
      #|<Bytes: [0x79, 0x78]>
    ),
  )
}

///|
test "BytesRegex: repeated named groups across combinators" {
  let alt_re = @bytes.BytesRegex("(?<x>a)") | BytesRegex("(?<x>b)")
  guard alt_re.execute(b"a") is Some(m1) else { fail("expected match on a") }
  debug_inspect(
    m1.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: [0x61]>)
    ),
  )
  guard alt_re.execute(b"b") is Some(m2) else { fail("expected match on b") }
  debug_inspect(
    m2.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: [0x62]>)
    ),
  )

  // Empty capture in a later branch must be returned (start >= 0 && end >= 0).
  let opt_alt_re = @bytes.BytesRegex("(?<x>a)") | BytesRegex("(?<x>b?)")
  guard opt_alt_re.execute(b"c") is Some(m3) else {
    fail("expected empty match on c")
  }
  debug_inspect(
    m3.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: []>)
    ),
  )
  let empty_alt_re = @bytes.BytesRegex("(?<x>a)") | BytesRegex("(?<x>)")
  let data = b"zza"
  let slice = data[1:]
  guard empty_alt_re.execute(slice) is Some(m4) else {
    fail("expected empty match on slice")
  }
  debug_inspect(
    m4
    .named_group("x")
    .map(g => (g.to_owned(), g.start_offset() - slice.start_offset())),
    content=(
      #|Some((<Bytes: []>, 0))
    ),
  )
  guard empty_alt_re.execute(slice, last_index=1) is Some(m5) else {
    fail("expected match at last_index=1")
  }
  debug_inspect(
    m5
    .named_group("x")
    .map(g => (g.to_owned(), g.start_offset() - slice.start_offset())),
    content=(
      #|Some((<Bytes: [0x61]>, 1))
    ),
  )

  // Repeated named groups via `+`: skip non-participating first group, keep first participating.
  let seq_opt_re = @bytes.BytesRegex("(?<x>a)?") + BytesRegex("(?<x>b)")
  guard seq_opt_re.execute(b"b") is Some(m6) else {
    fail("expected match on b")
  }
  debug_inspect(
    m6.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: [0x62]>)
    ),
  )
  guard seq_opt_re.execute(b"ab") is Some(m7) else {
    fail("expected match on ab")
  }
  debug_inspect(
    m7.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: [0x61]>)
    ),
  )

  // Participating empty capture comes before later non-empty capture with same name.
  let seq_empty_re = @bytes.BytesRegex("(?<x>a?)") + BytesRegex("(?<x>b)")
  guard seq_empty_re.execute(b"b") is Some(m8) else {
    fail("expected match on b")
  }
  debug_inspect(
    m8.named_group("x").map(g => g.to_owned()),
    content=(
      #|Some(<Bytes: []>)
    ),
  )
}
