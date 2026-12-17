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
const GCM_NONCE_SIZE : Int32 = 12

///|
const GCM_TAG_SIZE : Int32 = 16

///|
/// Maximum plaintext length that fits in `Int32` after appending the 16-byte
/// authentication tag (also well below NIST SP 800-38D's `(2^32 - 2) * 16`
/// byte limit).
const GCM_MAX_PLAINTEXT_LEN : Int32 = 0x7FFF_FFEF

///|
/// AES-GCM (Galois/Counter Mode) authenticated encryption with associated data
/// (AEAD), as defined in NIST SP 800-38D, using the standard 12-byte nonce
/// and 16-byte authentication tag.
///
/// GHASH uses table-free carryless multiplication (avoiding secret-dependent
/// memory lookups), and tag verification compares all 16 bytes without early
/// exit.
///
/// Per NIST SP 800-38D §5.1, the AES key MUST be dedicated exclusively to GCM
/// and never reused with another mode, and each 12-byte nonce MUST be unique
/// for every encryption under the same key.
struct Gcm {
  cipher : Cipher
  ghash : GhashKey
}

///|
/// Alignment-safe big-endian 32-bit store to `FixedArray[Byte]`.
fn write_u32_be_fixed(
  dst : FixedArray[Byte],
  offset : Int32,
  v : UInt32,
) -> Unit {
  // SAFETY: callers prove `0 <= offset && offset + 4 <= dst.length()`.
  dst.unsafe_set(offset, (v >> 24).to_byte())
  dst.unsafe_set(offset + 1, (v >> 16).to_byte())
  dst.unsafe_set(offset + 2, (v >> 8).to_byte())
  dst.unsafe_set(offset + 3, v.to_byte())
}

///|
/// Encrypt or decrypt `src` into `dst[0..src.length()]` using GCTR starting at
/// counter `nonce || 0x00000002` with 32-bit modular counter increment (`inc32`).
fn Gcm::gctr(
  self : Gcm,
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
  let counter = FixedArray::make(BLOCK_SIZE, b'\x00')
  counter.blit_from_bytesview(0, nonce)
  let keystream = FixedArray::make(BLOCK_SIZE, b'\x00')
  let ks_view = keystream.mut_view()
  let mut ctr_word : UInt32 = 2U
  let mut offset = 0
  while len - offset >= BLOCK_SIZE {
    write_u32_be_fixed(counter, 12, ctr_word)
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      keystream.unsafe_set(i, counter.unsafe_get(i))
    }
    encrypt_block_unchecked(self.cipher, ks_view)
    ctr_word = ctr_word + 1U
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      dst.unsafe_set(
        offset + i,
        src_bytes.unsafe_get(src_base + offset + i) ^ keystream.unsafe_get(i),
      )
    }
    offset += BLOCK_SIZE
  }
  let rem = len - offset
  if rem > 0 {
    write_u32_be_fixed(counter, 12, ctr_word)
    for i = 0; i < BLOCK_SIZE; i = i + 1 {
      keystream.unsafe_set(i, counter.unsafe_get(i))
    }
    encrypt_block_unchecked(self.cipher, ks_view)
    for i = 0; i < rem; i = i + 1 {
      dst.unsafe_set(
        offset + i,
        src_bytes.unsafe_get(src_base + offset + i) ^ keystream.unsafe_get(i),
      )
    }
  }
}

///|
/// Creates an AES-GCM AEAD instance from a 16-, 24-, or 32-byte `key`
/// (selecting AES-128-GCM, AES-192-GCM, or AES-256-GCM respectively).
///
/// Raises `AesError` if `key.length()` is not 16, 24, or 32.
#label_migration(key, allow_positional=true)
pub fn Gcm::Gcm(key~ : BytesView) -> Gcm raise AesError {
  let cipher = Cipher(key~)
  let h = FixedArray::make(BLOCK_SIZE, b'\x00')
  encrypt_block_unchecked(cipher, h.mut_view())
  { cipher, ghash: GhashKey::new(h), }
}

///|
/// Encrypt and authenticate `plaintext` with optional additional authenticated
/// data `aad`, returning `ciphertext || tag` (length `plaintext.length() + 16`).
///
/// The `nonce` must be 12 bytes long and MUST be unique for every encryption
/// under the same key. Raises `AesError` if `nonce.length() != 12` or if
/// `plaintext` is too large.
pub fn Gcm::seal(
  self : Gcm,
  nonce~ : BytesView,
  plaintext : BytesView,
  aad~ : BytesView = b"",
) -> Bytes raise AesError {
  if nonce.length() != GCM_NONCE_SIZE {
    raise AesError("crypto/aes: GCM requires a 12-byte nonce")
  }
  let pt_len = plaintext.length()
  if pt_len > GCM_MAX_PLAINTEXT_LEN {
    raise AesError("crypto/aes: plaintext too large for GCM")
  }
  let tag_mask = FixedArray::make(BLOCK_SIZE, b'\x00')
  tag_mask.blit_from_bytesview(0, nonce)
  tag_mask.unsafe_set(15, b'\x01')
  encrypt_block_unchecked(self.cipher, tag_mask.mut_view())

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
/// plaintext is decrypted or allocated. Raises `AesError` if
/// `nonce.length() != 12`, `ciphertext.length() < 16`, or authentication fails.
pub fn Gcm::open(
  self : Gcm,
  nonce~ : BytesView,
  ciphertext : BytesView,
  aad~ : BytesView = b"",
) -> Bytes raise AesError {
  if nonce.length() != GCM_NONCE_SIZE {
    raise AesError("crypto/aes: GCM requires a 12-byte nonce")
  }
  let total_len = ciphertext.length()
  if total_len < GCM_TAG_SIZE {
    raise AesError("crypto/aes: ciphertext too short")
  }
  let pt_len = total_len - GCM_TAG_SIZE
  let ct = ciphertext.unsafe_view(start=0, end=pt_len)
  let expected_tag = ciphertext.unsafe_view(start=pt_len, end=total_len)

  let tag_mask = FixedArray::make(BLOCK_SIZE, b'\x00')
  tag_mask.blit_from_bytesview(0, nonce)
  tag_mask.unsafe_set(15, b'\x01')
  encrypt_block_unchecked(self.cipher, tag_mask.mut_view())

  let computed_tag = FixedArray::make(GCM_TAG_SIZE, b'\x00')
  self.ghash.tag_from_view(aad, ct, tag_mask, computed_tag)
  if @subtle.constant_time_compare(
      computed_tag.unsafe_reinterpret_as_bytes(),
      expected_tag,
    ) !=
    1 {
    raise AesError("crypto/aes: message authentication failed")
  }

  let out = FixedArray::make(pt_len, b'\x00')
  self.gctr(nonce, ct, out)
  out.unsafe_reinterpret_as_bytes()
}
