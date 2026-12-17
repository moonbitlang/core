# Crypto Subtle

Constant-time primitives for cryptographic code, modeled after Go's
`crypto/subtle`. Each comparison predicate returns `1` for true and `0` for
false so callers can combine results branchlessly with bitwise `&`, `|`, and
`^`, and feed them directly into `constant_time_select` and
`constant_time_copy`.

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

The destination of `constant_time_copy` and `xor_bytes` is a mutable byte view.
Each source can be `Bytes`, `BytesView`, or a byte array or array view.
You can pass a digest directly and mix source types in the same call.
For literal sources, use `b"abc"`, `[b'a', b'b', b'c']`, or an explicit
type such as `([0x61, 0x62, 0x63] : Bytes)`. An unannotated array of
numbers is inferred as `Array[Int32]`.

```mbt check
///|
test "constant_time_copy and xor_bytes" {
  let dst : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let src = b"\x10\x11\x12\x13"
  @subtle.constant_time_copy(1, dst.mut_view(), src)
  inspect(Bytes::from_array(dst), content="b\"\\x10\\x11\\x12\\x13\"")
  let mask = b"\xff\x0f\xf0\x00"
  let n = @subtle.xor_bytes(dst.mut_view(), dst, mask)
  inspect(n, content="4")
  inspect(Bytes::from_array(dst), content="b\"\\xef\\x1e\\xe2\\x13\"")
}
```

## Differences from Go's `crypto/subtle`

- `constant_time_select` operates on 32-bit `Int32` values, whereas Go's
  `ConstantTimeSelect` operates on machine-width `int`.
- `constant_time_less_or_eq` is defined for the full signed 32-bit `Int32`
  range (`-2147483648` to `2147483647`), whereas Go leaves negative inputs
  undefined.
- `constant_time_copy` guarantees snapshot semantics for overlapping `x` and
  `y` (as if `y` were read before writing `x`), whereas Go's implementation
  copies forward without promising snapshot semantics.
- On the `js` target, when `dst` and an input to `xor_bytes` are backed by
  distinct TypedArray buffer objects whose effective offsets intersect at
  different positions (such as distinct `SharedArrayBuffer` wrappers),
  `xor_bytes` snapshots the input before writing `dst` so independent buffers
  succeed and aliased shared wrappers do not corrupt output (same-buffer
  inexact overlaps still panic without modifying `dst`).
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
