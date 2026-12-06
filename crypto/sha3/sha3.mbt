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
const STATE_LANES : Int32 = 25

///|
const RATE_224 : Int32 = 144

///|
const RATE_256 : Int32 = 136

///|
const RATE_384 : Int32 = 104

///|
const RATE_512 : Int32 = 72

///|
const RATE_SHAKE128 : Int32 = 168

///|
const RATE_SHAKE256 : Int32 = 136

///|
const SIZE_224 : Int32 = 28

///|
const SIZE_256 : Int32 = 32

///|
const SIZE_384 : Int32 = 48

///|
const SIZE_512 : Int32 = 64

///|
/// Domain separation bits merged with the first `1` bit of `pad10*1`:
/// - SHA-3 appends `01` (LSB-first) + `1` -> `0b00000110` (`0x06`).
/// - SHAKE appends `1111` (LSB-first) + `1` -> `0b00011111` (`0x1f`).
const DSBYTE_SHA3 : Byte = b'\x06'

///|
const DSBYTE_SHAKE : Byte = b'\x1f'

///|
/// Keccak-f[1600] iota round constants (FIPS 202 section 3.2.5).
let rc : ReadOnlyArray[UInt64] = [
  0x0000000000000001UL, 0x0000000000008082UL, 0x800000000000808aUL, 0x8000000080008000UL,
  0x000000000000808bUL, 0x0000000080000001UL, 0x8000000080008081UL, 0x8000000000008009UL,
  0x000000000000008aUL, 0x0000000000000088UL, 0x0000000080008009UL, 0x000000008000000aUL,
  0x000000008000808bUL, 0x800000000000008bUL, 0x8000000000008089UL, 0x8000000000008003UL,
  0x8000000000008002UL, 0x8000000000000080UL, 0x000000000000800aUL, 0x800000008000000aUL,
  0x8000000080008081UL, 0x8000000000008080UL, 0x0000000080000001UL, 0x8000000080008008UL,
]

///|
/// Rotate `x` left by `n` bits (`1 <= n <= 63`).
#inline
fn rotl64(x : UInt64, n : Int32) -> UInt64 {
  (x << n) | (x >> (64 - n))
}

///|
/// Read a little-endian 64-bit word from `bytes` at `offset`.
/// On the native C backend, byte literals only guarantee 4-byte alignment while
/// the runtime fast path of `Bytes::unsafe_read_uint64_le` uses a `uint64_t *`
/// dereference (falling back to `memcpy` only when `SUPPORTS_UNALIGNED_ACCESS`
/// is 0), so read bytewise to avoid C alignment UB for both literals and
/// unaligned views.
#cfg(target="native")
#inline
fn read_u64_le(bytes : Bytes, offset : Int32) -> UInt64 {
  // SAFETY: callers prove `0 <= offset && offset + 8 <= bytes.length()`.
  bytes.unsafe_get(offset).to_uint64() |
  (bytes.unsafe_get(offset + 1).to_uint64() << 8) |
  (bytes.unsafe_get(offset + 2).to_uint64() << 16) |
  (bytes.unsafe_get(offset + 3).to_uint64() << 24) |
  (bytes.unsafe_get(offset + 4).to_uint64() << 32) |
  (bytes.unsafe_get(offset + 5).to_uint64() << 40) |
  (bytes.unsafe_get(offset + 6).to_uint64() << 48) |
  (bytes.unsafe_get(offset + 7).to_uint64() << 56)
}

///|
/// Read a little-endian 64-bit word from `bytes` at `offset`.
/// On non-native targets, `Bytes::unsafe_read_uint64_le` is safe at any byte
/// offset (`i64.load align=1` on linear Wasm, `DataView.getBigUint64` on JS,
/// and bytewise loads on Wasm-GC).
#cfg(not(target="native"))
#inline
fn read_u64_le(bytes : Bytes, offset : Int32) -> UInt64 {
  // SAFETY: callers prove `0 <= offset && offset + 8 <= bytes.length()`.
  bytes.unsafe_read_uint64_le(offset)
}

