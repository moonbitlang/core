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
test "quickcheck roundtrip across orders and lit_width 2..=8" {
  @quickcheck.check((input : (Bool, Int32, Bytes)) => {
    let (use_msb, raw_lw, raw_bytes) = input
    let order : @lzw.Order = if use_msb { Msb } else { Lsb }
    let lit_width = 2 + (raw_lw.reinterpret_as_uint() % 7U).reinterpret_as_int()
    let mask = (1 << lit_width) - 1
    let buf = FixedArray::make(raw_bytes.length(), b'\x00')
    for i in 0..<raw_bytes.length() {
      buf[i] = (raw_bytes[i].to_int() & mask).to_byte()
    }
    let data = Bytes::from_array(buf)
    let compressed = try! @lzw.compress(data, order~, lit_width~)
    let restored = try! @lzw.decompress(compressed, order~, lit_width~)
    restored == data
  })
}
