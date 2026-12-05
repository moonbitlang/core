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
// Independent bitwise reference that does not share lookup tables.
fn crc64_bitwise_reference(data : BytesView, poly : UInt64) -> UInt64 {
  let mut crc = 0xFFFFFFFFFFFFFFFFUL
  for byte in data {
    crc = crc ^ byte.to_uint64()
    for _ in 0..<8 {
      crc = if (crc & 1UL) == 0UL { crc >> 1 } else { (crc >> 1) ^ poly }
    }
  }
  crc ^ 0xFFFFFFFFFFFFFFFFUL
}

///|
// Golden vectors from Go's hash/crc64 test suite.
let golden : Array[(UInt64, UInt64, Bytes)] = [
  (0x0UL, 0x0UL, b""),
  (0x3420000000000000UL, 0x330284772e652b05UL, b"a"),
  (0x36c4200000000000UL, 0xbc6573200e84b046UL, b"ab"),
  (0x3776c42000000000UL, 0x2cd8094a1a277627UL, b"abc"),
  (0x336776c420000000UL, 0x3c9d28596e5960baUL, b"abcd"),
  (0x32d36776c4200000UL, 0x040bdf58fb0895f2UL, b"abcde"),
  (0x3002d36776c42000UL, 0xd08e9f8545a700f4UL, b"abcdef"),
  (0x31b002d36776c420UL, 0xec20a3a8cc710e66UL, b"abcdefg"),
  (0x0e21b002d36776c4UL, 0x67b4f30a647a0c59UL, b"abcdefgh"),
  (0x8b6e21b002d36776UL, 0x9966f6c89d56ef8eUL, b"abcdefghi"),
  (0x7f5b6e21b002d367UL, 0x32093a2ecd5773f4UL, b"abcdefghij"),
  (
    0x8ec0e7c835bf9cdfUL, 0x8a0825223ea6d221UL, b"Discard medicine more than two years old.",
  ),
  (
    0xc7db1759e2be5ab4UL, 0x8562c0ac2ab9a00dUL, b"He who has a shady past knows that nice guys finish last.",
  ),
  (
    0xfbf9d9603a6fa020UL, 0x3ee2a39c083f38b4UL, b"I wouldn't marry him with a ten foot pole.",
  ),
  (
    0xeafc4211a6daa0efUL, 0x1f603830353e518aUL, b"Free! Free!/A trip/to Mars/for 900/empty jars/Burma Shave",
  ),
  (
    0x3e05b21c7a4dc4daUL, 0x02fd681d7b2421fdUL, b"The days of the digital watch are numbered.  -Tom Stoppard",
  ),
  (0x5255866ad6ef28a6UL, 0x790ef2b16a745a41UL, b"Nepal premier won't resign."),
  (
    0x8a79895be1e9c361UL, 0x3ef8f06daccdcddfUL, b"For every action there is an equal and opposite government program.",
  ),
  (
    0x8878963a649d4916UL, 0x049e41b2660b106dUL, b"His money is twice tainted: 'taint yours and 'taint mine.",
  ),
  (
    0xa7b9d53ea87eb82fUL, 0x561cc0cfa235ac68UL, b"There is no reason for any individual to have a computer in their home. -Ken Olsen, 1977",
  ),
  (
    0xdb6805c0966a2f9cUL, 0xd4fe9ef082e69f59UL, b"It's a tiny change to the code and not completely disgusting. - Bob Manchek",
  ),
  (0xf3553c65dacdadd2UL, 0xe3b5e46cd8d63a4dUL, b"size:  a.out:  bad magic"),
  (
    0x9d5e034087a676b9UL, 0x865aaf6b94f2a051UL, b"The major problem is with sendmail.  -Mark Horton",
  ),
  (
    0xa6db2d7f8da96417UL, 0x7eca10d2f8136eb4UL, b"Give me a rock, paper and scissors and I will move the world.  CCFestoon",
  ),
  (
    0x325e00cd2fe819f9UL, 0xd7dd118c98e98727UL, b"If the enemy is within range, then so are you.",
  ),
  (
    0x88c6600ce58ae4c6UL, 0x70fb33c119c29318UL, b"It's well we cannot hear the screams/That we create in others' dreams.",
  ),
  (
    0x28c4a3f3b769e078UL, 0x57c891e39a97d9b7UL, b"You remind me of a TV show, but that's all right: I watch it anyway.",
  ),
  (
    0xa698a34c9d9f1dcaUL, 0xa1f46ba20ad06eb7UL, b"C is as portable as Stonehedge!!",
  ),
  (
    0xf6c1e2a8c26c5cfcUL, 0x7ad25fafa1710407UL, b"Even if I could be Shakespeare, I think I should still choose to be Faraday. - A. Huxley",
  ),
  (
    0x0d402559dfe9b70cUL, 0x73cef1666185c13fUL, b"The fugacity of a constituent in a mixture of gases at a given temperature is proportional to its mole fraction.  Lewis-Randall Rule",
  ),
  (
    0xdb6efff26aa94946UL, 0xb41858f73c389602UL, b"How can you write a big system without C++?  -Paul Glick",
  ),
  (
    0xe7fcf1006b503b61UL, 0x27db187fc15bbc72UL, b"This is a test of the emergency broadcast system.",
  ),
]

