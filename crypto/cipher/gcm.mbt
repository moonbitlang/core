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
const GCM_BLOCK_SIZE : Int32 = 16

///|
const GCM_NONCE_SIZE : Int32 = 12

///|
const GCM_TAG_SIZE : Int32 = 16

///|
/// Maximum plaintext length that fits in `Int32` after appending the 16-byte
/// authentication tag (also well below NIST SP 800-38D's `(2^32 - 2) * 16`
/// byte limit).
const GCM_MAX_PLAINTEXT_LEN : Int32 = 0x7FFF_FFEF

///|
/// Galois/Counter Mode (GCM) authenticated encryption with associated data
/// (AEAD), as defined in NIST SP 800-38D, using the standard 12-byte nonce
/// and 16-byte authentication tag.
///
/// GHASH uses table-free carryless multiplication (avoiding secret-dependent
/// memory lookups), and tag verification compares all 16 bytes without early
/// exit. End-to-end timing resistance also depends on the `Block`
/// implementation and target runtime.
///
/// Per NIST SP 800-38D §5.1, the underlying block cipher key MUST be dedicated
/// exclusively to GCM and never reused with another mode, and each 12-byte
/// nonce MUST be unique for every encryption under the same key.
struct Gcm[B] {
  block : B
  ghash : GhashKey
}

///|
/// Alignment-safe big-endian 32-bit store to `FixedArray[Byte]`.
fn write_u32_be_fixed(
  dst : FixedArray[Byte],
  offset : Int32,
  v : UInt32,
) -> Unit {
  dst.unsafe_set(offset, (v >> 24).to_byte())
  dst.unsafe_set(offset + 1, (v >> 16).to_byte())
  dst.unsafe_set(offset + 2, (v >> 8).to_byte())
  dst.unsafe_set(offset + 3, v.to_byte())
}

///|
/// Compare all 16 tag bytes without early exit using fixed-width 32-bit
/// operations.
#inline(never)
fn ct_tag_equal(
  computed : FixedArray[Byte],
  expected : Bytes,
  expected_offset : Int32,
) -> Bool {
  let mut diff : UInt32 = 0U
  for i = 0; i < GCM_TAG_SIZE; i = i + 1 {
    let a = computed.unsafe_get(i).to_uint()
    let b = expected.unsafe_get(expected_offset + i).to_uint()
    diff = diff | (a ^ b)
  }
  (diff - 1U) >> 31 == 1U
}

///|
/// Encrypt or decrypt `src` into `dst[0..src.length()]` using GCTR starting at
/// counter `nonce || 0x00000002` with 32-bit modular counter increment (`inc32`).
fn[B : Block] Gcm::gctr(
  self : Gcm[B],
  nonce : BytesView,
  src : BytesView,
  dst : FixedArray[Byte],
) -> Unit {
  let len = src.length()
  if len == 0 {
    return
  }
  let src_bytes = src.data()
  let src_base = src.start_offset()
  let counter = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
  counter.blit_from_bytesview(0, nonce)
  let keystream = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
  let ks_view = keystream.mut_view()
  let mut ctr_word : UInt32 = 2U
  let mut offset = 0
  while len - offset >= GCM_BLOCK_SIZE {
    write_u32_be_fixed(counter, 12, ctr_word)
    for i = 0; i < GCM_BLOCK_SIZE; i = i + 1 {
      keystream.unsafe_set(i, counter.unsafe_get(i))
    }
    self.block.encrypt_block(ks_view)
    ctr_word = ctr_word + 1U
    for i = 0; i < GCM_BLOCK_SIZE; i = i + 1 {
      dst.unsafe_set(
        offset + i,
        src_bytes.unsafe_get(src_base + offset + i) ^ keystream.unsafe_get(i),
      )
    }
    offset += GCM_BLOCK_SIZE
  }
  let rem = len - offset
  if rem > 0 {
    write_u32_be_fixed(counter, 12, ctr_word)
    for i = 0; i < GCM_BLOCK_SIZE; i = i + 1 {
      keystream.unsafe_set(i, counter.unsafe_get(i))
    }
    self.block.encrypt_block(ks_view)
    for i = 0; i < rem; i = i + 1 {
      dst.unsafe_set(
        offset + i,
        src_bytes.unsafe_get(src_base + offset + i) ^ keystream.unsafe_get(i),
      )
    }
  }
}

