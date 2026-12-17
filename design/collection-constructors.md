# Collection constructors

Keep initial elements positional in `Set([a, b])` and `Map([(k, v)])`.
Label the capacity hint. For example, `Set([a, b], capacity=8)` reserves
room for eight elements in total, including `a` and `b`.

## Why keep `Set([])`?

MoonBit only allows default values on labelled parameters. Giving `items`
a default of `[]` would allow `Set()` and `Set(capacity=8)`, but would
also turn `Set([a, b])` into `Set(items=[a, b])`.
Even with `moon fix`, the trial migration touched 166 calls in core alone.
Revisit this if MoonBit can support both `Set()` and `Set([a, b])`
without a migration.

## Why does `Array` take only capacity?

An array literal already builds the desired collection. For a stack with
one initial element and room for eight, use `Array(capacity=8)..push(first)`.
This writes directly into the reserved buffer. In the native build of
[the proposed constructor](https://github.com/moonbitlang/core/pull/5323),
`Array(items=[first], capacity=8)` allocated a temporary array and copied
its element into the reserved buffer.
