# moonbitlang/core

[![check](https://github.com/moonbitlang/core/actions/workflows/stable-check.yml/badge.svg)](https://github.com/moonbitlang/core/actions/workflows/stable-check.yml) [![Coverage Status](https://coveralls.io/repos/github/moonbitlang/core/badge.svg?branch=main)](https://coveralls.io/github/moonbitlang/core?branch=main)
[![doc](https://img.shields.io/badge/docs-mooncakes.io-green)](https://mooncakes.io/docs/moonbitlang/core)




moonbitlang/core is the standard library of the [MoonBit language](https://www.moonbitlang.com/). It is released alongside the compiler. You can view the documentation for the latest official release at <https://mooncakes.io/docs/moonbitlang/core/>. This repository serves as the development repository.

## Architecture at a glance

Almost every package in this repository sits on top of `builtin`, which is
available in every MoonBit program without an import (`builtin` itself
bootstraps on the tiny `abort` package). `prelude` is opened automatically
and re-exports the commonly used names from `builtin` plus a few companions
(`Debug`, `Json`, `ToJson`, `BigInt`, `Ref`, `Lazy`, test assertions, …). Everything else is an
ordinary package imported as `moonbitlang/core/<pkg>` and used via `@<pkg>`:

```mermaid
graph BT
  builtin["<b>builtin</b> (implicitly available, no import)<br/>Array · FixedArray · Map · String · Bytes · views<br/>Iter · StringBuilder<br/>traits: Eq · Compare · Hash · Show · Default"]
  prelude["<b>prelude</b> — auto-opened re-exports<br/>from builtin, json, debug, test, bigint, …"] --> builtin
  values["<b>value types</b><br/>bool · byte · char · unit · option · result<br/>error · ref · tuple · cmp · range · lazy"] --> builtin
  numbers["<b>numerics</b><br/>int · uint · int8 · int16 · uint16<br/>int64 · uint64 · int128 · uint128<br/>double · float · bigint · v128 · math"] --> builtin
  text["<b>text & binary</b><br/>string · bytes · buffer · encoding/*<br/>lexbuf"] --> builtin
  mut["<b>mutable collections</b><br/>array · hashmap · hashset · deque · queue<br/>priority_queue · set · sorted_map · sorted_set"] --> builtin
  imm["<b>immutable collections</b><br/>list · lazy_list · immut/vector<br/>immut/hashmap · immut/sorted_map · …"] --> builtin
  tools["<b>algorithms & tooling</b><br/>json · diff · random · quickcheck · argparse<br/>bench · test · debug · env"] --> builtin
```

## Fixed-width integers

The prelude exports `Int8`, `Int128` and `UInt128`. Use explicit constructors
such as `Int8(-1)` and `UInt128(1) << 127`. Constructors require in-range
values. Integer conversions keep the low bits when narrowing, so
`Int8::from_int(255)` returns `Int8(-1)`. Floating-point conversions truncate
toward zero, saturate at the bounds and map NaN to zero.

Addition, subtraction and multiplication wrap at the type width. Shifts use the
count modulo that width. Division and remainder reject a zero divisor and
the signed minimum divided by `-1`.

The default implementation uses `Int32` for `Int8` and `BigInt` for the 128-bit
types. Use package values such as `@int128.min_value` and `@uint128.max_value`.
A compiler supporting all three builtins and their primitives can select
the intrinsic implementation with `moonc -cfg builtin_integers=true` when
compiling core. That configuration also supports typed integer literals and
package constants such as `@int128.MIN_VALUE`.

## Current status

It is experimental and under active development. At this early stage, our primary focus is on enhancing the functionality of `moonbitlang/core`.

⚠️**The API is subject to change.**

## Contributing

We are actively developing moonbitlang/core and appreciate your help!

To contribute, please read the contribution guidelines at [CONTRIBUTING.md](./CONTRIBUTING.md).

### Being a collaborator

Note we regularly evaluate external contributions and invite active contributors to join us as collaborators, thank you!
To keep the contributors manageable, we will revoke commit rights if external collaborators are not active for over 6 months.