///|
/// Apply the 24-round Keccak-f[1600] permutation in place on `state`.
fn keccak_f1600(state : FixedArray[UInt64]) -> Unit {
  // SAFETY: `state` always has length `STATE_LANES` (25).
  let mut a0 = state.unsafe_get(0)
  let mut a1 = state.unsafe_get(1)
  let mut a2 = state.unsafe_get(2)
  let mut a3 = state.unsafe_get(3)
  let mut a4 = state.unsafe_get(4)
  let mut a5 = state.unsafe_get(5)
  let mut a6 = state.unsafe_get(6)
  let mut a7 = state.unsafe_get(7)
  let mut a8 = state.unsafe_get(8)
  let mut a9 = state.unsafe_get(9)
  let mut a10 = state.unsafe_get(10)
  let mut a11 = state.unsafe_get(11)
  let mut a12 = state.unsafe_get(12)
  let mut a13 = state.unsafe_get(13)
  let mut a14 = state.unsafe_get(14)
  let mut a15 = state.unsafe_get(15)
  let mut a16 = state.unsafe_get(16)
  let mut a17 = state.unsafe_get(17)
  let mut a18 = state.unsafe_get(18)
  let mut a19 = state.unsafe_get(19)
  let mut a20 = state.unsafe_get(20)
  let mut a21 = state.unsafe_get(21)
  let mut a22 = state.unsafe_get(22)
  let mut a23 = state.unsafe_get(23)
  let mut a24 = state.unsafe_get(24)

  for round in 0..<24 {
    // Theta
    let c0 = a0 ^ a5 ^ a10 ^ a15 ^ a20
    let c1 = a1 ^ a6 ^ a11 ^ a16 ^ a21
    let c2 = a2 ^ a7 ^ a12 ^ a17 ^ a22
    let c3 = a3 ^ a8 ^ a13 ^ a18 ^ a23
    let c4 = a4 ^ a9 ^ a14 ^ a19 ^ a24

    let d0 = c4 ^ rotl64(c1, 1)
    let d1 = c0 ^ rotl64(c2, 1)
    let d2 = c1 ^ rotl64(c3, 1)
    let d3 = c2 ^ rotl64(c4, 1)
    let d4 = c3 ^ rotl64(c0, 1)

    // Rho and Pi
    let b0 = a0 ^ d0
    let b10 = rotl64(a1 ^ d1, 1)
    let b20 = rotl64(a2 ^ d2, 62)
    let b5 = rotl64(a3 ^ d3, 28)
    let b15 = rotl64(a4 ^ d4, 27)

    let b16 = rotl64(a5 ^ d0, 36)
    let b1 = rotl64(a6 ^ d1, 44)
    let b11 = rotl64(a7 ^ d2, 6)
    let b21 = rotl64(a8 ^ d3, 55)
    let b6 = rotl64(a9 ^ d4, 20)

    let b7 = rotl64(a10 ^ d0, 3)
    let b17 = rotl64(a11 ^ d1, 10)
    let b2 = rotl64(a12 ^ d2, 43)
    let b12 = rotl64(a13 ^ d3, 25)
    let b22 = rotl64(a14 ^ d4, 39)

    let b23 = rotl64(a15 ^ d0, 41)
    let b8 = rotl64(a16 ^ d1, 45)
    let b18 = rotl64(a17 ^ d2, 15)
    let b3 = rotl64(a18 ^ d3, 21)
    let b13 = rotl64(a19 ^ d4, 8)

    let b14 = rotl64(a20 ^ d0, 18)
    let b24 = rotl64(a21 ^ d1, 2)
    let b9 = rotl64(a22 ^ d2, 61)
    let b19 = rotl64(a23 ^ d3, 56)
    let b4 = rotl64(a24 ^ d4, 14)

    // Chi and Iota
    // SAFETY: `round` is in `0..<24`, matching `rc.length()`.
    a0 = b0 ^ (b1.lnot() & b2) ^ rc.unsafe_get(round)
    a1 = b1 ^ (b2.lnot() & b3)
    a2 = b2 ^ (b3.lnot() & b4)
    a3 = b3 ^ (b4.lnot() & b0)
    a4 = b4 ^ (b0.lnot() & b1)

    a5 = b5 ^ (b6.lnot() & b7)
    a6 = b6 ^ (b7.lnot() & b8)
    a7 = b7 ^ (b8.lnot() & b9)
    a8 = b8 ^ (b9.lnot() & b5)
    a9 = b9 ^ (b5.lnot() & b6)

    a10 = b10 ^ (b11.lnot() & b12)
    a11 = b11 ^ (b12.lnot() & b13)
    a12 = b12 ^ (b13.lnot() & b14)
    a13 = b13 ^ (b14.lnot() & b10)
    a14 = b14 ^ (b10.lnot() & b11)

    a15 = b15 ^ (b16.lnot() & b17)
    a16 = b16 ^ (b17.lnot() & b18)
    a17 = b17 ^ (b18.lnot() & b19)
    a18 = b18 ^ (b19.lnot() & b15)
    a19 = b19 ^ (b15.lnot() & b16)

    a20 = b20 ^ (b21.lnot() & b22)
    a21 = b21 ^ (b22.lnot() & b23)
    a22 = b22 ^ (b23.lnot() & b24)
    a23 = b23 ^ (b24.lnot() & b20)
    a24 = b24 ^ (b20.lnot() & b21)
  }

  // SAFETY: `state` always has length `STATE_LANES` (25).
  state.unsafe_set(0, a0)
  state.unsafe_set(1, a1)
  state.unsafe_set(2, a2)
  state.unsafe_set(3, a3)
  state.unsafe_set(4, a4)
  state.unsafe_set(5, a5)
  state.unsafe_set(6, a6)
  state.unsafe_set(7, a7)
  state.unsafe_set(8, a8)
  state.unsafe_set(9, a9)
  state.unsafe_set(10, a10)
  state.unsafe_set(11, a11)
  state.unsafe_set(12, a12)
  state.unsafe_set(13, a13)
  state.unsafe_set(14, a14)
  state.unsafe_set(15, a15)
  state.unsafe_set(16, a16)
  state.unsafe_set(17, a17)
  state.unsafe_set(18, a18)
  state.unsafe_set(19, a19)
  state.unsafe_set(20, a20)
  state.unsafe_set(21, a21)
  state.unsafe_set(22, a22)
  state.unsafe_set(23, a23)
  state.unsafe_set(24, a24)
}

