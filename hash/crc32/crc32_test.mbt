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

// Independent golden values from Python zlib; the Stonehedge CRC vector
// is also published by gmlewis/crc32.

///|
test "crc32 matches the zlib reference (and gmlewis golden vector)" {
  for
    (input, expected) in [
      (b"", 0x00000000U),
      (b"hello", 0x3610A686U),
      (b"C is as portable as Stonehedge!!", 0x7D0A377FU),
      (b"The quick brown fox jumps over the lazy dog", 0x414FA339U),
      (Bytes::makei(256, i => i.to_byte()), 0x29058C73U),
    ] {
    @test.assert_eq(@crc32.checksum(input), expected)
  }
}

///|
test "array view crc32 matches byte updates across offsets and block boundaries" {
  let source = Bytes::makei(12000, i => ((i * 71 + i / 13) & 255).to_byte())
  let fixed = source.to_fixedarray()
  let array = source.to_array()
  for size in [0, 1, 7, 8, 15, 16, 257, 3799, 3800, 3801, 11000] {
    for data in [fixed[3:3 + size], array[3:3 + size]] {
      let crc = @crc32.Crc32()
      // A preceding update and two unequal array pieces exercise accumulation.
      crc.update(b"prefix")
      let mid = size / 3
      crc.update_array(data[:mid])
      crc.update_array(data[mid:])
      let expected = b"prefix" + source[3:3 + size].to_owned()
      @test.assert_eq(crc.finish(), @crc32.checksum(expected))
    }
  }
}
