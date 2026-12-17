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
/// `Bytes` and `FixedArray[Byte]` share one backing layout on native and linear
/// wasm backends; the borrowed array is used strictly for read-only vector loads.
#cfg(any(target="native", target="wasm"))
fn bytes_as_fixedarray(data : Bytes) -> FixedArray[Byte] = "%identity"

///|
/// Runtime-allocated zero slot used as a mask barrier on the native C backend
/// without requiring a `native-stub` archive (which Moon's linker skips for
/// prebuilt standard-library packages). Because `FixedArray::make` allocates
/// through the external `moonbit_make_int32_array` runtime symbol, standard
/// non-LTO C/LLVM builds cannot prove the element is zero and therefore cannot
/// fold masked loads into secret-selected addresses (e.g. `csel` + single
/// `ldrb`). Whole-program LTO that inlines the runtime allocator may still
/// optimize through this barrier.
#cfg(target="native")
let native_barrier_zero : FixedArray[UInt32] = FixedArray::make(1, 0U)

///|
#cfg(target="native")
#inline
fn value_barrier_u32(x : UInt32) -> UInt32 {
  // SAFETY: `native_barrier_zero` always has length 1.
  x ^ native_barrier_zero.unsafe_get(0)
}

///|
#cfg(any(target="wasm", target="wasm-gc"))
#inline
fn value_barrier_u32(x : UInt32) -> UInt32 {
  x
}

///|
/// Returns `1` if `x == 0U` and `0` otherwise, using only 32-bit unsigned
/// bitwise/arithmetic operations (branchless).
#cfg(not(target="js"))
#inline
fn ct_is_zero_u32(x : UInt32) -> Int32 {
  // For any non-zero 32-bit `x`, either `x` or `0U - x` has bit 31 set,
  // whereas for `x == 0U` both have bit 31 clear.
  value_barrier_u32(((x | (0U - x)) >> 31) ^ 1U).reinterpret_as_int()
}

///|
/// Returns `1` if `x == y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`.
#cfg(not(target="js"))
pub fn constant_time_byte_eq(x : Byte, y : Byte) -> Int32 {
  let z = (x ^ y).to_uint()
  value_barrier_u32((z - 1U) >> 31).reinterpret_as_int()
}

///|
/// Returns `1` if `x == y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`.
#cfg(target="js")
pub fn constant_time_byte_eq(x : Byte, y : Byte) -> Int32 {
  // Pure signed Int32 arithmetic over [0, 255] avoids unsigned `>>> 0`
  // conversions and sign-bit deoptimizations in JS JITs.
  let z = (x ^ y).to_int()
  ((z - 1) >> 31) & 1
}

///|
/// Returns `1` if `x == y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`.
#cfg(not(target="js"))
pub fn constant_time_eq(x : Int32, y : Int32) -> Int32 {
  ct_is_zero_u32((x ^ y).reinterpret_as_uint())
}

///|
/// Returns `1` if `x == y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`. Note that JS runtimes may box 32-bit integers outside the Smi
/// range (`[-2^30, 2^30 - 1]`).
#cfg(target="js")
pub fn constant_time_eq(x : Int32, y : Int32) -> Int32 {
  // Fold the 32-bit XOR into [0, 65535] using only signed shifts/masks so no
  // intermediate can overflow or trigger unsigned `>>> 0` sign guards in V8.
  let z = x ^ y
  let any = (z & 0xFFFF) | ((z >> 16) & 0xFFFF)
  ((any - 1) >> 31) & 1
}

///|
/// Returns `1` if `x <= y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`. Defined for all signed 32-bit integers.
#cfg(not(target="js"))
pub fn constant_time_less_or_eq(x : Int32, y : Int32) -> Int32 {
  // Compute signed `y < x` in bit 31 via wrapping 32-bit unsigned arithmetic:
  // when `x` and `y` have the same sign, `y - x` never overflows and its sign
  // bit is `y < x`; when their signs differ, `y < x` iff `y` is negative.
  let ux = x.reinterpret_as_uint()
  let uy = y.reinterpret_as_uint()
  let diff = uy - ux
  let lt = (diff ^ ((uy ^ ux) & (diff ^ uy))) >> 31
  value_barrier_u32(lt ^ 1U).reinterpret_as_int()
}

///|
/// Returns `1` if `x <= y` and `0` otherwise, using branchless arithmetic on
/// `x` and `y`. Defined for all signed 32-bit integers. Note that JS runtimes
/// may box 32-bit integers outside the Smi range (`[-2^30, 2^30 - 1]`).
#cfg(target="js")
pub fn constant_time_less_or_eq(x : Int32, y : Int32) -> Int32 {
  // Split into signed high 16 bits [-32768, 32767] and unsigned low 16 bits
  // [0, 65535]. Every intermediate stays in [-65536, 65535], avoiding both
  // 32-bit signed overflow and unsigned `>>> 0` sign-bit guards in JS JITs.
  let xh = x >> 16
  let yh = y >> 16
  let xl = x & 0xFFFF
  let yl = y & 0xFFFF
  let borrow = (yl - xl) >> 31
  let res = yh - xh + borrow
  ((res >> 31) & 1) ^ 1
}

///|
/// Returns `x` if `v == 1` and `y` if `v == 0`, using branchless arithmetic on
/// `v`, `x`, and `y`.
///
/// The result is unspecified if `v` is neither `0` nor `1`.
#cfg(not(target="js"))
pub fn constant_time_select(v : Int32, x : Int32, y : Int32) -> Int32 {
  let mask = value_barrier_u32(0U - v.reinterpret_as_uint()).reinterpret_as_int()
  (mask & x) | (mask.lnot() & y)
}

