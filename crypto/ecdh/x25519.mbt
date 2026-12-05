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
/// Alignment-safe little-endian 64-bit load from `Bytes`.
#inline
fn read_u64_le_bytes(src : Bytes, off : Int32) -> UInt64 {
  src.unsafe_get(off).to_uint64() |
  (src.unsafe_get(off + 1).to_uint64() << 8) |
  (src.unsafe_get(off + 2).to_uint64() << 16) |
  (src.unsafe_get(off + 3).to_uint64() << 24) |
  (src.unsafe_get(off + 4).to_uint64() << 32) |
  (src.unsafe_get(off + 5).to_uint64() << 40) |
  (src.unsafe_get(off + 6).to_uint64() << 48) |
  (src.unsafe_get(off + 7).to_uint64() << 56)
}

///|
/// Alignment-safe little-endian 64-bit store to `FixedArray[Byte]`.
#inline
fn write_u64_le_fixed(dst : FixedArray[Byte], off : Int32, v : UInt64) -> Unit {
  dst.unsafe_set(off, v.to_byte())
  dst.unsafe_set(off + 1, (v >> 8).to_byte())
  dst.unsafe_set(off + 2, (v >> 16).to_byte())
  dst.unsafe_set(off + 3, (v >> 24).to_byte())
  dst.unsafe_set(off + 4, (v >> 32).to_byte())
  dst.unsafe_set(off + 5, (v >> 40).to_byte())
  dst.unsafe_set(off + 6, (v >> 48).to_byte())
  dst.unsafe_set(off + 7, (v >> 56).to_byte())
}

///|
/// RFC 7748 Section 4.1 basepoint u-coordinate (`u = 9`, little-endian).
let x25519_basepoint : Bytes = b"\x09\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"

///|
/// Repeatedly square `a` `n` times and write the result into `out`.
/// `out` and `a` may alias.
fn fe_square_n(out : Fe, a : Fe, n : Int32) -> Unit {
  fe_square(out, a)
  for _ in 1..<n {
    fe_square(out, out)
  }
}

///|
/// Compute `out = z^(p - 2) mod p` where `p = 2^255 - 19`, using the standard
/// constant-time addition chain (254 squarings, 11 multiplications).
/// When `z == 0`, returns `0`.
fn fe_inv(out : Fe, z : Fe) -> Unit {
  let t0 = Fe::zero()
  let t1 = Fe::zero()
  let t2 = Fe::zero()
  let t3 = Fe::zero()

  fe_square(t0, z) // 2
  fe_square(t1, t0) // 4
  fe_square(t1, t1) // 8
  fe_mul(t1, z, t1) // 9
  fe_mul(t0, t0, t1) // 11 = 0b01011
  fe_square(t2, t0) // 22
  fe_mul(t1, t1, t2) // 31 = 2^5 - 1

  fe_square_n(t2, t1, 5)
  fe_mul(t1, t2, t1) // 2^10 - 1

  fe_square_n(t2, t1, 10)
  fe_mul(t2, t2, t1) // 2^20 - 1

  fe_square_n(t3, t2, 20)
  fe_mul(t2, t3, t2) // 2^40 - 1

  fe_square_n(t2, t2, 10)
  fe_mul(t1, t2, t1) // 2^50 - 1

  fe_square_n(t2, t1, 50)
  fe_mul(t2, t2, t1) // 2^100 - 1

  fe_square_n(t3, t2, 100)
  fe_mul(t2, t3, t2) // 2^200 - 1

  fe_square_n(t2, t2, 50)
  fe_mul(t2, t2, t1) // 2^250 - 1

  fe_square_n(t2, t2, 5) // 2^255 - 32
  fe_mul(out, t2, t0) // 2^255 - 21 = p - 2
  fe_zeroize(t0)
  fe_zeroize(t1)
  fe_zeroize(t2)
  fe_zeroize(t3)
}

