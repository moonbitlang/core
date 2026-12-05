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
/// Borrow the backing buffer of a `MutArrayView[Byte]`. Callers must access
/// only `[view.start_offset(), view.start_offset() + view.length())`.
fn mut_view_buf(view : MutArrayView[Byte]) -> FixedArray[Byte] = "%arrayview.buf"

///|
/// Borrow the backing buffer of an `ArrayView[Byte]` for read-only access or
/// alias checks. Callers must access only
/// `[view.start_offset(), view.start_offset() + view.length())`.
fn array_view_buf(view : ArrayView[Byte]) -> FixedArray[Byte] = "%arrayview.buf"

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
/// Returns `true` when `[a_start, a_start + n)` and `[b_start, b_start + n)`
/// share backing storage and overlap at different start offsets (`n > 0`).
/// Depends only on public buffer identities and slice bounds.
#cfg(not(target="js"))
fn has_inexact_overlap(
  a_buf : FixedArray[Byte],
  a_start : Int32,
  b_buf : FixedArray[Byte],
  b_start : Int32,
  n : Int32,
) -> Bool {
  physical_equal(a_buf, b_buf) &&
  a_start != b_start &&
  a_start < b_start + n &&
  b_start < a_start + n
}

///|
/// Cached intrinsic `%TypedArray%.prototype` getters captured at package
/// initialization time so subclass overrides or later prototype mutations
/// cannot spoof buffer identity or `byteOffset`.
#cfg(target="js")
#external
priv type JsIntrinsics

///|
#cfg(target="js")
extern "js" fn js_capture_intrinsics() -> JsIntrinsics =
  #|() => {
  #|  const taProto = Object.getPrototypeOf(Uint8Array.prototype);
  #|  const getBuf = Object.getOwnPropertyDescriptor(taProto, "buffer")?.get;
  #|  const getOff = Object.getOwnPropertyDescriptor(taProto, "byteOffset")?.get;
  #|  return { getBuf, getOff };
  #|}

///|
#cfg(target="js")
let js_intrinsics : JsIntrinsics = js_capture_intrinsics()

///|
#cfg(target="js")
extern "js" fn js_has_inexact_overlap(
  intr : JsIntrinsics,
  a_buf : FixedArray[Byte],
  a_start : Int32,
  b_buf : FixedArray[Byte],
  b_start : Int32,
  n : Int32,
) -> Bool =
  #|(intr, a, a_start, b, b_start, n) => {
  #|  const aIsView = ArrayBuffer.isView(a);
  #|  const bIsView = ArrayBuffer.isView(b);
  #|  let ab, ao = a_start, bb, bo = b_start;
  #|  if (aIsView) {
  #|    ab = intr.getBuf.call(a);
  #|    ao = intr.getOff.call(a) + a_start;
  #|  }
  #|  if (bIsView) {
  #|    bb = intr.getBuf.call(b);
  #|    bo = intr.getOff.call(b) + b_start;
  #|  }
  #|  if (a !== b && (!aIsView || !bIsView || ab !== bb)) return false;
  #|  return ao !== bo && ao < bo + n && bo < ao + n;
  #|}

///|
/// On JS, `FixedArray[Byte]` is a `Uint8Array`, so two distinct views (for
/// example created via `.subarray(...)` over FFI) can alias the same
/// `ArrayBuffer` or `SharedArrayBuffer` at different `byteOffset`s. Reads
/// `buffer` and `byteOffset` through cached `%TypedArray%.prototype` intrinsic
/// getters so subclass property overrides cannot spoof overlap detection. Plain
/// `Array[Byte]` is not a TypedArray view and falls back to reference identity.
#cfg(target="js")
fn has_inexact_overlap(
  a_buf : FixedArray[Byte],
  a_start : Int32,
  b_buf : FixedArray[Byte],
  b_start : Int32,
  n : Int32,
) -> Bool {
  js_has_inexact_overlap(js_intrinsics, a_buf, a_start, b_buf, b_start, n)
}

