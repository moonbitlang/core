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
const IPAD : Byte = b'\x36'

///|
const OPAD : Byte = b'\x5c'

///|
const ONESHOT_COPY_THRESHOLD : Int32 = 1024

///|
fn block_size(hash : @crypto.Hash) -> Int32 {
  match hash {
    Sha1 | Sha256 => 64
    Sha384 | Sha512 => 128
    @crypto.Hash::.. => panic()
  }
}

///|
fn sum_bytes(hash : @crypto.Hash, data : BytesView) -> Bytes {
  match hash {
    Sha1 => @sha1.sum(data)
    Sha256 => @sha256.sum256(data)
    Sha384 => @sha512.sum384(data)
    Sha512 => @sha512.sum512(data)
    @crypto.Hash::.. => panic()
  }
}

///|
priv enum Inner {
  Sha1(@sha1.Sha1)
  Sha256(@sha256.Sha256)
  Sha384(@sha512.Sha384)
  Sha512(@sha512.Sha512)
}

///|
fn Inner::new(hash : @crypto.Hash, ipad : Bytes) -> Inner {
  match hash {
    Sha1 => {
      let h = @sha1.Sha1()
      h.update(ipad)
      Sha1(h)
    }
    Sha256 => {
      let h = @sha256.Sha256()
      h.update(ipad)
      Sha256(h)
    }
    Sha384 => {
      let h = @sha512.Sha384()
      h.update(ipad)
      Sha384(h)
    }
    Sha512 => {
      let h = @sha512.Sha512()
      h.update(ipad)
      Sha512(h)
    }
    @crypto.Hash::.. => panic()
  }
}

///|
fn Inner::hash(self : Inner) -> @crypto.Hash {
  match self {
    Sha1(_) => Sha1
    Sha256(_) => Sha256
    Sha384(_) => Sha384
    Sha512(_) => Sha512
  }
}

///|
fn Inner::update(self : Inner, data : BytesView) -> Unit {
  match self {
    Sha1(h) => h.update(data)
    Sha256(h) => h.update(data)
    Sha384(h) => h.update(data)
    Sha512(h) => h.update(data)
  }
}

///|
fn Inner::update_byte(self : Inner, byte : Byte) -> Unit {
  match self {
    Sha1(h) => h.update_byte(byte)
    Sha256(h) => h.update_byte(byte)
    Sha384(h) => h.update_byte(byte)
    Sha512(h) => h.update_byte(byte)
  }
}

///|
fn Inner::finish(self : Inner) -> Bytes {
  match self {
    Sha1(h) => h.finish()
    Sha256(h) => h.finish()
    Sha384(h) => h.finish()
    Sha512(h) => h.finish()
  }
}

///|
/// Incremental Keyed-Hash Message Authentication Code (HMAC) accumulator
/// (RFC 2104 / FIPS 198-1).
///
/// Because the inner hash consumes one full key pad block before the first
/// message byte, the cumulative message length across all `update` and
/// `update_byte` calls must stay strictly below `2^61 - 64` bytes for `Sha1`
/// and `Sha256`, and strictly below `2^125 - 128` bytes for `Sha384` and
/// `Sha512`.
struct Hmac {
  inner : Inner
  opad : Bytes
}

///|
/// Create a fresh HMAC accumulator for `hash` keyed with `key`.
pub fn Hmac::Hmac(hash : @crypto.Hash, key~ : BytesView) -> Hmac {
  let block_size = block_size(hash)
  let key_view : BytesView = if key.length() > block_size {
    sum_bytes(hash, key)
  } else {
    key
  }
  let key_bytes = key_view.data()
  let key_off = key_view.start_offset()
  let key_len = key_view.length()
  let ipad = FixedArray::make(block_size, IPAD)
  let opad = FixedArray::make(block_size, OPAD)
  for i in 0..<key_len {
    // SAFETY: `i` is in `0..<key_len`, `key_len <= block_size == ipad.length() == opad.length()`,
    // and `key_off + i` is within bounds of `key_bytes` (backing `key_view`).
    let k = key_bytes.unsafe_get(key_off + i)
    ipad.unsafe_set(i, k ^ IPAD)
    opad.unsafe_set(i, k ^ OPAD)
  }
  // SAFETY: `ipad` and `opad` are freshly allocated and never mutated after
  // reinterpretation.
  let inner = Inner::new(hash, ipad.unsafe_reinterpret_as_bytes())
  { inner, opad: opad.unsafe_reinterpret_as_bytes(), }
}

///|
/// Fold `data` into the running HMAC calculation.
pub fn Hmac::update(self : Hmac, data : BytesView) -> Unit {
  self.inner.update(data)
}

///|
/// Fold a single byte into the running HMAC calculation.
pub fn Hmac::update_byte(self : Hmac, byte : Byte) -> Unit {
  self.inner.update_byte(byte)
}

