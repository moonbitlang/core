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
test "JS encode_bit_len_u32 handles high 32-bit word carry" {
  @test.assert_eq(encode_bit_len_u32(0), (0U, 0U))
  @test.assert_eq(encode_bit_len_u32(16), (0U, 128U))
  @test.assert_eq(encode_bit_len_u32(0x1FFF_FFFF), (0U, 0xFFFF_FFF8U))
  @test.assert_eq(encode_bit_len_u32(0x2000_0000), (1U, 0U))
  @test.assert_eq(encode_bit_len_u32(0x7FFF_FFEF), (3U, 0xFFFF_FF78U))
}
