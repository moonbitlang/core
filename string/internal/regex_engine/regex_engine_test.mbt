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
let profile : @regex_engine.Profile = Profile(
  valid=@regex_engine.RecharSet::char_range(0, 0x10FFFF),
  word=@regex_engine.RecharSet::char_range('a', 'z') +
    @regex_engine.RecharSet::char_range('A', 'Z') +
    @regex_engine.RecharSet::char_range('0', '9') +
    @regex_engine.RecharSet::char('_'),
  category=c => {
    match c {
      'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' =>
        @regex_engine.Category::word()
      '\n' => @regex_engine.Category::newline()
      _ => @regex_engine.Category::not_word()
    }
  },
)

///|
test "abc" {
  let pat = @regex_engine.seq([
    @regex_engine.char(@regex_engine.RecharSet::char('a')),
    @regex_engine.char(@regex_engine.RecharSet::char('b')),
    @regex_engine.char(@regex_engine.RecharSet::char('c')),
  ])
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("abc", 0) is Some(result) else { fail("Expected match") }
  @test.assert_eq(result.group(0), Some((0, 3)))
  @test.assert_eq(result.group(1), None)
}

///|
test "anchored start-of-input mismatch" {
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.char(@regex_engine.RecharSet::char('a')),
  ])
  let re = @regex_engine.compile(profile~, pat)
  assert_true(re.execute("b", 0) is None)
}

///|
test "execute with last_index and cached transitions/start-state" {
  let pat = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("ba", 1) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((1, 2)))
  // second run hits cached start state + transition
  guard re.execute("ba", 1) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((1, 2)))
}

///|
test "execute with last_index and cached failure transitions" {
  let pat = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let re = @regex_engine.compile(profile~, pat)
  assert_true(re.execute("bb", 1) is None)
  // second run hits cached start state + failed transition
  assert_true(re.execute("bb", 1) is None)
}

///|
test "nested stars execute repeatedly" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let inner = @regex_engine.quantifier(a, { min: 0, max: None, mode: Greedy, })
  let outer = @regex_engine.quantifier(inner, {
    min: 0,
    max: None,
    mode: Greedy,
  })
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input, outer, @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("aaa", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 3)))
  // Repeat the same execution path to exercise cached transitions.
  guard re.execute("aaa", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 3)))
}

///|
test "alternation compiles and matches" {
  let pat = @regex_engine.alt([
    @regex_engine.char(@regex_engine.RecharSet::char('a')),
    @regex_engine.char(@regex_engine.RecharSet::char('b')),
  ])
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("b", 0) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((0, 1)))
}

///|
test "finite quantifiers greedy vs non-greedy compile" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let greedy = @regex_engine.quantifier(a, {
    min: 0,
    max: Some(2),
    mode: Greedy,
  })
  let pat1 = @regex_engine.seq([greedy, a])
  let re1 = @regex_engine.compile(profile~, pat1)
  guard re1.execute("aa", 0) is Some(_mr) else { fail("Expected match") }
  let nongreedy = @regex_engine.quantifier(a, {
    min: 0,
    max: Some(2),
    mode: NonGreedy,
  })
  let pat2 = @regex_engine.seq([nongreedy, a])
  let re2 = @regex_engine.compile(profile~, pat2)
  guard re2.execute("aa", 0) is Some(_mr) else { fail("Expected match") }
}

///|
test "nested sequence vs flattened sequence preserve effective-tail preference" {
  let any = @regex_engine.char(@regex_engine.RecharSet::char_range(0, 0x10FFFF))
  let dot = @regex_engine.char(@regex_engine.RecharSet::char('.'))
  let space = @regex_engine.char(@regex_engine.RecharSet::char(' '))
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
  let nested_re = @regex_engine.compile(profile~, nested_pat)
  let flat_re = @regex_engine.compile(profile~, flat_pat)
  guard nested_re.execute("abc. ", 0) is Some(nested_match) else {
    fail("Expected nested match")
  }
  guard flat_re.execute("abc. ", 0) is Some(flat_match) else {
    fail("Expected flattened match")
  }
  @test.assert_eq(nested_match.group(0), Some((0, 5)))
  @test.assert_eq(flat_match.group(0), Some((0, 5)))
}

///|
test "epsilon in sequences (translate eps optimizations)" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let pat1 = @regex_engine.seq([
    @regex_engine.start_of_input, a, @regex_engine.end_of_input, @regex_engine.epsilon,
  ])
  let re1 = @regex_engine.compile(profile~, pat1)
  guard re1.execute("a", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 1)))
  let pat2 = @regex_engine.seq([
    @regex_engine.start_of_input, @regex_engine.epsilon, a, @regex_engine.end_of_input,
  ])
  let re2 = @regex_engine.compile(profile~, pat2)
  guard re2.execute("a", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
}

///|
test "line assertions" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))

  // StartOfLine should match after newline.
  let pat1 = @regex_engine.seq([@regex_engine.start_of_line, a])
  let re1 = @regex_engine.compile(profile~, pat1)
  guard re1.execute("\na", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((1, 2)))

  // EndOfLine is a lookahead (needs next-cat check).
  let pat2 = @regex_engine.seq([a, @regex_engine.end_of_line])
  let re2 = @regex_engine.compile(profile~, pat2)
  guard re2.execute("a\n", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
}

