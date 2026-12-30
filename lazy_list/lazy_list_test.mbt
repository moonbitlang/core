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
test "empty / is_empty / head / tail" {
  let xs : @lazy_list.LazyList[Int32] = @lazy_list.empty()
  inspect(xs.is_empty(), content="true")
  debug_inspect(xs.head(), content="None")
  debug_inspect(xs.tail(), content="None")
}

///|
test "lazy_cons / head / tail" {
  let ys = @lazy_list.from_iter([|2, 3|])
  let xs = @lazy_list.lazy_cons(1, () => ys)
  debug_inspect(xs.head(), content="Some(1)")
  debug_inspect(xs.tail().unwrap().to_array(), content="[2, 3]")
}

///|
test "from_iter is re-traversable and memoizes pulls" {
  let pulls : Ref[Int32] = Ref(0)
  let source = [1, 2, 3, 4]
  let underlying = source.iter()
  let counted = Iter(() => {
    match underlying.next() {
      None => None
      Some(x) => {
        pulls.val += 1
        Some(x)
      }
    }
  })
  let xs = @lazy_list.from_iter(counted)
  // First traversal forces every cell.
  debug_inspect(xs.to_array(), content="[1, 2, 3, 4]")
  let after_first = pulls.val
  // Second traversal must not pull again — every tail is memoized.
  debug_inspect(xs.to_array(), content="[1, 2, 3, 4]")
  inspect(pulls.val == after_first, content="true")
  // One pull per element; the trailing `None` does not increment the
  // counter (it only fires inside `Some`).
  inspect(pulls.val, content="4")
}

///|
test "infinite streams are safe to take a prefix from" {
  fn repeat(value : Int32) -> @lazy_list.LazyList[Int32] {
    @lazy_list.lazy_cons(value, () => repeat(value))
  }

  fn iterate(seed : Int32, f : (Int32) -> Int32) -> @lazy_list.LazyList[Int32] {
    @lazy_list.lazy_cons(seed, () => iterate(f(seed), f))
  }

  debug_inspect(repeat(7).take(0).to_array(), content="[]")
  debug_inspect(repeat(7).take(3).to_array(), content="[7, 7, 7]")
  debug_inspect(
    iterate(1, x => x * 2).take(5).to_array(),
    content="[1, 2, 4, 8, 16]",
  )
}

///|
test "map / filter (lazy)" {
  let xs = @lazy_list.from_iter([|1, 2, 3, 4, 5|])
  debug_inspect(xs.map(x => x + 10).to_array(), content="[11, 12, 13, 14, 15]")
  debug_inspect(xs.filter(x => x % 2 == 0).to_array(), content="[2, 4]")
}

///|
test "the head of a lazy prefix does not demand its second element" {
  let pulls = Ref(0)
  let xs = @lazy_list.lazy_cons(4, () => {
    pulls.val += 1
    LazyList([8])
  })
  assert_eq(xs.take(2).head(), Some(4))
  assert_eq(pulls.val, 0)
  assert_eq(xs.take_while(x => x < 7).head(), Some(4))
  assert_eq(pulls.val, 0)
  assert_eq(xs.iter().next(), Some(4))
  assert_eq(pulls.val, 0)
  assert_eq(xs.take(2).to_array(), [4, 8])
  assert_eq(pulls.val, 1)
}

///|
test "take / drop / take_while / drop_while" {
  let xs = @lazy_list.from_iter([|1, 2, 3, 4, 5|])
  debug_inspect(xs.take(3).to_array(), content="[1, 2, 3]")
  debug_inspect(xs.take(0).to_array(), content="[]")
  debug_inspect(xs.take(99).to_array(), content="[1, 2, 3, 4, 5]")
  debug_inspect(xs.drop(2).to_array(), content="[3, 4, 5]")
  debug_inspect(xs.drop(99).to_array(), content="[]")
  let ys = @lazy_list.from_iter([|1, 2, 3, 4, 1, 2|])
  debug_inspect(ys.take_while(x => x < 3).to_array(), content="[1, 2]")
  debug_inspect(ys.drop_while(x => x < 3).to_array(), content="[3, 4, 1, 2]")
}

