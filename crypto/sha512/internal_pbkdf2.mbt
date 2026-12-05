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
/// Compute one PBKDF2-HMAC-SHA384 output block `T_i` using pre-compressed
/// `ipad` and `opad` states (`inner` and `outer` must each have absorbed
/// exactly one 128-byte HMAC pad block) and write its leading `take` bytes to
/// `dk[out_offset..<out_offset + take]`.
#internal(internal, "for internal use only")
#doc(hidden)
pub fn pbkdf2_block_sha384(
  inner : Sha384,
  outer : Sha384,
  salt : BytesView,
  block_be : BytesView,
  iter : Int32,
  dk : FixedArray[Byte],
  out_offset : Int32,
  take : Int32,
) -> Unit {
  guard inner.engine.buf_len == 0 &&
    inner.engine.total_len_hi == 0UL &&
    inner.engine.total_len_lo == 128UL &&
    outer.engine.buf_len == 0 &&
    outer.engine.total_len_hi == 0UL &&
    outer.engine.total_len_lo == 128UL &&
    iter > 0 &&
    out_offset >= 0 &&
    take >= 0 &&
    take <= SHA384_SIZE &&
    out_offset <= dk.length() - take else {
    abort("pbkdf2_block_sha384: invalid arguments")
  }
  let ist = inner.engine.state
  let ost = outer.engine.state
  let ih0 = ist.h0
  let ih1 = ist.h1
  let ih2 = ist.h2
  let ih3 = ist.h3
  let ih4 = ist.h4
  let ih5 = ist.h5
  let ih6 = ist.h6
  let ih7 = ist.h7
  let oh0 = ost.h0
  let oh1 = ost.h1
  let oh2 = ost.h2
  let oh3 = ost.h3
  let oh4 = ost.h4
  let oh5 = ost.h5
  let oh6 = ost.h6
  let oh7 = ost.h7

  // U_1 inner hash: SHA-384(ipad || salt || INT_32_BE(i))
  let u1_engine : Engine = {
    state: ist.copy(),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len_hi: 0UL,
    total_len_lo: 128UL,
  }
  u1_engine.update(salt)
  u1_engine.update(block_be)
  let u1_inner = u1_engine.finish(Sha384)

  // Reusable pre-padded second block for 176-byte (1408-bit) HMAC inner/outer
  // inputs: `[48-byte digest] || 0x80 || 0x00*63 || uint128_be(1408)`.
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  block.blit_from_bytes(0, u1_inner, 0, SHA384_SIZE)
  // SAFETY: `block.length() == 128`.
  block.unsafe_set(SHA384_SIZE, b'\x80')
  block.unsafe_write_uint64_be(120, 1408UL)

  let work : State = {
    h0: oh0,
    h1: oh1,
    h2: oh2,
    h3: oh3,
    h4: oh4,
    h5: oh5,
    h6: oh6,
    h7: oh7,
  }
  work.compress_array_block(block)
  let mut t0 = work.h0
  let mut t1 = work.h1
  let mut t2 = work.h2
  let mut t3 = work.h3
  let mut t4 = work.h4
  let mut t5 = work.h5

  for _ in 1..<iter {
    // SAFETY: `block.length() == 128`; writing 48 bytes preserves padding in `[48..<128]`.
    block.unsafe_write_uint64_be(0, work.h0)
    block.unsafe_write_uint64_be(8, work.h1)
    block.unsafe_write_uint64_be(16, work.h2)
    block.unsafe_write_uint64_be(24, work.h3)
    block.unsafe_write_uint64_be(32, work.h4)
    block.unsafe_write_uint64_be(40, work.h5)
    work.h0 = ih0
    work.h1 = ih1
    work.h2 = ih2
    work.h3 = ih3
    work.h4 = ih4
    work.h5 = ih5
    work.h6 = ih6
    work.h7 = ih7
    work.compress_array_block(block)

    block.unsafe_write_uint64_be(0, work.h0)
    block.unsafe_write_uint64_be(8, work.h1)
    block.unsafe_write_uint64_be(16, work.h2)
    block.unsafe_write_uint64_be(24, work.h3)
    block.unsafe_write_uint64_be(32, work.h4)
    block.unsafe_write_uint64_be(40, work.h5)
    work.h0 = oh0
    work.h1 = oh1
    work.h2 = oh2
    work.h3 = oh3
    work.h4 = oh4
    work.h5 = oh5
    work.h6 = oh6
    work.h7 = oh7
    work.compress_array_block(block)

    t0 = t0 ^ work.h0
    t1 = t1 ^ work.h1
    t2 = t2 ^ work.h2
    t3 = t3 ^ work.h3
    t4 = t4 ^ work.h4
    t5 = t5 ^ work.h5
  }

  block.unsafe_write_uint64_be(0, t0)
  block.unsafe_write_uint64_be(8, t1)
  block.unsafe_write_uint64_be(16, t2)
  block.unsafe_write_uint64_be(24, t3)
  block.unsafe_write_uint64_be(32, t4)
  block.unsafe_write_uint64_be(40, t5)
  for i in 0..<take {
    // SAFETY: guarded `0 <= take <= 48` and `out_offset + take <= dk.length()`.
    dk.unsafe_set(out_offset + i, block.unsafe_get(i))
  }
  block.fill(b'\x00')
}

