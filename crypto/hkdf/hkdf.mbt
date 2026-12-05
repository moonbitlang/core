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
/// Maximum number of output blocks defined by RFC 5869 section 2.3.
const MAX_BLOCKS : Int32 = 255

///|
/// Threshold below which short HMAC inputs are assembled into a single buffer
/// to use the one-shot hash path without incremental engine overhead.
const SMALL_INPUT_LIMIT : Int32 = 256

///|
/// Error raised when HKDF key derivation parameters are invalid.
#derive(@debug.Debug)
suberror HkdfError {
  HkdfError(String)
}

///|
pub impl Show for HkdfError with fn to_string(self) {
  let HkdfError(msg) = self
  msg
}

///|
/// Hash algorithm used to instantiate HMAC in HKDF (RFC 5869).
#non_exhaustive
#derive(Eq, @debug.Debug)
pub(all) enum Hash {
  /// SHA-1 (20-byte digest, 64-byte block; legacy compatibility only).
  Sha1
  /// SHA-256 (32-byte digest, 64-byte block).
  Sha256
  /// SHA-384 (48-byte digest, 128-byte block).
  Sha384
  /// SHA-512 (64-byte digest, 128-byte block).
  Sha512
}

///|
fn Hash::digest_len(self : Hash) -> Int32 {
  match self {
    Sha1 => 20
    Sha256 => 32
    Sha384 => 48
    Sha512 => 64
  }
}

///|
fn Hash::block_size(self : Hash) -> Int32 {
  match self {
    Sha1 | Sha256 => 64
    Sha384 | Sha512 => 128
  }
}

///|
fn Hash::sum(self : Hash, data : BytesView) -> Bytes {
  match self {
    Sha1 => @sha1.sum(data)
    Sha256 => @sha256.sum256(data)
    Sha384 => @sha512.sum384(data)
    Sha512 => @sha512.sum512(data)
  }
}

///|
/// Precomputed RFC 2104 HMAC key pads (`K' ^ ipad` and `K' ^ opad`).
priv struct HmacKey {
  hash : Hash
  ipad : Bytes
  opad : Bytes
}

///|
fn HmacKey::new(hash : Hash, key : BytesView) -> HmacKey {
  let block_size = hash.block_size()
  let key_bytes : BytesView = if key.length() > block_size {
    hash.sum(key)
  } else {
    key
  }
  let key_len = key_bytes.length()
  let ipad = FixedArray::make(block_size, b'\x36')
  let opad = FixedArray::make(block_size, b'\x5c')
  for i in 0..<key_len {
    let b = key_bytes[i]
    ipad[i] = b ^ b'\x36'
    opad[i] = b ^ b'\x5c'
  }
  {
    hash,
    ipad: ipad.unsafe_reinterpret_as_bytes(),
    opad: opad.unsafe_reinterpret_as_bytes(),
  }
}

///|
fn HmacKey::outer_hash(self : HmacKey, inner_digest : Bytes) -> Bytes {
  let block_size = self.ipad.length()
  let digest_len = inner_digest.length()
  let buf = FixedArray::make(block_size + digest_len, b'\x00')
  buf.blit_from_bytes(0, self.opad, 0, block_size)
  buf.blit_from_bytes(block_size, inner_digest, 0, digest_len)
  self.hash.sum(buf.unsafe_reinterpret_as_bytes())
}

///|
fn HmacKey::mac(self : HmacKey, msg : BytesView) -> Bytes {
  let block_size = self.ipad.length()
  let inner_digest = if msg.length() <= SMALL_INPUT_LIMIT {
    let buf = FixedArray::make(block_size + msg.length(), b'\x00')
    buf.blit_from_bytes(0, self.ipad, 0, block_size)
    buf.blit_from_bytesview(block_size, msg)
    self.hash.sum(buf.unsafe_reinterpret_as_bytes())
  } else {
    match self.hash {
      Sha1 => {
        let h = @sha1.Sha1()
        h.update(self.ipad)
        h.update(msg)
        h.finish()
      }
      Sha256 => {
        let h = @sha256.Sha256()
        h.update(self.ipad)
        h.update(msg)
        h.finish()
      }
      Sha384 => {
        let h = @sha512.Sha384()
        h.update(self.ipad)
        h.update(msg)
        h.finish()
      }
      Sha512 => {
        let h = @sha512.Sha512()
        h.update(self.ipad)
        h.update(msg)
        h.finish()
      }
    }
  }
  self.outer_hash(inner_digest)
}

