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
/// A node of the priority-ordered tagged NFA.
///
/// This is the runtime counterpart of the compiler's `Tnfa2`: alternatives of
/// a `Union` are ordered by priority, capture endpoints are `Tag` nodes, and
/// zero-width assertions are explicit nodes resolved during epsilon closure.
priv enum Node {
  /// Consume one symbol from the set, then continue at the target node.
  Char(ByteSet, Int32)
  /// Epsilon alternatives, highest priority first.
  Union(FixedArray[Int32])
  /// Record the current position in the tag, then continue.
  Tag(Int32, Int32)
  /// Look-behind: bit index into the DFA state's context mask.
  After(Int32, Int32)
  /// Look-ahead: the category of the next symbol must intersect.
  Before(Category, Int32)
  Accept
}

///|
/// The pattern after capture groups are numbered and character sets are
/// mapped to symbols. Group numbers are fixed here so that copies made for
/// counted repetitions keep sharing the same tags.
priv enum Ir {
  IChar(ByteSet)
  ISeq(Array[Ir])
  IAlt(Array[Ir])
  IRepeat(Ir, min~ : Int32, max~ : Int32?, greedy~ : Bool, nullable~ : Bool)
  IGroup(Int32, Ir)
  IAfter(Category)
  IBefore(Category)
}

///|
priv struct Builder {
  nodes : Array[Node]
  table : @symbol_map.Table
  groups : Array[String?]
  after_cats : Array[Category]
}

///|
fn Builder::insert(self : Builder, node : Node) -> Int32 {
  self.nodes.push(node)
  self.nodes.length() - 1
}

///|
fn Builder::after_bit(self : Builder, cat : Category) -> Int32 {
  match self.after_cats.search(cat) {
    Some(i) => i
    None => {
      self.after_cats.push(cat)
      self.after_cats.length() - 1
    }
  }
}

///|
fn ir_after(cat : Category) -> Ir {
  IAfter(cat)
}

///|
fn ir_before(cat : Category) -> Ir {
  IBefore(cat)
}

///|
fn lower_assertion(asrt : Assertion) -> Ir {
  match asrt {
    StartOfInput => ir_after(Category::inexistant())
    EndOfInput => ir_before(Category::inexistant())
    StartOfLine => ir_after(Category::inexistant_or_newline())
    EndOfLine => ir_before(Category::inexistant_or_newline())
    StartOfWord =>
      ISeq([
        ir_after(Category::inexistant_or_non_word_end()),
        ir_before(Category::word()),
      ])
    EndOfWord =>
      ISeq([
        ir_after(Category::word()),
        ir_before(Category::inexistant_or_non_word_start()),
      ])
    NotWordBoundary =>
      IAlt([
        ISeq([ir_after(Category::word()), ir_before(Category::word())]),
        ISeq([
          ir_after(Category::inexistant_or_non_word_end()),
          ir_before(Category::inexistant_or_non_word_start()),
        ]),
      ])
  }
}

///|
priv enum LowerTask {
  Visit(Pattern)
  BuildSeq(Int32)
  BuildAlt(Int32)
  BuildRepeat(min~ : Int32, max~ : Int32?, greedy~ : Bool, nullable~ : Bool)
  BuildGroup(Int32)
}

///|
/// Number capture groups in pre-order and map character sets to symbols.
fn Builder::lower(self : Builder, pat : Pattern) -> Ir {
  let tasks : Array[LowerTask] = [Visit(pat)]
  let values : Array[Ir] = []
  while tasks.pop() is Some(task) {
    match task {
      Visit(p) =>
        match p.desc {
          Char(set) => values.push(IChar(self.table.map_set(set)))
          Sequence(pats) => {
            tasks.push(BuildSeq(pats.length()))
            for i in (pats.length() - 1)>=..0 {
              tasks.push(Visit(pats[i]))
            }
          }
          Alternation(_) => {
            // Flatten left-nested alternations built by repeated `|` so that
            // neither this pass nor code emission recurses once per operand.
            let flat : Array[Pattern] = []
            let work : Array[Pattern] = [p]
            while work.pop() is Some(cur) {
              match cur.desc {
                Alternation(ps) =>
                  for i in (ps.length() - 1)>=..0 {
                    work.push(ps[i])
                  }
                _ => flat.push(cur)
              }
            }
            tasks.push(BuildAlt(flat.length()))
            for i in (flat.length() - 1)>=..0 {
              tasks.push(Visit(flat[i]))
            }
          }
          Quantifier(q, inner) => {
            let greedy = q.mode is Greedy
            tasks.push(
              BuildRepeat(
                min=q.min,
                max=q.max,
                greedy~,
                nullable=inner.nullable,
              ),
            )
            tasks.push(Visit(inner))
          }
          Capture(name~, inner) => {
            let index = self.groups.length()
            self.groups.push(name)
            tasks.push(BuildGroup(index))
            tasks.push(Visit(inner))
          }
          Assertion(asrt) => values.push(lower_assertion(asrt))
        }
      BuildSeq(n) => {
        let start = values.length() - n
        values.push(ISeq(values.drain(start, values.length())))
      }
      BuildAlt(n) => {
        let start = values.length() - n
        values.push(IAlt(values.drain(start, values.length())))
      }
      BuildRepeat(min~, max~, greedy~, nullable~) => {
        let inner = values.unsafe_pop()
        values.push(IRepeat(inner, min~, max~, greedy~, nullable~))
      }
      BuildGroup(index) => {
        let inner = values.unsafe_pop()
        values.push(IGroup(index, inner))
      }
    }
  }
  values.unsafe_pop()
}

