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
test "finish does not mutate internal engine state" {
  let h = Sha256::Sha256()
  h.update(Bytes::make(60, b'x'))
  let h0 = h.engine.state.h0
  let h1 = h.engine.state.h1
  let h2 = h.engine.state.h2
  let h3 = h.engine.state.h3
  let h4 = h.engine.state.h4
  let h5 = h.engine.state.h5
  let h6 = h.engine.state.h6
  let h7 = h.engine.state.h7
  let _ = h.finish()
  @test.assert_eq(h.engine.buf_len, 60)
  @test.assert_eq(h.engine.total_len, 60UL)
  @test.assert_eq(h.engine.state.h0, h0)
  @test.assert_eq(h.engine.state.h1, h1)
  @test.assert_eq(h.engine.state.h2, h2)
  @test.assert_eq(h.engine.state.h3, h3)
  @test.assert_eq(h.engine.state.h4, h4)
  @test.assert_eq(h.engine.state.h5, h5)
  @test.assert_eq(h.engine.state.h6, h6)
  @test.assert_eq(h.engine.state.h7, h7)
}

///|
test "64-bit bit-length encoding crosses 2^32 bits (2^29 + 1 zero bytes)" {
  // Chaining states at 2^29 - 64 = 536_870_848 zero bytes and final digests at
  // 2^29 + 1 = 536_870_913 zero bytes verified against Go 1.26.5 crypto/sha256.
  let h256 = Sha256::Sha256()
  h256.engine.state.h0 = 0x70e51bf9U
  h256.engine.state.h1 = 0x7a691b70U
  h256.engine.state.h2 = 0x8432a251U
  h256.engine.state.h3 = 0xdf0e6d25U
  h256.engine.state.h4 = 0xeb7d37d9U
  h256.engine.state.h5 = 0x13df91feU
  h256.engine.state.h6 = 0xc58549eaU
  h256.engine.state.h7 = 0x81461308U
  h256.engine.total_len = 536870848UL
  h256.update(Bytes::make(65, b'\x00'))
  @test.assert_eq(h256.engine.total_len, 536870913UL)
  @test.assert_eq(
    @hex.encode(h256.finish()),
    "7c40fe5ce847740d0f0d0cdde3949d6585804cdec3ae61a15b923165699c8137",
  )

  let h224 = Sha224::Sha224()
  h224.engine.state.h0 = 0x33676a7dU
  h224.engine.state.h1 = 0xe2e1795cU
  h224.engine.state.h2 = 0xa0629a39U
  h224.engine.state.h3 = 0xdae575f4U
  h224.engine.state.h4 = 0xd6c40c10U
  h224.engine.state.h5 = 0xf788714eU
  h224.engine.state.h6 = 0x6cb85f08U
  h224.engine.state.h7 = 0x71b71a5eU
  h224.engine.total_len = 536870848UL
  h224.update(Bytes::make(65, b'\x00'))
  @test.assert_eq(h224.engine.total_len, 536870913UL)
  @test.assert_eq(
    @hex.encode(h224.finish()),
    "ee98422b717357c0befd88fe5ea456a333238038c756f695465275c3",
  )
}