///|
/// Compute one PBKDF2-HMAC-SHA512 output block `T_i` using pre-compressed
/// `ipad` and `opad` states (`inner` and `outer` must each have absorbed
/// exactly one 128-byte HMAC pad block) and write its leading `take` bytes to
/// `dk[out_offset..<out_offset + take]`.
#internal(internal, "for internal use only")
#doc(hidden)
pub fn pbkdf2_block_sha512(
  inner : Sha512,
  outer : Sha512,
  salt : BytesView,
  block_be : BytesView,
  iter : Int32,
  dk : FixedArray[Byte],
  out_offset : Int32,
  take : Int32,
) -> Unit {
  guard inner.engine.buf_len == 0 &&
    inner.engine.total_len_hi == 0UL &&
    inner.engine.total_len_lo == 128UL &&
    outer.engine.buf_len == 0 &&
    outer.engine.total_len_hi == 0UL &&
    outer.engine.total_len_lo == 128UL &&
    iter > 0 &&
    out_offset >= 0 &&
    take >= 0 &&
    take <= SHA512_SIZE &&
    out_offset <= dk.length() - take else {
    abort("pbkdf2_block_sha512: invalid arguments")
  }
  let ist = inner.engine.state
  let ost = outer.engine.state
  let ih0 = ist.h0
  let ih1 = ist.h1
  let ih2 = ist.h2
  let ih3 = ist.h3
  let ih4 = ist.h4
  let ih5 = ist.h5
  let ih6 = ist.h6
  let ih7 = ist.h7
  let oh0 = ost.h0
  let oh1 = ost.h1
  let oh2 = ost.h2
  let oh3 = ost.h3
  let oh4 = ost.h4
  let oh5 = ost.h5
  let oh6 = ost.h6
  let oh7 = ost.h7

  // U_1 inner hash: SHA-512(ipad || salt || INT_32_BE(i))
  let u1_engine : Engine = {
    state: ist.copy(),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len_hi: 0UL,
    total_len_lo: 128UL,
  }
  u1_engine.update(salt)
  u1_engine.update(block_be)
  let u1_inner = u1_engine.finish(Sha512)

  // Reusable pre-padded second block for 192-byte (1536-bit) HMAC inner/outer
  // inputs: `[64-byte digest] || 0x80 || 0x00*47 || uint128_be(1536)`.
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  block.blit_from_bytes(0, u1_inner, 0, SHA512_SIZE)
  // SAFETY: `block.length() == 128`.
  block.unsafe_set(SHA512_SIZE, b'\x80')
  block.unsafe_write_uint64_be(120, 1536UL)

  let work : State = {
    h0: oh0,
    h1: oh1,
    h2: oh2,
    h3: oh3,
    h4: oh4,
    h5: oh5,
    h6: oh6,
    h7: oh7,
  }
  work.compress_array_block(block)
  let mut t0 = work.h0
  let mut t1 = work.h1
  let mut t2 = work.h2
  let mut t3 = work.h3
  let mut t4 = work.h4
  let mut t5 = work.h5
  let mut t6 = work.h6
  let mut t7 = work.h7

  for _ in 1..<iter {
    // SAFETY: `block.length() == 128`; writing 64 bytes preserves padding in `[64..<128]`.
    block.unsafe_write_uint64_be(0, work.h0)
    block.unsafe_write_uint64_be(8, work.h1)
    block.unsafe_write_uint64_be(16, work.h2)
    block.unsafe_write_uint64_be(24, work.h3)
    block.unsafe_write_uint64_be(32, work.h4)
    block.unsafe_write_uint64_be(40, work.h5)
    block.unsafe_write_uint64_be(48, work.h6)
    block.unsafe_write_uint64_be(56, work.h7)
    work.h0 = ih0
    work.h1 = ih1
    work.h2 = ih2
    work.h3 = ih3
    work.h4 = ih4
    work.h5 = ih5
    work.h6 = ih6
    work.h7 = ih7
    work.compress_array_block(block)

    block.unsafe_write_uint64_be(0, work.h0)
    block.unsafe_write_uint64_be(8, work.h1)
    block.unsafe_write_uint64_be(16, work.h2)
    block.unsafe_write_uint64_be(24, work.h3)
    block.unsafe_write_uint64_be(32, work.h4)
    block.unsafe_write_uint64_be(40, work.h5)
    block.unsafe_write_uint64_be(48, work.h6)
    block.unsafe_write_uint64_be(56, work.h7)
    work.h0 = oh0
    work.h1 = oh1
    work.h2 = oh2
    work.h3 = oh3
    work.h4 = oh4
    work.h5 = oh5
    work.h6 = oh6
    work.h7 = oh7
    work.compress_array_block(block)

    t0 = t0 ^ work.h0
    t1 = t1 ^ work.h1
    t2 = t2 ^ work.h2
    t3 = t3 ^ work.h3
    t4 = t4 ^ work.h4
    t5 = t5 ^ work.h5
    t6 = t6 ^ work.h6
    t7 = t7 ^ work.h7
  }

  block.unsafe_write_uint64_be(0, t0)
  block.unsafe_write_uint64_be(8, t1)
  block.unsafe_write_uint64_be(16, t2)
  block.unsafe_write_uint64_be(24, t3)
  block.unsafe_write_uint64_be(32, t4)
  block.unsafe_write_uint64_be(40, t5)
  block.unsafe_write_uint64_be(48, t6)
  block.unsafe_write_uint64_be(56, t7)
  for i in 0..<take {
    // SAFETY: guarded `0 <= take <= 64` and `out_offset + take <= dk.length()`.
    dk.unsafe_set(out_offset + i, block.unsafe_get(i))
  }
  block.fill(b'\x00')
}
