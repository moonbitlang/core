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
/// The reflected ISO 3309 polynomial (`0xD800000000000000`), matching Go's
/// `hash/crc64.ISO`. With reflected bit order and `0xFFFFFFFFFFFFFFFF`
/// initial/final XOR, `Table::go_iso()` computes CRC-64/GO-ISO.
const GO_ISO : UInt64 = 0xD800000000000000UL

///|
/// The reflected ECMA-182 polynomial (`0xC96C5795D7870F42`), matching Go's
/// `hash/crc64.ECMA`. With reflected bit order and `0xFFFFFFFFFFFFFFFF`
/// initial/final XOR, `Table::xz()` computes CRC-64/XZ.
const XZ : UInt64 = 0xC96C5795D7870F42UL

///|
/// Build an 8-slice (16 KiB) lookup table for a reflected 64-bit CRC
/// polynomial. Slice 0 is the standard single-byte table; slice `k` gives the
/// remainder after `k` further zero bytes.
fn build_slicing8_table(poly : UInt64) -> FixedArray[UInt64] {
  let t = FixedArray::make(8 * 256, 0UL)
  for n in 0..<256 {
    let mut c = n.to_uint64()
    for _k in 0..<8 {
      c = if (c & 1UL) != 0UL { (c >> 1) ^ poly } else { c >> 1 }
    }
    t[n] = c
  }
  for slice in 1..<8 {
    for n in 0..<256 {
      let previous = t[(slice - 1) * 256 + n]
      t[slice * 256 + n] = t[(previous & 0xFFUL).to_int()] ^ (previous >> 8)
    }
  }
  t
}

///|
/// Precomputed lookup table representing a 64-bit CRC polynomial for fast
/// slicing-by-8 evaluation.
struct Table {
  slices : FixedArray[UInt64]
}

///|
priv struct LazyTable {
  mut cached : Table?
}

///|
let go_iso_table : LazyTable = { cached: None, }

///|
let xz_table : LazyTable = { cached: None, }

///|
/// Return the shared lazily-initialized lookup table for CRC-64/XZ (reflected
/// ECMA-182 polynomial `0xC96C5795D7870F42` with `0xFFFFFFFFFFFFFFFF` initial
/// state and final XOR).
pub fn Table::xz() -> Table {
  match xz_table.cached {
    Some(table) => table
    None => {
      let table : Table = { slices: build_slicing8_table(XZ), }
      xz_table.cached = Some(table)
      table
    }
  }
}

///|
/// Return the shared lazily-initialized lookup table for CRC-64/GO-ISO
/// (reflected ISO 3309 polynomial `0xD800000000000000` with
/// `0xFFFFFFFFFFFFFFFF` initial state and final XOR).
pub fn Table::go_iso() -> Table {
  match go_iso_table.cached {
    Some(table) => table
    None => {
      let table : Table = { slices: build_slicing8_table(GO_ISO), }
      go_iso_table.cached = Some(table)
      table
    }
  }
}

///|
/// Construct a CRC-64 lookup table for the reflected 64-bit polynomial
/// `reflected_poly`.
///
/// This covers reflected (LSB-first) 64-bit CRC variants whose initial state
/// and final XOR are both `0xFFFFFFFFFFFFFFFF` (matching Go's `hash/crc64`).
/// Non-reflected CRCs or variants with different initial/final XOR values
/// (such as raw CRC-64/ECMA-182 with zero init/xorout) are not covered.
/// Returns the shared lazily-initialized table for the CRC-64/XZ and
/// CRC-64/GO-ISO polynomials.
pub fn Table::Table(reflected_poly~ : UInt64) -> Table {
  match reflected_poly {
    GO_ISO => Table::go_iso()
    XZ => Table::xz()
    _ => { slices: build_slicing8_table(reflected_poly), }
  }
}

///|
/// Incremental CRC-64 accumulator. Feed bytes with `update` or `update_byte`,
/// then read the result with `finish`.
struct Crc64 {
  table : Table
  mut state : UInt64 // running CRC, before the final one's-complement
}

