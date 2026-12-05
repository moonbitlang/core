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
fn wb_from_hex(s : String) -> Bytes {
  try! @hex.decode(s)
}

///|
test "field canonical reduction boundaries" {
  // 0, 1, p-1, p (= 0), p+1 (= 1), 2^255-1 (= 18), and same with bit 255 set.
  let cases : Array[(String, String)] = [
    (
      "0000000000000000000000000000000000000000000000000000000000000000", "0000000000000000000000000000000000000000000000000000000000000000",
    ),
    (
      "0100000000000000000000000000000000000000000000000000000000000000", "0100000000000000000000000000000000000000000000000000000000000000",
    ),
    // p - 1 = 2^255 - 20
    (
      "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    ),
    // p = 2^255 - 19 == 0 mod p
    (
      "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", "0000000000000000000000000000000000000000000000000000000000000000",
    ),
    // p + 1 == 1 mod p
    (
      "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", "0100000000000000000000000000000000000000000000000000000000000000",
    ),
    // 2^255 - 1 == 18 (0x12) mod p
    (
      "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", "1200000000000000000000000000000000000000000000000000000000000000",
    ),
    // 2^256 - 1 with bit 255 masked -> 2^255 - 1 == 18 (0x12) mod p
    (
      "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff", "1200000000000000000000000000000000000000000000000000000000000000",
    ),
    // bit 255 only -> 0
    (
      "0000000000000000000000000000000000000000000000000000000000000080", "0000000000000000000000000000000000000000000000000000000000000000",
    ),
  ]
  let fe = Fe::zero()
  for pair in cases {
    fe_from_bytes(fe, wb_from_hex(pair.0))
    @test.assert_eq(@hex.encode(fe_to_bytes(fe)), pair.1)
  }
}

///|
test "fe_from_bytes decodes unaligned odd-offset BytesView directly" {
  let u_hex = "e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c"
  let u = wb_from_hex(u_hex)
  let fe_ref = Fe::zero()
  fe_from_bytes(fe_ref, u)
  let expected = fe_to_bytes(fe_ref)
  let fe = Fe::zero()
  for off in [1, 3, 5, 7] {
    let buf = FixedArray::make(48, b'\x5a')
    buf.blit_from_bytes(off, u, 0, 32)
    let backing = buf.unsafe_reinterpret_as_bytes()
    fe_from_bytes(fe, backing[off:off + 32])
    @test.assert_eq(fe_to_bytes(fe), expected)
  }
}

///|
test "field arithmetic identities and aliasing" {
  let a = Fe::zero()
  let b = Fe::zero()
  let c = Fe::zero()
  let d = Fe::zero()
  let e = Fe::zero()

  // a = p - 1 (= -1 mod p), b = p - 2 (= -2 mod p)
  fe_from_bytes(
    a,
    wb_from_hex(
      "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    ),
  )
  fe_from_bytes(
    b,
    wb_from_hex(
      "ebffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    ),
  )

  // (-1) + (-1) = -2 = p - 2
  fe_add(c, a, a)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "ebffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )

  // (-1) - (-1) = 0
  fe_sub(c, a, a)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0000000000000000000000000000000000000000000000000000000000000000",
  )

  // (-1) * (-1) = 1
  fe_mul(c, a, a)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0100000000000000000000000000000000000000000000000000000000000000",
  )

  // (-2)^2 = 4 (both non-aliased and aliased)
  fe_square(c, b)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0400000000000000000000000000000000000000000000000000000000000000",
  )
  fe_copy(d, b)
  fe_square(d, d)
  @test.assert_eq(fe_to_bytes(d), fe_to_bytes(c))

  // Aliased mul: d = d * b = 4 * (-2) = -8 = p - 8 = 2^255 - 27 = 0xe5ff...7f
  fe_mul(d, d, b)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "e5ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )

  // a24 * 1 = 121665 = 0x01db41 (little-endian: 41 db 01 00...)
  fe_mul_a24(c, Fe::one())
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "41db010000000000000000000000000000000000000000000000000000000000",
  )

  // (a - b) * a24 == a24 * (1)
  fe_sub(c, a, b)
  fe_mul_a24(d, c)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "41db010000000000000000000000000000000000000000000000000000000000",
  )

  // Inversion: x * x^(-1) == 1, and 0^(-1) == 0
  let x = Fe::zero()
  fe_from_bytes(
    x,
    wb_from_hex(
      "e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c",
    ),
  )
  fe_inv(c, x)
  fe_mul(d, x, c)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "0100000000000000000000000000000000000000000000000000000000000000",
  )
  fe_inv(e, Fe::zero())
  @test.assert_eq(
    @hex.encode(fe_to_bytes(e)),
    "0000000000000000000000000000000000000000000000000000000000000000",
  )

  // cswap: swap=0 leaves unchanged, swap=1 swaps, self-swap is a no-op
  let orig_a = fe_to_bytes(a)
  let orig_b = fe_to_bytes(b)
  fe_cswap(a, b, 0)
  @test.assert_eq(fe_to_bytes(a), orig_a)
  @test.assert_eq(fe_to_bytes(b), orig_b)
  fe_cswap(a, b, 1)
  @test.assert_eq(fe_to_bytes(a), orig_b)
  @test.assert_eq(fe_to_bytes(b), orig_a)
  fe_cswap(a, a, 1)
  @test.assert_eq(fe_to_bytes(a), orig_b)

  // fe_sub with a < b (negative/borrow path)
  fe_sub(c, Fe::zero(), Fe::one())
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  // (p - 2) - (p - 1) == p - 1
  fe_from_bytes(
    a,
    wb_from_hex(
      "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    ),
  )
  fe_from_bytes(
    b,
    wb_from_hex(
      "ebffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    ),
  )
  fe_sub(c, b, a)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )

  // Unreduced sums at p, 2p - 1, 2p, 2p + 1 reduce canonically in fe_to_bytes
  fe_add(c, a, Fe::one()) // (p - 1) + 1 = p == 0
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0000000000000000000000000000000000000000000000000000000000000000",
  )
  let two_pm1 = Fe::zero()
  fe_add(two_pm1, a, a) // 2p - 2
  fe_add(c, two_pm1, Fe::one()) // 2p - 1 == p - 1
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  fe_add(c, c, Fe::one()) // 2p == 0
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0000000000000000000000000000000000000000000000000000000000000000",
  )
  fe_add(c, c, Fe::one()) // 2p + 1 == 1
  @test.assert_eq(
    @hex.encode(fe_to_bytes(c)),
    "0100000000000000000000000000000000000000000000000000000000000000",
  )

  // Additional aliasing: out == b, out == a == b, fe_mul_a24(d, d), fe_inv(x, x)
  fe_copy(d, b) // d = -2
  fe_mul(d, a, d) // (-1) * (-2) = 2
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "0200000000000000000000000000000000000000000000000000000000000000",
  )
  fe_mul(d, d, d) // 2 * 2 = 4
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "0400000000000000000000000000000000000000000000000000000000000000",
  )
  fe_copy(d, Fe::one())
  fe_mul_a24(d, d)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "41db010000000000000000000000000000000000000000000000000000000000",
  )
  let x_inv_alias = Fe::zero()
  fe_copy(x_inv_alias, x)
  fe_inv(x_inv_alias, x_inv_alias)
  fe_mul(d, x, x_inv_alias)
  @test.assert_eq(
    @hex.encode(fe_to_bytes(d)),
    "0100000000000000000000000000000000000000000000000000000000000000",
  )
}

///|
test "RFC 7748 section 5.2 iterated X25519 (1 and 1000 iterations)" {
  let mut k = x25519_basepoint
  let mut u = x25519_basepoint
  for i in 1..<=1000 {
    let next = x25519_scalar_mult(k, u)
    u = k
    k = next
    if i == 1 {
      @test.assert_eq(
        @hex.encode(k),
        "422c8e7a6227d7bca1350b3e2bb7279f7897b87bb6854b783c60e80311ae3079",
      )
    }
  }
  @test.assert_eq(
    @hex.encode(k),
    "684cf59ba83309552800ef566f2f4d3c1c3887c49360e3875f2eb94d99532c51",
  )
}