///|
test "crc64 matches ISO and ECMA golden vectors" {
  let tab_iso = @crc64.Table(@crc64.ISO)
  let tab_ecma = @crc64.Table(@crc64.ECMA)
  inspect(@crc64.SIZE, content="8")
  for item in golden {
    let (out_iso, out_ecma, input) = item
    @test.assert_eq(@crc64.checksum(input, tab_iso), out_iso)
    @test.assert_eq(@crc64.checksum(input, tab_ecma), out_ecma)
    let h_iso = @crc64.Crc64(tab_iso)
    h_iso.update(input)
    @test.assert_eq(h_iso.finish(), out_iso)
    let h_ecma = @crc64.Crc64(tab_ecma)
    h_ecma.update(input)
    @test.assert_eq(h_ecma.finish(), out_ecma)
  }
}

///|
test "crc64 reset and stateless update" {
  let tab = @crc64.Table(@crc64.ECMA)
  let h = @crc64.Crc64(tab)
  h.update(b"The quick brown ")
  let partial = h.finish()
  h.update(b"fox jumps over the lazy dog")
  let full = h.finish()
  @test.assert_eq(
    @crc64.update(partial, tab, b"fox jumps over the lazy dog"),
    full,
  )
  h.reset()
  @test.assert_eq(h.finish(), 0UL)
  h.update(b"The quick brown fox jumps over the lazy dog")
  @test.assert_eq(h.finish(), full)
}

///|
test "crc64 slicing matches bitwise reference for ISO, ECMA, and custom polynomials" {
  let data = Bytes::makei(4200, i => (i * 73 + i / 19).to_byte())
  let custom_poly = 0x95AC9329AC4BC9B5UL // CRC-64-Jones
  for poly in [@crc64.ISO, @crc64.ECMA, custom_poly] {
    let tab = @crc64.Table(poly)
    for offset in 0..<8 {
      for size in [0, 1, 2, 7, 8, 9, 15, 16, 17, 63, 64, 65, 255, 256, 4097] {
        let view = data[offset:offset + size]
        @test.assert_eq(
          @crc64.checksum(view, tab),
          crc64_bitwise_reference(view, poly),
        )
      }
    }
  }
}

///|
test "crc64 incremental updates, update_byte, and non-destructive finish" {
  let input = Bytes::makei(4200, i => (i * 37 + i / 11).to_byte())
  let tab = @crc64.Table(@crc64.ECMA)
  for chunk in [1, 7, 8, 9, 15, 16, 64, 257] {
    let h = @crc64.Crc64(tab)
    let mut position = 0
    while position < input.length() {
      let end = (position + chunk).min(input.length())
      h.update(input[position:end])
      h.update(b"")
      if end % 97 == 0 || end == input.length() {
        let expected = crc64_bitwise_reference(input[:end], @crc64.ECMA)
        @test.assert_eq(h.finish(), expected)
        @test.assert_eq(h.finish(), expected)
      }
      position = end
      if position < input.length() {
        h.update_byte(input[position])
        position += 1
      }
    }
    @test.assert_eq(h.finish(), crc64_bitwise_reference(input, @crc64.ECMA))
  }
}

///|
test "crc64 update_array matches byte updates across offsets and block boundaries" {
  let source = Bytes::makei(10000, i => ((i * 71 + i / 13) & 255).to_byte())
  let fixed = source.to_fixedarray()
  let array = source.to_array()
  let custom_poly = 0x95AC9329AC4BC9B5UL
  // Verify the CRC-64/XZ check value for "123456789".
  @test.assert_eq(
    @crc64.checksum(b"123456789", Table(@crc64.ECMA)),
    0x995DC9BBDF1939FAUL,
  )
  for poly in [@crc64.ISO, @crc64.ECMA, custom_poly] {
    let tab = @crc64.Table(poly)
    for size in [0, 1, 7, 8, 15, 16, 257, 4095, 4096, 4097, 9000] {
      for data in [fixed[3:3 + size], array[3:3 + size]] {
        let h = @crc64.Crc64(tab)
        h.update(b"prefix")
        let mid = size / 3
        h.update_array(data[:mid])
        h.update_array(data[mid:])
        let expected = b"prefix" + source[3:3 + size].to_owned()
        @test.assert_eq(h.finish(), @crc64.checksum(expected, tab))
        if size == 257 {
          @test.assert_eq(h.finish(), crc64_bitwise_reference(expected, poly))
        }
      }
    }
  }
}
