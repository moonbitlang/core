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
/// Quantifier metadata for a regex pattern.
///
/// - `min`: minimum repetition count.
/// - `max`: optional maximum repetition count.
/// - `mode`: greedy/non-greedy mode.
#derive(@debug.Debug)
pub(all) struct Quantifier {
  min : Int32
  max : Int32?
  mode : @shared_types.QuantifierMode
}

///|
/// Zero-width regex assertions.
#derive(@debug.Debug)
pub enum Assertion {
  StartOfInput
  EndOfInput
  StartOfLine
  EndOfLine
  StartOfWord
  EndOfWord
  NotWordBoundary
}

///|
/// Core regex pattern AST node with cached nullability.
pub struct Pattern {
  desc : PatternDesc
  nullable : Bool
}

///|
pub impl @debug.Debug for Pattern with fn to_repr(self) {
  Repr(self.desc)
}

///|
/// Variants of regex pattern syntax nodes.
#derive(@debug.Debug)
pub enum PatternDesc {
  Char(@shared_types.ByteSet)
  Sequence(ReadOnlyArray[Pattern])
  Alternation(ReadOnlyArray[Pattern])
  Quantifier(Quantifier, Pattern)
  Capture(name~ : String?, Pattern)
  Assertion(Assertion)
}

///|
/// Return whether the pattern is anchored to input boundaries.
pub fn Pattern::is_anchored(self : Pattern) -> Bool {
  // Each frame is `(is_all, pending)` where `pending` holds remaining children
  // in reverse order (top of `pending` is next to evaluate).
  let stack : Array[(Bool, Array[Pattern])] = []
  outer~: for cur = self; true; {
    let res = match cur.desc {
      Char(_) => false
      Assertion(StartOfInput) => true
      Assertion(_) => false
      Capture(expr, ..) => continue outer~ expr
      Quantifier(q, expr) =>
        if q.min > 0 {
          continue outer~ expr
        } else {
          false
        }
      Sequence(exprs) =>
        match exprs {
          [] => false
          [expr] => continue outer~ expr
          _ => {
            if stack.last() is Some((false, pending)) {
              for i in (exprs.length() - 1)>=..1 {
                pending.push(exprs[i])
              }
            } else {
              let pending : Array[Pattern] = []
              for i in (exprs.length() - 1)>=..1 {
                pending.push(exprs[i])
              }
              stack.push((false, pending))
            }
            continue outer~ exprs[0]
          }
        }
      Alternation(exprs) =>
        match exprs {
          [] => true
          [expr] => continue outer~ expr
          _ => {
            if stack.last() is Some((true, pending)) {
              for i in (exprs.length() - 1)>=..1 {
                pending.push(exprs[i])
              }
            } else {
              let pending : Array[Pattern] = []
              for i in (exprs.length() - 1)>=..1 {
                pending.push(exprs[i])
              }
              stack.push((true, pending))
            }
            continue outer~ exprs[0]
          }
        }
    }
    let next = while stack.last() is Some((is_all, pending)) {
      if res != is_all {
        ignore(stack.pop())
      } else {
        match pending.pop() {
          Some(expr) => {
            if pending.is_empty() {
              ignore(stack.pop())
            }
            break Some(expr)
          }
          None => ignore(stack.pop())
        }
      }
    } nobreak {
      None
    }
    match next {
      Some(expr) => continue outer~ expr
      None => return res
    }
  } nobreak {
    false
  }
}

///|
/// Build a character-class pattern.
pub fn char(cs : @shared_types.ByteSet) -> Pattern {
  if cs.is_empty() {
    empty
  } else {
    { desc: Char(cs), nullable: false, }
  }
}

///|
/// Epsilon pattern that matches empty input.
pub let epsilon : Pattern = { desc: Sequence([]), nullable: true, }

///|
/// Concatenate patterns.
pub fn seq(exprs : ReadOnlyArray[Pattern]) -> Pattern {
  // Flatten nested Sequence nodes to avoid deep nesting
  let flatten = []
  for expr in exprs {
    if expr.desc is Sequence(nested) {
      for e in nested {
        flatten.push(e)
      }
    } else {
      flatten.push(expr)
    }
  }
  match flatten {
    [expr] | ([] with expr = epsilon) => expr
    exprs =>
      {
        desc: Sequence(ReadOnlyArray::from_array(exprs)),
        nullable: exprs.all(e => e.nullable),
      }
  }
}

///|
/// Empty pattern that matches nothing.
pub let empty : Pattern = { desc: Alternation([]), nullable: false, }

///|
/// Build an alternation of patterns.
pub fn alt(exprs : ReadOnlyArray[Pattern]) -> Pattern {
  match exprs {
    [expr] | ([] with expr = empty) => expr
    exprs => { desc: Alternation(exprs), nullable: exprs.any(e => e.nullable), }
  }
}

///|
/// Apply a quantifier to a pattern.
///
/// Panics if `q` is invalid (`min < 0` or `max < min`).
pub fn quantifier(expr : Pattern, q : Quantifier) -> Pattern {
  guard q.min >= 0 else { panic() }
  guard q.max is None || (q.max is Some(max) && max >= q.min) else { panic() }
  { desc: Quantifier(q, expr), nullable: expr.nullable || q.min == 0, }
}

///|
/// Wrap a pattern in a capturing group.
pub fn capture(name? : String, expr : Pattern) -> Pattern {
  { desc: Capture(name~, expr), nullable: expr.nullable, }
}

///|
/// Create an assertion pattern node.
pub fn assertion(a : Assertion) -> Pattern {
  { desc: Assertion(a), nullable: true, }
}

///|
/// Start-of-input assertion pattern.
pub let start_of_input : Pattern = assertion(StartOfInput)

///|
/// End-of-input assertion pattern.
pub let end_of_input : Pattern = assertion(EndOfInput)

///|
/// Start-of-line assertion pattern.
pub let start_of_line : Pattern = assertion(StartOfLine)

///|
/// End-of-line assertion pattern.
pub let end_of_line : Pattern = assertion(EndOfLine)

///|
/// Start-of-word-boundary assertion pattern.
pub let start_of_word : Pattern = assertion(StartOfWord)

///|
/// End-of-word-boundary assertion pattern.
pub let end_of_word : Pattern = assertion(EndOfWord)

///|
/// Not-a-word-boundary assertion pattern.
pub let not_word_boundary : Pattern = assertion(NotWordBoundary)
