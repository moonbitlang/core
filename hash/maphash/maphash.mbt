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
/// The internal block size in bytes used by streaming `Hash` instances.
const BLOCK_SIZE : Int32 = 128

///|
const M5 : UInt64 = 0x1d8e4e27c47d124fUL

///|
/// Per-process odd mixing keys (matching Go's runtime wyhash `hashkey`).
/// On targets with host entropy (`native`, `js`, linear `wasm` with host
/// random), these keys are randomized at startup so crafted inputs cannot zero
/// a multiplication operand and cancel the per-table `Seed`. On targets without
/// host entropy (such as `wasm-gc`), `@random` falls back to its fixed default
/// ChaCha8 seed, so keys and seed sequences repeat across separate runs.
let hash_key0 : UInt64 = @random.uint64() | 1UL

///|
let hash_key1 : UInt64 = @random.uint64() | 1UL

///|
let hash_key2 : UInt64 = @random.uint64() | 1UL

///|
let hash_key3 : UInt64 = @random.uint64() | 1UL

///|
/// Exact 64x64 -> 128-bit unsigned multiplication, returning `hi ^ lo`.
#inline
fn mix(a : UInt64, b : UInt64) -> UInt64 {
  let a_lo = a & 0xFFFFFFFFUL
  let a_hi = a >> 32
  let b_lo = b & 0xFFFFFFFFUL
  let b_hi = b >> 32
  let p0 = a_lo * b_lo
  let p1 = a_lo * b_hi
  let p2 = a_hi * b_lo
  let p3 = a_hi * b_hi
  let mid = (p0 >> 32) + (p1 & 0xFFFFFFFFUL) + (p2 & 0xFFFFFFFFUL)
  let hi = p3 + (p1 >> 32) + (p2 >> 32) + (mid >> 32)
  let lo = (p0 & 0xFFFFFFFFUL) | (mid << 32)
  hi ^ lo
}

///|
/// Hash `len` bytes of `data` starting at `offset` with `seed` and explicit
/// mixing keys using wyhash. Caller must ensure `0 <= offset` and
/// `offset + len <= data.length()`.
fn rthash_bytes_with_keys(
  data : Bytes,
  offset : Int32,
  len : Int32,
  seed : UInt64,
  k0 : UInt64,
  k1 : UInt64,
  k2 : UInt64,
  k3 : UInt64,
) -> UInt64 {
  if len == 0 {
    return seed
  }
  let mut p = offset
  let mut i = len
  let mut s = seed ^ k0
  if i > 16 {
    if i > 48 {
      let mut s1 = s
      let mut s2 = s
      while i > 48 {
        s = mix(
          data.unsafe_read_uint64_le(p) ^ k1,
          data.unsafe_read_uint64_le(p + 8) ^ s,
        )
        s1 = mix(
          data.unsafe_read_uint64_le(p + 16) ^ k2,
          data.unsafe_read_uint64_le(p + 24) ^ s1,
        )
        s2 = mix(
          data.unsafe_read_uint64_le(p + 32) ^ k3,
          data.unsafe_read_uint64_le(p + 40) ^ s2,
        )
        p += 48
        i -= 48
      }
      s = s ^ s1 ^ s2
    }
    while i > 16 {
      s = mix(
        data.unsafe_read_uint64_le(p) ^ k1,
        data.unsafe_read_uint64_le(p + 8) ^ s,
      )
      p += 16
      i -= 16
    }
  }
  if i < 4 {
    let a = (data.unsafe_get(p).to_uint64() << 16) |
      (data.unsafe_get(p + (i >> 1)).to_uint64() << 8) |
      data.unsafe_get(p + i - 1).to_uint64()
    mix(M5 ^ len.to_uint64(), mix(a ^ k1, s))
  } else {
    let n = i >> 3 << 2
    let a = (data.unsafe_read_uint32_le(p).to_uint64() << 32) |
      data.unsafe_read_uint32_le(p + n).to_uint64()
    let b = (data.unsafe_read_uint32_le(p + i - 4).to_uint64() << 32) |
      data.unsafe_read_uint32_le(p + i - 4 - n).to_uint64()
    mix(M5 ^ len.to_uint64(), mix(a ^ k1, b ^ s))
  }
}

///|
#inline
fn rthash_bytes(
  data : Bytes,
  offset : Int32,
  len : Int32,
  seed : UInt64,
) -> UInt64 {
  rthash_bytes_with_keys(
    data, offset, len, seed, hash_key0, hash_key1, hash_key2, hash_key3,
  )
}

