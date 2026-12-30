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
#warnings("+unsafe_operation")
test "register swizzle/shuffle need no #trust_unsafe, memory load/store do" {
  let a = @simd.i8x16_const(
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x80, 0xff, 0xaa, 0xbb, 0xcc,
    0xdd, 0xee, 0xff,
  )
  let b = @simd.i8x16_const(
    0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x1b, 0x1c,
    0x1d, 0x1e, 0x1f,
  )
  let idx = @simd.i8x16_const(
    15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0,
  )
  // Pure register ops must not emit unsafe_operation warnings.
  inspect(
    @simd.i8x16_swizzle(a, idx),
    content=(
      #|V128(0x80ffaabbccddeeff, 0x0001020304050607)
    ),
  )
  inspect(
    @simd.i8x16_relaxed_swizzle(a, idx),
    content=(
      #|V128(0x80ffaabbccddeeff, 0x0001020304050607)
    ),
  )
  inspect(
    @simd.i8x16_shuffle(
      a, b, 0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23,
    ),
    content="V128(0x1303120211011000, 0x1707160615051404)",
  )

  let bytes : FixedArray[Byte] = [
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x80, 0xff, 0xaa, 0xbb, 0xcc,
    0xdd, 0xee, 0xff,
  ]
  let str = "AB\u{4E2D}\u{6587}CDEF"
  let out = FixedArray::make(16, b'\x00')
  let base = @simd.i64x2_splat(0UL)
  // Safety: `bytes` and `out` are 16 bytes, `str` has 8 code units, and all
  // offsets and lane indices stay strictly within bounds.
  #trust_unsafe
  {
    let loaded = @simd.v128_load(bytes, 0)
    inspect(
      loaded,
      content=(
        #|V128(0x0706050403020100, 0xffeeddccbbaaff80)
      ),
    )
    inspect(
      @simd.v128_load_i16x8(str, 0),
      content="V128(0x65874e2d00420041, 0x0046004500440043)",
    )
    inspect(
      @simd.v128_load8x8_s(bytes, 8),
      content=(
        #|V128(0xffbbffaaffffff80, 0xffffffeeffddffcc)
      ),
    )
    inspect(
      @simd.v128_load8x8_u(bytes, 8),
      content="V128(0x00bb00aa00ff0080, 0x00ff00ee00dd00cc)",
    )
    inspect(
      @simd.v128_load16x4_s(bytes, 8),
      content="V128(0xffffbbaaffffff80, 0xffffffeeffffddcc)",
    )
    inspect(
      @simd.v128_load16x4_u(bytes, 8),
      content="V128(0x0000bbaa0000ff80, 0x0000ffee0000ddcc)",
    )
    inspect(
      @simd.v128_load32x2_s(bytes, 8),
      content="V128(0xffffffffbbaaff80, 0xffffffffffeeddcc)",
    )
    inspect(
      @simd.v128_load32x2_u(bytes, 8),
      content="V128(0x00000000bbaaff80, 0x00000000ffeeddcc)",
    )
    inspect(
      @simd.v128_load8_splat(bytes, 8),
      content="V128(0x8080808080808080, 0x8080808080808080)",
    )
    inspect(
      @simd.v128_load16_splat(bytes, 8),
      content="V128(0xff80ff80ff80ff80, 0xff80ff80ff80ff80)",
    )
    inspect(
      @simd.v128_load32_splat(bytes, 8),
      content="V128(0xbbaaff80bbaaff80, 0xbbaaff80bbaaff80)",
    )
    inspect(
      @simd.v128_load64_splat(bytes, 8),
      content="V128(0xffeeddccbbaaff80, 0xffeeddccbbaaff80)",
    )
    inspect(
      @simd.v128_load32_zero(bytes, 8),
      content="V128(0x00000000bbaaff80, 0x0000000000000000)",
    )
    inspect(
      @simd.v128_load64_zero(bytes, 8),
      content="V128(0xffeeddccbbaaff80, 0x0000000000000000)",
    )
    inspect(
      @simd.v128_load8_lane(bytes, 8, base, 1),
      content="V128(0x0000000000008000, 0x0000000000000000)",
    )
    inspect(
      @simd.v128_load16_lane(bytes, 8, base, 1),
      content="V128(0x00000000ff800000, 0x0000000000000000)",
    )
    inspect(
      @simd.v128_load32_lane(bytes, 8, base, 1),
      content="V128(0xbbaaff8000000000, 0x0000000000000000)",
    )
    inspect(
      @simd.v128_load64_lane(bytes, 8, base, 1),
      content="V128(0x0000000000000000, 0xffeeddccbbaaff80)",
    )
    @simd.v128_store(out, 0, loaded)
    inspect(
      @simd.v128_load(out, 0),
      content=(
        #|V128(0x0706050403020100, 0xffeeddccbbaaff80)
      ),
    )
    let lane_out = FixedArray::make(16, b'\x00')
    @simd.v128_store8_lane(lane_out, 0, loaded, 8)
    @simd.v128_store16_lane(lane_out, 2, loaded, 4)
    @simd.v128_store32_lane(lane_out, 4, loaded, 2)
    @simd.v128_store64_lane(lane_out, 8, loaded, 1)
    inspect(
      @simd.v128_load(lane_out, 0),
      content="V128(0xbbaaff80ff800080, 0xffeeddccbbaaff80)",
    )
  }
}