///|
test "word boundary assertions" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let b = @regex_engine.char(@regex_engine.RecharSet::char('b'))
  let pat1 = @regex_engine.seq([@regex_engine.start_of_word, a])
  let re1 = @regex_engine.compile(profile~, pat1)
  guard re1.execute("a", 0) is Some(mr1) else { fail("Expected match") }
  @test.assert_eq(mr1.group(0), Some((0, 1)))
  let pat2 = @regex_engine.seq([a, @regex_engine.end_of_word])
  let re2 = @regex_engine.compile(profile~, pat2)
  guard re2.execute("a!", 0) is Some(mr2) else { fail("Expected match") }
  @test.assert_eq(mr2.group(0), Some((0, 1)))
  assert_true(re2.execute("ab", 0) is None)
  let pat3 = @regex_engine.seq([a, @regex_engine.not_word_boundary, b])
  let re3 = @regex_engine.compile(profile~, pat3)
  guard re3.execute("ab", 0) is Some(mr3) else { fail("Expected match") }
  @test.assert_eq(mr3.group(0), Some((0, 2)))
}

///|
test "quantifier min > 0 uses iter step" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.quantifier(a, { min: 2, max: Some(3), mode: Greedy, }),
    @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("aa", 0) is Some(mr) else { fail("Expected match") }
  @test.assert_eq(mr.group(0), Some((0, 2)))
}

///|
test "Regex::group_names includes capture name" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let pat = @regex_engine.seq([
    @regex_engine.start_of_input,
    @regex_engine.capture(name="x", a),
    @regex_engine.end_of_input,
  ])
  let re = @regex_engine.compile(profile~, pat)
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
    @regex_engine.capture(
      @regex_engine.char(@regex_engine.RecharSet::char('a')),
    ),
    @regex_engine.quantifier(
      @regex_engine.char(@regex_engine.RecharSet::char('a')),
      { min: n, max: Some(n), mode: Greedy, },
    ),
  ])
  let re = @regex_engine.compile(profile~, pat)
  guard re.execute("a".repeat(n + 100), 0) is Some(m) else {
    fail("Expected match")
  }
  @test.assert_eq(m.group(0), Some((0, n + 1)))
  @test.assert_eq(m.group(1), Some((0, 1)))
}

///|
test "deeply nested alternation and sequence patterns compile without stack overflow" {
  let a = @regex_engine.char(@regex_engine.RecharSet::char('a'))
  let b = @regex_engine.char(@regex_engine.RecharSet::char('b'))
  let mut deep_alt = @regex_engine.seq([@regex_engine.start_of_input, a])
  for _ in 1..<50000 {
    deep_alt = @regex_engine.alt([
      deep_alt,
      @regex_engine.seq([@regex_engine.start_of_input, b]),
    ])
  }
  assert_true(deep_alt.is_anchored())
  let re = @regex_engine.compile(profile~, deep_alt)
  guard re.execute("b", 0) is Some(m) else { fail("Expected match") }
  @test.assert_eq(m.group(0), Some((0, 1)))
  assert_true(re.execute("xb", 0) is None)

  // Deeply alternating Sequence/Alternation/Capture/Quantifier layers.
  let mut deep_mix = a
  for _ in 0..<5000 {
    deep_mix = @regex_engine.alt([
      @regex_engine.seq([
        @regex_engine.capture(
          @regex_engine.quantifier(deep_mix, {
            min: 1,
            max: Some(1),
            mode: Greedy,
          }),
        ),
        a,
      ]),
      b,
    ])
  }
  assert_false(deep_mix.is_anchored())
  let re_mix = @regex_engine.compile(profile~, deep_mix)
  guard re_mix.execute("b", 0) is Some(m2) else { fail("Expected match") }
  @test.assert_eq(m2.group(0), Some((0, 1)))

  // Right-nested 50,000-branch alternation and is_anchored edge cases.
  let mut right_alt = @regex_engine.seq([@regex_engine.start_of_input, a])
  for _ in 1..<50000 {
    right_alt = @regex_engine.alt([
      @regex_engine.seq([@regex_engine.start_of_input, b]),
      right_alt,
    ])
  }
  assert_true(right_alt.is_anchored())
  let re_right = @regex_engine.compile(profile~, right_alt)
  guard re_right.execute("a", 0) is Some(m3) else { fail("Expected match") }
  @test.assert_eq(m3.group(0), Some((0, 1)))

  assert_true(@regex_engine.empty.is_anchored())
  assert_false(@regex_engine.epsilon.is_anchored())
  assert_true(
    @regex_engine.alt([@regex_engine.empty, @regex_engine.start_of_input]).is_anchored(),
  )
  assert_false(@regex_engine.alt([@regex_engine.empty, a]).is_anchored())
  assert_true(
    @regex_engine.seq([@regex_engine.epsilon, @regex_engine.start_of_input]).is_anchored(),
  )
  assert_false(@regex_engine.seq([@regex_engine.epsilon, a]).is_anchored())
  assert_true(
    @regex_engine.alt([
      @regex_engine.seq([a, @regex_engine.start_of_input]),
      @regex_engine.seq([@regex_engine.start_of_input, b]),
    ]).is_anchored(),
  )
  assert_false(
    @regex_engine.alt([@regex_engine.seq([a, @regex_engine.start_of_input]), b]).is_anchored(),
  )
  assert_false(
    @regex_engine.quantifier(@regex_engine.start_of_input, {
      min: 0,
      max: Some(1),
      mode: Greedy,
    }).is_anchored(),
  )
  assert_true(
    @regex_engine.quantifier(@regex_engine.start_of_input, {
      min: 1,
      max: Some(1),
      mode: Greedy,
    }).is_anchored(),
  )
}
