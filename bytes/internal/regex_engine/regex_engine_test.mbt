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
test "abc" {
  let pat = @regex_engine.seq([
    @regex_engine.char(@regex_engine.ByteSet::char('a')),
    @regex_engine.char(@regex_engine.ByteSet::char('b')),
    @regex_engine.char(@regex_engine.ByteSet::char('c')),
  ])
  let re = @regex_engine.compile(pat)
  guard re.execute(b"abc", 0) is Some(result) else { fail("Expected match") }
  @test.assert_eq(result.group(0), Some((0, 3)))
  @test.assert_eq(result.group(1), None)
}

///|
test "anchored start-of-input mismatch" {
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.char(@regex_engine.ByteSet::char('a')),
  ])
  let re = @regex_engine.compile(pat)
  assert_true(re.execute(b"b", 0) is None)
}

///|
test "execute with last_index and cached transitions/start-state" {
  let pat = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let re = @regex_engine.compile(pat)
  guard re.execute(b"ba", 1) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((1, 2)))
  // second run hits cached start state + transition
  guard re.execute(b"ba", 1) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((1, 2)))
}

///|
test "execute with last_index and cached failure transitions" {
  let pat = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let re = @regex_engine.compile(pat)
  assert_true(re.execute(b"bb", 1) is None)
  // second run hits cached start state + failed transition
  assert_true(re.execute(b"bb", 1) is None)
}

///|
test "nested stars execute repeatedly" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let inner = @regex_engine.quantifier(a, { min: 0, max: None, mode: Greedy, })
  let outer = @regex_engine.quantifier(inner, {
    min: 0,
    max: None,
    mode: Greedy,
  })
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input, outer, @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(pat)
  guard re.execute(b"aaa", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 3)))
  // Repeat the same execution path to exercise cached transitions.
  guard re.execute(b"aaa", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 3)))
}

///|
test "alternation compiles and matches" {
  let pat = @regex_engine.alt([
    @regex_engine.char(@regex_engine.ByteSet::char('a')),
    @regex_engine.char(@regex_engine.ByteSet::char('b')),
  ])
  let re = @regex_engine.compile(pat)
  guard re.execute(b"b", 0) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((0, 1)))
}

///|
test "finite quantifiers greedy vs non-greedy compile" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let greedy = @regex_engine.quantifier(a, {
    min: 0,
    max: Some(2),
    mode: Greedy,
  })
  let pat1 = @regex_engine.seq([greedy, a])
  let re1 = @regex_engine.compile(pat1)
  guard re1.execute(b"aa", 0) is Some(_mr) else { fail("Expected match") }
  let nongreedy = @regex_engine.quantifier(a, {
    min: 0,
    max: Some(2),
    mode: NonGreedy,
  })
  let pat2 = @regex_engine.seq([nongreedy, a])
  let re2 = @regex_engine.compile(pat2)
  guard re2.execute(b"aa", 0) is Some(_mr) else { fail("Expected match") }
}

///|
test "nested sequence vs flattened sequence preserve effective-tail preference" {
  let any = @regex_engine.char(@regex_engine.ByteSet::char_range(0, 255))
  let dot = @regex_engine.char(@regex_engine.ByteSet::char('.'))
  let space = @regex_engine.char(@regex_engine.ByteSet::char(' '))
  let reluctant_any = @regex_engine.quantifier(any, {
    min: 0,
    max: None,
    mode: NonGreedy,
  })
  let nested_pat = @regex_engine.seq([
    @regex_engine.seq([reluctant_any, dot]),
    @regex_engine.epsilon,
    space,
  ])
  let flat_pat = @regex_engine.seq([
    reluctant_any, dot, @regex_engine.epsilon, space,
  ])
  let nested_re = @regex_engine.compile(nested_pat)
  let flat_re = @regex_engine.compile(flat_pat)
  guard nested_re.execute(b"abc. ", 0) is Some(nested_match) else {
    fail("Expected nested match")
  }
  guard flat_re.execute(b"abc. ", 0) is Some(flat_match) else {
    fail("Expected flattened match")
  }
  @test.assert_eq(nested_match.group(0), Some((0, 5)))
  @test.assert_eq(flat_match.group(0), Some((0, 5)))
}

///|
test "epsilon in sequences (translate eps optimizations)" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let pat1 = @regex_engine.seq([
    @regex_engine.start_of_input, a, @regex_engine.end_of_input, @regex_engine.epsilon,
  ])
  let re1 = @regex_engine.compile(pat1)
  guard re1.execute(b"a", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 1)))
  let pat2 = @regex_engine.seq([
    @regex_engine.start_of_input, @regex_engine.epsilon, a, @regex_engine.end_of_input,
  ])
  let re2 = @regex_engine.compile(pat2)
  guard re2.execute(b"a", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
}

///|
test "line assertions" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))

  // StartOfLine should match after newline.
  let pat1 = @regex_engine.seq([@regex_engine.start_of_line, a])
  let re1 = @regex_engine.compile(pat1)
  guard re1.execute(b"\na", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((1, 2)))

  // EndOfLine is a lookahead (needs next-cat check).
  let pat2 = @regex_engine.seq([a, @regex_engine.end_of_line])
  let re2 = @regex_engine.compile(pat2)
  guard re2.execute(b"a\n", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
}

