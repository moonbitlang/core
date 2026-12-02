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

/// Tests for the private frame-header encoding primitives in `conn.mbt`.

///|
test "frame_second_byte encodes MASK bit and short payload length" {
  let lens : Array[Int32] = [0, 1, 124, 125]
  // Unmasked: the length sits in the low 7 bits.
  for len in lens {
    @debug.assert_eq(frame_second_byte(len, false), len.to_byte())
  }
  // Masked: the MASK bit is set alongside the length.
  for len in lens {
    @debug.assert_eq(frame_second_byte(len, true), 0x80 | len.to_byte())
  }
  // Extended length: the field becomes 126 and the real length follows in the
  // extended-length bytes.
  @debug.assert_eq(frame_second_byte(126, false), 0x7e)
  @debug.assert_eq(frame_second_byte(65535, false), 0x7e)
  @debug.assert_eq(frame_second_byte(65535, true), 0xfe)
}

///|
test "control_frame_layout derives payload offset and second byte" {
  let (start, second) = control_frame_layout(0, false)
  @debug.assert_eq(start, 2)
  @debug.assert_eq(second, 0)
  let (start2, second2) = control_frame_layout(125, true)
  @debug.assert_eq(start2, 2 + MASK_SIZE)
  @debug.assert_eq(second2, 0xfd)
}