///|
priv struct Sponge {
  state : FixedArray[UInt64]
  rate : Int32
  dsbyte : Byte
  mut pos : Int32
  mut squeezing : Bool
}

///|
fn Sponge::new(rate : Int32, dsbyte : Byte) -> Sponge {
  {
    state: FixedArray::make(STATE_LANES, 0UL),
    rate,
    dsbyte,
    pos: 0,
    squeezing: false,
  }
}

///|
fn Sponge::absorb_byte(self : Sponge, byte : Byte) -> Unit {
  let lane = self.pos >> 3
  let shift = (self.pos & 7) << 3
  // SAFETY: while absorbing, `0 <= self.pos < self.rate <= 168`, so `lane < 21 < 25`.
  self.state.unsafe_set(
    lane,
    self.state.unsafe_get(lane) ^ (byte.to_uint64() << shift),
  )
  let next_pos = self.pos + 1
  if next_pos == self.rate {
    keccak_f1600(self.state)
    self.pos = 0
  } else {
    self.pos = next_pos
  }
}

///|
fn Sponge::absorb(self : Sponge, data : BytesView) -> Unit {
  let bytes = data.data()
  let mut off = data.start_offset()
  let end = off + data.length()
  if off == end {
    return
  }
  let state = self.state
  let rate = self.rate

  // Finish any partially-filled rate block first.
  if self.pos > 0 {
    let mut pos = self.pos
    // Align `pos` to an 8-byte lane boundary.
    while pos < rate && (pos & 7) != 0 && off < end {
      let lane = pos >> 3
      let shift = (pos & 7) << 3
      // SAFETY: `pos < rate <= 168` gives `lane < 21 < 25`; `off < end <= bytes.length()`.
      state.unsafe_set(
        lane,
        state.unsafe_get(lane) ^ (bytes.unsafe_get(off).to_uint64() << shift),
      )
      pos += 1
      off += 1
    }
    // Absorb whole 8-byte lanes into the remainder of this block.
    // Because `rate` is a multiple of 8 and `(pos & 7) == 0`, `pos < rate`
    // implies `pos + 8 <= rate`.
    while pos < rate && end - off >= 8 {
      let lane = pos >> 3
      // SAFETY: `pos + 8 <= rate <= 168` gives `lane < 21 < 25`,
      // and `off + 8 <= end <= bytes.length()`.
      state.unsafe_set(lane, state.unsafe_get(lane) ^ read_u64_le(bytes, off))
      pos += 8
      off += 8
    }
    // Absorb remaining tail bytes up to `rate` or `end`.
    while pos < rate && off < end {
      let lane = pos >> 3
      let shift = (pos & 7) << 3
      // SAFETY: `pos < rate <= 168` and `off < end <= bytes.length()`.
      state.unsafe_set(
        lane,
        state.unsafe_get(lane) ^ (bytes.unsafe_get(off).to_uint64() << shift),
      )
      pos += 1
      off += 1
    }
    if pos == rate {
      keccak_f1600(state)
      self.pos = 0
    } else {
      self.pos = pos
      return
    }
  }

  // Absorb full rate-sized blocks directly when `self.pos == 0`.
  let rate_lanes = rate >> 3
  while end - off >= rate {
    for j in 0..<rate_lanes {
      // SAFETY: `j < rate_lanes <= 21 < 25` and
      // `off + (j << 3) + 8 <= off + rate <= end <= bytes.length()`.
      state.unsafe_set(
        j,
        state.unsafe_get(j) ^ read_u64_le(bytes, off + (j << 3)),
      )
    }
    keccak_f1600(state)
    off += rate
  }

  // Absorb the final partial block (`end - off < rate`).
  // Invariant: `pos + (end - off) == original_tail_len < rate`.
  let mut pos = 0
  while end - off >= 8 {
    let lane = pos >> 3
    // SAFETY: `pos + (end - off) < rate <= 168` and `end - off >= 8`,
    // so `pos + 8 < rate` (giving `lane < 21 < 25`) and `off + 8 <= end <= bytes.length()`.
    state.unsafe_set(lane, state.unsafe_get(lane) ^ read_u64_le(bytes, off))
    pos += 8
    off += 8
  }
  while off < end {
    let lane = pos >> 3
    let shift = (pos & 7) << 3
    // SAFETY: `pos < rate <= 168` and `off < end <= bytes.length()`.
    state.unsafe_set(
      lane,
      state.unsafe_get(lane) ^ (bytes.unsafe_get(off).to_uint64() << shift),
    )
    pos += 1
    off += 1
  }
  self.pos = pos
}

