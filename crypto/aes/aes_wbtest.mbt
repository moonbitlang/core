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
/// Reference FIPS 197 GF(2^8) multiplication for whitebox verification.
fn ref_gf256_mul(a_in : UInt32, b_in : UInt32) -> UInt32 {
  let mut a = a_in
  let mut b = b_in
  let mut r = 0U
  for _ in 0..<8 {
    if (b & 1U) != 0U {
      r = r ^ a
    }
    let hi = a & 0x80U
    a = (a << 1) & 0xFFU
    if hi != 0U {
      a = a ^ 0x1bU
    }
    b = b >> 1
  }
  r
}

///|
/// Reference FIPS 197 multiplicative inverse in GF(2^8) (0 -> 0).
fn ref_gf256_inv(x : UInt32) -> UInt32 {
  if x == 0U {
    return 0U
  }
  // x^254 via square-and-multiply.
  let mut r = 1U
  let mut base = x
  let mut e = 254U
  while e != 0U {
    if (e & 1U) != 0U {
      r = ref_gf256_mul(r, base)
    }
    base = ref_gf256_mul(base, base)
    e = e >> 1
  }
  r
}

///|
/// Reference FIPS 197 S-box computed directly from GF(2^8) inversion + affine map.
fn ref_sbox(x : UInt32) -> Byte {
  let inv = ref_gf256_inv(x)
  let mut r = 0x63U
  for i in 0..<8 {
    let bit = ((inv >> i) & 1U) ^
      ((inv >> ((i + 4) % 8)) & 1U) ^
      ((inv >> ((i + 5) % 8)) & 1U) ^
      ((inv >> ((i + 6) % 8)) & 1U) ^
      ((inv >> ((i + 7) % 8)) & 1U)
    r = r ^ (bit << i)
  }
  r.to_byte()
}

///|
#cfg(target="wasm")
test "v128 SubBytes matches FIPS 197 for all 256 bytes" {
  let buf = FixedArray::make(16, b'\x00')
  let out = FixedArray::make(16, b'\x00')
  for chunk in 0..<16 {
    for lane in 0..<16 {
      buf[lane] = (chunk * 16 + lane).to_byte()
    }
    let v = load_block_v128(buf.mut_view())
    let sub = sub_bytes_v128(v)
    store_block_v128(out.mut_view(), sub)
    for lane in 0..<16 {
      let x = (chunk * 16 + lane).reinterpret_as_uint()
      @test.assert_eq(out[lane], ref_sbox(x))
    }
  }
}

///|
#cfg(target="wasm")
test "v128 MixColumns and InvMixColumns invert cleanly" {
  let buf = FixedArray::make(16, b'\x00')
  let out = FixedArray::make(16, b'\x00')
  for i in 0..<16 {
    buf[i] = (i * 17 + 3).to_byte()
  }
  let v = load_block_v128(buf.mut_view())
  let roundtrip_mc = inv_mix_columns_v128(mix_columns_v128(v))
  store_block_v128(out.mut_view(), roundtrip_mc)
  for i in 0..<16 {
    @test.assert_eq(out[i], buf[i])
  }
}

///|
#cfg(not(target="wasm"))
test "scalar bitsliced SubWord matches FIPS 197 for all 256 bytes" {
  for chunk in 0..<64 {
    let b0 = (chunk * 4).reinterpret_as_uint()
    let b1 = (chunk * 4 + 1).reinterpret_as_uint()
    let b2 = (chunk * 4 + 2).reinterpret_as_uint()
    let b3 = (chunk * 4 + 3).reinterpret_as_uint()
    let w = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
    let out = sub_word_scalar(w)
    @test.assert_eq((out & 0xFFU).to_byte(), ref_sbox(b0))
    @test.assert_eq(((out >> 8) & 0xFFU).to_byte(), ref_sbox(b1))
    @test.assert_eq(((out >> 16) & 0xFFU).to_byte(), ref_sbox(b2))
    @test.assert_eq(((out >> 24) & 0xFFU).to_byte(), ref_sbox(b3))
  }
}

///|
#cfg(not(target="wasm"))
test "scalar bitsliced ShiftRows plane inverts cleanly" {
  let samples : ReadOnlyArray[UInt32] = [0U, 0xFFFFU, 0x1234U, 0xA55AU, 0x9C3EU]
  for x in samples {
    @test.assert_eq(inv_shift_rows_plane(shift_rows_plane(x)), x)
  }
}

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

    // Verify tag_from_view matches tag_from_fixed on partial-block AAD + CT
    let partial_aad = b"abc"
    let partial_ct = FixedArray::makei(21, i => (i * 11 + 5).to_byte())
    let tag_fixed = FixedArray::make(16, b'\x00')
    let tag_view = FixedArray::make(16, b'\x00')
    ghash.tag_from_fixed(partial_aad, partial_ct, 21, zero_mask, tag_fixed, 0)
    ghash.tag_from_view(
      partial_aad,
      partial_ct.unsafe_reinterpret_as_bytes(),
      zero_mask,
      tag_view,
    )
    @test.assert_eq(tag_fixed, tag_view)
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