///|
test "word boundary assertions" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let b = @regex_engine.char(@regex_engine.ByteSet::char('b'))
  let pat1 = @regex_engine.seq([@regex_engine.start_of_word, a])
  let re1 = @regex_engine.compile(pat1)
  guard re1.execute(b"a", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 1)))
  let pat2 = @regex_engine.seq([a, @regex_engine.end_of_word])
  let re2 = @regex_engine.compile(pat2)
  guard re2.execute(b"a!", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
  assert_true(re2.execute(b"ab", 0) is None)
  let pat3 = @regex_engine.seq([a, @regex_engine.not_word_boundary, b])
  let re3 = @regex_engine.compile(pat3)
  guard re3.execute(b"ab", 0) is Some(mr3) else { fail("Expected match") }
  @test.assert_eq(mr3.group(0), Some((0, 2)))
}

///|
test "quantifier min > 0 uses iter step" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.quantifier(a, { min: 2, max: Some(3), mode: Greedy, }),
    @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(pat)
  guard re.execute(b"aa", 0) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((0, 2)))
}

///|
test "Regex::group_names includes capture name" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.capture(name="x", a),
    @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(pat)
  let names = re.group_names()
  @test.assert_eq(names.length(), 2)
  @test.assert_eq(names[0], None)
  @test.assert_eq(names[1], Some("x"))
}

///|
test "slot indices above 2047 keep matching" {
  // Regression: the packed state id used to reserve 11 bits for the slot, so
  // once more than 2047 positions had to be remembered at once the encoding
  // silently corrupted and the match was lost. Every start position of the
  // literal run below needs its own slot for the group-0 start mark.
  let n = 2100
  let pat = @regex_engine.seq([
    @regex_engine.capture(@regex_engine.char(@regex_engine.ByteSet::char('a'))),
    @regex_engine.quantifier(
      @regex_engine.char(@regex_engine.ByteSet::char('a')),
      { min: n, max: Some(n), mode: Greedy, },
    ),
  ])
  let re = @regex_engine.compile(pat)
  guard re.execute(b"a".repeat(n + 100), 0) is Some(m) else {
    fail("Expected match")
  }
  @test.assert_eq(m.group(0), Some((0, n + 1)))
  @test.assert_eq(m.group(1), Some((0, 1)))
}

///|
test "deep Pattern::is_anchored and compile preserve semantics iteratively" {
  let a = @regex_engine.char(@regex_engine.ByteSet::char('a'))
  let b = @regex_engine.char(@regex_engine.ByteSet::char('b'))
  let anchored_a = @regex_engine.seq([@regex_engine.start_of_input, a])

  // Deep left-nested Alternation (50k exceeds native 8MB stack if recursive).
  let mut all_anchored = anchored_a
  for _ in 0..<50000 {
    all_anchored = @regex_engine.alt([all_anchored, anchored_a])
  }
  assert_true(all_anchored.is_anchored())
  assert_false(@regex_engine.alt([all_anchored, a]).is_anchored())
  assert_false(@regex_engine.alt([a, all_anchored]).is_anchored())
  let compiled_50k = @regex_engine.compile(
    @regex_engine.alt([
      all_anchored,
      @regex_engine.seq([@regex_engine.start_of_input, b]),
    ]),
  )
  guard compiled_50k.execute(b"b", 0) is Some(m50k) else {
    fail("Expected 50k alternation match")
  }
  @test.assert_eq(m50k.group(0), Some((0, 1)))

  // Deep mixed Sequence / Alternation / Capture / Quantifier.
  let mut mixed = a
  for i in 0..<3000 {
    let wrapped = if i % 2 == 0 {
      @regex_engine.capture(mixed)
    } else {
      @regex_engine.quantifier(mixed, { min: 1, max: Some(1), mode: Greedy, })
    }
    mixed = @regex_engine.alt([@regex_engine.seq([wrapped, b]), a])
  }
  assert_false(mixed.is_anchored())
  let anchored_tail = @regex_engine.seq([mixed, @regex_engine.start_of_input])
  assert_true(anchored_tail.is_anchored())
  assert_false(
    @regex_engine.quantifier(anchored_tail, {
      min: 0,
      max: Some(1),
      mode: Greedy,
    }).is_anchored(),
  )

  // Deep mixed tree compiles and preserves left-to-right pre-order group numbering.
  let mut tree = @regex_engine.capture(name="leaf", a)
  for _ in 0..<3000 {
    tree = @regex_engine.alt([
      @regex_engine.seq([tree, b]),
      @regex_engine.capture(name="alt", b),
    ])
  }
  let re = @regex_engine.compile(tree)
  let names = re.group_names()
  @test.assert_eq(names.length(), 3002)
  @test.assert_eq(names[0], None)
  @test.assert_eq(names[1], Some("leaf"))
  @test.assert_eq(names[2], Some("alt"))
  guard re.execute(b"xb", 0) is Some(m) else { fail("Expected match") }
  @test.assert_eq(m.group(0), Some((1, 2)))
  @test.assert_eq(m.group(1), None)
  @test.assert_eq(m.group(3001), Some((1, 2)))
}