///|
/// Apply domain separation + `pad10*1` padding and permute `state` in place.
/// Handles the single-byte padding case (`pos == rate - 1`) without branching
/// because XORing `dsbyte` then `0x80` into the same byte yields `dsbyte | 0x80`.
fn pad_and_permute_state(
  state : FixedArray[UInt64],
  pos : Int32,
  rate : Int32,
  dsbyte : Byte,
) -> Unit {
  let ds_lane = pos >> 3
  let ds_shift = (pos & 7) << 3
  let last_lane = (rate >> 3) - 1
  // SAFETY: `0 <= pos < rate <= 168` and `rate` is a positive multiple of 8,
  // so both `ds_lane` and `last_lane` are in `0..<21 < 25`.
  state.unsafe_set(
    ds_lane,
    state.unsafe_get(ds_lane) ^ (dsbyte.to_uint64() << ds_shift),
  )
  state.unsafe_set(last_lane, state.unsafe_get(last_lane) ^ (0x80UL << 56))
  keccak_f1600(state)
}

///|
fn Sponge::pad_and_permute(self : Sponge) -> Unit {
  pad_and_permute_state(self.state, self.pos, self.rate, self.dsbyte)
  self.pos = 0
  self.squeezing = true
}

///|
/// Extract `output_len` bytes from the start of a freshly-permuted `state`.
/// Callers must pass one of the four SHA-3 digest sizes (`28`, `32`, `48`, or
/// `64` bytes), all of which are `<= 64 < 72 <= rate`.
fn extract_fixed_digest(
  state : FixedArray[UInt64],
  output_len : Int32,
) -> Bytes {
  let out = FixedArray::make(output_len, b'\x00')
  let mut written = 0
  let mut lane = 0
  while output_len - written >= 8 {
    // SAFETY: `out` is a freshly allocated `FixedArray[Byte]` (8-byte-aligned
    // payload after the 8-byte native header), `written` is a multiple of 8,
    // `written + 8 <= output_len == out.length()`, and `lane < 8 < 25`.
    out.unsafe_write_uint64_le(written, state.unsafe_get(lane))
    written += 8
    lane += 1
  }
  if written < output_len {
    // SAFETY: `lane < 8 < 25` (`output_len <= 64`).
    let word = state.unsafe_get(lane)
    let mut shift = 0
    while written < output_len {
      // SAFETY: `written < output_len == out.length()`.
      out.unsafe_set(written, (word >> shift).to_byte())
      written += 1
      shift += 8
    }
  }
  // SAFETY: `out` is freshly allocated and never mutated after conversion.
  out.unsafe_reinterpret_as_bytes()
}

