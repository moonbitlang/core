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
#cfg(target="native")
test "static native ReadOnlyArray tables match bitwise CRC-32 recurrence" {
  let slices : Array[ReadOnlyArray[UInt32]] = [
    crc32_s0, crc32_s1, crc32_s2, crc32_s3, crc32_s4, crc32_s5, crc32_s6, crc32_s7,
    crc32_s8, crc32_s9, crc32_s10, crc32_s11, crc32_s12, crc32_s13, crc32_s14, crc32_s15,
  ]
  for n in 0..<256 {
    let mut c = n.reinterpret_as_uint()
    for _ in 0..<8 {
      c = if (c & 1U) != 0U { 0xEDB88320U ^ (c >> 1) } else { c >> 1 }
    }
    @test.assert_eq(crc32_s0[n], c)
  }
  for s in 1..<16 {
    for n in 0..<256 {
      let prev = slices[s - 1][n]
      let expected = crc32_s0[(prev & 0xFFU).reinterpret_as_int()] ^ (prev >> 8)
      @test.assert_eq(slices[s][n], expected)
    }
  }
  // Verify the 256-byte GF(2) shift tables match feeding 256 zero bytes.
  let shift_tables : Array[ReadOnlyArray[UInt32]] = [
    crc32_shift256_0, crc32_shift256_1, crc32_shift256_2, crc32_shift256_3,
  ]
  for k in 0..<4 {
    let shift = k * 8
    for b in 0..<256 {
      let mut state = b.reinterpret_as_uint() << shift
      for _ in 0..<256 {
        state = crc32_s0[(state & 0xFFU).reinterpret_as_int()] ^ (state >> 8)
      }
      @test.assert_eq(shift_tables[k][b], state)
    }
  }
}

///|
#cfg(target="wasm")
test "wasm slicing-by-4 and shift-256 tables match bitwise recurrence" {
  let slices : Array[FixedArray[UInt32]] = [
    crc32_w0, crc32_w1, crc32_w2, crc32_w3, crc32_w4, crc32_w5, crc32_w6, crc32_w7,
  ]
  for n in 0..<256 {
    let mut c = n.reinterpret_as_uint()
    for _ in 0..<8 {
      c = if (c & 1U) != 0U { 0xEDB88320U ^ (c >> 1) } else { c >> 1 }
    }
    @test.assert_eq(crc32_w0[n], c)
  }
  for s in 1..<8 {
    for n in 0..<256 {
      let prev = slices[s - 1][n]
      let expected = crc32_w0[(prev & 0xFFU).reinterpret_as_int()] ^ (prev >> 8)
      @test.assert_eq(slices[s][n], expected)
    }
  }
  let shift_table = get_shift_256_table()
  for k in 0..<4 {
    let shift = k * 8
    for b in 0..<256 {
      let mut state = b.reinterpret_as_uint() << shift
      for _ in 0..<256 {
        state = crc32_w0[(state & 0xFFU).reinterpret_as_int()] ^ (state >> 8)
      }
      @test.assert_eq(shift_table[k * 256 + b], state)
    }
  }
}

///|
#cfg(not(any(target="native", target="wasm")))
test "slice-0 table matches bitwise CRC-32 recurrence" {
  for n in 0..<256 {
    let mut c = n.reinterpret_as_uint()
    for _ in 0..<8 {
      c = if (c & 1U) != 0U { 0xEDB88320U ^ (c >> 1) } else { c >> 1 }
    }
    @test.assert_eq(crc32_table[n], c)
  }
}
