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
/// Incremental CRC-32 accumulator. Feed bytes with `update` across as many
/// calls as you like, then read the result with `finish`; this is what a
/// streaming gzip/ZIP container uses so it never has to hold the whole input.
struct Crc32 {
  mut state : UInt32 // running CRC, before the final one's-complement
}

///|
/// Create a fresh CRC-32 accumulator.
pub fn Crc32::Crc32() -> Crc32 {
  { state: 0xFFFFFFFF, }
}

///|
/// The CRC-32 of everything fed so far. Non-destructive: more `update`s may
/// follow.
pub fn Crc32::finish(self : Crc32) -> UInt32 {
  self.state ^ 0xFFFFFFFF
}

///|
/// Compute the CRC-32 checksum of `data` in one shot.
pub fn checksum(data : BytesView) -> UInt32 {
  let d = Crc32()
  d.update(data)
  d.finish()
}

// ============================================================================
// Native / LLVM backends: precomputed ReadOnlyArray slice tables
// (`crc32_s0..crc32_s15`, `crc32_shift256_0..3`) requiring no runtime table
// construction or heap allocation, accessed with `unsafe_get` (every byte
// index is in `0..255` and every table has 256 entries).
// ============================================================================

///|
#cfg(target="native")
#inline
fn crc32_native_shift_256(crc : UInt32) -> UInt32 {
  crc32_shift256_0.unsafe_get((crc & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_1.unsafe_get(((crc >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_2.unsafe_get(((crc >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_3.unsafe_get((crc >> 24).reinterpret_as_int())
}

///|
#cfg(target="native")
#inline
fn crc32_native_shift_1024(crc : UInt32) -> UInt32 {
  crc32_native_shift_256(
    crc32_native_shift_256(crc32_native_shift_256(crc32_native_shift_256(crc))),
  )
}

///|
#cfg(target="native")
#inline
fn crc32_native_slice8_step(
  crc : UInt32,
  bytes : Bytes,
  offset : Int32,
) -> UInt32 {
  let q = bytes.unsafe_read_uint64_le(offset) ^ crc.to_uint64()
  let w0 = q.to_uint()
  let w1 = (q >> 32).to_uint()
  crc32_s7.unsafe_get((w0 & 0xFFU).reinterpret_as_int()) ^
  crc32_s6.unsafe_get(((w0 >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_s5.unsafe_get(((w0 >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_s4.unsafe_get((w0 >> 24).reinterpret_as_int()) ^
  crc32_s3.unsafe_get((w1 & 0xFFU).reinterpret_as_int()) ^
  crc32_s2.unsafe_get(((w1 >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_s1.unsafe_get(((w1 >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_s0.unsafe_get((w1 >> 24).reinterpret_as_int())
}

///|
/// Slicing-by-16 kernel for medium inputs (`16..1023` bytes) on native/LLVM.
#cfg(target="native")
fn crc32_native_blocks16(
  initial : UInt32,
  bytes : Bytes,
  start : Int32,
  len : Int32,
) -> UInt32 {
  let mut crc = initial
  let mut position = 0
  while len - position >= 16 {
    // SAFETY: the loop proves sixteen bytes remain inside the view.
    let offset = start + position
    let q0 = bytes.unsafe_read_uint64_le(offset) ^ crc.to_uint64()
    let q1 = bytes.unsafe_read_uint64_le(offset + 8)
    let w0 = q0.to_uint()
    let w1 = (q0 >> 32).to_uint()
    let w2 = q1.to_uint()
    let w3 = (q1 >> 32).to_uint()
    crc = crc32_s15.unsafe_get((w0 & 0xFFU).reinterpret_as_int()) ^
      crc32_s14.unsafe_get(((w0 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_s13.unsafe_get(((w0 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_s12.unsafe_get((w0 >> 24).reinterpret_as_int()) ^
      crc32_s11.unsafe_get((w1 & 0xFFU).reinterpret_as_int()) ^
      crc32_s10.unsafe_get(((w1 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_s9.unsafe_get(((w1 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_s8.unsafe_get((w1 >> 24).reinterpret_as_int()) ^
      crc32_s7.unsafe_get((w2 & 0xFFU).reinterpret_as_int()) ^
      crc32_s6.unsafe_get(((w2 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_s5.unsafe_get(((w2 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_s4.unsafe_get((w2 >> 24).reinterpret_as_int()) ^
      crc32_s3.unsafe_get((w3 & 0xFFU).reinterpret_as_int()) ^
      crc32_s2.unsafe_get(((w3 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_s1.unsafe_get(((w3 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_s0.unsafe_get((w3 >> 24).reinterpret_as_int())
    position += 16
  }
  crc
}

///|
/// Process all complete 1024-byte blocks on native/LLVM across four
/// independent CRC-32 streams (slicing-by-8). Always consumes `len & -1024`
/// bytes.
#cfg(target="native")
fn crc32_native_blocks_striped(
  initial : UInt32,
  bytes : Bytes,
  start : Int32,
  len : Int32,
) -> UInt32 {
  let mut crc = initial
  let mut position = 0
  while len - position >= 4096 {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut i = 0
    while i < 1024 {
      let o0 = base + i
      let q0 = bytes.unsafe_read_uint64_le(o0) ^ c0.to_uint64()
      let w0a = q0.to_uint()
      let w0b = (q0 >> 32).to_uint()
      c0 = crc32_s7.unsafe_get((w0a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w0a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w0a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w0a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w0b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w0b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w0b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w0b >> 24).reinterpret_as_int())
      let q1 = bytes.unsafe_read_uint64_le(o0 + 1024) ^ c1.to_uint64()
      let w1a = q1.to_uint()
      let w1b = (q1 >> 32).to_uint()
      c1 = crc32_s7.unsafe_get((w1a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w1a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w1a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w1a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w1b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w1b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w1b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w1b >> 24).reinterpret_as_int())
      let q2 = bytes.unsafe_read_uint64_le(o0 + 2048) ^ c2.to_uint64()
      let w2a = q2.to_uint()
      let w2b = (q2 >> 32).to_uint()
      c2 = crc32_s7.unsafe_get((w2a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w2a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w2a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w2a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w2b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w2b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w2b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w2b >> 24).reinterpret_as_int())
      let q3 = bytes.unsafe_read_uint64_le(o0 + 3072) ^ c3.to_uint64()
      let w3a = q3.to_uint()
      let w3b = (q3 >> 32).to_uint()
      c3 = crc32_s7.unsafe_get((w3a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w3a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w3a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w3a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w3b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w3b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w3b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w3b >> 24).reinterpret_as_int())
      i += 8
    }
    crc = crc32_native_shift_1024(
        crc32_native_shift_1024(crc32_native_shift_1024(c0) ^ c1) ^ c2,
      ) ^
      c3
    position += 4096
  }
  while len - position >= 1024 {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut i = 0
    while i < 256 {
      let o0 = base + i
      let q0 = bytes.unsafe_read_uint64_le(o0) ^ c0.to_uint64()
      let w0a = q0.to_uint()
      let w0b = (q0 >> 32).to_uint()
      c0 = crc32_s7.unsafe_get((w0a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w0a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w0a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w0a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w0b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w0b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w0b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w0b >> 24).reinterpret_as_int())
      let q1 = bytes.unsafe_read_uint64_le(o0 + 256) ^ c1.to_uint64()
      let w1a = q1.to_uint()
      let w1b = (q1 >> 32).to_uint()
      c1 = crc32_s7.unsafe_get((w1a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w1a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w1a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w1a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w1b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w1b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w1b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w1b >> 24).reinterpret_as_int())
      let q2 = bytes.unsafe_read_uint64_le(o0 + 512) ^ c2.to_uint64()
      let w2a = q2.to_uint()
      let w2b = (q2 >> 32).to_uint()
      c2 = crc32_s7.unsafe_get((w2a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w2a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w2a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w2a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w2b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w2b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w2b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w2b >> 24).reinterpret_as_int())
      let q3 = bytes.unsafe_read_uint64_le(o0 + 768) ^ c3.to_uint64()
      let w3a = q3.to_uint()
      let w3b = (q3 >> 32).to_uint()
      c3 = crc32_s7.unsafe_get((w3a & 0xFFU).reinterpret_as_int()) ^
        crc32_s6.unsafe_get(((w3a >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s5.unsafe_get(((w3a >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s4.unsafe_get((w3a >> 24).reinterpret_as_int()) ^
        crc32_s3.unsafe_get((w3b & 0xFFU).reinterpret_as_int()) ^
        crc32_s2.unsafe_get(((w3b >> 8) & 0xFFU).reinterpret_as_int()) ^
        crc32_s1.unsafe_get(((w3b >> 16) & 0xFFU).reinterpret_as_int()) ^
        crc32_s0.unsafe_get((w3b >> 24).reinterpret_as_int())
      i += 8
    }
    crc = crc32_native_shift_256(
        crc32_native_shift_256(crc32_native_shift_256(c0) ^ c1) ^ c2,
      ) ^
      c3
    position += 1024
  }
  crc
}

///|
/// Fold bytes using 4-way striped slicing-by-8 for large inputs (`>= 1024`
/// bytes), 16-byte slicing for medium inputs, an 8-byte block, and a scalar
/// tail on precomputed `ReadOnlyArray` tables.
#cfg(target="native")
pub fn Crc32::update(self : Crc32, data : BytesView) -> Unit {
  let mut crc = self.state
  let len = data.length()
  guard len >= 8 else {
    for byte in data {
      crc = crc32_s0.unsafe_get(
          ((crc ^ byte.to_uint()) & 0xFFU).reinterpret_as_int(),
        ) ^
        (crc >> 8)
    }
    self.state = crc
    return
  }
  let mut position = 0
  let bytes = data.data()
  let start = data.start_offset()
  if len >= 1024 {
    crc = crc32_native_blocks_striped(crc, bytes, start, len)
    position = len & 0xfffffc00
  }
  let rem = len - position
  if rem >= 16 {
    crc = crc32_native_blocks16(crc, bytes, start + position, rem)
    position += rem & 0xfffffff0
  }
  if len - position >= 8 {
    // SAFETY: the condition proves eight bytes remain inside the view.
    crc = crc32_native_slice8_step(crc, bytes, start + position)
    position += 8
  }
  for i in position..<len {
    crc = crc32_s0.unsafe_get(
        ((crc ^ data[i].to_uint()) & 0xFFU).reinterpret_as_int(),
      ) ^
      (crc >> 8)
  }
  self.state = crc
}

///|
/// Fold a single byte into the running checksum. Lets a caller checksum bytes
/// it can only reach one at a time (e.g. read back from a `MutArrayView`
/// output) without materializing a `Bytes`.
#cfg(target="native")
pub fn Crc32::update_byte(self : Crc32, b : Byte) -> Unit {
  self.state = crc32_s0.unsafe_get(
      ((self.state ^ b.to_uint()) & 0xFFU).reinterpret_as_int(),
    ) ^
    (self.state >> 8)
}

// ============================================================================
// Non-native backends (Wasm, Wasm-GC, JS): runtime-constructed FixedArray
// table (keeps `.wasm` / `.js` binaries compact without static table data).
// ============================================================================

///|
/// CRC-32 (IEEE 802.3 / ISO 3309, polynomial 0xEDB88320 reflected) as used by
/// gzip and ZIP. Shared primitive: `@crc32.checksum`.
#cfg(not(target="native"))
fn build_crc32_table() -> FixedArray[UInt32] {
  let t = FixedArray::make(16 * 256, 0U)
  for n in 0..<256 {
    let mut c = n.reinterpret_as_uint()
    for _k in 0..<8 {
      c = if (c & 1) != 0 { 0xEDB88320 ^ (c >> 1) } else { c >> 1 }
    }
    t[n] = c
  }
  // Sixteen slices occupy 16 KiB. Slice k is the remainder after k further
  // zero bytes. Keep slice zero compatible with the byte-at-a-time tail and
  // incremental update_byte.
  for slice in 1..<16 {
    for n in 0..<256 {
      let previous = t[(slice - 1) * 256 + n]
      t[slice * 256 + n] = t[(previous & 0xFF).reinterpret_as_int()] ^
        (previous >> 8)
    }
  }
  t
}

///|
#cfg(not(target="native"))
let crc32_table : FixedArray[UInt32] = build_crc32_table()

///|
/// Multiply a 32-bit vector by a 32x32 GF(2) matrix represented as 32 rows.
#cfg(target="wasm")
fn gf2_matrix_times(mat : FixedArray[UInt32], vec : UInt32) -> UInt32 {
  let mut sum = 0U
  let mut v = vec
  let mut i = 0
  while v != 0U {
    if (v & 1U) != 0U {
      sum = sum ^ mat.unsafe_get(i)
    }
    v = v >> 1
    i += 1
  }
  sum
}

///|
/// Square a 32x32 GF(2) matrix.
#cfg(target="wasm")
fn gf2_matrix_square(mat : FixedArray[UInt32]) -> FixedArray[UInt32] {
  let out = FixedArray::make(32, 0U)
  for i in 0..<32 {
    out[i] = gf2_matrix_times(mat, mat[i])
  }
  out
}

///|
/// Stripe lengths (in bytes) for the four parallel CRC-32 streams on
/// linear-memory Wasm. Four 256-byte stripes cover 1024 bytes; four 1024-byte
/// stripes cover 4096 bytes for lower combine overhead on larger buffers.
#cfg(target="wasm")
const CRC32_STRIPE_SMALL : Int32 = 256

///|
#cfg(target="wasm")
const CRC32_STRIPE_LARGE : Int32 = 1024

///|
/// Build a 4x256-entry table (4 KiB) applying the GF(2) shift by 256 zero bytes
/// (2048 zero bits) to a 32-bit raw CRC state in four lookups.
#cfg(target="wasm")
fn build_shift_256_table() -> FixedArray[UInt32] {
  let mut mat = FixedArray::make(32, 0U)
  mat[0] = 0xEDB88320U
  for i in 1..<32 {
    mat[i] = 1U << (i - 1)
  }
  // Square 11 times: 2^11 = 2048 zero bits = 256 zero bytes.
  for _ in 0..<11 {
    mat = gf2_matrix_square(mat)
  }
  let table = FixedArray::make(4 * 256, 0U)
  for k in 0..<4 {
    let base = k * 256
    for bit in 0..<8 {
      let step = 1 << bit
      let m = mat[k * 8 + bit]
      for j in 0..<step {
        table[base + step + j] = table[base + j] ^ m
      }
    }
  }
  table
}

///|
#cfg(target="wasm")
priv struct ShiftTableCache {
  mut table : FixedArray[UInt32]?
}

///|
#cfg(target="wasm")
let crc32_shift_256_cache : ShiftTableCache = { table: None, }

///|
#cfg(target="wasm")
fn get_shift_256_table() -> FixedArray[UInt32] {
  match crc32_shift_256_cache.table {
    Some(t) => t
    None => {
      let t = build_shift_256_table()
      crc32_shift_256_cache.table = Some(t)
      t
    }
  }
}

///|
#cfg(target="wasm")
#inline
fn crc32_shift_256(table : FixedArray[UInt32], crc : UInt32) -> UInt32 {
  table.unsafe_get((crc & 0xFFU).reinterpret_as_int()) ^
  table.unsafe_get(256 + ((crc >> 8) & 0xFFU).reinterpret_as_int()) ^
  table.unsafe_get(512 + ((crc >> 16) & 0xFFU).reinterpret_as_int()) ^
  table.unsafe_get(768 + (crc >> 24).reinterpret_as_int())
}

///|
#cfg(target="wasm")
#inline
fn crc32_shift_1024(table : FixedArray[UInt32], crc : UInt32) -> UInt32 {
  crc32_shift_256(
    table,
    crc32_shift_256(table, crc32_shift_256(table, crc32_shift_256(table, crc))),
  )
}

///|
#cfg(target="wasm")
#inline
fn crc32_slice8_step(crc : UInt32, bytes : Bytes, offset : Int32) -> UInt32 {
  let q = bytes.unsafe_read_uint64_le(offset) ^ crc.to_uint64()
  let w0 = q.to_uint()
  let w1 = (q >> 32).to_uint()
  crc32_table.unsafe_get(1792 + (w0 & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get(1536 + ((w0 >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get(1280 + ((w0 >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get(1024 + (w0 >> 24).reinterpret_as_int()) ^
  crc32_table.unsafe_get(768 + (w1 & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get(512 + ((w1 >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get(256 + ((w1 >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_table.unsafe_get((w1 >> 24).reinterpret_as_int())
}

///|
/// Process all complete 1024-byte blocks (using 4x1024-byte stripes for
/// 4096-byte chunks and 4x256-byte stripes for remaining 1024-byte chunks)
/// across four independent CRC-32 streams to break the loop-carried dependency
/// chain. Always consumes exactly `len & 0xfffffc00` bytes.
#cfg(target="wasm")
fn crc32_blocks_4way(
  initial : UInt32,
  bytes : Bytes,
  start : Int32,
  len : Int32,
) -> UInt32 {
  let shift_table = get_shift_256_table()
  let mut crc = initial
  let mut position = 0
  let large_block = CRC32_STRIPE_LARGE * 4
  while len - position >= large_block {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut i = 0
    while i < CRC32_STRIPE_LARGE {
      let o0 = base + i
      c0 = crc32_slice8_step(c0, bytes, o0)
      c1 = crc32_slice8_step(c1, bytes, o0 + CRC32_STRIPE_LARGE)
      c2 = crc32_slice8_step(c2, bytes, o0 + CRC32_STRIPE_LARGE * 2)
      c3 = crc32_slice8_step(c3, bytes, o0 + CRC32_STRIPE_LARGE * 3)
      i += 8
    }
    crc = crc32_shift_1024(
        shift_table,
        crc32_shift_1024(shift_table, crc32_shift_1024(shift_table, c0) ^ c1) ^
        c2,
      ) ^
      c3
    position += large_block
  }
  let small_block = CRC32_STRIPE_SMALL * 4
  while len - position >= small_block {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut i = 0
    while i < CRC32_STRIPE_SMALL {
      let o0 = base + i
      c0 = crc32_slice8_step(c0, bytes, o0)
      c1 = crc32_slice8_step(c1, bytes, o0 + CRC32_STRIPE_SMALL)
      c2 = crc32_slice8_step(c2, bytes, o0 + CRC32_STRIPE_SMALL * 2)
      c3 = crc32_slice8_step(c3, bytes, o0 + CRC32_STRIPE_SMALL * 3)
      i += 8
    }
    crc = crc32_shift_256(
        shift_table,
        crc32_shift_256(shift_table, crc32_shift_256(shift_table, c0) ^ c1) ^ c2,
      ) ^
      c3
    position += small_block
  }
  crc
}

///|
/// Keep the larger kernel separate so short updates do not pay its register
/// save/restore cost. Called only when at least one full block is available.
#cfg(target="wasm")
fn crc32_blocks16(
  initial : UInt32,
  bytes : Bytes,
  start : Int32,
  len : Int32,
) -> UInt32 {
  let mut crc = initial
  let mut position = 0
  while len - position >= 16 {
    // SAFETY: the loop proves sixteen bytes remain inside the view. Its backing
    // offset plus position cannot overflow because the view lies inside Bytes.
    let offset = start + position
    let q0 = bytes.unsafe_read_uint64_le(offset) ^ crc.to_uint64()
    let q1 = bytes.unsafe_read_uint64_le(offset + 8)
    let w0 = q0.to_uint()
    let w1 = (q0 >> 32).to_uint()
    let w2 = q1.to_uint()
    let w3 = (q1 >> 32).to_uint()
    // Each index selects one of sixteen 256-entry slices. Masked bytes and
    // unsigned shifts keep every index in the private 4096-entry table.
    crc = crc32_table.unsafe_get(3840 + (w0 & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3584 + ((w0 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3328 + ((w0 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3072 + (w0 >> 24).reinterpret_as_int()) ^
      crc32_table.unsafe_get(2816 + (w1 & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(2560 + ((w1 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(2304 + ((w1 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(2048 + (w1 >> 24).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1792 + (w2 & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1536 + ((w2 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1280 + ((w2 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1024 + (w2 >> 24).reinterpret_as_int()) ^
      crc32_table.unsafe_get(768 + (w3 & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(512 + ((w3 >> 8) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get(256 + ((w3 >> 16) & 0xFFU).reinterpret_as_int()) ^
      crc32_table.unsafe_get((w3 >> 24).reinterpret_as_int())
    position = position + 16
  }
  crc
}

///|
/// Fold bytes using 4-way striped slicing-by-8 for large inputs, 16-byte
/// slicing for medium inputs, an 8-byte block, and a scalar tail. Little-endian
/// loads support unaligned views on every backend, independently of host byte
/// order.
#cfg(target="wasm")
pub fn Crc32::update(self : Crc32, data : BytesView) -> Unit {
  let mut crc = self.state
  let len = data.length()
  // Short streaming updates need neither the wide kernel nor a backing Bytes
  // reference. Keep their original checked scalar path before acquiring it.
  guard len >= 8 else {
    for byte in data {
      crc = crc32_table[((crc ^ byte.to_uint()) & 0xFF).reinterpret_as_int()] ^
        (crc >> 8)
    }
    self.state = crc
    return
  }
  let mut position = 0
  let bytes = data.data()
  let start = data.start_offset()
  if len >= 1024 {
    crc = crc32_blocks_4way(crc, bytes, start, len)
    position = len & 0xfffffc00
  }
  let rem = len - position
  if rem >= 16 {
    crc = crc32_blocks16(crc, bytes, start + position, rem)
    position = position + (rem & 0xfffffff0)
  }
  if len - position >= 8 {
    // SAFETY: the condition proves eight bytes remain inside the view. Its backing
    // offset plus position cannot overflow because the view lies inside Bytes.
    crc = crc32_slice8_step(crc, bytes, start + position)
    position = position + 8
  }
  for i in position..<len {
    crc = crc32_table[((crc ^ data[i].to_uint()) & 0xFF).reinterpret_as_int()] ^
      (crc >> 8)
  }
  self.state = crc
}

///|
/// Keep the larger kernel separate so short updates do not pay its register
/// save/restore cost. Called only when at least one full block is available.
/// Kept inline inside the loop so JS/Wasm-GC engines avoid a per-block call.
#cfg(not(any(target="native", target="wasm")))
fn crc32_blocks16(initial : UInt32, data : BytesView) -> UInt32 {
  let mut crc = initial
  let mut position = 0
  let bytes = data.data()
  let start = data.start_offset()
  while data.length() - position >= 16 {
    // SAFETY: the loop proves sixteen bytes remain inside the view. Its backing
    // offset plus position cannot overflow because the view lies inside Bytes.
    let offset = start + position
    let first = crc ^ bytes.unsafe_read_uint32_le(offset)
    // Each index selects one of sixteen 256-entry slices. Masked bytes and
    // unsigned shifts keep every index in the private 4096-entry table.
    crc = crc32_table.unsafe_get(3840 + (first & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3584 + ((first >> 8) & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3328 + ((first >> 16) & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(3072 + (first >> 24).reinterpret_as_int()) ^
      crc32_table.unsafe_get(2816 + bytes.unsafe_get(offset + 4).to_int()) ^
      crc32_table.unsafe_get(2560 + bytes.unsafe_get(offset + 5).to_int()) ^
      crc32_table.unsafe_get(2304 + bytes.unsafe_get(offset + 6).to_int()) ^
      crc32_table.unsafe_get(2048 + bytes.unsafe_get(offset + 7).to_int()) ^
      crc32_table.unsafe_get(1792 + bytes.unsafe_get(offset + 8).to_int()) ^
      crc32_table.unsafe_get(1536 + bytes.unsafe_get(offset + 9).to_int()) ^
      crc32_table.unsafe_get(1280 + bytes.unsafe_get(offset + 10).to_int()) ^
      crc32_table.unsafe_get(1024 + bytes.unsafe_get(offset + 11).to_int()) ^
      crc32_table.unsafe_get(768 + bytes.unsafe_get(offset + 12).to_int()) ^
      crc32_table.unsafe_get(512 + bytes.unsafe_get(offset + 13).to_int()) ^
      crc32_table.unsafe_get(256 + bytes.unsafe_get(offset + 14).to_int()) ^
      crc32_table.unsafe_get(bytes.unsafe_get(offset + 15).to_int())
    position = position + 16
  }
  crc
}

///|
/// Fold sixteen bytes at a time using independent table lookups, then handle
/// an eight-byte block and the scalar tail. Little-endian loads support
/// unaligned views on every backend, independently of host byte order.
#cfg(not(any(target="native", target="wasm")))
pub fn Crc32::update(self : Crc32, data : BytesView) -> Unit {
  let mut crc = self.state
  // Short streaming updates need neither the wide kernel nor a backing Bytes
  // reference. Keep their original checked scalar path before acquiring it.
  guard data.length() >= 8 else {
    for byte in data {
      crc = crc32_table[((crc ^ byte.to_uint()) & 0xFF).reinterpret_as_int()] ^
        (crc >> 8)
    }
    self.state = crc
    return
  }
  let mut position = 0
  let bytes = data.data()
  let start = data.start_offset()
  if data.length() >= 16 {
    crc = crc32_blocks16(crc, data)
    position = data.length() & 0xfffffff0
  }
  if data.length() - position >= 8 {
    // SAFETY: the condition proves eight bytes remain inside the view. Its backing
    // offset plus position cannot overflow because the view lies inside Bytes.
    let offset = start + position
    let first = crc ^ bytes.unsafe_read_uint32_le(offset)
    // Each index selects one of eight 256-entry slices. Masked bytes and
    // unsigned shifts keep every index in the first 2048 entries of the private table.
    crc = crc32_table.unsafe_get(1792 + (first & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1536 + ((first >> 8) & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1280 + ((first >> 16) & 0xFF).reinterpret_as_int()) ^
      crc32_table.unsafe_get(1024 + (first >> 24).reinterpret_as_int()) ^
      crc32_table.unsafe_get(768 + bytes.unsafe_get(offset + 4).to_int()) ^
      crc32_table.unsafe_get(512 + bytes.unsafe_get(offset + 5).to_int()) ^
      crc32_table.unsafe_get(256 + bytes.unsafe_get(offset + 6).to_int()) ^
      crc32_table.unsafe_get(bytes.unsafe_get(offset + 7).to_int())
    position = position + 8
  }
  for i in position..<data.length() {
    crc = crc32_table[((crc ^ data[i].to_uint()) & 0xFF).reinterpret_as_int()] ^
      (crc >> 8)
  }
  self.state = crc
}

///|
/// Fold a single byte into the running checksum. Lets a caller checksum bytes
/// it can only reach one at a time (e.g. read back from a `MutArrayView`
/// output) without materializing a `Bytes`.
#cfg(not(target="native"))
pub fn Crc32::update_byte(self : Crc32, b : Byte) -> Unit {
  self.state = crc32_table[((self.state ^ b.to_uint()) & 0xFF).reinterpret_as_int()] ^
    (self.state >> 8)
}