///|
/// Create a GCM AEAD instance over a 128-bit (16-byte) block cipher.
///
/// Raises `CipherError` if `block.block_size() != 16`.
pub fn[B : Block] Gcm::Gcm(block : B) -> Gcm[B] raise CipherError {
  if block.block_size() != GCM_BLOCK_SIZE {
    raise CipherError("crypto/cipher: GCM requires a 128-bit block cipher")
  }
  let h = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
  block.encrypt_block(h.mut_view())
  { block, ghash: GhashKey::new(h), }
}

///|
/// Encrypt and authenticate `plaintext` with optional additional authenticated
/// data `aad`, returning `ciphertext || tag` (length `plaintext.length() + 16`).
///
/// The `nonce` must be 12 bytes long and MUST be unique for every encryption
/// under the same key. Raises `CipherError` if `nonce.length() != 12` or if
/// `plaintext` is too large.
pub fn[B : Block] Gcm::seal(
  self : Gcm[B],
  nonce~ : BytesView,
  plaintext : BytesView,
  aad~ : BytesView = b"",
) -> Bytes raise CipherError {
  if nonce.length() != GCM_NONCE_SIZE {
    raise CipherError("crypto/cipher: GCM requires a 12-byte nonce")
  }
  let pt_len = plaintext.length()
  if pt_len > GCM_MAX_PLAINTEXT_LEN {
    raise CipherError("crypto/cipher: plaintext too large for GCM")
  }
  let tag_mask = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
  tag_mask.blit_from_bytesview(0, nonce)
  tag_mask.unsafe_set(15, b'\x01')
  self.block.encrypt_block(tag_mask.mut_view())

  let out = FixedArray::make(pt_len + GCM_TAG_SIZE, b'\x00')
  self.gctr(nonce, plaintext, out)
  self.ghash.tag_from_fixed(aad, out, pt_len, tag_mask, out, pt_len)
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Verify and decrypt `ciphertext` (in `ciphertext || tag` format) with
/// optional additional authenticated data `aad`, returning the plaintext.
///
/// The 16-byte authentication tag is verified without early exit before any
/// plaintext is decrypted or allocated. Raises `CipherError` if
/// `nonce.length() != 12`, `ciphertext.length() < 16`, or authentication fails.
pub fn[B : Block] Gcm::open(
  self : Gcm[B],
  nonce~ : BytesView,
  ciphertext : BytesView,
  aad~ : BytesView = b"",
) -> Bytes raise CipherError {
  if nonce.length() != GCM_NONCE_SIZE {
    raise CipherError("crypto/cipher: GCM requires a 12-byte nonce")
  }
  let total_len = ciphertext.length()
  if total_len < GCM_TAG_SIZE {
    raise CipherError("crypto/cipher: ciphertext too short")
  }
  let pt_len = total_len - GCM_TAG_SIZE
  let ct = ciphertext.unsafe_view(start=0, end=pt_len)
  let ct_src = ciphertext.data()
  let tag_offset = ciphertext.start_offset() + pt_len

  let tag_mask = FixedArray::make(GCM_BLOCK_SIZE, b'\x00')
  tag_mask.blit_from_bytesview(0, nonce)
  tag_mask.unsafe_set(15, b'\x01')
  self.block.encrypt_block(tag_mask.mut_view())

  let computed_tag = FixedArray::make(GCM_TAG_SIZE, b'\x00')
  self.ghash.tag_from_view(aad, ct, tag_mask, computed_tag)
  if !ct_tag_equal(computed_tag, ct_src, tag_offset) {
    raise CipherError("crypto/cipher: message authentication failed")
  }

  let out = FixedArray::make(pt_len, b'\x00')
  self.gctr(nonce, ct, out)
  out.unsafe_reinterpret_as_bytes()
}
