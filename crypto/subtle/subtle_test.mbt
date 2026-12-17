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
const INT32_MAX : Int32 = 2147483647

///|
const INT32_MIN : Int32 = -2147483648

///|
test "constant_time_byte_eq exhaustive 256x256" {
  for a in 0..<256 {
    let ba = a.to_byte()
    for b in 0..<256 {
      let bb = b.to_byte()
      let expected = if a == b { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_byte_eq(ba, bb), expected)
    }
  }
}

///|
test "constant_time_eq signed Int32 boundaries" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    INT32_MIN + 1,
    -65536,
    -256,
    -2,
    -1,
    0,
    1,
    2,
    255,
    256,
    65535,
    0x3fff_ffff,
    INT32_MAX - 1,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      let expected = if x == y { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_eq(x, y), expected)
    }
  }
  // Single-bit differences at every bit position 0..31.
  for bit in 0..<32 {
    let delta = (1U << bit).reinterpret_as_int()
    @test.assert_eq(@subtle.constant_time_eq(0, delta), 0)
    @test.assert_eq(@subtle.constant_time_eq(delta, 0), 0)
    @test.assert_eq(@subtle.constant_time_eq(delta, delta), 1)
    @test.assert_eq(@subtle.constant_time_eq(-1, -1 ^ delta), 0)
  }
}

///|
test "constant_time_less_or_eq signed Int32 boundaries" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    INT32_MIN + 1,
    -0x4000_0000,
    -1000,
    -2,
    -1,
    0,
    1,
    2,
    10,
    20,
    1000,
    0x4000_0000,
    INT32_MAX - 1,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      let expected = if x <= y { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_less_or_eq(x, y), expected)
    }
  }
}

///|
test "constant_time_select" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    -1,
    0,
    1,
    42,
    -42,
    0x5555_5555,
    -0x5555_5556,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      @test.assert_eq(@subtle.constant_time_select(1, x, y), x)
      @test.assert_eq(@subtle.constant_time_select(0, x, y), y)
    }
  }
}

///|
test "constant_time_compare basic and length mismatches" {
  // Golden cases from Go's crypto/subtle test suite.
  inspect(@subtle.constant_time_compare(b"", b""), content="1")
  inspect(@subtle.constant_time_compare(b"\x11", b"\x11"), content="1")
  inspect(@subtle.constant_time_compare(b"\x12", b"\x11"), content="0")
  inspect(@subtle.constant_time_compare(b"\x11", b"\x11\x12"), content="0")
  inspect(@subtle.constant_time_compare(b"\x11\x12", b"\x11"), content="0")
  inspect(@subtle.constant_time_compare(b"", b"\x00"), content="0")
  inspect(@subtle.constant_time_compare(b"\x00", b""), content="0")
}

///|
test "constant_time_compare across SIMD boundaries and non-zero offsets" {
  let lengths : FixedArray[Int32] = [
    0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 47, 48, 49, 63, 64, 65, 100, 128, 129, 192,
    193,
  ]
  for len in lengths {
    for off_x in 0..<4 {
      for off_y in 0..<4 {
        let bx = Bytes::makei(off_x + len + 5, i => {
          ((i - off_x) * 37 + 13).to_byte()
        })
        let by = Bytes::makei(off_y + len + 5, i => {
          ((i - off_y) * 37 + 13).to_byte()
        })
        let vx = bx[off_x:off_x + len]
        let vy = by[off_y:off_y + len]
        @test.assert_eq(@subtle.constant_time_compare(vx, vy), 1)

        if len > 0 {
          // Test single-bit flips across all four 16B vectors of the first 64B
          // block, subsequent 64B blocks, and tail positions.
          let probes : Array[Int32] = [0, len / 2, len - 1]
          let fixed_probes : FixedArray[Int32] = [
            3, 15, 16, 19, 31, 32, 35, 47, 48, 51, 63, 64, 80, 96, 112, 127,
          ]
          for p in fixed_probes {
            if len > p {
              probes.push(p)
            }
          }
          for pos in probes {
            for bit in [0, 7] {
              let mutated = Bytes::makei(off_y + len + 5, i => {
                let b = by[i]
                if i == off_y + pos {
                  b ^ (1 << bit).to_byte()
                } else {
                  b
                }
              })
              @test.assert_eq(
                @subtle.constant_time_compare(vx, mutated[off_y:off_y + len]),
                0,
              )
            }
          }
        }
      }
    }
  }
}