///|
test "concat / flat_map / zip" {
  let xs = @lazy_list.from_iter([|1, 2, 3|])
  let ys = @lazy_list.from_iter([|4, 5|])
  debug_inspect(xs.concat(ys).to_array(), content="[1, 2, 3, 4, 5]")
  debug_inspect(
    xs.flat_map(x => @lazy_list.from_iter([|x, x * 10|])).to_array(),
    content="[1, 10, 2, 20, 3, 30]",
  )
  // flat_map skipping empty mappings.
  debug_inspect(
    xs
    .flat_map(x => {
      if x == 2 {
        @lazy_list.empty()
      } else {
        @lazy_list.lazy_cons(x, () => @lazy_list.empty())
      }
    })
    .to_array(),
    content="[1, 3]",
  )
  debug_inspect(xs.zip(ys).to_array(), content="[(1, 4), (2, 5)]")
}

///|
test "each / fold" {
  let xs = @lazy_list.from_iter([|10, 20, 30, 40|])
  inspect(xs.fold(init=0, (acc, x) => acc + x), content="100")
  let buf = []
  xs.each(x => buf.push(x))
  debug_inspect(buf, content="[10, 20, 30, 40]")
}

///|
test "iter bridge is independent per call" {
  let xs = @lazy_list.from_iter([|1, 2, 3|])
  let i1 = xs.iter()
  let i2 = xs.iter()
  debug_inspect(i1.next(), content="Some(1)")
  // Second iterator starts from the beginning.
  debug_inspect(i2.next(), content="Some(1)")
  debug_inspect(i1.next(), content="Some(2)")
  debug_inspect(i2.next(), content="Some(2)")
}

///|
test "iter does not over-force the tail" {
  // Pulling the head element must not run the tail thunk.
  let pulls : Ref[Int32] = Ref(0)
  let xs = @lazy_list.lazy_cons(1, () => {
    pulls.val += 1
    @lazy_list.empty()
  })
  let it = xs.iter()
  debug_inspect(it.next(), content="Some(1)")
  inspect(pulls.val, content="0")
  // Second call advances and forces the (now empty) tail.
  debug_inspect(it.next(), content="None")
  inspect(pulls.val, content="1")
}

///|
test "iter handles empty, exhaustion, and step-by-step forcing" {
  let empty_it : Iter[Int32] = @lazy_list.empty().iter()
  debug_inspect(empty_it.next(), content="None")
  debug_inspect(empty_it.next(), content="None")
  let pulls : Ref[Int32] = Ref(0)
  fn nats(n : Int32) -> @lazy_list.LazyList[Int32] {
    @lazy_list.lazy_cons(n, () => {
      pulls.val += 1
      if n >= 2 {
        @lazy_list.empty()
      } else {
        nats(n + 1)
      }
    })
  }

  let it = nats(0).iter()
  inspect(pulls.val, content="0")
  debug_inspect((it.next(), pulls.val), content="(Some(0), 0)")
  debug_inspect((it.next(), pulls.val), content="(Some(1), 1)")
  debug_inspect((it.next(), pulls.val), content="(Some(2), 2)")
  debug_inspect((it.next(), pulls.val), content="(None, 3)")
  debug_inspect((it.next(), pulls.val), content="(None, 3)")
}

///|
suberror NegativeFound

///|
test "drop_while accepts a raising predicate" {
  // Strict skip phase: a raising predicate propagates immediately. The
  // lazy combinators (map / filter / take_while / flat_map) cannot
  // accept raise? because they run the callback inside the memoized
  // tail thunks, which are non-raising by design.
  fn pred(x : Int32) -> Bool raise NegativeFound {
    if x < 0 {
      raise NegativeFound
    }
    x < 3
  }

  let xs = @lazy_list.from_iter([|1, 2, 3, 4|])
  debug_inspect(xs.drop_while(pred).to_array(), content="[3, 4]")
  // Short-circuits: pred(3) returns false, so pred(-1) is never called
  // and no error is raised even though -1 would trigger one.
  let zs = @lazy_list.from_iter([|1, 3, -1|])
  debug_inspect(zs.drop_while(pred).to_array(), content="[3, -1]")
  // A predicate that raises mid-skip propagates out of drop_while.
  let ys = @lazy_list.from_iter([|1, -1, 5|])
  try ys.drop_while(pred) catch {
    _ => ()
  } noraise {
    _ => fail("expected NegativeFound to propagate")
  }
}

///|
test "zip leaves both tails suspended until the next pair is needed" {
  let pulls = Ref(0)
  let left = @lazy_list.lazy_cons(4, () => {
    pulls.val += 1
    @lazy_list.empty()
  })
  let right = @lazy_list.lazy_cons(8, () => {
    pulls.val += 1
    @lazy_list.empty()
  })
  let pairs = left.zip(right)
  assert_eq(pairs.head(), Some((4, 8)))
  assert_eq(pulls.val, 0)
  assert_eq(pairs.to_array(), [(4, 8)])
  assert_eq(pulls.val, 1)
}

