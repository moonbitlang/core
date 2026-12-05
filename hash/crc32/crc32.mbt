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
// Native, LLVM, and linear-memory Wasm backends: static `.rodata` ReadOnlyArray
// slice tables (`crc32_s0..crc32_s15`, `crc32_shift256_0..3`) accessed with
// `unsafe_get` (every byte index is in `0..255` and every table has 256 entries).
// ============================================================================

///|
#cfg(any(target="native", target="wasm"))
#inline
fn crc32_shift_256(crc : UInt32) -> UInt32 {
  crc32_shift256_0.unsafe_get((crc & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_1.unsafe_get(((crc >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_2.unsafe_get(((crc >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_shift256_3.unsafe_get((crc >> 24).reinterpret_as_int())
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn crc32_shift_1024(crc : UInt32) -> UInt32 {
  crc32_shift_256(crc32_shift_256(crc32_shift_256(crc32_shift_256(crc))))
}

///|
#cfg(any(target="native", target="wasm"))
#inline
fn crc32_slice8_step(crc : UInt32, bytes : Bytes, offset : Int32) -> UInt32 {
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
/// Slicing-by-16 kernel for medium inputs (`16..1023` bytes) on native, LLVM,
/// and linear-memory Wasm.
#cfg(any(target="native", target="wasm"))
fn crc32_ro_blocks16(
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
fn crc32_blocks_striped(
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
    crc = crc32_shift_1024(crc32_shift_1024(crc32_shift_1024(c0) ^ c1) ^ c2) ^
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
    crc = crc32_shift_256(crc32_shift_256(crc32_shift_256(c0) ^ c1) ^ c2) ^ c3
    position += 1024
  }
  crc
}

///|
#cfg(target="wasm")
#inline
fn crc32_slice4_step(crc : UInt32, bytes : Bytes, offset : Int32) -> UInt32 {
  let w = bytes.unsafe_read_uint32_le(offset) ^ crc
  crc32_s3.unsafe_get((w & 0xFFU).reinterpret_as_int()) ^
  crc32_s2.unsafe_get(((w >> 8) & 0xFFU).reinterpret_as_int()) ^
  crc32_s1.unsafe_get(((w >> 16) & 0xFFU).reinterpret_as_int()) ^
  crc32_s0.unsafe_get((w >> 24).reinterpret_as_int())
}

///|
/// Process all complete 1024-byte blocks on linear-memory Wasm using 8-way
/// slicing-by-4 (8x1024B and 8x256B stripes) and 4-way slicing-by-4 (4x256B
/// stripes). Always consumes `len & -1024` bytes.
#cfg(target="wasm")
fn crc32_blocks_striped(
  initial : UInt32,
  bytes : Bytes,
  start : Int32,
  len : Int32,
) -> UInt32 {
  let mut crc = initial
  let mut position = 0
  while len - position >= 8192 {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut c4 = 0U
    let mut c5 = 0U
    let mut c6 = 0U
    let mut c7 = 0U
    let mut i = 0
    while i < 1024 {
      let o = base + i
      c0 = crc32_slice4_step(c0, bytes, o)
      c1 = crc32_slice4_step(c1, bytes, o + 1024)
      c2 = crc32_slice4_step(c2, bytes, o + 2048)
      c3 = crc32_slice4_step(c3, bytes, o + 3072)
      c4 = crc32_slice4_step(c4, bytes, o + 4096)
      c5 = crc32_slice4_step(c5, bytes, o + 5120)
      c6 = crc32_slice4_step(c6, bytes, o + 6144)
      c7 = crc32_slice4_step(c7, bytes, o + 7168)
      i += 4
    }
    let mut acc = crc32_shift_1024(c0) ^ c1
    acc = crc32_shift_1024(acc) ^ c2
    acc = crc32_shift_1024(acc) ^ c3
    acc = crc32_shift_1024(acc) ^ c4
    acc = crc32_shift_1024(acc) ^ c5
    acc = crc32_shift_1024(acc) ^ c6
    acc = crc32_shift_1024(acc) ^ c7
    crc = acc
    position += 8192
  }
  while len - position >= 2048 {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut c4 = 0U
    let mut c5 = 0U
    let mut c6 = 0U
    let mut c7 = 0U
    let mut i = 0
    while i < 256 {
      let o = base + i
      c0 = crc32_slice4_step(c0, bytes, o)
      c1 = crc32_slice4_step(c1, bytes, o + 256)
      c2 = crc32_slice4_step(c2, bytes, o + 512)
      c3 = crc32_slice4_step(c3, bytes, o + 768)
      c4 = crc32_slice4_step(c4, bytes, o + 1024)
      c5 = crc32_slice4_step(c5, bytes, o + 1280)
      c6 = crc32_slice4_step(c6, bytes, o + 1536)
      c7 = crc32_slice4_step(c7, bytes, o + 1792)
      i += 4
    }
    let mut acc = crc32_shift_256(c0) ^ c1
    acc = crc32_shift_256(acc) ^ c2
    acc = crc32_shift_256(acc) ^ c3
    acc = crc32_shift_256(acc) ^ c4
    acc = crc32_shift_256(acc) ^ c5
    acc = crc32_shift_256(acc) ^ c6
    acc = crc32_shift_256(acc) ^ c7
    crc = acc
    position += 2048
  }
  while len - position >= 1024 {
    let base = start + position
    let mut c0 = crc
    let mut c1 = 0U
    let mut c2 = 0U
    let mut c3 = 0U
    let mut i = 0
    while i < 256 {
      let o = base + i
      c0 = crc32_slice4_step(c0, bytes, o)
      c1 = crc32_slice4_step(c1, bytes, o + 256)
      c2 = crc32_slice4_step(c2, bytes, o + 512)
      c3 = crc32_slice4_step(c3, bytes, o + 768)
      i += 4
    }
    crc = crc32_shift_256(crc32_shift_256(crc32_shift_256(c0) ^ c1) ^ c2) ^ c3
    position += 1024
  }
  crc
}

///|
/// Fold bytes using striped parallel slicing for large inputs (`>= 1024`
/// bytes), 16-byte slicing for medium inputs, an 8-byte block, and a scalar
/// tail on static `ReadOnlyArray` tables.
#cfg(any(target="native", target="wasm"))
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
    crc = crc32_blocks_striped(crc, bytes, start, len)
    position = len & 0xfffffc00
  }
  let rem = len - position
  if rem >= 16 {
    crc = crc32_ro_blocks16(crc, bytes, start + position, rem)
    position += rem & 0xfffffff0
  }
  if len - position >= 8 {
    // SAFETY: the condition proves eight bytes remain inside the view.
    crc = crc32_slice8_step(crc, bytes, start + position)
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
#cfg(any(target="native", target="wasm"))
pub fn Crc32::update_byte(self : Crc32, b : Byte) -> Unit {
  self.state = crc32_s0.unsafe_get(
      ((self.state ^ b.to_uint()) & 0xFFU).reinterpret_as_int(),
    ) ^
    (self.state >> 8)
}

// ============================================================================
// Wasm-GC and JavaScript backends: unchanged inline slicing-by-16 path.
// ============================================================================

///|
/// CRC-32 (IEEE 802.3 / ISO 3309, polynomial 0xEDB88320 reflected) as used by
/// gzip and ZIP. Shared primitive: `@crc32.checksum`.
#cfg(not(any(target="native", target="wasm")))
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
#cfg(not(any(target="native", target="wasm")))
let crc32_table : FixedArray[UInt32] = build_crc32_table()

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
#cfg(not(any(target="native", target="wasm")))
pub fn Crc32::update_byte(self : Crc32, b : Byte) -> Unit {
  self.state = crc32_table[((self.state ^ b.to_uint()) & 0xFF).reinterpret_as_int()] ^
    (self.state >> 8)
}