///|
fn Sponge::finish_copy(self : Sponge, output_len : Int32) -> Bytes {
  let state = self.state.copy()
  pad_and_permute_state(state, self.pos, self.rate, self.dsbyte)
  extract_fixed_digest(state, output_len)
}

///|
fn Sponge::squeeze(self : Sponge, len : Int32) -> Bytes {
  if len < 0 {
    abort("sha3: negative output length")
  }
  if !self.squeezing {
    self.pad_and_permute()
  }
  if len == 0 {
    return b""
  }
  let out = FixedArray::make(len, b'\x00')
  let state = self.state
  let rate = self.rate
  let mut written = 0
  let mut pos = self.pos
  while written < len {
    if pos == rate {
      keccak_f1600(state)
      pos = 0
    }
    let avail = rate - pos
    let rem = len - written
    let take = if rem < avail { rem } else { avail }
    let chunk_end = written + take
    if (pos & 7) == 0 && (written & 7) == 0 {
      while chunk_end - written >= 8 {
        // SAFETY: `out` is a freshly allocated `FixedArray[Byte]` (8-byte-aligned
        // payload after the 8-byte native header), `(written & 7) == 0`,
        // `written + 8 <= chunk_end <= len == out.length()`, and `pos < rate <= 168`
        // gives `pos >> 3 < 21 < 25`.
        out.unsafe_write_uint64_le(written, state.unsafe_get(pos >> 3))
        written += 8
        pos += 8
      }
    }
    while written < chunk_end {
      let lane = pos >> 3
      let shift = (pos & 7) << 3
      // SAFETY: `pos < rate <= 168` gives `lane < 21 < 25`,
      // and `written < chunk_end <= len == out.length()`.
      out.unsafe_set(written, (state.unsafe_get(lane) >> shift).to_byte())
      written += 1
      pos += 1
    }
  }
  self.pos = pos
  // SAFETY: `out` is freshly allocated and never mutated after conversion.
  out.unsafe_reinterpret_as_bytes()
}

///|
fn sum_sha3(data : BytesView, rate : Int32, output_len : Int32) -> Bytes {
  let sponge = Sponge::new(rate, DSBYTE_SHA3)
  sponge.absorb(data)
  sponge.pad_and_permute()
  extract_fixed_digest(sponge.state, output_len)
}

///|
fn sum_shake(data : BytesView, rate : Int32, len : Int32) -> Bytes {
  if len < 0 {
    abort("sha3: negative output length")
  }
  let sponge = Sponge::new(rate, DSBYTE_SHAKE)
  sponge.absorb(data)
  sponge.squeeze(len)
}

///|
/// Compute the SHA3-224 digest of `data` in one shot, returning 28 bytes.
pub fn sum224(data : BytesView) -> Bytes {
  sum_sha3(data, RATE_224, SIZE_224)
}

///|
/// Compute the SHA3-256 digest of `data` in one shot, returning 32 bytes.
pub fn sum256(data : BytesView) -> Bytes {
  sum_sha3(data, RATE_256, SIZE_256)
}

///|
/// Compute the SHA3-384 digest of `data` in one shot, returning 48 bytes.
pub fn sum384(data : BytesView) -> Bytes {
  sum_sha3(data, RATE_384, SIZE_384)
}

