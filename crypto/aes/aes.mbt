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

// AES (Advanced Encryption Standard, FIPS 197) 128-, 192-, and 256-bit block
// cipher.
//
// At the source level, both the `V128` vector-permute path (`wasm`) and the
// bitsliced scalar path (`native`, `wasm-gc`, `js`) avoid secret-dependent
// memory lookups and secret-dependent branches across key expansion,
// encryption, and decryption. On `wasm`, register-only execution requires a
// runtime that lowers `i8x16.swizzle` to hardware SIMD rather than a branching
// interpreter. On managed runtimes such as JavaScript engines, runtime-level
// value representation transitions and JIT optimizations remain outside this
// package's control.

///|
/// The AES block size in bytes.
const BLOCK_SIZE : Int32 = 16

///|
/// Error raised when an AES key length is not 16, 24, or 32 bytes.
#derive(@debug.Debug)
suberror KeySizeError {
  KeySizeError(Int32)
}

///|
pub impl Show for KeySizeError with fn output(self, logger) {
  let KeySizeError(size) = self
  logger.write_string("crypto/aes: invalid key size \{size}")
}

///|
/// Expanded AES block cipher key schedule for AES-128, AES-192, or AES-256.
#cfg(target="wasm")
struct Cipher {
  rounds : Int32
  enc_keys : FixedArray[V128]
  dec_keys : FixedArray[V128]
}

///|
/// Expanded AES block cipher key schedule for AES-128, AES-192, or AES-256.
#cfg(not(target="wasm"))
struct Cipher {
  rounds : Int32
  round_keys : FixedArray[UInt32]
}

///|
/// Returns the number of AES rounds for `key_len` (16 -> 10, 24 -> 12,
/// 32 -> 14), or raises `KeySizeError`.
fn rounds_for_key_len(key_len : Int32) -> Int32 raise KeySizeError {
  match key_len {
    16 => 10
    24 => 12
    32 => 14
    _ => raise KeySizeError(key_len)
  }
}

///|
/// Reads 4 bytes from `bytes` starting at `offset` in little-endian order
/// without unaligned multi-byte loads.
#inline
fn read_u32_le(bytes : Bytes, offset : Int32) -> UInt32 {
  // SAFETY: callers prove `0 <= offset && offset + 4 <= bytes.length()`.
  bytes.unsafe_get(offset).to_uint() |
  (bytes.unsafe_get(offset + 1).to_uint() << 8) |
  (bytes.unsafe_get(offset + 2).to_uint() << 16) |
  (bytes.unsafe_get(offset + 3).to_uint() << 24)
}

///|
/// Expands a 16-, 24-, or 32-byte key into `4 * (rounds + 1)` little-endian
/// 32-bit words following FIPS 197 §5.2, using `sub_word` for the S-box step.
fn expand_key_words(
  key : BytesView,
  rounds : Int32,
  sub_word : (UInt32) -> UInt32,
) -> FixedArray[UInt32] {
  let nk = key.length() / 4
  let total_words = (rounds + 1) * 4
  let words = FixedArray::make(total_words, 0U)
  let raw = key.data()
  let base = key.start_offset()
  for i in 0..<nk {
    // SAFETY: `nk` is 4, 6, or 8 (`key.length() == nk * 4`),
    // `0 <= i < nk < total_words == words.length()`, and
    // `0 <= base <= base + i * 4 && base + i * 4 + 4 <= base + key.length() <= raw.length()`.
    words.unsafe_set(i, read_u32_le(raw, base + i * 4))
  }
  let mut rcon = 1U
  for i in nk..<total_words {
    // SAFETY: `nk` is 4, 6, or 8 and `nk <= i < total_words == words.length()`,
    // so `0 <= i - nk < i - 1 < i < words.length()`.
    let mut temp = words.unsafe_get(i - 1)
    if i % nk == 0 {
      // RotWord on little-endian word [b0, b1, b2, b3] -> [b1, b2, b3, b0].
      let rotated = (temp >> 8) | ((temp & 0xFFU) << 24)
      temp = sub_word(rotated) ^ rcon
      // Advance round constant in GF(2^8) (xtime).
      rcon = ((rcon << 1) ^ (((rcon >> 7) & 1U) * 0x1bU)) & 0xffU
    } else if nk == 8 && i % 8 == 4 {
      temp = sub_word(temp)
    }
    // SAFETY: same bounds as above (`0 <= i - nk < i < words.length()`).
    words.unsafe_set(i, words.unsafe_get(i - nk) ^ temp)
  }
  words
}

///|
#cfg(target="wasm")
fn make_cipher(key : BytesView, rounds : Int32) -> Cipher {
  let (enc_keys, dec_keys) = expand_key_v128(key, rounds)
  { rounds, enc_keys, dec_keys, }
}

///|
#cfg(not(target="wasm"))
fn make_cipher(key : BytesView, rounds : Int32) -> Cipher {
  let round_keys = expand_key_scalar(key, rounds)
  { rounds, round_keys, }
}

///|
#cfg(target="wasm")
fn encrypt_block_unchecked(cipher : Cipher, block : MutArrayView[Byte]) -> Unit {
  encrypt_block_v128(cipher.enc_keys, cipher.rounds, block)
}

///|
#cfg(not(target="wasm"))
fn encrypt_block_unchecked(cipher : Cipher, block : MutArrayView[Byte]) -> Unit {
  encrypt_block_scalar(cipher.round_keys, cipher.rounds, block)
}

///|
#cfg(target="wasm")
fn decrypt_block_unchecked(cipher : Cipher, block : MutArrayView[Byte]) -> Unit {
  decrypt_block_v128(cipher.dec_keys, cipher.rounds, block)
}

///|
#cfg(not(target="wasm"))
fn decrypt_block_unchecked(cipher : Cipher, block : MutArrayView[Byte]) -> Unit {
  decrypt_block_scalar(cipher.round_keys, cipher.rounds, block)
}

///|
/// Creates a new AES `Cipher` from a 16-, 24-, or 32-byte `key` (selecting
/// AES-128, AES-192, or AES-256 respectively).
///
/// Raises `KeySizeError` if `key.length()` is not 16, 24, or 32.
pub fn Cipher::Cipher(key : BytesView) -> Cipher raise KeySizeError {
  let rounds = rounds_for_key_len(key.length())
  make_cipher(key, rounds)
}

///|
/// Encrypts a single 16-byte `block` in place.
///
/// Aborts if `block.length() != 16`.
pub fn Cipher::encrypt_block(self : Cipher, block : MutArrayView[Byte]) -> Unit {
  if block.length() != BLOCK_SIZE {
    abort("crypto/aes: block length must be 16 bytes")
  }
  encrypt_block_unchecked(self, block)
}

///|
/// Decrypts a single 16-byte `block` in place.
///
/// Aborts if `block.length() != 16`.
pub fn Cipher::decrypt_block(self : Cipher, block : MutArrayView[Byte]) -> Unit {
  if block.length() != BLOCK_SIZE {
    abort("crypto/aes: block length must be 16 bytes")
  }
  decrypt_block_unchecked(self, block)
}

///|
pub impl @cipher.Block for Cipher with fn block_size(_self) {
  BLOCK_SIZE
}

///|
pub impl @cipher.Block for Cipher with fn encrypt_block(self, block) {
  self.encrypt_block(block)
}
