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
/// Counter (CTR) mode stream cipher, as defined in NIST SP 800-38A.
///
/// CTR turns a block cipher into a stream cipher by encrypting successive
/// full-width big-endian counter blocks and XORing the resulting keystream
/// with the input. Encryption and decryption are identical operations.
struct Ctr[B] {
  block : B
  block_size : Int32
  ctr : FixedArray[Byte]
  buf : FixedArray[Byte]
  mut out_used : Int32
}

///|
/// Increment the full `ctr` buffer as an unsigned big-endian integer modulo
/// `2^(8 * ctr.length())`.
fn increment_counter(ctr : FixedArray[Byte]) -> Unit {
  let mut i = ctr.length() - 1
  while i >= 0 {
    let next = (ctr.unsafe_get(i).to_int() + 1) & 0xFF
    ctr.unsafe_set(i, next.to_byte())
    if next != 0 {
      break
    }
    i -= 1
  }
}

///|
/// Create a CTR stream cipher from `block` and initial counter value `iv`.
///
/// Raises `CipherError` if `block.block_size() <= 0` or
/// `iv.length() != block.block_size()`.
///
/// Security: per NIST SP 800-38A Appendix B, callers MUST ensure that every
/// counter block encrypted under a given key is unique across all messages
/// (using disjoint counter ranges, not merely distinct IVs), stay within the
/// cipher's `2^(8 * block_size)`-block counter period for any single stream,
/// and use a cryptographically strong block size (typically 16 bytes, as in
/// AES). CTR does not provide authentication; use `Gcm` when integrity is
/// required.
pub fn[B : Block] Ctr::Ctr(
  block : B,
  iv~ : BytesView,
) -> Ctr[B] raise CipherError {
  let block_size = block.block_size()
  if block_size <= 0 {
    raise CipherError("crypto/cipher: block size must be positive")
  }
  if iv.length() != block_size {
    raise CipherError("crypto/cipher: IV length must equal block size")
  }
  let ctr = FixedArray::make(block_size, b'\x00')
  ctr.blit_from_bytesview(0, iv)
  let buf = FixedArray::make(block_size, b'\x00')
  { block, block_size, ctr, buf, out_used: block_size, }
}

///|
/// XOR `data` in place with the next `data.length()` bytes of the CTR
/// keystream.
///
/// Multiple calls preserve the keystream position, producing the same output
/// as concatenating the buffers into a single call.
pub fn[B : Block] Ctr::xor_key_stream(
  self : Ctr[B],
  data : MutArrayView[Byte],
) -> Unit {
  let len = data.length()
  if len == 0 {
    return
  }
  let bs = self.block_size
  let buf = self.buf
  let ctr = self.ctr
  let mut offset = 0
  while offset < len && self.out_used < bs {
    data.unsafe_set(
      offset,
      data.unsafe_get(offset) ^ buf.unsafe_get(self.out_used),
    )
    offset += 1
    self.out_used += 1
  }
  if offset == len {
    return
  }
  let buf_view = buf.mut_view()
  while len - offset >= bs {
    for i = 0; i < bs; i = i + 1 {
      buf.unsafe_set(i, ctr.unsafe_get(i))
    }
    increment_counter(ctr)
    self.block.encrypt_block(buf_view)
    for i = 0; i < bs; i = i + 1 {
      data.unsafe_set(
        offset + i,
        data.unsafe_get(offset + i) ^ buf.unsafe_get(i),
      )
    }
    offset += bs
  }
  if offset < len {
    for i = 0; i < bs; i = i + 1 {
      buf.unsafe_set(i, ctr.unsafe_get(i))
    }
    increment_counter(ctr)
    self.block.encrypt_block(buf_view)
    let rem = len - offset
    for i = 0; i < rem; i = i + 1 {
      data.unsafe_set(
        offset + i,
        data.unsafe_get(offset + i) ^ buf.unsafe_get(i),
      )
    }
    self.out_used = rem
  }
}