///|
/// A random seed that selects a specific hash function for `Hash`, `bytes`,
/// and `string`.
///
/// Two hashes with the same `Seed` produce identical outputs for identical
/// inputs; two hashes with different `Seed` values are very likely to produce
/// distinct outputs. Seeds are process-local and opaque.
#derive(Eq)
struct Seed {
  s : UInt64
}

///|
/// Create a new random `Seed`.
///
/// Uses `@random.uint64()`, which draws from a shared ChaCha8 generator seeded
/// with platform entropy when available (and a fixed default seed on targets
/// without host entropy such as `wasm-gc`, where separate runs repeat the same
/// seed sequence while still advancing per call). Because it advances the
/// shared `@random` generator, concurrent calls from multiple threads require
/// external synchronization.
pub fn Seed::Seed() -> Seed {
  for s = @random.uint64() {
    if s != 0UL {
      break { s, }
    }
    continue @random.uint64()
  }
}

///|
/// Compute the seeded 64-bit hash of `data` in one shot.
///
/// Produces the exact same value as creating `Hash(seed~)`, calling
/// `update(data)`, and calling `finish()`.
pub fn bytes(seed : Seed, data : BytesView) -> UInt64 {
  let backing = data.data()
  let mut offset = data.start_offset()
  let mut remaining = data.length()
  let mut state = seed.s
  while remaining > BLOCK_SIZE {
    state = rthash_bytes(backing, offset, BLOCK_SIZE, state)
    offset += BLOCK_SIZE
    remaining -= BLOCK_SIZE
  }
  rthash_bytes(backing, offset, remaining, state)
}

///|
/// Compute the seeded 64-bit hash of the UTF-8 byte sequence of `data` in one
/// shot.
///
/// For any valid Unicode string `s`, `string(seed, s)` equals
/// `bytes(seed, @utf8.encode(s))` as well as streaming `update_string(s)` on a
/// `Hash` with the same `seed`. Unpaired UTF-16 surrogates are encoded as
/// 3-byte WTF-8 sequences without panicking.
pub fn string(seed : Seed, data : StringView) -> UInt64 {
  if data.length() == 0 {
    return seed.s
  }
  let h = Hash(seed~)
  h.update_string(data)
  h.finish()
}

///|
/// Incremental seeded 64-bit hash accumulator.
///
/// The computed hash depends only on the `Seed` and the sequence of bytes fed
/// into the `Hash`, regardless of how inputs are chunked across `update`,
/// `update_byte`, and `update_string` (at Unicode scalar boundaries).
///
/// This hash is non-cryptographic and intended for hash tables and randomized
/// data structures.
struct Hash {
  mut seed : Seed
  mut state : UInt64
  buf : FixedArray[Byte]
  mut n : Int32
}

///|
/// Create a new `Hash`. If `seed` is omitted, a fresh random `Seed` is
/// generated via `Seed()` (which uses the shared `@random` generator and
/// requires external synchronization across threads; passing an explicit
/// `seed~` does not touch shared state).
pub fn Hash::Hash(seed? : Seed) -> Hash {
  let s = match seed {
    Some(s) => s
    None => Seed()
  }
  { seed: s, state: s.s, buf: FixedArray::make(BLOCK_SIZE, b'\x00'), n: 0, }
}

///|
/// Return the `Seed` used by this `Hash`.
pub fn Hash::seed(self : Hash) -> Seed {
  self.seed
}

///|
/// Switch this `Hash` to use `seed` and discard any previously written bytes.
pub fn Hash::set_seed(self : Hash, seed : Seed) -> Unit {
  self.seed = seed
  self.state = seed.s
  self.n = 0
}

///|
/// Discard all bytes written so far while keeping the current `Seed`.
pub fn Hash::reset(self : Hash) -> Unit {
  self.state = self.seed.s
  self.n = 0
}

///|
#inline
fn Hash::flush(self : Hash) -> Unit {
  // SAFETY: the reinterpreted Bytes view is only read synchronously by
  // `rthash_bytes` before `self.buf` is mutated again, and does not escape.
  self.state = rthash_bytes(
    self.buf.unsafe_reinterpret_as_bytes(),
    0,
    BLOCK_SIZE,
    self.state,
  )
  self.n = 0
}

///|
/// Fold a single byte into the running hash.
pub fn Hash::update_byte(self : Hash, byte : Byte) -> Unit {
  if self.n == BLOCK_SIZE {
    self.flush()
  }
  self.buf.unsafe_set(self.n, byte)
  self.n += 1
}

