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
