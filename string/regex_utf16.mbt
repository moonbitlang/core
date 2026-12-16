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
fn re_surrogate_pair(codepoint : Int32) -> (Int32, Int32) {
  let cp = codepoint - 0x10000
  let high = 0xD800 + ((cp >> 10) & 0x3FF)
  let low = 0xDC00 + (cp & 0x3FF)
  (high, low)
}

///|
fn re_lower_cset(cs : @re.RecharSet) -> @re.Pattern {
  let cset1 = cs & @re.RecharSet::char_range(0x0000, 0xFFFF)
  let cset2 = cs & @re.RecharSet::char_range(0x10000, 0x10FFFF)
  let alts = []
  if !cset1.is_empty() {
    alts.push(@re.char(cset1))
  }
  for (lo, hi) in cset2.intervals() {
    if lo == hi {
      let pair = re_surrogate_pair(lo)
      alts.push(
        @re.seq([
          @re.char(@re.RecharSet::char(pair.0)),
          @re.char(@re.RecharSet::char(pair.1)),
        ]),
      )
    } else {
      let lo = re_surrogate_pair(lo)
      let hi = re_surrogate_pair(hi)
      if lo.0 == hi.0 {
        alts.push(
          @re.seq([
            @re.char(@re.RecharSet::char(lo.0)),
            @re.char(@re.RecharSet::char_range(lo.1, hi.1)),
          ]),
        )
      } else {
        alts.push(
          @re.seq([
            @re.char(@re.RecharSet::char(lo.0)),
            @re.char(@re.RecharSet::char_range(lo.1, 0xDFFF)),
          ]),
        )
        if lo.0 + 1 < hi.0 {
          alts.push(
            @re.seq([
              @re.char(@re.RecharSet::char_range(lo.0 + 1, hi.0 - 1)),
              @re.char(@re.RecharSet::char_range(0xDC00, 0xDFFF)),
            ]),
          )
        }
        alts.push(
          @re.seq([
            @re.char(@re.RecharSet::char(hi.0)),
            @re.char(@re.RecharSet::char_range(0xDC00, hi.1)),
          ]),
        )
      }
    }
  }
  // The BMP alternative comes first and the others all consume two code
  // units, so the first alternative that matches is also the shortest.
  @re.alt(ReadOnlyArray::from_array(alts))
}

///|
priv enum LowerUtf16Task {
  Visit(@re.Pattern)
  BuildSeq(Int32)
  BuildAlt(Int32)
  BuildQuantifier(@re.Quantifier)
  BuildCapture(String?)
}

///|
fn flatten_seq_into(pat : @re.Pattern, out : Array[@re.Pattern]) -> Unit {
  let stack : Array[@re.Pattern] = [pat]
  while stack.pop() is Some(cur) {
    match cur.desc {
      Sequence(exprs) =>
        for i in (exprs.length() - 1)>=..0 {
          stack.push(exprs[i])
        }
      _ => out.push(cur)
    }
  }
}

///|
fn flatten_alt_into(pat : @re.Pattern, out : Array[@re.Pattern]) -> Unit {
  let stack : Array[@re.Pattern] = [pat]
  while stack.pop() is Some(cur) {
    match cur.desc {
      Alternation(exprs) =>
        for i in (exprs.length() - 1)>=..0 {
          stack.push(exprs[i])
        }
      _ => out.push(cur)
    }
  }
}

///|
fn re_lower_to_utf16(ast : @re.Pattern) -> @re.Pattern {
  let work : Array[LowerUtf16Task] = [Visit(ast)]
  let results : Array[@re.Pattern] = []
  let flat : Array[@re.Pattern] = []
  while work.pop() is Some(task) {
    match task {
      Visit(pat) =>
        match pat.desc {
          Char(cs) => results.push(re_lower_cset(cs))
          Assertion(a) => results.push(@re.assertion(a))
          Quantifier(q, expr) => {
            work.push(BuildQuantifier(q))
            work.push(Visit(expr))
          }
          Capture(name~, expr) => {
            work.push(BuildCapture(name))
            work.push(Visit(expr))
          }
          Sequence(_) => {
            flat.clear()
            flatten_seq_into(pat, flat)
            if flat.is_empty() {
              results.push(@re.epsilon)
            } else if flat.length() == 1 {
              work.push(Visit(flat[0]))
            } else {
              work.push(BuildSeq(flat.length()))
              for i in (flat.length() - 1)>=..0 {
                work.push(Visit(flat[i]))
              }
            }
          }
          Alternation(_) => {
            flat.clear()
            flatten_alt_into(pat, flat)
            if flat.is_empty() {
              results.push(@re.empty)
            } else if flat.length() == 1 {
              work.push(Visit(flat[0]))
            } else {
              work.push(BuildAlt(flat.length()))
              for i in (flat.length() - 1)>=..0 {
                work.push(Visit(flat[i]))
              }
            }
          }
        }
      BuildSeq(count) => {
        let start = results.length() - count
        let exprs = ReadOnlyArray::from_array(results[start:])
        results.truncate(start)
        results.push(@re.seq(exprs))
      }
      BuildAlt(count) => {
        let start = results.length() - count
        let exprs = ReadOnlyArray::from_array(results[start:])
        results.truncate(start)
        results.push(@re.alt(exprs))
      }
      BuildQuantifier(q) => {
        let expr = results.pop().unwrap()
        results.push(@re.quantifier(expr, q))
      }
      BuildCapture(name) => {
        let expr = results.pop().unwrap()
        results.push(@re.capture(name?, expr))
      }
    }
  }
  results.pop().unwrap()
}