///|
/// Create a fresh CRC-64 accumulator using `table` (defaults to
/// `Table::xz()`, computing CRC-64/XZ).
pub fn Crc64::Crc64(table~ : Table = Table::xz()) -> Crc64 {
  { table, state: 0xFFFFFFFFFFFFFFFFUL, }
}

///|
/// Keep the wide slicing-by-8 loop separate so short updates do not pay its
/// register save/restore cost. Called only when at least eight bytes remain.
fn crc64_blocks8(
  initial : UInt64,
  slices : FixedArray[UInt64],
  data : BytesView,
) -> UInt64 {
  let mut crc = initial
  let mut position = 0
  let bytes = data.data()
  let start = data.start_offset()
  while data.length() - position >= 8 {
    // SAFETY: the loop proves eight bytes remain inside the view. Its backing
    // offset plus position cannot overflow because the view lies inside Bytes.
    let first = crc ^ bytes.unsafe_read_uint64_le(start + position)
    // Each index selects one of eight 256-entry slices. Masked bytes and
    // unsigned shifts keep every index in the private 2048-entry table.
    crc = slices.unsafe_get(1792 + (first & 0xFFUL).to_int()) ^
      slices.unsafe_get(1536 + ((first >> 8) & 0xFFUL).to_int()) ^
      slices.unsafe_get(1280 + ((first >> 16) & 0xFFUL).to_int()) ^
      slices.unsafe_get(1024 + ((first >> 24) & 0xFFUL).to_int()) ^
      slices.unsafe_get(768 + ((first >> 32) & 0xFFUL).to_int()) ^
      slices.unsafe_get(512 + ((first >> 40) & 0xFFUL).to_int()) ^
      slices.unsafe_get(256 + ((first >> 48) & 0xFFUL).to_int()) ^
      slices.unsafe_get((first >> 56).to_int())
    position += 8
  }
  crc
}

///|
/// Fold `data` into the pre-inverted CRC-64 state using slicing-by-8 for whole
/// 8-byte blocks and slice 0 for any short input or trailing tail.
fn crc64_update_state(
  initial : UInt64,
  slices : FixedArray[UInt64],
  data : BytesView,
) -> UInt64 {
  let mut crc = initial
  guard data.length() >= 8 else {
    for byte in data {
      crc = slices.unsafe_get(((crc ^ byte.to_uint64()) & 0xFFUL).to_int()) ^
        (crc >> 8)
    }
    return crc
  }
  crc = crc64_blocks8(crc, slices, data)
  let position = data.length() & -8
  for i in position..<data.length() {
    crc = slices.unsafe_get(
        ((crc ^ data.unsafe_get(i).to_uint64()) & 0xFFUL).to_int(),
      ) ^
      (crc >> 8)
  }
  crc
}

///|
/// Fold `data` into the running CRC-64 checksum.
pub fn Crc64::update(self : Crc64, data : BytesView) -> Unit {
  self.state = crc64_update_state(self.state, self.table.slices, data)
}

///|
/// Fold a single byte into the running CRC-64 checksum.
pub fn Crc64::update_byte(self : Crc64, byte : Byte) -> Unit {
  self.state = self.table.slices.unsafe_get(
      ((self.state ^ byte.to_uint64()) & 0xFFUL).to_int(),
    ) ^
    (self.state >> 8)
}

///|
/// The CRC-64 of everything fed so far. Non-destructive: more `update`s may
/// follow.
pub fn Crc64::finish(self : Crc64) -> UInt64 {
  self.state ^ 0xFFFFFFFFFFFFFFFFUL
}

///|
/// Compute the CRC-64 checksum of `data` in one shot using `table` (defaults
/// to `Table::xz()`, computing CRC-64/XZ).
pub fn checksum(data : BytesView, table~ : Table = Table::xz()) -> UInt64 {
  crc64_update_state(0xFFFFFFFFFFFFFFFFUL, table.slices, data) ^
  0xFFFFFFFFFFFFFFFFUL
}