///|
/// Compute the SHA3-512 digest of `data` in one shot, returning 64 bytes.
pub fn sum512(data : BytesView) -> Bytes {
  sum_sha3(data, RATE_512, SIZE_512)
}

///|
/// Apply the SHAKE128 extendable-output function to `data` and return `len`
/// bytes of output. Aborts if `len < 0`.
pub fn shake128(data : BytesView, len~ : Int32) -> Bytes {
  sum_shake(data, RATE_SHAKE128, len)
}

///|
/// Apply the SHAKE256 extendable-output function to `data` and return `len`
/// bytes of output. Aborts if `len < 0`.
pub fn shake256(data : BytesView, len~ : Int32) -> Bytes {
  sum_shake(data, RATE_SHAKE256, len)
}

///|
/// Incremental SHA3-224 cryptographic hash accumulator (FIPS 202, 28-byte digest).
struct Sha3_224 {
  sponge : Sponge
}

///|
/// Create a fresh SHA3-224 hash accumulator (28-byte digest).
pub fn Sha3_224::Sha3_224() -> Sha3_224 {
  { sponge: Sponge::new(RATE_224, DSBYTE_SHA3), }
}

///|
/// Absorb `data` into the running SHA3-224 hash.
pub fn Sha3_224::update(self : Sha3_224, data : BytesView) -> Unit {
  self.sponge.absorb(data)
}

///|
/// Absorb a single byte into the running SHA3-224 hash.
pub fn Sha3_224::update_byte(self : Sha3_224, byte : Byte) -> Unit {
  self.sponge.absorb_byte(byte)
}

///|
/// Return the 28-byte SHA3-224 digest of all bytes absorbed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha3_224::finish(self : Sha3_224) -> Bytes {
  self.sponge.finish_copy(SIZE_224)
}

///|
/// Incremental SHA3-256 cryptographic hash accumulator (FIPS 202, 32-byte digest).
struct Sha3_256 {
  sponge : Sponge
}

///|
/// Create a fresh SHA3-256 hash accumulator (32-byte digest).
pub fn Sha3_256::Sha3_256() -> Sha3_256 {
  { sponge: Sponge::new(RATE_256, DSBYTE_SHA3), }
}

///|
/// Absorb `data` into the running SHA3-256 hash.
pub fn Sha3_256::update(self : Sha3_256, data : BytesView) -> Unit {
  self.sponge.absorb(data)
}

///|
/// Absorb a single byte into the running SHA3-256 hash.
pub fn Sha3_256::update_byte(self : Sha3_256, byte : Byte) -> Unit {
  self.sponge.absorb_byte(byte)
}

///|
/// Return the 32-byte SHA3-256 digest of all bytes absorbed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha3_256::finish(self : Sha3_256) -> Bytes {
  self.sponge.finish_copy(SIZE_256)
}

///|
/// Incremental SHA3-384 cryptographic hash accumulator (FIPS 202, 48-byte digest).
struct Sha3_384 {
  sponge : Sponge
}

///|
/// Create a fresh SHA3-384 hash accumulator (48-byte digest).
pub fn Sha3_384::Sha3_384() -> Sha3_384 {
  { sponge: Sponge::new(RATE_384, DSBYTE_SHA3), }
}

///|
/// Absorb `data` into the running SHA3-384 hash.
pub fn Sha3_384::update(self : Sha3_384, data : BytesView) -> Unit {
  self.sponge.absorb(data)
}

///|
/// Absorb a single byte into the running SHA3-384 hash.
pub fn Sha3_384::update_byte(self : Sha3_384, byte : Byte) -> Unit {
  self.sponge.absorb_byte(byte)
}

///|
/// Return the 48-byte SHA3-384 digest of all bytes absorbed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha3_384::finish(self : Sha3_384) -> Bytes {
  self.sponge.finish_copy(SIZE_384)
}

///|
/// Incremental SHA3-512 cryptographic hash accumulator (FIPS 202, 64-byte digest).
struct Sha3_512 {
  sponge : Sponge
}