///|
/// Fold `data` into the running hash.
pub fn Hash::update(self : Hash, data : BytesView) -> Unit {
  let mut remaining = data.length()
  if remaining == 0 {
    return
  }
  let backing = data.data()
  let mut offset = data.start_offset()
  // Fill any partially buffered block first.
  if self.n > 0 {
    let space = BLOCK_SIZE - self.n
    if remaining < space {
      self.buf.blit_from_bytes(self.n, backing, offset, remaining)
      self.n += remaining
      return
    }
    if space > 0 {
      self.buf.blit_from_bytes(self.n, backing, offset, space)
      offset += space
      remaining -= space
    }
    self.flush()
    if remaining == 0 {
      return
    }
  }
  // Hash full 128-byte blocks directly from `backing` without copying.
  while remaining > BLOCK_SIZE {
    self.state = rthash_bytes(backing, offset, BLOCK_SIZE, self.state)
    offset += BLOCK_SIZE
    remaining -= BLOCK_SIZE
  }
  // Buffer the remaining tail (1..=BLOCK_SIZE bytes).
  self.buf.blit_from_bytes(0, backing, offset, remaining)
  self.n = remaining
}

///|
/// Fold the UTF-8 byte sequence of `data` into the running hash without
/// allocating an intermediate `Bytes`.
///
/// Each call encodes its `StringView` independently: valid Unicode scalar
/// values produce standard UTF-8 (so chunking across Unicode scalar boundaries
/// is invariant), while unpaired UTF-16 surrogates — including a surrogate pair
/// split across separate calls — are encoded as 3-byte WTF-8 sequences.
pub fn Hash::update_string(self : Hash, data : StringView) -> Unit {
  let len = data.length()
  if len == 0 {
    return
  }
  let src = data.data()
  let start = data.start_offset()
  let end = start + len
  let mut i = start
  while i < end {
    let unit = src.unsafe_get(i)
    let code = unit.to_int()
    if code < 0x80 {
      if self.n == BLOCK_SIZE {
        self.flush()
      }
      self.buf.unsafe_set(self.n, code.to_byte())
      self.n += 1
      i += 1
    } else if code < 0x800 {
      let b0 = (0xC0 | (code >> 6)).to_byte()
      let b1 = (0x80 | (code & 0x3F)).to_byte()
      if self.n + 2 <= BLOCK_SIZE {
        self.buf.unsafe_set(self.n, b0)
        self.buf.unsafe_set(self.n + 1, b1)
        self.n += 2
      } else {
        self.update_byte(b0)
        self.update_byte(b1)
      }
      i += 1
    } else if unit.is_leading_surrogate() &&
      i + 1 < end &&
      src.unsafe_get(i + 1).is_trailing_surrogate() {
      let scalar = ((code - 0xD800) << 10) +
        (src.unsafe_get(i + 1).to_int() - 0xDC00) +
        0x10000
      let b0 = (0xF0 | (scalar >> 18)).to_byte()
      let b1 = (0x80 | ((scalar >> 12) & 0x3F)).to_byte()
      let b2 = (0x80 | ((scalar >> 6) & 0x3F)).to_byte()
      let b3 = (0x80 | (scalar & 0x3F)).to_byte()
      if self.n + 4 <= BLOCK_SIZE {
        self.buf.unsafe_set(self.n, b0)
        self.buf.unsafe_set(self.n + 1, b1)
        self.buf.unsafe_set(self.n + 2, b2)
        self.buf.unsafe_set(self.n + 3, b3)
        self.n += 4
      } else {
        self.update_byte(b0)
        self.update_byte(b1)
        self.update_byte(b2)
        self.update_byte(b3)
      }
      i += 2
    } else {
      let b0 = (0xE0 | (code >> 12)).to_byte()
      let b1 = (0x80 | ((code >> 6) & 0x3F)).to_byte()
      let b2 = (0x80 | (code & 0x3F)).to_byte()
      if self.n + 3 <= BLOCK_SIZE {
        self.buf.unsafe_set(self.n, b0)
        self.buf.unsafe_set(self.n + 1, b1)
        self.buf.unsafe_set(self.n + 2, b2)
        self.n += 3
      } else {
        self.update_byte(b0)
        self.update_byte(b1)
        self.update_byte(b2)
      }
      i += 1
    }
  }
}

///|
/// Return the 64-bit hash of everything fed so far. Non-destructive: more
/// updates may follow.
pub fn Hash::finish(self : Hash) -> UInt64 {
  // SAFETY: the reinterpreted Bytes view is only read synchronously by
  // `rthash_bytes` and does not escape.
  rthash_bytes(self.buf.unsafe_reinterpret_as_bytes(), 0, self.n, self.state)
}