///|
/// Compute the RFC 7748 Section 5 X25519 scalar multiplication `X25519(k, u)`.
///
/// Both `scalar` and `u_bytes` must be 32 bytes. `scalar` is clamped on a
/// temporary copy (leaving `scalar` unchanged), and bit 255 of `u_bytes` is
/// masked off during field decoding.
fn x25519_scalar_mult(scalar : Bytes, u_bytes : BytesView) -> Bytes {
  if scalar.length() != X25519_KEY_LEN || u_bytes.length() != X25519_KEY_LEN {
    abort("ecdh: expected 32-byte X25519 inputs")
  }
  let e = FixedArray::make(X25519_KEY_LEN, b'\x00')
  e.blit_from_bytes(0, scalar, 0, X25519_KEY_LEN)
  // RFC 7748 Section 5 scalar clamping.
  // SAFETY: `e.length() == X25519_KEY_LEN == 32`.
  e.unsafe_set(0, e.unsafe_get(0) & b'\xf8')
  e.unsafe_set(31, (e.unsafe_get(31) & b'\x7f') | b'\x40')

  let x_1 = Fe::zero()
  fe_from_bytes(x_1, u_bytes)
  let x_2 = Fe::one()
  let z_2 = Fe::zero()
  let x_3 = Fe::zero()
  fe_copy(x_3, x_1)
  let z_3 = Fe::one()

  let a = Fe::zero()
  let aa = Fe::zero()
  let b = Fe::zero()
  let bb = Fe::zero()
  let e_fe = Fe::zero()
  let c = Fe::zero()
  let d = Fe::zero()
  let da = Fe::zero()
  let cb = Fe::zero()
  let t0 = Fe::zero()
  let t1 = Fe::zero()

  let mut swap = 0
  let mut t = 254
  while t >= 0 {
    // SAFETY: `0 <= t <= 254`, so `0 <= (t >> 3) <= 31 < e.length()`.
    let k_t = (e.unsafe_get(t >> 3).to_int() >> (t & 7)) & 1
    swap = swap ^ k_t
    fe_cswap(x_2, x_3, swap)
    fe_cswap(z_2, z_3, swap)
    swap = k_t

    fe_add(a, x_2, z_2) // A = x_2 + z_2
    fe_square(aa, a) // AA = A^2
    fe_sub(b, x_2, z_2) // B = x_2 - z_2
    fe_square(bb, b) // BB = B^2
    fe_sub(e_fe, aa, bb) // E = AA - BB
    fe_add(c, x_3, z_3) // C = x_3 + z_3
    fe_sub(d, x_3, z_3) // D = x_3 - z_3
    fe_mul(da, d, a) // DA = D * A
    fe_mul(cb, c, b) // CB = C * B
    fe_add(t0, da, cb) // DA + CB
    fe_square(x_3, t0) // x_3 = (DA + CB)^2
    fe_sub(t0, da, cb) // DA - CB
    fe_square(t1, t0) // (DA - CB)^2
    fe_mul(z_3, x_1, t1) // z_3 = x_1 * (DA - CB)^2
    fe_mul(x_2, aa, bb) // x_2 = AA * BB
    fe_mul_a24(t0, e_fe) // a24 * E
    fe_add(t1, aa, t0) // AA + a24 * E
    fe_mul(z_2, e_fe, t1) // z_2 = E * (AA + a24 * E)
    t -= 1
  }
  fe_cswap(x_2, x_3, swap)
  fe_cswap(z_2, z_3, swap)

  for i in 0..<X25519_KEY_LEN {
    // SAFETY: `0 <= i < 32 == e.length()`.
    e.unsafe_set(i, b'\x00')
  }

  fe_inv(t0, z_2)
  fe_mul(t1, x_2, t0)
  let out = fe_to_bytes(t1)
  fe_zeroize(x_1)
  fe_zeroize(x_2)
  fe_zeroize(z_2)
  fe_zeroize(x_3)
  fe_zeroize(z_3)
  fe_zeroize(a)
  fe_zeroize(aa)
  fe_zeroize(b)
  fe_zeroize(bb)
  fe_zeroize(e_fe)
  fe_zeroize(c)
  fe_zeroize(d)
  fe_zeroize(da)
  fe_zeroize(cb)
  fe_zeroize(t0)
  fe_zeroize(t1)
  out
}
