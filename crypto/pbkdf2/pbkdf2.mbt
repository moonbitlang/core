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
const SHA1_BLOCK_SIZE : Int32 = 64

///|
const SHA1_DIGEST_SIZE : Int32 = 20

///|
const SHA256_BLOCK_SIZE : Int32 = 64

///|
const SHA256_DIGEST_SIZE : Int32 = 32

///|
const SHA384_BLOCK_SIZE : Int32 = 128

///|
const SHA384_DIGEST_SIZE : Int32 = 48

///|
const SHA512_BLOCK_SIZE : Int32 = 128

///|
const SHA512_DIGEST_SIZE : Int32 = 64

///|
/// Error returned by PBKDF2 key derivation when input parameters are invalid.
#derive(@debug.Debug)
suberror Pbkdf2Error {
  InvalidIterationCount(Int32)
  InvalidKeyLength(Int32)
}

///|
pub impl Show for Pbkdf2Error with fn output(self, logger) {
  match self {
    InvalidIterationCount(iter) =>
      logger <+ "pbkdf2: iteration count must be positive, got \{iter}"
    InvalidKeyLength(key_len) =>
      logger <+ "pbkdf2: key length must be positive, got \{key_len}"
  }
}

///|
/// Cryptographic hash function used with HMAC as the pseudorandom function
/// (PRF) in PBKDF2.
#derive(Eq, @debug.Debug)
#non_exhaustive
pub(all) enum Hash {
  /// HMAC-SHA-1 (legacy compatibility; prefer SHA-256 or SHA-512 for new
  /// applications).
  Sha1
  /// HMAC-SHA-256.
  Sha256
  /// HMAC-SHA-384.
  Sha384
  /// HMAC-SHA-512.
  Sha512
}

///|
fn build_hmac_pads(
  password : BytesView,
  block_size : Int32,
  sum : (BytesView) -> Bytes,
) -> (FixedArray[Byte], FixedArray[Byte]) {
  let ipad = FixedArray::make(block_size, b'\x36')
  let opad = FixedArray::make(block_size, b'\x5c')
  let key_bytes : BytesView = if password.length() > block_size {
    sum(password)
  } else {
    password
  }
  let key_len = key_bytes.length()
  for i in 0..<key_len {
    let b = key_bytes[i]
    // SAFETY: `key_len <= block_size == ipad.length() == opad.length()`.
    ipad.unsafe_set(i, b ^ b'\x36')
    opad.unsafe_set(i, b ^ b'\x5c')
  }
  (ipad, opad)
}

///|
fn write_block_be(block_be : FixedArray[Byte], block_num : Int32) -> Unit {
  block_be[0] = ((block_num >> 24) & 0xff).to_byte()
  block_be[1] = ((block_num >> 16) & 0xff).to_byte()
  block_be[2] = ((block_num >> 8) & 0xff).to_byte()
  block_be[3] = (block_num & 0xff).to_byte()
}

///|
fn derive_blocks(
  digest_size : Int32,
  key_len : Int32,
  derive_block : (BytesView, FixedArray[Byte], Int32, Int32) -> Unit,
) -> Bytes {
  let dk = FixedArray::make(key_len, b'\x00')
  let block_be = FixedArray::make(4, b'\x00')
  let num_blocks = (key_len - 1) / digest_size + 1
  for block_idx in 0..<num_blocks {
    write_block_be(block_be, block_idx + 1)
    let out_offset = block_idx * digest_size
    let remaining = key_len - out_offset
    let take = if remaining < digest_size { remaining } else { digest_size }
    // SAFETY: `block_be` is only read synchronously during `derive_block`.
    derive_block(block_be.unsafe_reinterpret_as_bytes(), dk, out_offset, take)
  }
  // SAFETY: `dk` is freshly allocated and never mutated after reinterpretation.
  dk.unsafe_reinterpret_as_bytes()
}