///|
/// Return the authentication tag for all bytes fed so far. Non-destructive:
/// subsequent `update` calls continue the same HMAC.
pub fn Hmac::finish(self : Hmac) -> Bytes {
  let inner_digest = self.inner.finish()
  let block_size = self.opad.length()
  let digest_size = inner_digest.length()
  let outer_buf = FixedArray::make(block_size + digest_size, b'\x00')
  outer_buf.blit_from_bytes(0, self.opad, 0, block_size)
  outer_buf.blit_from_bytes(block_size, inner_digest, 0, digest_size)
  // SAFETY: `outer_buf` is freshly allocated and never mutated after
  // reinterpretation.
  sum_bytes(self.inner.hash(), outer_buf.unsafe_reinterpret_as_bytes())
}

///|
/// Verify that the authentication tag for all bytes fed so far matches `tag`
/// without a content-dependent early exit on equal-length tags.
///
/// Non-destructive: subsequent `update` calls continue the same HMAC.
/// Delegates tag comparison to `equal`.
pub fn Hmac::verify(self : Hmac, tag : BytesView) -> Bool {
  equal(self.finish(), tag)
}

///|
/// Compute the HMAC tag of `data` under `hash` and `key` in one shot.
pub fn sum(hash : @crypto.Hash, key~ : BytesView, data : BytesView) -> Bytes {
  let block_size = block_size(hash)
  let key_view : BytesView = if key.length() > block_size {
    sum_bytes(hash, key)
  } else {
    key
  }
  let key_bytes = key_view.data()
  let key_off = key_view.start_offset()
  let key_len = key_view.length()
  let data_len = data.length()
  let inner_digest = if data_len <= ONESHOT_COPY_THRESHOLD {
    let inner_buf = FixedArray::make(block_size + data_len, IPAD)
    for i in 0..<key_len {
      // SAFETY: `i` is in `0..<key_len`, `key_len <= block_size <= inner_buf.length()`,
      // and `key_off + i` is within bounds of `key_bytes` (backing `key_view`).
      inner_buf.unsafe_set(i, key_bytes.unsafe_get(key_off + i) ^ IPAD)
    }
    if data_len > 0 {
      inner_buf.blit_from_bytes(
        block_size,
        data.data(),
        data.start_offset(),
        data_len,
      )
    }
    // SAFETY: `inner_buf` is freshly allocated and never mutated after
    // reinterpretation.
    sum_bytes(hash, inner_buf.unsafe_reinterpret_as_bytes())
  } else {
    let ipad = FixedArray::make(block_size, IPAD)
    for i in 0..<key_len {
      // SAFETY: `i` is in `0..<key_len`, `key_len <= block_size == ipad.length()`,
      // and `key_off + i` is within bounds of `key_bytes` (backing `key_view`).
      ipad.unsafe_set(i, key_bytes.unsafe_get(key_off + i) ^ IPAD)
    }
    // SAFETY: `ipad` is freshly allocated and never mutated after
    // reinterpretation.
    let inner = Inner::new(hash, ipad.unsafe_reinterpret_as_bytes())
    inner.update(data)
    inner.finish()
  }
  let digest_size = inner_digest.length()
  let outer_buf = FixedArray::make(block_size + digest_size, OPAD)
  for i in 0..<key_len {
    // SAFETY: `i` is in `0..<key_len`, `key_len <= block_size < outer_buf.length()`,
    // and `key_off + i` is within bounds of `key_bytes` (backing `key_view`).
    outer_buf.unsafe_set(i, key_bytes.unsafe_get(key_off + i) ^ OPAD)
  }
  outer_buf.blit_from_bytes(block_size, inner_digest, 0, digest_size)
  // SAFETY: `outer_buf` is freshly allocated and never mutated after
  // reinterpretation.
  sum_bytes(hash, outer_buf.unsafe_reinterpret_as_bytes())
}

///|
/// Verify that the HMAC tag of `data` under `hash` and `key` matches `tag`
/// without a content-dependent early exit on equal-length tags.
///
/// Delegates tag comparison to `equal`.
pub fn verify(
  hash : @crypto.Hash,
  key~ : BytesView,
  data : BytesView,
  tag~ : BytesView,
) -> Bool {
  equal(sum(hash, key~, data), tag)
}

///|
/// Compare two MAC tags for equality without a content-dependent early exit.
///
/// Delegates to `@subtle.constant_time_compare`: if `a` and `b` have different
/// lengths, this function returns `false` immediately; otherwise it scans every
/// byte without secret-dependent branches or secret-indexed memory accesses.
/// Actual execution timing still depends on the target compiler, runtime, and
/// CPU microarchitecture.
pub fn equal(a : BytesView, b : BytesView) -> Bool {
  @subtle.constant_time_compare(a, b) == 1
}
