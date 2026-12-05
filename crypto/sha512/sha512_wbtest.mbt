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
  let h = Sha512::Sha512()
  h.update(Bytes::make(120, b'x'))
  let h0 = h.engine.state.h0
  let h1 = h.engine.state.h1
  let h2 = h.engine.state.h2
  let h3 = h.engine.state.h3
  let h4 = h.engine.state.h4
  let h5 = h.engine.state.h5
  let h6 = h.engine.state.h6
  let h7 = h.engine.state.h7
  let _ = h.finish()
  @test.assert_eq(h.engine.buf_len, 120)
  @test.assert_eq(h.engine.total_len_hi, 0UL)
  @test.assert_eq(h.engine.total_len_lo, 120UL)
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
test "128-bit length counter crosses 2^32 bits, 2^61 bytes, and 2^64 bytes" {
  // 1. Cross 2^32 bits (total_len = 2^29 bytes = 0x2000_0000 bytes -> 2^32 bits).
  // Verified against Go crypto/sha512 BinaryUnmarshaler with len = 1 << 29.
  let h_32bit = Sha512::Sha512()
  h_32bit.engine.total_len_lo = 0x2000_0000UL
  let expected_32bit = b"\xfd\xa3\x7a\xce\x39\x0d\xbe\xcc\x3e\x83\x7e\xd9\xaa\x24\x90\x1b\xd7\x13\xe2\xf4\xa8\x63\xa9\xdd\x62\x99\xb8\xa9\x60\x57\x0f\x62\xd3\xac\x12\x34\xcd\xd2\xc7\xc5\x14\x94\xd7\x99\xaf\x51\x9f\x95\xd2\x1a\xbd\xa3\x70\x2b\xdb\x19\x55\xf4\x50\x34\xfc\x79\xc0\x5c"
  @test.assert_eq(h_32bit.finish(), expected_32bit)

  // 2. Cross 2^61 bytes (2^64 bits): bit_len_hi = 1, bit_len_lo = 0.
  // Manually construct the exact FIPS 180-4 final padded block and compare.
  let h_61 = Sha512::Sha512()
  h_61.engine.total_len_lo = 1UL << 61
  let manual_block = FixedArray::make(BLOCK_SIZE, b'\x00')
  manual_block[0] = b'\x80'
  manual_block.unsafe_write_uint64_be(112, 1UL)
  manual_block.unsafe_write_uint64_be(120, 0UL)
  let manual_state = State::new(Sha512)
  manual_state.compress_array_block(manual_block)
  let expected_61 = FixedArray::make(SHA512_SIZE, b'\x00')
  expected_61.unsafe_write_uint64_be(0, manual_state.h0)
  expected_61.unsafe_write_uint64_be(8, manual_state.h1)
  expected_61.unsafe_write_uint64_be(16, manual_state.h2)
  expected_61.unsafe_write_uint64_be(24, manual_state.h3)
  expected_61.unsafe_write_uint64_be(32, manual_state.h4)
  expected_61.unsafe_write_uint64_be(40, manual_state.h5)
  expected_61.unsafe_write_uint64_be(48, manual_state.h6)
  expected_61.unsafe_write_uint64_be(56, manual_state.h7)
  let got_61 = h_61.finish()
  @test.assert_eq(got_61, expected_61.unsafe_reinterpret_as_bytes())
  // Must differ from empty SHA-512 (which has bit_len_hi = 0, bit_len_lo = 0).
  @test.assert_not_eq(got_61, sum512(b""))

  // 3. Carry across 2^64 bytes into total_len_hi while preserving the
  // invariant `buf_len == total_len_lo % 128`: seed 126 buffered bytes first
  // since `(2^64 - 2) % 128 == 126`, then append "abcde" so "ab" completes
  // that block and "cde" remains buffered for the final padded block.
  let h_carry = Sha512::Sha512()
  h_carry.update(Bytes::make(126, b'z'))
  h_carry.engine.total_len_lo = 0xffff_ffff_ffff_fffeUL
  h_carry.update(b"abcde")
  @test.assert_eq(h_carry.engine.buf_len, 3)
  @test.assert_eq(h_carry.engine.total_len_hi, 1UL)
  @test.assert_eq(h_carry.engine.total_len_lo, 3UL)
  // Expect completed block `126*'z' || "ab"`, then padded tail `"cde" || 0x80`
  // with bit_len_hi = (1 << 3) | (3 >> 61) = 8, bit_len_lo = 3 << 3 = 24.
  let full_block = FixedArray::make(BLOCK_SIZE, b'z')
  full_block[126] = b'a'
  full_block[127] = b'b'
  let tail_block = FixedArray::make(BLOCK_SIZE, b'\x00')
  tail_block[0] = b'c'
  tail_block[1] = b'd'
  tail_block[2] = b'e'
  tail_block[3] = b'\x80'
  tail_block.unsafe_write_uint64_be(112, 8UL)
  tail_block.unsafe_write_uint64_be(120, 24UL)
  let carry_state = State::new(Sha512)
  carry_state.compress_array_block(full_block)
  carry_state.compress_array_block(tail_block)
  let expected_carry = FixedArray::make(SHA512_SIZE, b'\x00')
  expected_carry.unsafe_write_uint64_be(0, carry_state.h0)
  expected_carry.unsafe_write_uint64_be(8, carry_state.h1)
  expected_carry.unsafe_write_uint64_be(16, carry_state.h2)
  expected_carry.unsafe_write_uint64_be(24, carry_state.h3)
  expected_carry.unsafe_write_uint64_be(32, carry_state.h4)
  expected_carry.unsafe_write_uint64_be(40, carry_state.h5)
  expected_carry.unsafe_write_uint64_be(48, carry_state.h6)
  expected_carry.unsafe_write_uint64_be(56, carry_state.h7)
  @test.assert_eq(
    h_carry.finish(),
    expected_carry.unsafe_reinterpret_as_bytes(),
  )
}
