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
test "finish does not mutate internal state" {
  let h = Sha1::Sha1()
  h.update(Bytes::make(60, b'x'))
  let h0 = h.state.h0
  let h1 = h.state.h1
  let h2 = h.state.h2
  let h3 = h.state.h3
  let h4 = h.state.h4
  let _ = h.finish()
  @test.assert_eq(h.buf_len, 60)
  @test.assert_eq(h.total_len, 60UL)
  @test.assert_eq(h.state.h0, h0)
  @test.assert_eq(h.state.h1, h1)
  @test.assert_eq(h.state.h2, h2)
  @test.assert_eq(h.state.h3, h3)
  @test.assert_eq(h.state.h4, h4)
}

///|
test "64-bit bit-length padding across 2^29-byte (2^32-bit) high word boundary matches Go crypto/sha1" {
  // Start below 2^29 bytes and cross the 2^32-bit boundary inside `update`.
  let h0 = Sha1::Sha1()
  h0.total_len = (1UL << 29) - 64UL
  h0.update(Bytes::make(62, b'z'))
  inspect(h0.total_len, content="536870910")
  inspect(h0.buf_len, content="62")
  inspect(
    @hex.encode(h0.finish()),
    content="7e512e884611c3df0db858d572bd9c97820bf3a9",
  )
  h0.update(b"abc")
  inspect(h0.total_len, content="536870913")
  inspect(h0.buf_len, content="1")
  inspect(
    @hex.encode(h0.finish()),
    content="2bf3d5724256af4ec73ad2c0f2a0763673928482",
  )

  // Exact 2^29 bytes (0x2000_0000), bit length = 0x0000_0001_0000_0000, buf_len = 0.
  let h1 = Sha1::Sha1()
  h1.total_len = 1UL << 29
  inspect(
    @hex.encode(h1.finish()),
    content="e1f400733164ed1642437ffce12ecd024ac97ef2",
  )

  // (2^29) + 3 bytes with "abc" buffered, bit length = 0x0000_0001_0000_0018.
  let h2 = Sha1::Sha1()
  h2.total_len = 1UL << 29
  h2.update(b"abc")
  inspect(h2.total_len, content="536870915")
  inspect(
    @hex.encode(h2.finish()),
    content="70b64c9af3edb08d2c55ece5b6747e1d137a837b",
  )

  // (2^29) + 56 bytes (triggers two-block padding) with high length word set.
  let h3 = Sha1::Sha1()
  h3.total_len = 1UL << 29
  h3.update(Bytes::make(56, b'a'))
  inspect(h3.buf_len, content="56")
  inspect(
    @hex.encode(h3.finish()),
    content="22aa62a70a89a8d3f4e9e1c2c66e8d345a846880",
  )

  // Maximum FIPS 180-4 / RFC 3174 length: (2^61) - 1 bytes = (2^64 - 8) bits.
  let h4 = Sha1::Sha1()
  h4.total_len = (1UL << 61) - 64UL
  h4.update(Bytes::makei(63, i => i.to_byte()))
  inspect(h4.total_len, content="2305843009213693951")
  inspect(h4.buf_len, content="63")
  inspect(
    @hex.encode(h4.finish()),
    content="fee8f73a520e21b263566ee69b1dbe651f0c7f39",
  )
}
