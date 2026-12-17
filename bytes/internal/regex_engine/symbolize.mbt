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
fn symbolize(symbol_map~ : @symbol_map.SymbolMap, expr : Pattern) -> Unit {
  let stack : Array[Pattern] = [expr]
  while stack.pop() is Some(expr) {
    match expr.desc {
      Char(s) => symbol_map.split(s)
      Sequence(l) | Alternation(l) =>
        for i in (l.length() - 1)>=..0 {
          stack.push(l[i])
        }
      Quantifier(_, r) | Capture(r, ..) => stack.push(r)
      Assertion(StartOfLine) | Assertion(EndOfLine) =>
        symbol_map.split(ByteSet::char('\n'))
      Assertion(StartOfWord)
      | Assertion(EndOfWord)
      | Assertion(NotWordBoundary) => symbol_map.split(word_set)
      Assertion(StartOfInput) | Assertion(EndOfInput) => ()
    }
  }
}
