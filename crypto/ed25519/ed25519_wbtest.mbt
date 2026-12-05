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
fn wb_fe_bytes(fe : FieldElement) -> Bytes {
  let out = FixedArray::make(32, b'\x00')
  fe.write_bytes(out)
  out.unsafe_reinterpret_as_bytes()
}

///|
fn wb_hex(s : String) -> Bytes raise {
  @hex.decode(s)
}

///|
test "field arithmetic identities and canonical reduction" {
  // sqrt(-1)^2 == -1 == p - 1
  let sq = FieldElement::zero()
  sq.set_square(fe_sqrt_m1)
  let neg1 = FieldElement::zero()
  neg1.set_neg(FieldElement::one())
  @test.assert_eq(wb_fe_bytes(sq), wb_fe_bytes(neg1))
  @test.assert_eq(
    @hex.encode(wb_fe_bytes(neg1)),
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  // Invert(0) == 0
  let inv0 = FieldElement::zero()
  inv0.set_invert(FieldElement::zero())
  @test.assert_eq(inv0.is_zero(), 1)
  // Invert(d) * d == 1
  let inv_d = FieldElement::zero()
  inv_d.set_invert(fe_d)
  let prod = FieldElement::zero()
  prod.set_mul(inv_d, fe_d)
  @test.assert_eq(prod.equal(FieldElement::one()), 1)
  // Canonical from_bytes_canonical boundary checks around p = 2^255 - 19
  let p_minus_1 = wb_hex(
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let p_exact = wb_hex(
    "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let p_plus_1 = wb_hex(
    "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let max_255 = wb_hex(
    "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let p_exact_msb = wb_hex(
    "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
  )
  match FieldElement::from_bytes_canonical(p_minus_1) {
    Some(fe) => @test.assert_eq(wb_fe_bytes(fe), p_minus_1)
    None => fail("p - 1 must be accepted")
  }
  assert_true(FieldElement::from_bytes_canonical(p_exact) is None)
  assert_true(FieldElement::from_bytes_canonical(p_plus_1) is None)
  assert_true(FieldElement::from_bytes_canonical(max_255) is None)
  assert_true(FieldElement::from_bytes_canonical(p_exact_msb) is None)
  // Repeated unreduced add/sub then canonical write_bytes: (p-1) + 1 == 0
  let pm1 = FieldElement::from_bytes_unchecked(p_minus_1)
  let sum = FieldElement::zero()
  sum.set_add(pm1, FieldElement::one())
  @test.assert_eq(sum.is_zero(), 1)
  // p - 1 - (p - 1) == 0
  let diff = FieldElement::zero()
  diff.set_sub(pm1, pm1)
  @test.assert_eq(diff.is_zero(), 1)
  // set_square2: 2 * d^2 == d^2 + d^2
  let s1 = FieldElement::zero()
  let s2 = FieldElement::zero()
  s1.set_square(fe_d)
  s1.set_add(s1, s1)
  s2.set_square2(fe_d)
  @test.assert_eq(s1.equal(s2), 1)
  // Direct canonical serialization checks around 2p - 1, 2p, 2p + 1
  // 2p - 1 == (p - 1) + (p - 1) + 1 == p - 1 (mod p)
  // 2p     == (p - 1) + (p - 1) + 2 == 0     (mod p)
  // 2p + 1 == (p - 1) + (p - 1) + 3 == 1     (mod p)
  let two_pm1 = FieldElement::zero()
  two_pm1.set_add(pm1, pm1)
  let two_p_minus_1 = FieldElement::zero()
  two_p_minus_1.set_add(two_pm1, FieldElement::one())
  @test.assert_eq(wb_fe_bytes(two_p_minus_1), p_minus_1)
  let two_p = FieldElement::zero()
  two_p.set_add(two_p_minus_1, FieldElement::one())
  @test.assert_eq(wb_fe_bytes(two_p), Bytes::make(32, b'\x00'))
  let two_p_plus_1 = FieldElement::zero()
  two_p_plus_1.set_add(two_p, FieldElement::one())
  @test.assert_eq(wb_fe_bytes(two_p_plus_1), wb_fe_bytes(FieldElement::one()))
}

///|
test "unreduced positive limbs around p and 2p serialize canonically" {
  let p_minus_1 = wb_hex(
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let zero32 = Bytes::make(32, b'\x00')
  let one32 = wb_fe_bytes(FieldElement::one())
  // Raw unreduced limbs for p = (2^26 - 19) + (2^25 - 1)*2^26 + ... + (2^25 - 1)*2^230
  let fe_p : FieldElement = {
    h0: 0x3FFFFED,
    h1: 0x1FFFFFF,
    h2: 0x3FFFFFF,
    h3: 0x1FFFFFF,
    h4: 0x3FFFFFF,
    h5: 0x1FFFFFF,
    h6: 0x3FFFFFF,
    h7: 0x1FFFFFF,
    h8: 0x3FFFFFF,
    h9: 0x1FFFFFF,
  }
  let fe_p_minus_1 = fe_p.clone()
  fe_p_minus_1.h0 -= 1
  let fe_p_plus_1 = fe_p.clone()
  fe_p_plus_1.h0 += 1
  @test.assert_eq(wb_fe_bytes(fe_p_minus_1), p_minus_1)
  @test.assert_eq(wb_fe_bytes(fe_p), zero32)
  @test.assert_eq(wb_fe_bytes(fe_p_plus_1), one32)
  // Raw unreduced limbs for 2p - 1, 2p, and 2p + 1
  let fe_2p = FieldElement::zero()
  fe_2p.set_add(fe_p, fe_p)
  let fe_2p_minus_1 = fe_2p.clone()
  fe_2p_minus_1.h0 -= 1
  let fe_2p_plus_1 = fe_2p.clone()
  fe_2p_plus_1.h0 += 1
  @test.assert_eq(wb_fe_bytes(fe_2p_minus_1), p_minus_1)
  @test.assert_eq(wb_fe_bytes(fe_2p), zero32)
  @test.assert_eq(wb_fe_bytes(fe_2p_plus_1), one32)
}

///|
test "sqrt_ratio zero denominator and residue contracts" {
  let zero = FieldElement::zero()
  let one = FieldElement::one()
  // v == 0 must report failure even when u == 0
  let (_, ok00) = FieldElement::sqrt_ratio(zero, zero)
  @test.assert_eq(ok00, 0)
  let (_, ok10) = FieldElement::sqrt_ratio(one, zero)
  @test.assert_eq(ok10, 0)
  // u == 0, v == 1 => sqrt(0) == 0, success
  let (r01, ok01) = FieldElement::sqrt_ratio(zero, one)
  @test.assert_eq(ok01, 1)
  @test.assert_eq(r01.is_zero(), 1)
  // u == -1, v == 1 => sqrt(-1), success, non-negative root
  let neg1 = FieldElement::zero()
  neg1.set_neg(one)
  let (r_m1, ok_m1) = FieldElement::sqrt_ratio(neg1, one)
  @test.assert_eq(ok_m1, 1)
  @test.assert_eq(r_m1.is_negative(), 0)
  let r_m1_sq = FieldElement::zero()
  r_m1_sq.set_square(r_m1)
  @test.assert_eq(r_m1_sq.equal(neg1), 1)
  // Non-residue: d is non-square mod p, so sqrt(d / 1) fails
  let (_, ok_d) = FieldElement::sqrt_ratio(fe_d, one)
  @test.assert_eq(ok_d, 0)
}

///|
test "field constant-time masks" {
  let a = fe_d.clone()
  let b = fe_sqrt_m1.clone()
  let dst = a.clone()
  dst.cmov_mask(b, 0)
  @test.assert_eq(dst.equal(a), 1)
  dst.cmov_mask(b, -1)
  @test.assert_eq(dst.equal(b), 1)
  let x = a.clone()
  let y = b.clone()
  x.cswap_mask(y, 0)
  @test.assert_eq(x.equal(a), 1)
  @test.assert_eq(y.equal(b), 1)
  x.cswap_mask(y, -1)
  @test.assert_eq(x.equal(b), 1)
  @test.assert_eq(y.equal(a), 1)
  let z = a.clone()
  z.cneg_mask(0)
  @test.assert_eq(z.equal(a), 1)
  z.cneg_mask(-1)
  let sum = FieldElement::zero()
  sum.set_add(z, a)
  @test.assert_eq(sum.is_zero(), 1)
}

///|
test "scalar canonical check, reduction, and muladd" {
  let l_minus_1 = wb_hex(
    "ecd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let l_exact = wb_hex(
    "edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let l_plus_1 = wb_hex(
    "eed3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let zero32 = Bytes::make(32, b'\x00')
  let all_ff32 = Bytes::make(32, b'\xff')
  assert_true(sc_is_canonical(zero32))
  assert_true(sc_is_canonical(l_minus_1))
  assert_false(sc_is_canonical(l_exact))
  assert_false(sc_is_canonical(l_plus_1))
  assert_false(sc_is_canonical(all_ff32))
  // sc_reduce(L) == 0
  let wide_l = FixedArray::make(64, b'\x00')
  for i = 0; i < 32; i = i + 1 {
    wide_l[i] = l_exact[i]
  }
  let red_l = sc_reduce(wide_l.unsafe_reinterpret_as_bytes())
  @test.assert_eq(red_l.unsafe_reinterpret_as_bytes(), zero32)
  // sc_reduce(L - 1) == L - 1
  let wide_lm1 = FixedArray::make(64, b'\x00')
  for i = 0; i < 32; i = i + 1 {
    wide_lm1[i] = l_minus_1[i]
  }
  let red_lm1 = sc_reduce(wide_lm1.unsafe_reinterpret_as_bytes())
  @test.assert_eq(red_lm1.unsafe_reinterpret_as_bytes(), l_minus_1)
  // ((L - 1) * (L - 1) + (L - 1)) mod L == ((-1)*(-1) + (-1)) mod L == 0
  let res = sc_muladd(l_minus_1, l_minus_1, l_minus_1)
  @test.assert_eq(res.unsafe_reinterpret_as_bytes(), zero32)
  // sc_signed_radix16 bounds check on L - 1
  let digits = sc_signed_radix16(l_minus_1)
  for i = 0; i < 64; i = i + 1 {
    assert_true(digits[i] >= -8 && digits[i] <= 8)
  }
  // sc_naf consistency: [s]B via scalar_base_mult == [0]B + [s]B and [s]B + [0]B
  // via var_time_double_scalar_base_mult (exercising w=5 and w=8 NAF on boundary scalars)
  let two252_minus_1 = wb_hex(
    "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff0f",
  )
  let two252 = wb_hex(
    "0000000000000000000000000000000000000000000000000000000000000010",
  )
  let b_pt = ExtendedPoint::generator()
  for s in [zero32, l_minus_1, two252_minus_1, two252] {
    let expected = ExtendedPoint::scalar_base_mult(s).to_bytes()
    let via_a = ExtendedPoint::var_time_double_scalar_base_mult(s, b_pt, zero32).to_bytes()
    let via_b = ExtendedPoint::var_time_double_scalar_base_mult(zero32, b_pt, s).to_bytes()
    @test.assert_eq(via_a, expected)
    @test.assert_eq(via_b, expected)
  }
}

///|
test "point group order and double scalar mult consistency" {
  // [0]B == identity
  let zero32 = Bytes::make(32, b'\x00')
  let p0 = ExtendedPoint::scalar_base_mult(zero32)
  @test.assert_eq(
    @hex.encode(p0.to_bytes()),
    "0100000000000000000000000000000000000000000000000000000000000000",
  )
  // [1]B == B
  let one32 = FixedArray::make(32, b'\x00')
  one32[0] = b'\x01'
  let p1 = ExtendedPoint::scalar_base_mult(one32.unsafe_reinterpret_as_bytes())
  @test.assert_eq(p1.to_bytes(), generator_bytes)
  // [L - 1]B == -B
  let l_minus_1 = wb_hex(
    "ecd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let plm1 = ExtendedPoint::scalar_base_mult(l_minus_1)
  let neg_b = ExtendedPoint::generator().negate()
  @test.assert_eq(plm1.to_bytes(), neg_b.to_bytes())
  // [a]B + [b]B == [a + b]B via var_time_double_scalar_base_mult
  let a = wb_hex(
    "0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f00",
  )
  let b = wb_hex(
    "1f1e1d1c1b1a191817161514131211100f0e0d0c0b0a09080706050403020100",
  )
  let sum_ab = sc_muladd(a, one32.unsafe_reinterpret_as_bytes(), b)
  let lhs = ExtendedPoint::var_time_double_scalar_base_mult(
    a,
    ExtendedPoint::generator(),
    b,
  )
  let rhs = ExtendedPoint::scalar_base_mult(
    sum_ab.unsafe_reinterpret_as_bytes(),
  )
  @test.assert_eq(lhs.to_bytes(), rhs.to_bytes())
}

///|
fn wb_bigint_from_le(bs : BytesView) -> @bigint.BigInt {
  let mut acc = @bigint.BigInt::from_int(0)
  for i = bs.length() - 1; i >= 0; i = i - 1 {
    acc = (acc << 8) + @bigint.BigInt::from_int(bs[i].to_int())
  }
  acc
}

///|
fn wb_le_from_bigint(x : @bigint.BigInt, len : Int32) -> Bytes {
  let out = FixedArray::make(len, b'\x00')
  let mut v = x
  let mask = @bigint.BigInt::from_int(0xFF)
  for i = 0; i < len; i = i + 1 {
    out[i] = (v & mask).to_int().to_byte()
    v = v >> 8
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
fn wb_prng_bytes(state : FixedArray[UInt64], len : Int32) -> Bytes {
  let out = FixedArray::make(len, b'\x00')
  let mut s = state[0]
  for i = 0; i < len; i = i + 1 {
    // SplitMix64 step
    s = s + 0x9E3779B97F4A7C15UL
    let mut z = s
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
    z = z ^ (z >> 31)
    out[i] = (z & 0xFFUL).to_byte()
  }
  state[0] = s
  out.unsafe_reinterpret_as_bytes()
}

///|
test "randomized field arithmetic matches BigInt mod 2^255 - 19" {
  let p = (@bigint.BigInt::from_int(1) << 255) - @bigint.BigInt::from_int(19)
  let rng : FixedArray[UInt64] = [0x1234_5678_9ABC_DEF0UL]
  let tmp = FieldElement::zero()
  for _ in 0..<50 {
    let a_raw = wb_prng_bytes(rng, 32)
    let b_raw = wb_prng_bytes(rng, 32)
    // Mask bit 255 to match FieldElement::from_bytes_unchecked (low 255 bits)
    let a_arr = a_raw.to_fixedarray()
    let b_arr = b_raw.to_fixedarray()
    a_arr[31] = (a_arr[31].to_int() & 0x7F).to_byte()
    b_arr[31] = (b_arr[31].to_int() & 0x7F).to_byte()
    let a_bytes = a_arr.unsafe_reinterpret_as_bytes()
    let b_bytes = b_arr.unsafe_reinterpret_as_bytes()
    let fa = FieldElement::from_bytes_unchecked(a_bytes)
    let fb = FieldElement::from_bytes_unchecked(b_bytes)
    let ba = wb_bigint_from_le(a_bytes) % p
    let bb = wb_bigint_from_le(b_bytes) % p

    // add
    tmp.set_add(fa, fb)
    @test.assert_eq(wb_fe_bytes(tmp), wb_le_from_bigint((ba + bb) % p, 32))
    // sub
    tmp.set_sub(fa, fb)
    @test.assert_eq(wb_fe_bytes(tmp), wb_le_from_bigint((ba - bb + p) % p, 32))
    // neg
    tmp.set_neg(fa)
    @test.assert_eq(wb_fe_bytes(tmp), wb_le_from_bigint((p - ba) % p, 32))
    // mul
    tmp.set_mul(fa, fb)
    @test.assert_eq(wb_fe_bytes(tmp), wb_le_from_bigint(ba * bb % p, 32))
    // square
    tmp.set_square(fa)
    @test.assert_eq(wb_fe_bytes(tmp), wb_le_from_bigint(ba * ba % p, 32))
    // square2
    tmp.set_square2(fa)
    @test.assert_eq(
      wb_fe_bytes(tmp),
      wb_le_from_bigint(ba * ba * @bigint.BigInt::from_int(2) % p, 32),
    )
    // invert: fa * inv(fa) == 1 (for nonzero ba)
    if ba != @bigint.BigInt::from_int(0) {
      let inv = FieldElement::zero()
      inv.set_invert(fa)
      tmp.set_mul(fa, inv)
      @test.assert_eq(tmp.equal(FieldElement::one()), 1)
    }
  }
}

///|
test "randomized scalar reduction and muladd match BigInt mod L" {
  let l = wb_bigint_from_le(
    wb_hex("edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010"),
  )
  let rng : FixedArray[UInt64] = [0xFEDC_BA98_7654_3210UL]
  for _ in 0..<50 {
    let wide = wb_prng_bytes(rng, 64)
    let got_red = sc_reduce(wide).unsafe_reinterpret_as_bytes()
    let exp_red = wb_le_from_bigint(wb_bigint_from_le(wide) % l, 32)
    @test.assert_eq(got_red, exp_red)
    assert_true(sc_is_canonical(got_red))

    let a = sc_reduce(wb_prng_bytes(rng, 64)).unsafe_reinterpret_as_bytes()
    let b = sc_reduce(wb_prng_bytes(rng, 64)).unsafe_reinterpret_as_bytes()
    let c = sc_reduce(wb_prng_bytes(rng, 64)).unsafe_reinterpret_as_bytes()
    let got_ma = sc_muladd(a, b, c).unsafe_reinterpret_as_bytes()
    let exp_ma = wb_le_from_bigint(
      (wb_bigint_from_le(a) * wb_bigint_from_le(b) + wb_bigint_from_le(c)) % l,
      32,
    )
    @test.assert_eq(got_ma, exp_ma)
    assert_true(sc_is_canonical(got_ma))
  }
}
