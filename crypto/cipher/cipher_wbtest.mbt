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
/// Reference bit-by-bit GF(2^128) multiplication per NIST SP 800-38D Algorithm 1.
fn ref_ghash_mul(
  x_hi : UInt64,
  x_lo : UInt64,
  y_hi : UInt64,
  y_lo : UInt64,
) -> (UInt64, UInt64) {
  let mut z_hi = 0UL
  let mut z_lo = 0UL
  let mut v_hi = y_hi
  let mut v_lo = y_lo
  for i = 0; i < 128; i = i + 1 {
    let bit = if i < 64 {
      (x_hi >> (63 - i)) & 1UL
    } else {
      (x_lo >> (127 - i)) & 1UL
    }
    if bit != 0UL {
      z_hi = z_hi ^ v_hi
      z_lo = z_lo ^ v_lo
    }
    let lsb = v_lo & 1UL
    v_lo = (v_lo >> 1) | (v_hi << 63)
    v_hi = v_hi >> 1
    if lsb != 0UL {
      v_hi = v_hi ^ 0xE100_0000_0000_0000UL
    }
  }
  (z_hi, z_lo)
}

///|
fn u64_pair_to_fixed(hi : UInt64, lo : UInt64) -> FixedArray[Byte] {
  let out = FixedArray::make(16, b'\x00')
  write_u32_be_fixed(out, 0, (hi >> 32).to_uint())
  write_u32_be_fixed(out, 4, hi.to_uint())
  write_u32_be_fixed(out, 8, (lo >> 32).to_uint())
  write_u32_be_fixed(out, 12, lo.to_uint())
  out
}

///|
fn fixed_to_u64_pair(buf : FixedArray[Byte]) -> (UInt64, UInt64) {
  let mut hi = 0UL
  let mut lo = 0UL
  for i = 0; i < 8; i = i + 1 {
    hi = (hi << 8) | buf[i].to_uint64()
    lo = (lo << 8) | buf[i + 8].to_uint64()
  }
  (hi, lo)
}

///|
test "GHASH matches NIST bit-by-bit reference on all targets" {
  // Verify GhashKey::tag_from_fixed with 16-byte AAD, empty CT, zero tag mask:
  // GHASH(X, empty) = ((X * H) ^ (128 << 64)) * H
  let pairs : ReadOnlyArray[(UInt64, UInt64, UInt64, UInt64)] = [
    (0UL, 0UL, 0x66e9_4bd4_ef8a_2c3bUL, 0x884c_fa59_ca34_2b2eUL),
    (
      0x8000_0000_0000_0000UL, 0UL, 0x66e9_4bd4_ef8a_2c3bUL, 0x884c_fa59_ca34_2b2eUL,
    ),
    (
      0xFFFF_FFFF_FFFF_FFFFUL, 0xFFFF_FFFF_FFFF_FFFFUL, 0xFFFF_FFFF_FFFF_FFFFUL,
      0xFFFF_FFFF_FFFF_FFFFUL,
    ),
    (0UL, 1UL, 0UL, 1UL),
    (0UL, 1UL, 0x8000_0000_0000_0000UL, 0UL),
    (
      0x0388_dace_60b6_a392UL, 0xf328_c2b9_71b2_fe78UL, 0x66e9_4bd4_ef8a_2c3bUL,
      0x884c_fa59_ca34_2b2eUL,
    ),
    (
      0xdead_beef_cafe_babeUL, 0x0123_4567_89ab_cdefUL, 0xfedc_ba98_7654_3210UL,
      0x1357_9bdf_2468_ace0UL,
    ),
  ]
  let empty_ct = FixedArray::make(0, b'\x00')
  let zero_mask = FixedArray::make(16, b'\x00')
  let out_tag = FixedArray::make(16, b'\x00')
  for entry in pairs {
    let (x_hi, x_lo, h_hi, h_lo) = entry
    let ghash = GhashKey::new(u64_pair_to_fixed(h_hi, h_lo))
    let aad = u64_pair_to_fixed(x_hi, x_lo).unsafe_reinterpret_as_bytes()
    ghash.tag_from_fixed(aad, empty_ct, 0, zero_mask, out_tag, 0)
    let (t1_hi, t1_lo) = ref_ghash_mul(x_hi, x_lo, h_hi, h_lo)
    let want = ref_ghash_mul(t1_hi ^ 128UL, t1_lo, h_hi, h_lo)
    @test.assert_eq(fixed_to_u64_pair(out_tag), want)
  }
}

///|
test "ct_tag_equal detects single-bit differences in every byte position" {
  let tag = FixedArray::makei(16, i => (i * 17 + 3).to_byte())
  let expected = Bytes::makei(20, i => {
    if i >= 2 && i < 18 {
      ((i - 2) * 17 + 3).to_byte()
    } else {
      b'\xFF'
    }
  })
  @test.assert_eq(ct_tag_equal(tag, expected, 2), true)
  for pos = 0; pos < 16; pos = pos + 1 {
    let mutated = expected.to_fixedarray()
    mutated[2 + pos] = mutated[2 + pos] ^ b'\x01'
    @test.assert_eq(
      ct_tag_equal(tag, mutated.unsafe_reinterpret_as_bytes(), 2),
      false,
    )
  }
}

///|
test "increment_counter carry propagation and wraparound" {
  let ctr = FixedArray::make(4, b'\x00')
  ctr[3] = b'\xFE'
  increment_counter(ctr)
  @test.assert_eq(ctr, [b'\x00', b'\x00', b'\x00', b'\xFF'])
  increment_counter(ctr)
  @test.assert_eq(ctr, [b'\x00', b'\x00', b'\x01', b'\x00'])

  let max_ctr = FixedArray::make(4, b'\xFF')
  increment_counter(max_ctr)
  @test.assert_eq(max_ctr, [b'\x00', b'\x00', b'\x00', b'\x00'])
}
