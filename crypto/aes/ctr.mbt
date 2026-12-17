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
/// AES-CTR (Counter Mode) stream cipher, as defined in NIST SP 800-38A.
///
/// CTR encrypts successive 128-bit big-endian counter blocks and XORs the
/// resulting keystream with the input. Encryption and decryption are identical
/// operations.
struct Ctr {
  cipher : Cipher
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
/// Creates an AES-CTR stream cipher from a 16-, 24-, or 32-byte `key` and a
/// 16-byte initial counter value `iv`.
///
/// Raises `AesError` if `key.length()` is not 16, 24, or 32, or if
/// `iv.length() != 16`.
///
/// Security: per NIST SP 800-38A Appendix B, callers MUST ensure that every
/// counter block encrypted under a given key is unique across all messages
/// (using disjoint counter ranges, not merely distinct IVs) and stay within
/// the 2^128-block counter period for any single stream. CTR does not provide
/// authentication; use `Gcm` when integrity is required.
#label_migration(key, allow_positional=true)
pub fn Ctr::Ctr(key~ : BytesView, iv~ : BytesView) -> Ctr raise AesError {
  let cipher = Cipher(key~)
  if iv.length() != BLOCK_SIZE {
    raise AesError("crypto/aes: CTR requires a 16-byte IV")
  }
  let ctr = FixedArray::make(BLOCK_SIZE, b'\x00')
  ctr.blit_from_bytesview(0, iv)
  let buf = FixedArray::make(BLOCK_SIZE, b'\x00')
  { cipher, ctr, buf, out_used: BLOCK_SIZE, }
}

///|
/// XOR `data` in place with the next `data.length()` bytes of the CTR
/// keystream.
///
/// Multiple calls preserve the keystream position, producing the same output
/// as concatenating the buffers into a single call.
pub fn Ctr::xor_key_stream(self : Ctr, data : MutArrayView[Byte]) -> Unit {
  let len = data.length()
  if len == 0 {
    return
  }
  let buf = self.buf
  let ctr = self.ctr
  let mut offset = 0
  while offset < len && self.out_used < BLOCK_SIZE {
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
  while len - offset >= BLOCK_SIZE {
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      buf.unsafe_set(i, ctr.unsafe_get(i))
    }
    increment_counter(ctr)
    encrypt_block_unchecked(self.cipher, buf_view)
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      data.unsafe_set(
        offset + i,
        data.unsafe_get(offset + i) ^ buf.unsafe_get(i),
      )
    }
    offset += BLOCK_SIZE
  }
  if offset < len {
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      buf.unsafe_set(i, ctr.unsafe_get(i))
    }
    increment_counter(ctr)
    encrypt_block_unchecked(self.cipher, buf_view)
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