///|
#cfg(target="js")
extern "js" fn js_may_alias_distinct_buffers(
  intr : JsIntrinsics,
  x_buf : FixedArray[Byte],
  x_start : Int32,
  y_buf : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
) -> Bool =
  #|(intr, x, x_start, y, y_start, len) => {
  #|  if (x === y || !ArrayBuffer.isView(x) || !ArrayBuffer.isView(y)) {
  #|    return false;
  #|  }
  #|  const xb = intr.getBuf.call(x);
  #|  const yb = intr.getBuf.call(y);
  #|  if (xb === yb) return false;
  #|  const xo = intr.getOff.call(x) + x_start;
  #|  const yo = intr.getOff.call(y) + y_start;
  #|  return xo !== yo && xo < yo + len && yo < xo + len;
  #|}

///|
/// Returns `true` when `x` and `y` on JS are TypedArray views backed by
/// distinct buffer objects whose effective byte ranges intersect at different
/// offsets. Distinct `SharedArrayBuffer` wrappers (via structured cloning or
/// `WebAssembly.Memory.grow()`) can share underlying memory without exposing a
/// reliable brand check when prototypes are mutated, so callers snapshot in
/// this case without relying on `ArrayBuffer.prototype.byteLength`.
#cfg(target="js")
fn may_alias_distinct_buffers(
  x_buf : FixedArray[Byte],
  x_start : Int32,
  y_buf : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
) -> Bool {
  js_may_alias_distinct_buffers(
    js_intrinsics, x_buf, x_start, y_buf, y_start, len,
  )
}

///|
/// Returns `true` when copying `y` into `x` requires backward traversal to
/// preserve snapshot semantics (`x` starts strictly inside `y`).
#cfg(not(target="js"))
fn needs_backward_copy(
  x_buf : FixedArray[Byte],
  x_start : Int32,
  y_buf : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
) -> Bool {
  physical_equal(x_buf, y_buf) && x_start > y_start && x_start < y_start + len
}

///|
#cfg(target="js")
extern "js" fn js_needs_backward_copy(
  intr : JsIntrinsics,
  x_buf : FixedArray[Byte],
  x_start : Int32,
  y_buf : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
) -> Bool =
  #|(intr, x, x_start, y, y_start, len) => {
  #|  const xIsView = ArrayBuffer.isView(x);
  #|  const yIsView = ArrayBuffer.isView(y);
  #|  let xb, xo = x_start, yb, yo = y_start;
  #|  if (xIsView) {
  #|    xb = intr.getBuf.call(x);
  #|    xo = intr.getOff.call(x) + x_start;
  #|  }
  #|  if (yIsView) {
  #|    yb = intr.getBuf.call(y);
  #|    yo = intr.getOff.call(y) + y_start;
  #|  }
  #|  if (x !== y && (!xIsView || !yIsView || xb !== yb)) return false;
  #|  return xo > yo && xo < yo + len;
  #|}