///|
/// Create a fresh SHA3-512 hash accumulator (64-byte digest).
pub fn Sha3_512::Sha3_512() -> Sha3_512 {
  { sponge: Sponge::new(RATE_512, DSBYTE_SHA3), }
}

///|
/// Absorb `data` into the running SHA3-512 hash.
pub fn Sha3_512::update(self : Sha3_512, data : BytesView) -> Unit {
  self.sponge.absorb(data)
}

///|
/// Absorb a single byte into the running SHA3-512 hash.
pub fn Sha3_512::update_byte(self : Sha3_512, byte : Byte) -> Unit {
  self.sponge.absorb_byte(byte)
}

///|
/// Return the 64-byte SHA3-512 digest of all bytes absorbed so far.
/// Non-destructive: subsequent `update` calls continue the same hash.
pub fn Sha3_512::finish(self : Sha3_512) -> Bytes {
  self.sponge.finish_copy(SIZE_512)
}

///|
fn Sponge::absorb_xof(self : Sponge, data : BytesView) -> Unit {
  if self.squeezing {
    abort("sha3: update after read")
  }
  self.absorb(data)
}

///|
fn Sponge::absorb_byte_xof(self : Sponge, byte : Byte) -> Unit {
  if self.squeezing {
    abort("sha3: update after read")
  }
  self.absorb_byte(byte)
}

///|
/// Incremental SHAKE128 extendable-output function (XOF) accumulator (FIPS 202).
///
/// Absorb input bytes with `update` and `update_byte`, then squeeze arbitrary
/// output lengths with one or more `read` calls. Calling `update` or
/// `update_byte` after the first `read` (including `read(0)`) aborts.
struct Shake128 {
  sponge : Sponge
}

///|
/// Create a fresh SHAKE128 extendable-output function accumulator.
pub fn Shake128::Shake128() -> Shake128 {
  { sponge: Sponge::new(RATE_SHAKE128, DSBYTE_SHAKE), }
}

///|
/// Absorb `data` into the SHAKE128 sponge.
/// Aborts after the first `read`, including `read(0)`.
pub fn Shake128::update(self : Shake128, data : BytesView) -> Unit {
  self.sponge.absorb_xof(data)
}

///|
/// Absorb a single byte into the SHAKE128 sponge.
/// Aborts after the first `read`, including `read(0)`.
pub fn Shake128::update_byte(self : Shake128, byte : Byte) -> Unit {
  self.sponge.absorb_byte_xof(byte)
}

///|
/// Squeeze `len` bytes of output from the SHAKE128 sponge.
/// The first `read` call (including `len == 0`) finalizes absorption and
/// switches the sponge to squeezing mode. Aborts if `len < 0`.
pub fn Shake128::read(self : Shake128, len : Int32) -> Bytes {
  self.sponge.squeeze(len)
}

///|
/// Incremental SHAKE256 extendable-output function (XOF) accumulator (FIPS 202).
///
/// Absorb input bytes with `update` and `update_byte`, then squeeze arbitrary
/// output lengths with one or more `read` calls. Calling `update` or
/// `update_byte` after the first `read` (including `read(0)`) aborts.
struct Shake256 {
  sponge : Sponge
}

///|
/// Create a fresh SHAKE256 extendable-output function accumulator.
pub fn Shake256::Shake256() -> Shake256 {
  { sponge: Sponge::new(RATE_SHAKE256, DSBYTE_SHAKE), }
}

///|
/// Absorb `data` into the SHAKE256 sponge.
/// Aborts after the first `read`, including `read(0)`.
pub fn Shake256::update(self : Shake256, data : BytesView) -> Unit {
  self.sponge.absorb_xof(data)
}

///|
/// Absorb a single byte into the SHAKE256 sponge.
/// Aborts after the first `read`, including `read(0)`.
pub fn Shake256::update_byte(self : Shake256, byte : Byte) -> Unit {
  self.sponge.absorb_byte_xof(byte)
}

///|
/// Squeeze `len` bytes of output from the SHAKE256 sponge.
/// The first `read` call (including `len == 0`) finalizes absorption and
/// switches the sponge to squeezing mode. Aborts if `len < 0`.
pub fn Shake256::read(self : Shake256, len : Int32) -> Bytes {
  self.sponge.squeeze(len)
}
