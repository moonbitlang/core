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
pub using @splitmix {type RandomState}

///|
/// A size-aware random value generator.
struct Generator[T] {
  generate : (Int32, RandomState) -> T
}

///|
/// Creates a generator from a function of size and random state.
pub fn[T] Generator::Generator(
  generate : (Int32, RandomState) -> T,
) -> Generator[T] {
  { generate, }
}

///|
/// Creates a generator that draws values from the type's `Arbitrary`
/// instance, for mixing `Arbitrary`-based generation into hand-written
/// generators.
///
/// ```mbt check
/// test "spawn draws from Arbitrary" {
///   let strings : @quickcheck.Generator[String] = @quickcheck.spawn()
///   let lengths = strings.samples(count=3, size=4, seed=37).map(s => s.length())
///   debug_inspect(
///     lengths,
///     content=(
///       #|[4, 2, 2]
///     ),
///   )
/// }
/// ```
pub fn[T : Arbitrary] spawn() -> Generator[T] {
  Generator(Arbitrary::arbitrary)
}

///|
/// Runs a generator with an explicit size and random state.
pub fn[T] Generator::run(
  self : Generator[T],
  size : Int32,
  state : RandomState,
) -> T {
  (self.generate)(size, state)
}

///|
/// Generates one deterministic sample.
pub fn[T] Generator::sample(
  self : Generator[T],
  size~ : Int32 = 100,
  seed~ : UInt64 = 37,
) -> T {
  self.run(size, RandomState(seed~))
}

///|
/// Generates several deterministic samples from one random state.
pub fn[T] Generator::samples(
  self : Generator[T],
  count~ : Int32 = 10,
  size~ : Int32 = 100,
  seed~ : UInt64 = 37,
) -> Array[T] {
  let state = @splitmix.RandomState(seed~)
  Array::makei(count, _ => self.run(size, state))
}

///|
/// Creates a generator that always returns `value`.
pub fn[T] pure(value : T) -> Generator[T] {
  Generator((_, _) => value)
}

///|
/// Transforms the output of a generator.
pub fn[T, U] Generator::map(
  self : Generator[T],
  transform : (T) -> U,
) -> Generator[U] {
  Generator((size, state) => transform(self.run(size, state)))
}

///|
/// Sequences a generator with a generator-producing function.
pub fn[T, U] Generator::flat_map(
  self : Generator[T],
  transform : (T) -> Generator[U],
) -> Generator[U] {
  Generator((size, state) => {
    let next_state = state.split()
    transform(self.run(size, state)).run(size, next_state)
  })
}

///|
/// Combines two generators into one producing pairs.
pub fn[T, U] Generator::zip(
  self : Generator[T],
  other : Generator[U],
) -> Generator[(T, U)] {
  self.zip_with(other, (first, second) => (first, second))
}

///|
/// Combines the outputs of two generators with `combine`.
pub fn[T, U, V] Generator::zip_with(
  self : Generator[T],
  other : Generator[U],
  combine : (T, U) -> V,
) -> Generator[V] {
  Generator((size, state) => {
    let other_state = state.split()
    combine(self.run(size, state), other.run(size, other_state))
  })
}

///|
/// Combines the outputs of three generators with `combine`.
pub fn[T, U, V, W] Generator::zip_with3(
  self : Generator[T],
  second : Generator[U],
  third : Generator[V],
  combine : (T, U, V) -> W,
) -> Generator[W] {
  Generator((size, state) => {
    let second_state = state.split()
    let third_state = second_state.split()
    combine(
      self.run(size, state),
      second.run(size, second_state),
      third.run(size, third_state),
    )
  })
}

///|
/// Creates a generator that can inspect the current size.
pub fn[T] sized(create : (Int32) -> Generator[T]) -> Generator[T] {
  Generator((size, state) => create(size).run(size, state))
}

///|
/// Transforms the size supplied to a generator.
pub fn[T] Generator::scale(
  self : Generator[T],
  transform : (Int32) -> Int32,
) -> Generator[T] {
  Generator((size, state) => self.run(transform(size), state))
}

///|
/// Runs a generator with a fixed size.
pub fn[T] Generator::resize(self : Generator[T], size : Int32) -> Generator[T] {
  self.scale(_ => size)
}