///|
#cfg(target="js")
fn needs_backward_copy(
  x_buf : FixedArray[Byte],
  x_start : Int32,
  y_buf : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
) -> Bool {
  js_needs_backward_copy(js_intrinsics, x_buf, x_start, y_buf, y_start, len)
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

///|
#cfg(any(target="native", target="wasm"))
fn copy_bytes_forward(
  xb : FixedArray[Byte],
  x_start : Int32,
  yb : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
  ymask_u32 : UInt32,
) -> Unit {
  let mut i = 0
  if len >= 16 {
    let v_mask = @simd.i32x4_splat(ymask_u32)
    let end64 = len - len % 64
    while i < end64 {
      // SAFETY: `i + 64 <= len`, so all four 16-byte slices lie within `x` and
      // `y`. All eight vectors are loaded before any store, so forward overlap
      // with `x_start <= y_start` never overwrites an unread element of `y`.
      let x0 = @simd.v128_load(xb, x_start + i)
      let y0 = @simd.v128_load(yb, y_start + i)
      let x1 = @simd.v128_load(xb, x_start + i + 16)
      let y1 = @simd.v128_load(yb, y_start + i + 16)
      let x2 = @simd.v128_load(xb, x_start + i + 32)
      let y2 = @simd.v128_load(yb, y_start + i + 32)
      let x3 = @simd.v128_load(xb, x_start + i + 48)
      let y3 = @simd.v128_load(yb, y_start + i + 48)
      @simd.v128_store(xb, x_start + i, @simd.v128_bitselect(y0, x0, v_mask))
      @simd.v128_store(
        xb,
        x_start + i + 16,
        @simd.v128_bitselect(y1, x1, v_mask),
      )
      @simd.v128_store(
        xb,
        x_start + i + 32,
        @simd.v128_bitselect(y2, x2, v_mask),
      )
      @simd.v128_store(
        xb,
        x_start + i + 48,
        @simd.v128_bitselect(y3, x3, v_mask),
      )
      i += 64
    }
    let end16 = len - len % 16
    while i < end16 {
      // SAFETY: `i + 16 <= len`, so `[x_start + i, x_start + i + 16)` and
      // `[y_start + i, y_start + i + 16)` lie within `x` and `y`. Both vectors
      // are loaded before storing, so forward overlap with `x_start <= y_start`
      // never overwrites an unread element of `y`.
      let xv = @simd.v128_load(xb, x_start + i)
      let yv = @simd.v128_load(yb, y_start + i)
      @simd.v128_store(xb, x_start + i, @simd.v128_bitselect(yv, xv, v_mask))
      i += 16
    }
  }
  let ymask = ymask_u32.to_byte()
  let xmask = ymask.lnot()
  while i < len {
    // SAFETY: `i < len`, so `x_start + i` and `y_start + i` lie within `x` and `y`.
    let dst_byte = xb.unsafe_get(x_start + i)
    let src_byte = yb.unsafe_get(y_start + i)
    xb.unsafe_set(x_start + i, (dst_byte & xmask) | (src_byte & ymask))
    i += 1
  }
}

///|
#cfg(any(target="native", target="wasm"))
fn copy_bytes_backward(
  xb : FixedArray[Byte],
  x_start : Int32,
  yb : FixedArray[Byte],
  y_start : Int32,
  len : Int32,
  ymask_u32 : UInt32,
) -> Unit {
  let mut pos = len
  if pos >= 16 {
    let v_mask = @simd.i32x4_splat(ymask_u32)
    while pos >= 16 {
      pos -= 16
      // SAFETY: `0 <= pos` and `pos + 16 <= len`, so both 16-byte accesses lie
      // within `x` and `y`. Both vectors are loaded before storing, and
      // iterating backward with `x_start > y_start` never overwrites an unread
      // element of `y`.
      let xv = @simd.v128_load(xb, x_start + pos)
      let yv = @simd.v128_load(yb, y_start + pos)
      @simd.v128_store(xb, x_start + pos, @simd.v128_bitselect(yv, xv, v_mask))
    }
  }
  let ymask = ymask_u32.to_byte()
  let xmask = ymask.lnot()
  while pos > 0 {
    pos -= 1
    // SAFETY: `0 <= pos < len`, so `x_start + pos` and `y_start + pos` lie
    // within `x` and `y`.
    let dst_byte = xb.unsafe_get(x_start + pos)
    let src_byte = yb.unsafe_get(y_start + pos)
    xb.unsafe_set(x_start + pos, (dst_byte & xmask) | (src_byte & ymask))
  }
}

///|
/// Copies the contents of `y` into `x` (which must have equal length) if
/// `v == 1`, or leaves `x` unchanged if `v == 0`, without secret-dependent
/// branches or secret-selected memory addresses.
///
/// `x` and `y` may overlap in any way; the result is as if `y` were read
/// before writing `x`.
///
/// Panics if `x.length() != y.length()`. The behavior is unspecified if `v` is
/// neither `0` nor `1`.
#cfg(any(target="native", target="wasm"))
pub fn constant_time_copy(
  v : Int32,
  x : MutArrayView[Byte],
  y : ArrayView[Byte],
) -> Unit {
  let len = x.length()
  if len != y.length() {
    abort("subtle.constant_time_copy: slices have different lengths")
  }
  if len == 0 {
    return
  }
  let ymask_u32 = value_barrier_u32(0U - v.reinterpret_as_uint())
  let xb = mut_view_buf(x)
  let yb = array_view_buf(y)
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if needs_backward_copy(xb, x_start, yb, y_start, len) {
    copy_bytes_backward(xb, x_start, yb, y_start, len, ymask_u32)
  } else {
    copy_bytes_forward(xb, x_start, yb, y_start, len, ymask_u32)
  }
}

///|
/// Copies the contents of `y` into `x` (which must have equal length) if
/// `v == 1`, or leaves `x` unchanged if `v == 0`, without branching on `v` or
/// byte contents.
///
/// `x` and `y` may overlap in any way; the result is as if `y` were read
/// before writing `x`.
///
/// Panics if `x.length() != y.length()`. The behavior is unspecified if `v` is
/// neither `0` nor `1`.
#cfg(target="wasm-gc")
pub fn constant_time_copy(
  v : Int32,
  x : MutArrayView[Byte],
  y : ArrayView[Byte],
) -> Unit {
  let len = x.length()
  if len != y.length() {
    abort("subtle.constant_time_copy: slices have different lengths")
  }
  if len == 0 {
    return
  }
  let ymask = (0 - v).to_byte()
  let xmask = ymask.lnot()
  let xb = mut_view_buf(x)
  let yb = array_view_buf(y)
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if needs_backward_copy(xb, x_start, yb, y_start, len) {
    let mut i = len
    while i > 0 {
      i -= 1
      // SAFETY: `0 <= i < len == x.length() == y.length()`.
      let dst_byte = x.unsafe_get(i)
      let src_byte = y.unsafe_get(i)
      x.unsafe_set(i, (dst_byte & xmask) | (src_byte & ymask))
    }
  } else {
    for i in 0..<len {
      // SAFETY: `0 <= i < len == x.length() == y.length()`.
      let dst_byte = x.unsafe_get(i)
      let src_byte = y.unsafe_get(i)
      x.unsafe_set(i, (dst_byte & xmask) | (src_byte & ymask))
    }
  }
}

///|
/// Copies the contents of `y` into `x` (which must have equal length) if
/// `v == 1`, or leaves `x` unchanged if `v == 0`, without branching on `v` or
/// byte contents.
///
/// `x` and `y` may overlap in any way; the result is as if `y` were read
/// before writing `x`.
///
/// Panics if `x.length() != y.length()`. The behavior is unspecified if `v` is
/// neither `0` nor `1`.
#cfg(target="js")
pub fn constant_time_copy(
  v : Int32,
  x : MutArrayView[Byte],
  y : ArrayView[Byte],
) -> Unit {
  let len = x.length()
  if len != y.length() {
    abort("subtle.constant_time_copy: slices have different lengths")
  }
  if len == 0 {
    return
  }
  let ymask = (0 - v).to_byte()
  let xmask = ymask.lnot()
  let xb = mut_view_buf(x)
  let yb = array_view_buf(y)
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if may_alias_distinct_buffers(xb, x_start, yb, y_start, len) {
    // Snapshot `y` unconditionally (independent of `v`) when distinct
    // TypedArray backing buffers have intersecting byte ranges at different
    // offsets (e.g. structured-cloned or grown SharedArrayBuffer wrappers).
    // Allocate with a public zero so JS initialization never branches on `y[0]`.
    let snap = FixedArray::make(len, b'\x00')
    for i in 0..<len {
      // SAFETY: `0 <= i < len == y.length() == snap.length()`.
      snap.unsafe_set(i, y.unsafe_get(i))
    }
    for i in 0..<len {
      // SAFETY: `0 <= i < len == x.length() == snap.length()`.
      let dst_byte = x.unsafe_get(i)
      let src_byte = snap.unsafe_get(i)
      x.unsafe_set(i, (dst_byte & xmask) | (src_byte & ymask))
    }
  } else if needs_backward_copy(xb, x_start, yb, y_start, len) {
    let mut i = len
    while i > 0 {
      i -= 1
      // SAFETY: `0 <= i < len == x.length() == y.length()`.
      let dst_byte = x.unsafe_get(i)
      let src_byte = y.unsafe_get(i)
      x.unsafe_set(i, (dst_byte & xmask) | (src_byte & ymask))
    }
  } else {
    for i in 0..<len {
      // SAFETY: `0 <= i < len == x.length() == y.length()`.
      let dst_byte = x.unsafe_get(i)
      let src_byte = y.unsafe_get(i)
      x.unsafe_set(i, (dst_byte & xmask) | (src_byte & ymask))
    }
  }
}

///|
/// Sets `dst[i] = x[i] ^ y[i]` for all `0 <= i < n` where
/// `n = min(x.length(), y.length())`, returning `n`.
///
/// If `dst.length() < n`, panics without modifying `dst`.
/// `dst[:n]` and `x[:n]` (or `y[:n]`) may overlap exactly or not at all;
/// otherwise `xor_bytes` panics without modifying `dst`.
#cfg(any(target="native", target="wasm"))
pub fn xor_bytes(
  dst : MutArrayView[Byte],
  x : ArrayView[Byte],
  y : ArrayView[Byte],
) -> Int32 {
  let n = x.length().min(y.length())
  if n == 0 {
    return 0
  }
  if dst.length() < n {
    abort("subtle.xor_bytes: dst too short")
  }
  let db = mut_view_buf(dst)
  let xb = array_view_buf(x)
  let yb = array_view_buf(y)
  let d_start = dst.start_offset()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if has_inexact_overlap(db, d_start, xb, x_start, n) ||
    has_inexact_overlap(db, d_start, yb, y_start, n) {
    abort("subtle.xor_bytes: invalid overlap")
  }
  let mut i = 0
  if n >= 16 {
    let end64 = n - n % 64
    while i < end64 {
      // SAFETY: `i + 64 <= n <= min(dst.length(), x.length(), y.length())`,
      // and `dst[:n]` has no inexact overlap with `x[:n]` or `y[:n]`.
      @simd.v128_store(
        db,
        d_start + i,
        @simd.v128_xor(
          @simd.v128_load(xb, x_start + i),
          @simd.v128_load(yb, y_start + i),
        ),
      )
      @simd.v128_store(
        db,
        d_start + i + 16,
        @simd.v128_xor(
          @simd.v128_load(xb, x_start + i + 16),
          @simd.v128_load(yb, y_start + i + 16),
        ),
      )
      @simd.v128_store(
        db,
        d_start + i + 32,
        @simd.v128_xor(
          @simd.v128_load(xb, x_start + i + 32),
          @simd.v128_load(yb, y_start + i + 32),
        ),
      )
      @simd.v128_store(
        db,
        d_start + i + 48,
        @simd.v128_xor(
          @simd.v128_load(xb, x_start + i + 48),
          @simd.v128_load(yb, y_start + i + 48),
        ),
      )
      i += 64
    }
    let end16 = n - n % 16
    while i < end16 {
      // SAFETY: `i + 16 <= n <= min(dst.length(), x.length(), y.length())`.
      @simd.v128_store(
        db,
        d_start + i,
        @simd.v128_xor(
          @simd.v128_load(xb, x_start + i),
          @simd.v128_load(yb, y_start + i),
        ),
      )
      i += 16
    }
  }
  while i < n {
    // SAFETY: `i < n <= min(dst.length(), x.length(), y.length())`.
    db.unsafe_set(
      d_start + i,
      xb.unsafe_get(x_start + i) ^ yb.unsafe_get(y_start + i),
    )
    i += 1
  }
  n
}

///|
/// Sets `dst[i] = x[i] ^ y[i]` for all `0 <= i < n` where
/// `n = min(x.length(), y.length())`, returning `n`.
///
/// If `dst.length() < n`, panics without modifying `dst`.
/// `dst[:n]` and `x[:n]` (or `y[:n]`) may overlap exactly or not at all; if
/// they share the same backing buffer with inexact overlap, `xor_bytes` panics
/// without modifying `dst`.
#cfg(target="wasm-gc")
pub fn xor_bytes(
  dst : MutArrayView[Byte],
  x : ArrayView[Byte],
  y : ArrayView[Byte],
) -> Int32 {
  let n = x.length().min(y.length())
  if n == 0 {
    return 0
  }
  if dst.length() < n {
    abort("subtle.xor_bytes: dst too short")
  }
  let db = mut_view_buf(dst)
  let xb = array_view_buf(x)
  let yb = array_view_buf(y)
  let d_start = dst.start_offset()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if has_inexact_overlap(db, d_start, xb, x_start, n) ||
    has_inexact_overlap(db, d_start, yb, y_start, n) {
    abort("subtle.xor_bytes: invalid overlap")
  }
  for i in 0..<n {
    // SAFETY: `0 <= i < n <= min(dst.length(), x.length(), y.length())`.
    dst.unsafe_set(i, x.unsafe_get(i) ^ y.unsafe_get(i))
  }
  n
}

///|
/// Sets `dst[i] = x[i] ^ y[i]` for all `0 <= i < n` where
/// `n = min(x.length(), y.length())`, returning `n`.
///
/// If `dst.length() < n`, panics without modifying `dst`.
/// `dst[:n]` and `x[:n]` (or `y[:n]`) may overlap exactly or not at all; if
/// they share the same backing buffer with inexact overlap, `xor_bytes` panics
/// without modifying `dst`. On the `js` target, when `dst` and an input are
/// backed by distinct `SharedArrayBuffer` objects whose aliasing cannot be
/// determined without writing, `xor_bytes` snapshots the potentially aliasing
/// input before writing `dst` so independent shared buffers succeed and
/// aliased shared wrappers do not corrupt output.
#cfg(target="js")
pub fn xor_bytes(
  dst : MutArrayView[Byte],
  x : ArrayView[Byte],
  y : ArrayView[Byte],
) -> Int32 {
  let n = x.length().min(y.length())
  if n == 0 {
    return 0
  }
  if dst.length() < n {
    abort("subtle.xor_bytes: dst too short")
  }
  let db = mut_view_buf(dst)
  let xb = array_view_buf(x)
  let yb = array_view_buf(y)
  let d_start = dst.start_offset()
  let x_start = x.start_offset()
  let y_start = y.start_offset()
  if has_inexact_overlap(db, d_start, xb, x_start, n) ||
    has_inexact_overlap(db, d_start, yb, y_start, n) {
    abort("subtle.xor_bytes: invalid overlap")
  }
  let snap_x = may_alias_distinct_buffers(db, d_start, xb, x_start, n)
  let snap_y = may_alias_distinct_buffers(db, d_start, yb, y_start, n)
  let x_view : ArrayView[Byte] = if snap_x {
    let buf = FixedArray::make(n, b'\x00')
    for i in 0..<n {
      // SAFETY: `0 <= i < n <= x.length()`.
      buf.unsafe_set(i, x.unsafe_get(i))
    }
    buf
  } else {
    x
  }
  let y_view : ArrayView[Byte] = if snap_y {
    let buf = FixedArray::make(n, b'\x00')
    for i in 0..<n {
      // SAFETY: `0 <= i < n <= y.length()`.
      buf.unsafe_set(i, y.unsafe_get(i))
    }
    buf
  } else {
    y
  }
  for i in 0..<n {
    // SAFETY: `0 <= i < n <= min(dst.length(), x_view.length(), y_view.length())`.
    dst.unsafe_set(i, x_view.unsafe_get(i) ^ y_view.unsafe_get(i))
  }
  n
}
