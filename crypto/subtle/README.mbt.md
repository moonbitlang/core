# Crypto Subtle

Constant-time primitives for cryptographic code, modeled after Go's
`crypto/subtle`. Each comparison predicate returns `1` for true and `0` for
false so callers can combine results branchlessly with bitwise `&`, `|`, and
`^`, and feed them directly into `constant_time_select`.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/subtle",
}
```

Compare byte slices without secret-dependent branches:

```mbt check
///|
test "constant_time_compare" {
  inspect(@subtle.constant_time_compare(b"secret", b"secret"), content="1")
  inspect(@subtle.constant_time_compare(b"secret", b"secre!"), content="0")
  inspect(@subtle.constant_time_compare(b"secret", b"short"), content="0")
}
```

Branchless predicates and selection:

```mbt check
///|
test "constant_time predicates and select" {
  let eq = @subtle.constant_time_eq(42, 42)
  let le = @subtle.constant_time_less_or_eq(-5, 10)
  let ok = eq & le
  inspect(@subtle.constant_time_select(ok, 100, 200), content="100")
  inspect(@subtle.constant_time_byte_eq(b'\xff', b'\xff'), content="1")
}
```

## Differences from Go's `crypto/subtle`

- `constant_time_select` operates on 32-bit `Int32` values, whereas Go's
  `ConstantTimeSelect` operates on machine-width `int`.
- `constant_time_less_or_eq` is defined for the full signed 32-bit `Int32`
  range (`-2147483648` to `2147483647`), whereas Go leaves negative inputs
  undefined.
- Go's runtime-specific `WithDataIndependentTiming` is omitted.

## Target Timing Notes

- These functions use fixed-length scans and branchless arithmetic without
  secret-dependent control flow or secret-indexed memory accesses. Actual
  execution timing still depends on the target compiler, runtime/JIT, and CPU
  microarchitecture (hardware data-independent timing modes such as Arm
  `FEAT_DIT` are not configured by this package).
- On the `native` target, a runtime-initialized mask barrier prevents standard
  non-LTO C/LLVM builds (where the runtime allocator is external) from proving
  a mask is restricted to `{0, 0xFFFFFFFF}` and folding masked loads or
  selections into secret-dependent pointer selects or branches. Whole-program
  LTO that inlines the runtime allocator may still optimize through this
  barrier.
- On `wasm` and `wasm-gc`, the generated instructions avoid secret-dependent
  branches and secret-indexed loads, though ordinary WebAssembly does not
  provide a portable hardware timing guarantee across engines.
- On the `js` target, JavaScript engines (such as V8 with pointer compression)
  dynamically JIT-compile code and distinguish Smi (`[-2^30, 2^30 - 1]`) vs
  boxed `HeapNumber` representations for 32-bit integers across call
  boundaries.
