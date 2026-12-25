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
test "shuffle preserves every source byte in every output lane" {
  for base in [0, 64, 128, 224] {
    let input = FixedArray::makei(32, i => (base + i).to_byte())
    let a = @simd.v128_load(input, 0)
    let b = @simd.v128_load(input, 16)
    for start in 0..<32 {
      let indices = FixedArray::makei(16, i => (start + i) % 32)
      let value = @simd.i8x16_shuffle(
        a,
        b,
        indices[0],
        indices[1],
        indices[2],
        indices[3],
        indices[4],
        indices[5],
        indices[6],
        indices[7],
        indices[8],
        indices[9],
        indices[10],
        indices[11],
        indices[12],
        indices[13],
        indices[14],
        indices[15],
      )
      for lane in 0..<16 {
        let word = @simd.i64x2_extract_lane(value, lane / 8)
        let actual = (word >> (lane % 8 * 8)).to_byte()
        assert_eq(actual, input[indices[lane]])
      }
    }
  }
}

///|
test "constant shuffle keeps SHA-512 alignment and endian selections" {
  let input = FixedArray::makei(32, i => i.to_byte())
  let a = @simd.v128_load(input, 0)
  let b = @simd.v128_load(input, 16)
  let aligned = @simd.i8x16_shuffle(
    a, b, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
  )
  assert_eq(@simd.i64x2_extract_lane(aligned, 0), 0x0f0e0d0c0b0a0908UL)
  assert_eq(@simd.i64x2_extract_lane(aligned, 1), 0x1716151413121110UL)
  let swapped = @simd.i8x16_shuffle(
    a, a, 7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
  )
  assert_eq(@simd.i64x2_extract_lane(swapped, 0), 0x0001020304050607UL)
  assert_eq(@simd.i64x2_extract_lane(swapped, 1), 0x08090a0b0c0d0e0fUL)
}