///|
/// A two-way epsilon choice. `first` is preferred when `greedy`.
fn Builder::choice(
  self : Builder,
  greedy : Bool,
  first : Int32,
  second : Int32,
) -> Int32 {
  self.insert(Union(if greedy { [first, second] } else { [second, first] }))
}

///|
fn Builder::set_choice(
  self : Builder,
  at : Int32,
  greedy : Bool,
  first : Int32,
  second : Int32,
) -> Unit {
  self.nodes[at] = Union(if greedy { [first, second] } else { [second, first] })
}

///|
priv enum EmitTask {
  Emit(Ir, Int32)
  EmitNext(Ir)
  FinishGroup(Int32)
  FinishAlt(Int32)
  FinishRepeatNullable(plus~ : Int32, greedy~ : Bool, next~ : Int32)
  FinishRepeatLoop(
    loop_node~ : Int32,
    greedy~ : Bool,
    next~ : Int32,
    keep_body~ : Bool,
  )
  FinishRepeatOpt(
    greedy~ : Bool,
    next~ : Int32,
    remaining~ : Int32,
    inner~ : Ir,
  )
}

///|
/// Emit nodes matching `ir` and then continuing at `next`; returns the entry
/// node. The shapes follow the compiler's `Regex_compile2.build_tnfa`.
fn Builder::emit(self : Builder, ir : Ir, next : Int32) -> Int32 {
  let tasks : Array[EmitTask] = [Emit(ir, next)]
  let entries : Array[Int32] = []
  while tasks.pop() is Some(task) {
    match task {
      Emit(ir, next) =>
        match ir {
          IChar(set) => entries.push(self.insert(Char(set, next)))
          ISeq(irs) =>
            if irs.is_empty() {
              entries.push(next)
            } else {
              for i in 0..<(irs.length() - 1) {
                tasks.push(EmitNext(irs[i]))
              }
              tasks.push(Emit(irs[irs.length() - 1], next))
            }
          IAlt(irs) =>
            match irs {
              [] => entries.push(self.insert(Char(ByteSet::empty(), next)))
              [ir] => tasks.push(Emit(ir, next))
              _ => {
                tasks.push(FinishAlt(irs.length()))
                for i in (irs.length() - 1)>=..0 {
                  tasks.push(Emit(irs[i], next))
                }
              }
            }
          IGroup(index, inner) => {
            let close = self.insert(Tag(index * 2 + 1, next))
            tasks.push(FinishGroup(index))
            tasks.push(Emit(inner, close))
          }
          IAfter(cat) =>
            entries.push(self.insert(After(self.after_bit(cat), next)))
          IBefore(cat) => entries.push(self.insert(Before(cat, next)))
          IRepeat(inner, min~, max~, greedy~, nullable~) => {
            let mandatory = if max is None && min > 0 { min - 1 } else { min }
            for _ in 0..<mandatory {
              tasks.push(EmitNext(inner))
            }
            match max {
              None =>
                if min == 0 {
                  if nullable {
                    // `x*` with nullable `x` is `(x+)?`, which keeps leftmost-first
                    // semantics when an iteration can match the empty string.
                    let plus = self.insert(Accept)
                    tasks.push(FinishRepeatNullable(plus~, greedy~, next~))
                    tasks.push(Emit(inner, plus))
                  } else {
                    let star = self.insert(Accept)
                    tasks.push(
                      FinishRepeatLoop(
                        loop_node=star,
                        greedy~,
                        next~,
                        keep_body=false,
                      ),
                    )
                    tasks.push(Emit(inner, star))
                  }
                } else {
                  // The last mandatory copy loops: `x{n,}` is `x{n-1}x+`.
                  let plus = self.insert(Accept)
                  tasks.push(
                    FinishRepeatLoop(
                      loop_node=plus,
                      greedy~,
                      next~,
                      keep_body=true,
                    ),
                  )
                  tasks.push(Emit(inner, plus))
                }
              Some(max) => {
                let opt = max - min
                if opt > 0 {
                  tasks.push(
                    FinishRepeatOpt(greedy~, next~, remaining=opt, inner~),
                  )
                  tasks.push(Emit(inner, next))
                } else {
                  entries.push(next)
                }
              }
            }
          }
        }
      EmitNext(ir) => {
        let next = entries.unsafe_pop()
        tasks.push(Emit(ir, next))
      }
      FinishGroup(index) => {
        let body = entries.unsafe_pop()
        entries.push(self.insert(Tag(index * 2, body)))
      }
      FinishAlt(n) => {
        let start = entries.length() - n
        let targets = FixedArray::makei(n, i => entries[start + i])
        for _ in 0..<n {
          ignore(entries.unsafe_pop())
        }
        entries.push(self.insert(Union(targets)))
      }
      FinishRepeatNullable(plus~, greedy~, next~) => {
        let body = entries.unsafe_pop()
        self.set_choice(plus, greedy, body, next)
        entries.push(self.choice(greedy, body, next))
      }
      FinishRepeatLoop(loop_node~, greedy~, next~, keep_body~) => {
        let body = entries.unsafe_pop()
        self.set_choice(loop_node, greedy, body, next)
        entries.push(if keep_body { body } else { loop_node })
      }
      FinishRepeatOpt(greedy~, next~, remaining~, inner~) => {
        let body = entries.unsafe_pop()
        let rest = self.choice(greedy, body, next)
        if remaining > 1 {
          tasks.push(
            FinishRepeatOpt(greedy~, next~, remaining=remaining - 1, inner~),
          )
          tasks.push(Emit(inner, rest))
        } else {
          entries.push(rest)
        }
      }
    }
  }
  entries.unsafe_pop()
}