///|
fn HmacKey::mac_expand_block(
  self : HmacKey,
  prev : BytesView,
  info : BytesView,
  counter : Byte,
) -> Bytes {
  let block_size = self.ipad.length()
  let prev_len = prev.length()
  let info_len = info.length()
  let inner_digest = if info_len <= SMALL_INPUT_LIMIT {
    let total = block_size + prev_len + info_len + 1
    let buf = FixedArray::make(total, b'\x00')
    buf.blit_from_bytes(0, self.ipad, 0, block_size)
    buf.blit_from_bytesview(block_size, prev)
    buf.blit_from_bytesview(block_size + prev_len, info)
    buf[total - 1] = counter
    self.hash.sum(buf.unsafe_reinterpret_as_bytes())
  } else {
    match self.hash {
      Sha1 => {
        let h = @sha1.Sha1()
        h.update(self.ipad)
        h.update(prev)
        h.update(info)
        h.update_byte(counter)
        h.finish()
      }
      Sha256 => {
        let h = @sha256.Sha256()
        h.update(self.ipad)
        h.update(prev)
        h.update(info)
        h.update_byte(counter)
        h.finish()
      }
      Sha384 => {
        let h = @sha512.Sha384()
        h.update(self.ipad)
        h.update(prev)
        h.update(info)
        h.update_byte(counter)
        h.finish()
      }
      Sha512 => {
        let h = @sha512.Sha512()
        h.update(self.ipad)
        h.update(prev)
        h.update(info)
        h.update_byte(counter)
        h.finish()
      }
    }
  }
  self.outer_hash(inner_digest)
}

///|
fn validate_key_len(hash : Hash, key_len : Int32) -> Unit raise HkdfError {
  if key_len < 0 {
    raise HkdfError("hkdf: key length must be non-negative: \{key_len}")
  }
  let max_len = MAX_BLOCKS * hash.digest_len()
  if key_len > max_len {
    raise HkdfError(
      "hkdf: requested key length \{key_len} exceeds maximum \{max_len}",
    )
  }
}

///|
/// Extract a pseudorandom key (`PRK`) from input keying material `secret` and
/// an optional non-secret `salt` (RFC 5869 section 2.2).
///
/// When `salt` is omitted or empty, RFC 5869 treats it as a string of `HashLen`
/// zero bytes (which is equivalent to an empty HMAC key).
///
/// The returned `PRK` always has length equal to the digest size of `hash`
/// (20 bytes for `Sha1`, 32 for `Sha256`, 48 for `Sha384`, 64 for `Sha512`).
///
/// Use `extract` when you need to reuse the same `PRK` across multiple `expand`
/// calls with distinct `info` values; otherwise prefer `key`.
pub fn extract(hash : Hash, secret~ : BytesView, salt? : BytesView) -> Bytes {
  let salt_view : BytesView = match salt {
    Some(s) => s
    None => b""
  }
  HmacKey::new(hash, salt_view).mac(secret)
}

///|
/// Expand a pseudorandom key `pseudorandom_key` into `key_len` bytes of output
/// keying material bound to optional context `info` (RFC 5869 section 2.3).
///
/// `pseudorandom_key` should be generated by `extract` or already be a
/// uniformly random or pseudorandom cryptographic key of at least `HashLen`
/// bytes (see RFC 5869 section 3.3).
///
/// Raises `HkdfError` if `key_len < 0` or `key_len > 255 * HashLen`
/// (5100 for `Sha1`, 8160 for `Sha256`, 12240 for `Sha384`, 16320 for `Sha512`).
/// A `key_len` of `0` is valid and returns `b""`.
pub fn expand(
  hash : Hash,
  pseudorandom_key~ : BytesView,
  info? : BytesView,
  key_len~ : Int32,
) -> Bytes raise HkdfError {
  validate_key_len(hash, key_len)
  if key_len == 0 {
    return b""
  }
  let info_view : BytesView = match info {
    Some(v) => v
    None => b""
  }
  let digest_len = hash.digest_len()
  let blocks = (key_len + digest_len - 1) / digest_len
  let hmac = HmacKey::new(hash, pseudorandom_key)
  let out = FixedArray::make(key_len, b'\x00')
  let mut prev : BytesView = b""
  let mut written = 0
  for counter in 1..<=blocks {
    let block = hmac.mac_expand_block(prev, info_view, counter.to_byte())
    let remaining = key_len - written
    let copy_len = if remaining < digest_len { remaining } else { digest_len }
    out.blit_from_bytes(written, block, 0, copy_len)
    written += copy_len
    prev = block
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Derive `key_len` bytes of output keying material from `secret`, optional
/// `salt`, and optional context `info` in one shot (RFC 5869 Extract + Expand).
///
/// Raises `HkdfError` if `key_len < 0` or `key_len > 255 * HashLen`.
/// A `key_len` of `0` is valid and returns `b""`.
pub fn key(
  hash : Hash,
  secret~ : BytesView,
  salt? : BytesView,
  info? : BytesView,
  key_len~ : Int32,
) -> Bytes raise HkdfError {
  validate_key_len(hash, key_len)
  if key_len == 0 {
    return b""
  }
  let prk = extract(hash, secret~, salt?)
  expand(hash, pseudorandom_key=prk, info?, key_len~)
}