///|
/// Derive a cryptographic key of length `key_len` bytes from `password` and
/// `salt` using PBKDF2 (RFC 8018 / PKCS #5 v2.1) with HMAC over `hash` and
/// `iter` iterations.
///
/// Raises `Pbkdf2Error` if `iter <= 0` or `key_len <= 0`.
pub fn key(
  hash : Hash,
  password~ : BytesView,
  salt~ : BytesView,
  iter~ : Int32,
  key_len~ : Int32,
) -> Bytes raise Pbkdf2Error {
  if iter <= 0 {
    raise InvalidIterationCount(iter)
  }
  if key_len <= 0 {
    raise InvalidKeyLength(key_len)
  }
  match hash {
    Sha1 => {
      let (ipad, opad) = build_hmac_pads(password, SHA1_BLOCK_SIZE, @sha1.sum)
      let inner = @sha1.Sha1()
      let outer = @sha1.Sha1()
      // SAFETY: `ipad` and `opad` are read synchronously by `update`.
      inner.update(ipad.unsafe_reinterpret_as_bytes())
      outer.update(opad.unsafe_reinterpret_as_bytes())
      ipad.fill(b'\x00')
      opad.fill(b'\x00')
      derive_blocks(SHA1_DIGEST_SIZE, key_len, fn(
        block_be,
        dk,
        out_offset,
        take,
      ) {
        @sha1.pbkdf2_block_sha1(
          inner, outer, salt, block_be, iter, dk, out_offset, take,
        )
      })
    }
    Sha256 => {
      let (ipad, opad) = build_hmac_pads(
        password,
        SHA256_BLOCK_SIZE,
        @sha256.sum256,
      )
      let inner = @sha256.Sha256()
      let outer = @sha256.Sha256()
      // SAFETY: `ipad` and `opad` are read synchronously by `update`.
      inner.update(ipad.unsafe_reinterpret_as_bytes())
      outer.update(opad.unsafe_reinterpret_as_bytes())
      ipad.fill(b'\x00')
      opad.fill(b'\x00')
      derive_blocks(SHA256_DIGEST_SIZE, key_len, fn(
        block_be,
        dk,
        out_offset,
        take,
      ) {
        @sha256.pbkdf2_block_sha256(
          inner, outer, salt, block_be, iter, dk, out_offset, take,
        )
      })
    }
    Sha384 => {
      let (ipad, opad) = build_hmac_pads(
        password,
        SHA384_BLOCK_SIZE,
        @sha512.sum384,
      )
      let inner = @sha512.Sha384()
      let outer = @sha512.Sha384()
      // SAFETY: `ipad` and `opad` are read synchronously by `update`.
      inner.update(ipad.unsafe_reinterpret_as_bytes())
      outer.update(opad.unsafe_reinterpret_as_bytes())
      ipad.fill(b'\x00')
      opad.fill(b'\x00')
      derive_blocks(SHA384_DIGEST_SIZE, key_len, fn(
        block_be,
        dk,
        out_offset,
        take,
      ) {
        @sha512.pbkdf2_block_sha384(
          inner, outer, salt, block_be, iter, dk, out_offset, take,
        )
      })
    }
    Sha512 => {
      let (ipad, opad) = build_hmac_pads(
        password,
        SHA512_BLOCK_SIZE,
        @sha512.sum512,
      )
      let inner = @sha512.Sha512()
      let outer = @sha512.Sha512()
      // SAFETY: `ipad` and `opad` are read synchronously by `update`.
      inner.update(ipad.unsafe_reinterpret_as_bytes())
      outer.update(opad.unsafe_reinterpret_as_bytes())
      ipad.fill(b'\x00')
      opad.fill(b'\x00')
      derive_blocks(SHA512_DIGEST_SIZE, key_len, fn(
        block_be,
        dk,
        out_offset,
        take,
      ) {
        @sha512.pbkdf2_block_sha512(
          inner, outer, salt, block_be, iter, dk, out_offset, take,
        )
      })
    }
  }
}
