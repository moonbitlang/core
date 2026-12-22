This is the standard library for [MoonBit](https://docs.moonbitlang.com).

# Refactoring tips

- MoonBit code is organized in block style, each block is separated by `///|`,
the order of each block is irrelevant. In some refactorings, you can process
block by block independently.

- When every field of an exported struct is private, declare it as `struct T`
  and omit `priv` on its fields. This exposes the abstract type `T` to other packages.

- Try to keep deprecated blocks in file called `deprecated.mbt`  in each directory.

- `moon fmt` is used to format your code properly.

- `moon check` also updates the generated interface of the package, each package
has a generated interface file `.mbti`, it is a brief formal description of the package. 
If nothing in `.mbti` changes, this means your change does not bring the visible changes to the external package users, 
it is typically a safe refactoring.

- So in the last step, you typically run `moon check && moon fmt` to update the interface and format the code. You also
check the diffs of `.mbti` file to see if the changes are expected.

- You should run `moon test` to check the test is passed. MoonBit supports snapshot testing, so in some cases,
your changes indeed change the behavior of the code, you should run `moon test --update` to update the snapshot.

- You can run `moon check` to check the code is linted correctly.

- For Wasm benchmarks, build in release mode and run `wasm-opt` on both the
  baseline and candidate with the same flags before timing the optimized modules.
  For example, use `wasm-opt -all -Oz input.wasm -o input.opt.wasm`. Report
  the `wasm-opt` version, flags, and Wasm runtime alongside the timings.

- MoonBit packages are organized per directory, for each directory, there is a `moon.pkg` file listing its dependencies.
Each package has its files and blackbox test files (common, ending in `_test.mbt`) and whitebox test files (ending in `_wbtest.mbt`).

- In the toplevel directory, this is a `moon.mod` file listing about the module and some meta information.

- When writing tests, you are encouraged to use `inspect` and run `moon test --update` to update the snapshots, only use assertions
  like `assert_eq` when you are in some loops where each snapshot may vary. You can use `moon coverage analyze > uncovered.log` to see which parts of your code are not covered by tests.

- Prefer range pattern matching (`match c { '0'..<='9' => ..., 'A'..<='F' => ..., ... }`) over chained `if/else if` range comparisons.

# `String` / `StringView` UTF-16 invariant

- Standard library code assumes `String` and `StringView` values are **well-formed UTF-16** (no unpaired surrogates, and `StringView` boundaries do not split a surrogate pair).
- All safe constructors and slicing operations must maintain this invariant. Do not add defensive unpaired-surrogate handling or workarounds in ordinary string/text APIs that assume valid `String`/`StringView` inputs (only low-level UTF-16/decoding boundaries that explicitly convert raw bytes or code units need to handle ill-formed surrogates).
- Because `String`/`StringView` are well-formed UTF-16, idiomatic `StringView` pattern matching (`[c, .. rest]`), `lexscan`, and `lexmatch` can be used directly without extra surrogate guards.

# Trait-method promotion (`extend`)

When a type `impl`s a trait, the trait's methods can be *promoted* to inherent
methods (`x.method(..)`) via an explicit `pub extend` block in the package's
`extends.mbt`. The rule for what we promote vs. deprecate
(`#deprecated(.., skip_current_package=true)` + `#doc(hidden)`) is driven by
**where the trait lives** — because promoting a method couples the type's
package to the trait's package:

- **Traits whose home is `builtin`** (`Add`…`Sub`, `Compare`, `Eq`, `Hash`,
  `Show`, `Default`, `Logger`, `ToStringView`): every package already depends on
  `builtin`, so promoting them creates **no cycle** — safe on any type.
- **Traits whose home is a higher package** (`@json.ToJson`, `@json.FromJson`,
  `@quickcheck.Arbitrary`, `@debug.Debug`): promoting them on a lower-level type
  would form a cycle (`builtin → json` etc.), so they are **never promoted** —
  always use the free function (`@json.from_json`, `@quickcheck.…`,
  `@debug.Debug`).

Within the "safe to promote" set:

- **Operators** (`add`, `sub`, `mul`, `div`, `mod`, `neg`, `land`, `lor`, `lxor`,
  `shl`, `shr`): promoted on every type — the named method is a first-class value
  the operator syntax can't give you. Exception: `Path::div` stays deprecated
  toward `/` or `join`, because `Path::join` already provides the same operation
  as a first-class function with a clearer name.
- **`Compare::compare`, `Eq::equal`, `Hash::hash`**: promoted **uniformly on
  every type** that impls them (they're all in `builtin`, no cycle, and it keeps
  the surface uniform). Exactly **one** method per trait is promoted — the
  user-facing primary one. For the defaulted methods:
  - Omit `extend` for `Compare::{op_lt, op_le, op_ge, op_gt}`. Use `<`, `<=`, `>=`, and `>`.
  - Keep `Eq::not_equal` promotions deprecated in favor of `!=`.
  - Keep `Hash::hash_combine` promotions deprecated. Use it via the trait.

  (`compare` and `equal` are still worth promoting even though `<` and `==`
  exist, because they're the *required* trait methods and the only way to pass
  the operation as a first-class value — e.g. `Int::equal` into a fold. The
  derivatives above are defaulted members that add nothing over the operator.)

  **Tuples** get the same promotions but with `#doc(hidden)` (the synthetic
  `Tuple(N)::…` names are ugly in the interface; the methods still work without
  a warning).
- **`Show::to_string`**: promoted only for types with a **canonical string
  representation** (scalars, strings). Collections deprecate it toward
  `@debug.Debug` (there's no single canonical `Show` for a collection).
  **Error types** with a `Show` impl count as canonical: their `Show` is the
  human-readable message, so `to_string` is promoted (`fail(err.to_string())`).
  `CoverageCounter::to_string` also stays promoted: its `Show` renders the
  counter representation used by coverage reporting. Wrapping an array does
  not make it a general-purpose collection without a canonical string form.
  Omit `extend` for `Show::output`. Use `Show::output(x, logger)` to write to a logger.
- **`Default::default`**: **deprecated** — a literal (`0`, `[]`, `None`, `""`,
  `b'\x00'`) or `Default::default()` via the trait bound is clearer, and it keeps
  the interface lean. (Exception: `Byte::default()` is kept promoted **for now** —
  Moon's generated test drivers call `FixedArray::make(512, Byte::default())`, so
  deprecating it breaks `moon test --build-only --deny-warn`. moonbitlang/moon#1938
  removes that call; deprecate `Byte` like the rest once a moon release ships.)
- **`ToJson::to_json`**: **not promoted** — use **`Json(x)`**, the constructor of
  `Json` (re-exported by the prelude, so it needs no import in packages using
  the prelude). Between that and `Json`'s literal sugar
  (`([x, y] : Json)`, `({ "k": v } : Json)`) you rarely need `x.to_json()` at
  all, and serialization is cold, so nothing is lost by going through the
  constructor. `Json` and `ToJson` live in `@json`; the prelude keeps `Json(x)`
  available without a package qualifier, just as it does for `Repr(x)` from
  `@debug`.

This policy governs a package's own `extends.mbt` (its public API surface).

**Test fixtures should be `priv`.** A type declared in a `_test.mbt` file with no
visibility modifier is *abstract-public*, so `implicit_impl_as_method` fires for
its derived impls and you end up writing `pub extend` ceremony that has nothing
to do with the test. Declare such types `priv` instead — then they need no
`extend` at all. If a test needs to call a promoted method on one, use the trait
form (`ToJson::to_json(x)`, `Default::default()`).

After editing `extends.mbt`, run `moon check && moon fmt` and check the `.mbti`
diff. `#doc(hidden)` alone (no `#deprecated`) keeps a promotion working but hides
it from the generated interface — that's how tuples stay usable but tidy.
