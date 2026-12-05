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
/// Compute one PBKDF2-HMAC-SHA1 output block `T_i` using pre-compressed `ipad`
/// and `opad` states (`inner` and `outer` must each have absorbed exactly one
/// 64-byte HMAC pad block) and write its leading `take` bytes to
/// `dk[out_offset..<out_offset + take]`.
#internal(internal, "for internal use only")
#doc(hidden)
pub fn pbkdf2_block_sha1(
  inner : Sha1,
  outer : Sha1,
  salt : BytesView,
  block_be : BytesView,
  iter : Int32,
  dk : FixedArray[Byte],
  out_offset : Int32,
  take : Int32,
) -> Unit {
  guard inner.buf_len == 0 &&
    inner.total_len == 64UL &&
    outer.buf_len == 0 &&
    outer.total_len == 64UL &&
    iter > 0 &&
    out_offset >= 0 &&
    take >= 0 &&
    take <= DIGEST_SIZE &&
    out_offset <= dk.length() - take else {
    abort("pbkdf2_block_sha1: invalid arguments")
  }
  let ih0 = inner.state.h0
  let ih1 = inner.state.h1
  let ih2 = inner.state.h2
  let ih3 = inner.state.h3
  let ih4 = inner.state.h4
  let oh0 = outer.state.h0
  let oh1 = outer.state.h1
  let oh2 = outer.state.h2
  let oh3 = outer.state.h3
  let oh4 = outer.state.h4

  // U_1 inner hash: SHA-1(ipad || salt || INT_32_BE(i))
  let u1_hash : Sha1 = {
    state: inner.state.copy(),
    buf: FixedArray::make(BLOCK_SIZE, b'\x00'),
    buf_len: 0,
    total_len: 64UL,
  }
  u1_hash.update(salt)
  u1_hash.update(block_be)
  let u1_inner = u1_hash.finish()

  // Reusable pre-padded second block for 84-byte (672-bit) HMAC inner/outer
  // inputs: `[20-byte digest] || 0x80 || 0x00*35 || uint64_be(672)`.
  let block = FixedArray::make(BLOCK_SIZE, b'\x00')
  block.blit_from_bytes(0, u1_inner, 0, DIGEST_SIZE)
  // SAFETY: `block.length() == 64`.
  block.unsafe_set(DIGEST_SIZE, b'\x80')
  block.unsafe_write_uint64_be(56, 672UL)

  let work : State = { h0: oh0, h1: oh1, h2: oh2, h3: oh3, h4: oh4, }
  work.compress_array_block(block)
  let mut t0 = work.h0
  let mut t1 = work.h1
  let mut t2 = work.h2
  let mut t3 = work.h3
  let mut t4 = work.h4

  for _ in 1..<iter {
    // SAFETY: `block.length() == 64`; writing 20 bytes preserves padding in `[20..<64]`.
    block.unsafe_write_uint32_be(0, work.h0)
    block.unsafe_write_uint32_be(4, work.h1)
    block.unsafe_write_uint32_be(8, work.h2)
    block.unsafe_write_uint32_be(12, work.h3)
    block.unsafe_write_uint32_be(16, work.h4)
    work.h0 = ih0
    work.h1 = ih1
    work.h2 = ih2
    work.h3 = ih3
    work.h4 = ih4
    work.compress_array_block(block)

    block.unsafe_write_uint32_be(0, work.h0)
    block.unsafe_write_uint32_be(4, work.h1)
    block.unsafe_write_uint32_be(8, work.h2)
    block.unsafe_write_uint32_be(12, work.h3)
    block.unsafe_write_uint32_be(16, work.h4)
    work.h0 = oh0
    work.h1 = oh1
    work.h2 = oh2
    work.h3 = oh3
    work.h4 = oh4
    work.compress_array_block(block)

    t0 = t0 ^ work.h0
    t1 = t1 ^ work.h1
    t2 = t2 ^ work.h2
    t3 = t3 ^ work.h3
    t4 = t4 ^ work.h4
  }

  block.unsafe_write_uint32_be(0, t0)
  block.unsafe_write_uint32_be(4, t1)
  block.unsafe_write_uint32_be(8, t2)
  block.unsafe_write_uint32_be(12, t3)
  block.unsafe_write_uint32_be(16, t4)
  for i in 0..<take {
    // SAFETY: guarded `0 <= take <= 20` and `out_offset + take <= dk.length()`.
    dk.unsafe_set(out_offset + i, block.unsafe_get(i))
  }
  block.fill(b'\x00')
}
