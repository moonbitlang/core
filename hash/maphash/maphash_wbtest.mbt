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
test "mix matches exact 128-bit multiplication hi ^ lo" {
  // (2^64 - 1)^2 = (2^64 - 2) * 2^64 + 1 => hi ^ lo = 2^64 - 1
  @test.assert_eq(
    mix(0xFFFFFFFFFFFFFFFFUL, 0xFFFFFFFFFFFFFFFFUL),
    0xFFFFFFFFFFFFFFFFUL,
  )
  @test.assert_eq(mix(0UL, 0xFFFFFFFFFFFFFFFFUL), 0UL)
  @test.assert_eq(mix(1UL, 0x0123456789abcdefUL), 0x0123456789abcdefUL)
  // 2^32 * 2^32 = 2^64 => hi = 1, lo = 0 => hi ^ lo = 1
  @test.assert_eq(mix(0x100000000UL, 0x100000000UL), 1UL)
}

///|
// Golden vectors generated from Go's hash/maphash purego wyhash implementation
// with fixed mixing keys (m1..m4).
test "wyhash matches Go purego reference across all branch thresholds" {
  let k0 = 0xa0761d6478bd642fUL
  let k1 = 0xe7037ed1a0b428dbUL
  let k2 = 0x8ebc6af09c88c6e3UL
  let k3 = 0x589965cc75374cc3UL
  let seed = 0x0123456789abcdefUL
  let data = Bytes::makei(200, i => ((i * 37 + 13) & 255).to_byte())
  let vectors : Array[(Int32, UInt64)] = [
    (0, 0x0123456789abcdefUL),
    (1, 0x151ba58ed52713d3UL),
    (2, 0x7e5a33f4bb5137ecUL),
    (3, 0x42d2f5192bc746feUL),
    (4, 0xd953ba5590c60e49UL),
    (7, 0x5153c8ecabbaa9b3UL),
    (8, 0x0d1f6937c133af54UL),
    (15, 0xd6b84861a587458cUL),
    (16, 0x896cb97f681f3ea5UL),
    (17, 0x877979587cd256c3UL),
    (48, 0xaf0502c23b4a3397UL),
    (49, 0x75af17f694d7b30bUL),
    (128, 0x2e0557bccb2c31a8UL),
    (129, 0x9ee9c9443b57f3c7UL),
    (200, 0xedd22048194b2f4dUL),
  ]
  for item in vectors {
    let (n, expected) = item
    let mut offset = 0
    let mut rem = n
    let mut state = seed
    while rem > BLOCK_SIZE {
      state = rthash_bytes_with_keys(
        data,
        offset,
        BLOCK_SIZE,
        state,
        k0,
        k1,
        k2,
        k3,
      )
      offset += BLOCK_SIZE
      rem -= BLOCK_SIZE
    }
    let got = rthash_bytes_with_keys(data, offset, rem, state, k0, k1, k2, k3)
    @test.assert_eq(got, expected)
  }
}

///|
test "process-random mixing keys prevent fixed-constant seed cancellation" {
  // With fixed m2 = 0xe7037ed1a0b428db, an 8-byte key whose `a` equals m2
  // (hi32 = 0xe7037ed1, lo32 = 0xa0b428db in LE) would cancel every Seed.
  let crafted = FixedArray::make(8, b'\x00')
  crafted.unsafe_write_uint32_le(0, 0xe7037ed1U)
  crafted.unsafe_write_uint32_le(4, 0xa0b428dbU)
  let key = Bytes::from_array(crafted)
  let seen : Map[UInt64, Unit] = Map([])
  for _ in 0..<20 {
    seen[bytes(Seed(), key)] = ()
  }
  assert_true(seen.length() > 1)
}
