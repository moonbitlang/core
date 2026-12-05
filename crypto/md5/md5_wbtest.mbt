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
  let h = Md5::Md5()
  h.update(Bytes::make(60, b'x'))
  let a = h.state.a
  let b = h.state.b
  let c = h.state.c
  let d = h.state.d
  let _ = h.finish()
  @test.assert_eq(h.buf_len, 60)
  @test.assert_eq(h.total_len, 60UL)
  @test.assert_eq(h.state.a, a)
  @test.assert_eq(h.state.b, b)
  @test.assert_eq(h.state.c, c)
  @test.assert_eq(h.state.d, d)
}

///|
test "high length word crossing 2^29 bytes (2^32 bits) matches Go crypto/md5" {
  // Exact 2^29 bytes (0x2000_0000UL -> 0x0000_0001_0000_0000UL bits) with empty buffer.
  let h_exact = Md5::Md5()
  h_exact.total_len = 0x2000_0000UL
  inspect(
    @hex.encode(h_exact.finish()),
    content="dc65c2a962f7b56545e7840dde7949f8",
  )

  // Cross from 2^29 - 1 bytes (63 buffered bytes) across 2^29 bytes via update_byte and update.
  let h_cross = Md5::Md5()
  for i in 0..<63 {
    h_cross.buf[i] = b'A'
  }
  h_cross.buf_len = 63
  h_cross.total_len = 0x1fff_ffffUL
  inspect(
    @hex.encode(h_cross.finish()),
    content="527fcff7ddaba28cbb177425f5355967",
  )
  h_cross.update_byte(b'B')
  @test.assert_eq(h_cross.buf_len, 0)
  @test.assert_eq(h_cross.total_len, 0x2000_0000UL)
  inspect(
    @hex.encode(h_cross.finish()),
    content="86520de137b8716a27cd887cb7fdbf38",
  )
  h_cross.update(b"abc")
  @test.assert_eq(h_cross.buf_len, 3)
  @test.assert_eq(h_cross.total_len, 0x2000_0003UL)
  inspect(
    @hex.encode(h_cross.finish()),
    content="d3ff462f1310f1dfe530882653062417",
  )
}