///|
test "zip is left-biased: does not force right tail when left ends first" {
  // After consuming the only pair, the right side's tail must not be
  // forced — `zip` detects end-of-stream from the left side first.
  let right_pulls : Ref[Int32] = Ref(0)
  let short_left = @lazy_list.lazy_cons(1, () => @lazy_list.empty())
  let long_right = @lazy_list.lazy_cons(2, () => {
    right_pulls.val += 1
    @lazy_list.empty()
  })
  let zipped = short_left.zip(long_right).to_array()
  debug_inspect(zipped, content="[(1, 2)]")
  inspect(right_pulls.val, content="0")
}

///|
test "zip's left bias: right-shorter forces one extra left tail" {
  // Documenting the asymmetric behavior: when the right side is shorter,
  // `zip` cannot detect termination without first forcing the next left
  // cell. This is unavoidable without a look-ahead protocol.
  //
  // Setup: left has 2 elements ([1, 3]), right has 1 element ([2]).
  // After yielding (1, 2), zip forces the left tail to discover whether
  // there's a second pair — at that point it sees the right is empty
  // and stops. The left tail force is the "one extra".
  let left_pulls : Ref[Int32] = Ref(0)
  let long_left = @lazy_list.lazy_cons(1, () => {
    left_pulls.val += 1
    @lazy_list.lazy_cons(3, () => @lazy_list.empty())
  })
  let short_right = @lazy_list.lazy_cons(2, () => @lazy_list.empty())
  let zipped = long_left.zip(short_right).to_array()
  debug_inspect(zipped, content="[(1, 2)]")
  // Exactly one extra force on the left tail, as documented.
  inspect(left_pulls.val, content="1")
}

///|
test "lazy semantics: map does not force tail until observed" {
  let pulls : Ref[Int32] = Ref(0)
  let xs = @lazy_list.from_iter([|1, 2, 3|]).map(x => {
    pulls.val += 1
    x * 2
  })
  // map applies f to the head eagerly (odd-style), so one force already
  // happened when constructing the mapped Cons. Tails are still lazy.
  inspect(pulls.val, content="1")
  debug_inspect(xs.head(), content="Some(2)")
  debug_inspect(xs.take(2).to_array(), content="[2, 4]")
  // After observing two elements, exactly two map applications occurred.
  inspect(pulls.val, content="2")
}

///|
test "Debug walks only the forced prefix" {
  // Fully forced: every element printed.
  let strict = @lazy_list.from_iter([|1, 2, 3|]).map(x => x)
  // Force everything.
  let _ = strict.to_array()
  @debug.debug_inspect(strict, content="<LazyList: [1, 2, 3]>")
  // Infinite stream is safe — only forced cells contribute.
  fn iterate(seed : Int32, f : (Int32) -> Int32) -> @lazy_list.LazyList[Int32] {
    @lazy_list.lazy_cons(seed, () => iterate(f(seed), f))
  }

  let stream = iterate(0, x => x + 1)
  @debug.debug_inspect(stream, content="<LazyList: [0, ...]>")
  // Force a prefix and re-render: the previously evaluated cells stay
  // memoized, so the rendering grows accordingly.
  let buf = []
  stream.iter().take(3).each(x => buf.push(x))
  debug_inspect(buf, content="[0, 1, 2]")
  @debug.debug_inspect(stream, content="<LazyList: [0, 1, 2, ...]>")
  // Empty list has no prefix and no unforced marker.
  let empty : @lazy_list.LazyList[Int32] = @lazy_list.empty()
  @debug.debug_inspect(empty, content="<LazyList: []>")
}

// =====================================================================
// Stack safety of `concat`.
// =====================================================================

///|
/// `((([] ++ [from]) ++ [from + 1]) ++ ...) ++ [until - 1]` — every
/// `concat` ends up inside the left argument of the next one, which is
/// what the accumulator idiom `acc = acc.concat(...)` builds.
fn left_nested_concat(
  from : Int32,
  until : Int32,
) -> @lazy_list.LazyList[Int32] {
  let mut acc : @lazy_list.LazyList[Int32] = @lazy_list.empty()
  for i in from..<until {
    acc = acc.concat(@lazy_list.from_iter([|i|]))
  }
  acc
}

///|
/// The mirror image: `[from] ++ ([from + 1] ++ (... ++ [until - 1]))`.
fn right_nested_concat(
  from : Int32,
  until : Int32,
) -> @lazy_list.LazyList[Int32] {
  let mut acc : @lazy_list.LazyList[Int32] = @lazy_list.empty()
  for i = until - 1; i >= from; i = i - 1 {
    acc = @lazy_list.from_iter([|i|]).concat(acc)
  }
  acc
}

