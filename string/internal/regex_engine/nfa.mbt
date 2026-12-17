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
  Char(RecharSet, Int32)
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
  IChar(RecharSet)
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
priv enum LowerIrTask {
  Visit(Pattern)
  BuildSeq(Int32)
  BuildAlt(Int32)
  BuildRepeat(min~ : Int32, max~ : Int32?, greedy~ : Bool, nullable~ : Bool)
  BuildGroup(Int32)
}

///|
fn flatten_seq_patterns(pat : Pattern, out : Array[Pattern]) -> Unit {
  let stack : Array[Pattern] = [pat]
  while stack.pop() is Some(cur) {
    match cur.desc {
      Sequence(ps) =>
        for i in (ps.length() - 1)>=..0 {
          stack.push(ps[i])
        }
      _ => out.push(cur)
    }
  }
}

///|
fn flatten_alt_patterns(pat : Pattern, out : Array[Pattern]) -> Unit {
  let stack : Array[Pattern] = [pat]
  while stack.pop() is Some(cur) {
    match cur.desc {
      Alternation(ps) =>
        for i in (ps.length() - 1)>=..0 {
          stack.push(ps[i])
        }
      _ => out.push(cur)
    }
  }
}

///|
/// Number capture groups in pre-order and map character sets to symbols.
fn Builder::lower(self : Builder, pat : Pattern) -> Ir {
  let work : Array[LowerIrTask] = [Visit(pat)]
  let results : Array[Ir] = []
  let flat : Array[Pattern] = []
  while work.pop() is Some(task) {
    match task {
      Visit(cur) =>
        match cur.desc {
          Char(set) => results.push(IChar(self.table.map_set(set)))
          Sequence(_) => {
            flat.clear()
            flatten_seq_patterns(cur, flat)
            work.push(BuildSeq(flat.length()))
            for i in (flat.length() - 1)>=..0 {
              work.push(Visit(flat[i]))
            }
          }
          Alternation(_) => {
            flat.clear()
            flatten_alt_patterns(cur, flat)
            work.push(BuildAlt(flat.length()))
            for i in (flat.length() - 1)>=..0 {
              work.push(Visit(flat[i]))
            }
          }
          Quantifier(q, inner) => {
            work.push(
              BuildRepeat(
                min=q.min,
                max=q.max,
                greedy=q.mode is Greedy,
                nullable=inner.nullable,
              ),
            )
            work.push(Visit(inner))
          }
          Capture(name~, inner) => {
            let index = self.groups.length()
            self.groups.push(name)
            work.push(BuildGroup(index))
            work.push(Visit(inner))
          }
          Assertion(asrt) => results.push(lower_assertion(asrt))
        }
      BuildSeq(count) => {
        let start = results.length() - count
        results.push(ISeq(results.drain(start, results.length())))
      }
      BuildAlt(count) => {
        let start = results.length() - count
        results.push(IAlt(results.drain(start, results.length())))
      }
      BuildRepeat(min~, max~, greedy~, nullable~) => {
        let inner = results.pop().unwrap()
        results.push(IRepeat(inner, min~, max~, greedy~, nullable~))
      }
      BuildGroup(index) => {
        let inner = results.pop().unwrap()
        results.push(IGroup(index, inner))
      }
    }
  }
  results.pop().unwrap()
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
priv enum EmitCont {
  SeqStep(Array[Ir], Int32)
  AltCollect(Array[Ir], Int32, FixedArray[Int32], Int32)
  GroupOpen(Int32)
  RepeatUnboundedPatch(Int32, Bool, Int32, Int32, Int32, Ir)
  RepeatBoundedStep(Ir, Int32, Bool, Int32, Int32)
  RepeatMandatory(Ir, Int32)
}

///|
/// Emit nodes matching `ir` and then continuing at `next`; returns the entry
/// node. The shapes follow the compiler's `Regex_compile2.build_tnfa`.
fn Builder::emit(self : Builder, ir : Ir, next : Int32) -> Int32 {
  let conts : Array[EmitCont] = []
  let mut cur_ir = ir
  let mut cur_next = next
  let mut has_ir = true
  let mut ret = 0
  let mut done = false
  while !done {
    if has_ir {
      match cur_ir {
        IChar(set) => {
          ret = self.insert(Char(set, cur_next))
          has_ir = false
        }
        IAfter(cat) => {
          ret = self.insert(After(self.after_bit(cat), cur_next))
          has_ir = false
        }
        IBefore(cat) => {
          ret = self.insert(Before(cat, cur_next))
          has_ir = false
        }
        ISeq(irs) =>
          if irs.is_empty() {
            ret = cur_next
            has_ir = false
          } else {
            let last = irs.length() - 1
            if last > 0 {
              conts.push(SeqStep(irs, last - 1))
            }
            cur_ir = irs[last]
          }
        IAlt(irs) =>
          match irs {
            [] => {
              ret = self.insert(Char(RecharSet::empty(), cur_next))
              has_ir = false
            }
            [single] => cur_ir = single
            _ => {
              let entries = FixedArray::make(irs.length(), 0)
              conts.push(AltCollect(irs, cur_next, entries, 0))
              cur_ir = irs[0]
            }
          }
        IGroup(index, inner) => {
          let close = self.insert(Tag(index * 2 + 1, cur_next))
          conts.push(GroupOpen(index))
          cur_ir = inner
          cur_next = close
        }
        IRepeat(inner, min~, max~, greedy~, nullable~) => {
          let mandatory = if max is None && min > 0 { min - 1 } else { min }
          match max {
            None =>
              if min == 0 {
                if nullable {
                  // `x*` with nullable `x` is `(x+)?`, which keeps leftmost-first
                  // semantics when an iteration can match the empty string.
                  let plus = self.insert(Accept)
                  conts.push(
                    RepeatUnboundedPatch(
                      plus, greedy, cur_next, 0, mandatory, inner,
                    ),
                  )
                  cur_ir = inner
                  cur_next = plus
                } else {
                  let star = self.insert(Accept)
                  conts.push(
                    RepeatUnboundedPatch(
                      star, greedy, cur_next, 1, mandatory, inner,
                    ),
                  )
                  cur_ir = inner
                  cur_next = star
                }
              } else {
                // The last mandatory copy loops: `x{n,}` is `x{n-1}x+`.
                let plus = self.insert(Accept)
                conts.push(
                  RepeatUnboundedPatch(
                    plus, greedy, cur_next, 2, mandatory, inner,
                  ),
                )
                cur_ir = inner
                cur_next = plus
              }
            Some(max_val) => {
              let optional = max_val - min
              if optional > 0 {
                conts.push(
                  RepeatBoundedStep(
                    inner, optional, greedy, cur_next, mandatory,
                  ),
                )
                cur_ir = inner
              } else if mandatory > 0 {
                if mandatory > 1 {
                  conts.push(RepeatMandatory(inner, mandatory - 1))
                }
                cur_ir = inner
              } else {
                ret = cur_next
                has_ir = false
              }
            }
          }
        }
      }
    } else {
      match conts.pop() {
        None => done = true
        Some(SeqStep(irs, idx)) => {
          if idx > 0 {
            conts.push(SeqStep(irs, idx - 1))
          }
          cur_ir = irs[idx]
          cur_next = ret
          has_ir = true
        }
        Some(AltCollect(irs, alt_next, entries, idx)) => {
          entries[idx] = ret
          let next_idx = idx + 1
          if next_idx < irs.length() {
            conts.push(AltCollect(irs, alt_next, entries, next_idx))
            cur_ir = irs[next_idx]
            cur_next = alt_next
            has_ir = true
          } else {
            ret = self.insert(Union(entries))
          }
        }
        Some(GroupOpen(index)) => ret = self.insert(Tag(index * 2, ret))
        Some(
          RepeatUnboundedPatch(node, greedy, exit_next, kind, mandatory, inner),
        ) => {
          self.set_choice(node, greedy, ret, exit_next)
          let rest = match kind {
            0 => self.choice(greedy, ret, exit_next)
            1 => node
            _ => ret
          }
          if mandatory > 0 {
            if mandatory > 1 {
              conts.push(RepeatMandatory(inner, mandatory - 1))
            }
            cur_ir = inner
            cur_next = rest
            has_ir = true
          } else {
            ret = rest
          }
        }
        Some(RepeatBoundedStep(inner, remaining, greedy, exit_next, mandatory)) => {
          let rest = self.choice(greedy, ret, exit_next)
          if remaining > 1 {
            conts.push(
              RepeatBoundedStep(
                inner,
                remaining - 1,
                greedy,
                exit_next,
                mandatory,
              ),
            )
            cur_ir = inner
            cur_next = rest
            has_ir = true
          } else if mandatory > 0 {
            if mandatory > 1 {
              conts.push(RepeatMandatory(inner, mandatory - 1))
            }
            cur_ir = inner
            cur_next = rest
            has_ir = true
          } else {
            ret = rest
          }
        }
        Some(RepeatMandatory(inner, remaining)) => {
          if remaining > 1 {
            conts.push(RepeatMandatory(inner, remaining - 1))
          }
          cur_ir = inner
          cur_next = ret
          has_ir = true
        }
      }
    }
  }
  ret
}