///|
/// Returns `x` if `v == 1` and `y` if `v == 0`, using branchless arithmetic on
/// `v`, `x`, and `y`. Note that JS runtimes may box 32-bit integers outside
/// the Smi range (`[-2^30, 2^30 - 1]`).
///
/// The result is unspecified if `v` is neither `0` nor `1`.
#cfg(target="js")
pub fn constant_time_select(v : Int32, x : Int32, y : Int32) -> Int32 {
  let mask = 0 - v
  (mask & x) | (mask.lnot() & y)
}

///|
#cfg(any(target="native", target="wasm"))
fn compare_bytes(x : BytesView, y : BytesView, len : Int32) -> Int32 {
  let x_bytes = x.data()
  let y_bytes = y.data()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  let mut diff = 0U
  let mut i = 0
  if len >= 16 {
    let xb = bytes_as_fixedarray(x_bytes)
    let yb = bytes_as_fixedarray(y_bytes)
    let mut acc0 = @simd.i32x4_splat(0U)
    let mut acc1 = @simd.i32x4_splat(0U)
    let mut acc2 = @simd.i32x4_splat(0U)
    let mut acc3 = @simd.i32x4_splat(0U)
    let end64 = len - len % 64
    while i < end64 {
      // SAFETY: `i + 64 <= len == x.length() == y.length()`, so all four
      // 16-byte vector loads lie within their respective backing buffers.
      let x0 = @simd.v128_load(xb, x_start + i)
      let y0 = @simd.v128_load(yb, y_start + i)
      let x1 = @simd.v128_load(xb, x_start + i + 16)
      let y1 = @simd.v128_load(yb, y_start + i + 16)
      let x2 = @simd.v128_load(xb, x_start + i + 32)
      let y2 = @simd.v128_load(yb, y_start + i + 32)
      let x3 = @simd.v128_load(xb, x_start + i + 48)
      let y3 = @simd.v128_load(yb, y_start + i + 48)
      acc0 = @simd.v128_or_(acc0, @simd.v128_xor(x0, y0))
      acc1 = @simd.v128_or_(acc1, @simd.v128_xor(x1, y1))
      acc2 = @simd.v128_or_(acc2, @simd.v128_xor(x2, y2))
      acc3 = @simd.v128_or_(acc3, @simd.v128_xor(x3, y3))
      i += 64
    }
    let mut acc = @simd.v128_or_(
      @simd.v128_or_(acc0, acc1),
      @simd.v128_or_(acc2, acc3),
    )
    let end16 = len - len % 16
    while i < end16 {
      // SAFETY: `i + 16 <= len == x.length() == y.length()`.
      let xv = @simd.v128_load(xb, x_start + i)
      let yv = @simd.v128_load(yb, y_start + i)
      acc = @simd.v128_or_(acc, @simd.v128_xor(xv, yv))
      i += 16
    }
    diff = @simd.i32x4_extract_lane(acc, 0) |
      @simd.i32x4_extract_lane(acc, 1) |
      @simd.i32x4_extract_lane(acc, 2) |
      @simd.i32x4_extract_lane(acc, 3)
  }
  while i < len {
    // SAFETY: `i < len == x.length() == y.length()`, so `x_start + i` and
    // `y_start + i` lie within `x_bytes` and `y_bytes`.
    diff = diff |
      (x_bytes.unsafe_get(x_start + i) ^ y_bytes.unsafe_get(y_start + i)).to_uint()
    i += 1
  }
  ct_is_zero_u32(diff)
}

///|
#cfg(target="wasm-gc")
fn compare_bytes(x : BytesView, y : BytesView, len : Int32) -> Int32 {
  let x_bytes = x.data()
  let y_bytes = y.data()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  let mut diff = 0U
  for i in 0..<len {
    // SAFETY: `i < len == x.length() == y.length()`, so `x_start + i` and
    // `y_start + i` lie within `x_bytes` and `y_bytes`.
    diff = diff |
      (x_bytes.unsafe_get(x_start + i) ^ y_bytes.unsafe_get(y_start + i)).to_uint()
  }
  ct_is_zero_u32(diff)
}

///|
#cfg(target="js")
fn compare_bytes(x : BytesView, y : BytesView, len : Int32) -> Int32 {
  let x_bytes = x.data()
  let y_bytes = y.data()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  let mut diff = 0
  for i in 0..<len {
    // SAFETY: `i < len == x.length() == y.length()`, so `x_start + i` and
    // `y_start + i` lie within `x_bytes` and `y_bytes`.
    diff = diff |
      (x_bytes.unsafe_get(x_start + i) ^ y_bytes.unsafe_get(y_start + i)).to_int()
  }
  ((diff - 1) >> 31) & 1
}

///|
/// Returns `1` if `x` and `y` have equal lengths and equal contents, and `0`
/// otherwise.
///
/// When `x.length() == y.length()`, scans all bytes without secret-dependent
/// branches or secret-indexed memory accesses. If `x.length() != y.length()`,
/// returns `0` immediately. Actual execution timing still depends on the
/// target compiler, runtime, and CPU microarchitecture.
pub fn constant_time_compare(x : BytesView, y : BytesView) -> Int32 {
  let len = x.length()
  if len != y.length() {
    return 0
  }
  compare_bytes(x, y, len)
}