///|
test "concat: a left-nested chain forces without recursing" {
  // Reaching the *second* element is already the whole problem: it is
  // the first tail force, and it is the one that has to see through
  // every pending append at once.
  let xs = left_nested_concat(0, 50000)
  debug_inspect(xs.take(3).to_array(), content="[0, 1, 2]")
  // ...and the rest of the traversal has to stay linear: a forcing path
  // that re-nests the chain after every step would not finish here.
  inspect(xs.fold(init=0, (acc, x) => acc + x), content="1249975000")
}

///|
test "concat: a right-nested chain forces without recursing" {
  let xs = right_nested_concat(0, 50000)
  debug_inspect(xs.take(3).to_array(), content="[0, 1, 2]")
  inspect(xs.fold(init=0, (acc, x) => acc + x), content="1249975000")
}

///|
test "concat: appending empty lists neither accumulates nor diverges" {
  let mut acc = @lazy_list.from_iter([|1, 2, 3|])
  for _ in 0..<50000 {
    acc = acc.concat(@lazy_list.empty())
  }
  debug_inspect(acc.to_array(), content="[1, 2, 3]")
}

///|
test "flat_map forces the inner and outer tails only when each is needed" {
  let outer = Ref(0)
  let inner = Ref(0)
  let xs = @lazy_list.lazy_cons(4, () => {
    outer.val += 1
    @lazy_list.empty()
  })
  let ys = xs.flat_map(x => {
    @lazy_list.lazy_cons(x, () => {
      inner.val += 1
      LazyList([x + 1])
    })
  })
  assert_eq(ys.head(), Some(4))
  assert_eq((inner.val, outer.val), (0, 0))
  assert_eq(ys.take(2).to_array(), [4, 5])
  assert_eq((inner.val, outer.val), (1, 0))
  assert_eq(ys.to_array(), [4, 5])
  assert_eq((inner.val, outer.val), (1, 1))
}

///|
test "flat_map over a deeply nested concat is stack safe" {
  // `flat_map` chains through `concat_lazy`, which shares `concat`'s
  // representation, so it has to survive the same shape.
  let xs = left_nested_concat(0, 20000).flat_map(x => {
    @lazy_list.from_iter([|x, x|])
  })
  inspect(xs.iter().count(), content="40000")
}

///|
test "concat leaves the right-hand side untouched until the left ends" {
  let pulls : Ref[Int32] = Ref(0)
  let left = @lazy_list.from_iter([|1, 2|])
  let right = @lazy_list.lazy_cons(3, () => {
    pulls.val += 1
    @lazy_list.empty()
  })
  let both = left.concat(right)
  debug_inspect(both.take(3).to_array(), content="[1, 2, 3]")
  // Only the right-hand *head* has been observed; its tail thunk has
  // not run.
  inspect(pulls.val, content="0")
  debug_inspect(both.to_array(), content="[1, 2, 3]")
  inspect(pulls.val, content="1")
}

///|
test "concat keeps both sides memoized across traversals" {
  let pulls : Ref[Int32] = Ref(0)
  fn counted(source : Array[Int32]) -> @lazy_list.LazyList[Int32] {
    let underlying = source.iter()
    @lazy_list.from_iter(
      Iter(() => {
        match underlying.next() {
          None => None
          Some(x) => {
            pulls.val += 1
            Some(x)
          }
        }
      }),
    )
  }

  let both = counted([1, 2]).concat(counted([3, 4]))
  debug_inspect(both.to_array(), content="[1, 2, 3, 4]")
  inspect(pulls.val, content="4")
  // Second traversal walks cached cells only — no further pulls.
  debug_inspect(both.to_array(), content="[1, 2, 3, 4]")
  inspect(pulls.val, content="4")
}

///|
test "LazyList constructor copies the view" {
  let arr = [1, 2, 3, 4]
  let xs = @lazy_list.LazyList(arr[1:])
  arr[2] = 30
  debug_inspect(xs.to_array(), content="[2, 3, 4]")
  debug_inspect(xs.tail().map(t => t.to_array()), content="Some([3, 4])")
  inspect(@lazy_list.LazyList(([] : Array[Int32])).is_empty(), content="true")
}

///|
test "Default is the empty lazy list" {
  let xs : @lazy_list.LazyList[Int32] = Default::default()
  inspect(xs.is_empty(), content="true")
  debug_inspect(xs.to_array(), content="[]")
}