///|
/// Generates an integer from `lower` up to `upper`. Pass `inclusive=true`
/// to include the upper bound, or `inclusive=false` to exclude it.
///
/// The degenerate range where `lower == upper` always yields `lower`. Aborts
/// if `lower` is greater than `upper`.
#label_migration(inclusive, fill=true, msg="Pass inclusive=false to keep the previous int_range behavior")
pub fn int_range(
  lower : Int32,
  upper : Int32,
  inclusive~ : Bool = false,
) -> Generator[Int32] {
  guard lower < upper else {
    if lower == upper {
      return pure(lower)
    }
    abort("int_range: lower bound exceeds upper bound")
  }
  // A closed interval can contain all 2^32 values.
  let span = upper.to_int64() - lower.to_int64()
  let width = if inclusive { span + 1L } else { span }
  Generator((_, state) => {
    let offset = state.next_uint64(limit=width.reinterpret_as_uint64())
    (lower.to_int64() + offset.reinterpret_as_int64()).to_int()
  })
}

///|
/// Generates a character from `lower` up to `upper`. Pass `inclusive=true` to
/// include the upper bound, or `inclusive=false` to exclude it.
/// Equal bounds always yield `lower`, as in `int_range`.
///
/// A range spanning the surrogate block skips it, so every generated code
/// point is a valid Unicode scalar value. The bounds themselves must be
/// valid scalar values (aborts on a surrogate or out-of-range bound, which
/// can only be produced with `unsafe_to_char`) and must form a non-empty
/// range.
#label_migration(inclusive, fill=true, msg="Pass inclusive=true to keep the previous char_range behavior")
pub fn char_range(
  lower : Char,
  upper : Char,
  inclusive~ : Bool = true,
) -> Generator[Char] {
  let lo = lower.to_int()
  let hi = upper.to_int()
  fn is_surrogate(code : Int32) -> Bool {
    code >= 0xD800 && code <= 0xDFFF
  }

  guard lo <= hi else { abort("char_range: lower bound exceeds upper bound") }
  guard lo >= 0 && hi <= 0x10FFFF && !is_surrogate(lo) && !is_surrogate(hi) else {
    abort("char_range: bounds must be Unicode scalar values")
  }
  // When the range spans the surrogate block, draw from a contiguous index
  // space of the valid scalars and shift past the block.
  let gap = if lo < 0xD800 && hi > 0xDFFF { 0x800 } else { 0 }
  let end = hi - gap + (if inclusive { 1 } else { 0 })
  int_range(lo, end, inclusive=false).map(code => {
    let code = if code >= 0xD800 { code + gap } else { code }
    code.to_char().unwrap()
  })
}

///|
/// Randomly selects one of the supplied generators.
pub fn[T] one_of(generators : ArrayView[Generator[T]]) -> Generator[T] {
  guard !generators.is_empty() else { abort("one_of: empty array") }
  let generators = generators.to_owned()
  int_range(0, generators.length(), inclusive=false).flat_map(index => {
    generators[index]
  })
}

///|
/// Randomly selects one of the supplied values.
/// @alert unsafe "Panics if `values` is empty."
pub fn[T] elements(values : ArrayView[T]) -> Generator[T] {
  guard !values.is_empty() else { abort("elements: empty array") }
  let values = values.to_owned()
  int_range(0, values.length(), inclusive=false).map(index => values[index])
}

///|
/// Randomly selects a generator according to its weight.
pub fn[T] frequency(
  generators : ArrayView[(UInt32, Generator[T])],
) -> Generator[T] {
  guard !generators.is_empty() else { abort("frequency: empty array") }
  // UInt32 weights in an Int32-indexed array sum to less than 2^63.
  let total = for pair in generators; total = UInt64(0) {
    let (weight, _) = pair
    continue total + weight.to_uint64()
  } nobreak {
    total
  }
  guard total > 0 else { abort("frequency: total weight is zero") }
  let generators = generators.to_owned()
  Generator((size, state) => {
    let choice = state.next_uint64(limit=total)
    for pair in generators; remaining = choice {
      let (weight, generator) = pair
      if remaining < weight.to_uint64() {
        break generator.run(size, state)
      }
      continue remaining - weight.to_uint64()
    } nobreak {
      abort("frequency: invalid weights")
    }
  })
}

///|
/// Generates an array with exactly `size` independently drawn elements.
pub fn[T] Generator::array_with_size(
  self : Generator[T],
  size : Int32,
) -> Generator[Array[T]] {
  guard size >= 0 else { abort("array_with_size: negative size") }
  Generator((sample_size, state) => {
    Array::makei(size, _ => self.run(sample_size, state))
  })
}
