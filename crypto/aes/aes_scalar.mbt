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

// Bitsliced scalar AES implementation for `native`, `wasm-gc`, and `js`, using
// tower-field GF(((2^2)^2)^2) normal-basis arithmetic and SWAR 8x8 bit-matrix
// transposes.
//
// State layout: 8 bitplanes `q0..q7` (low 16 bits of each `UInt32`) in
// row-major order, where bit `4 * row + col` of `q_k` holds bit `k` of AES
// state byte `4 * col + row`. At the source level, every operation executes on
// all 16 bytes in parallel using pure bitwise arithmetic over the eight scalar
// bitplanes with no lookup tables, no secret-dependent branches, and no
// explicit scratch array or per-round tuple allocations.
//
// TODO(perf): Single-block SWAR bitslicing only uses 16 bits of each 32/64-bit
// register. For bulk CTR/GCM throughput in `crypto/cipher`, consider an
// internal 4-block parallel bitsliced path (packing 4 × 16 bits into `UInt64`
// bitplanes), or enabling `aes_v128.mbt` / hardware AES-CE / AES-NI on native
// when arch/feature gating is available.

///|
/// Transposes an 8x8 bit matrix stored in a 64-bit word (byte `j` bit `k` <->
/// byte `k` bit `j`) in 3 delta-swap steps (Hacker's Delight Fig. 7-2).
#cfg(not(target="wasm"))
#inline
fn transpose8x8(x_in : UInt64) -> UInt64 {
  let t0 = (x_in ^ (x_in >> 7)) & 0x00AA00AA00AA00AAUL
  let x1 = x_in ^ t0 ^ (t0 << 7)
  let t1 = (x1 ^ (x1 >> 14)) & 0x0000CCCC0000CCCCUL
  let x2 = x1 ^ t1 ^ (t1 << 14)
  let t2 = (x2 ^ (x2 >> 28)) & 0x00000000F0F0F0F0UL
  x2 ^ t2 ^ (t2 << 28)
}

///|
/// FIPS 197 `ShiftRows` on a single 16-bit row-major bitplane.
#cfg(not(target="wasm"))
#inline
fn shift_rows_plane(x : UInt32) -> UInt32 {
  (x & 0x000FU) |
  ((x & 0x00E0U) >> 1) |
  ((x & 0x0010U) << 3) |
  ((x & 0x0C00U) >> 2) |
  ((x & 0x0300U) << 2) |
  ((x & 0x8000U) >> 3) |
  ((x & 0x7000U) << 1)
}

///|
/// FIPS 197 `InvShiftRows` on a single 16-bit row-major bitplane.
#cfg(not(target="wasm"))
#inline
fn inv_shift_rows_plane(x : UInt32) -> UInt32 {
  (x & 0x000FU) |
  ((x & 0x0070U) << 1) |
  ((x & 0x0080U) >> 3) |
  ((x & 0x0C00U) >> 2) |
  ((x & 0x0300U) << 2) |
  ((x & 0x1000U) << 3) |
  ((x & 0xE000U) >> 1)
}

///|
/// Rotates rows within each column of a 16-bit row-major bitplane.
#cfg(not(target="wasm"))
#inline
fn rot_row1(x : UInt32) -> UInt32 {
  ((x >> 4) | (x << 12)) & 0xFFFFU
}

///|
#cfg(not(target="wasm"))
#inline
fn rot_row2(x : UInt32) -> UInt32 {
  ((x >> 8) | (x << 8)) & 0xFFFFU
}

///|
#cfg(not(target="wasm"))
#inline
fn rot_row3(x : UInt32) -> UInt32 {
  ((x >> 12) | (x << 4)) & 0xFFFFU
}

///|
/// Bitsliced `SubWord` on a little-endian 32-bit word via GF(((2^2)^2)^2)
/// inversion.
#cfg(not(target="wasm"))
fn sub_word_scalar(w : UInt32) -> UInt32 {
  let tr = transpose8x8(w.to_uint64())
  let b0 = (tr & 0xFUL).to_uint()
  let b1 = ((tr >> 8) & 0xFUL).to_uint()
  let b2 = ((tr >> 16) & 0xFUL).to_uint()
  let b3 = ((tr >> 24) & 0xFUL).to_uint()
  let b4 = ((tr >> 32) & 0xFUL).to_uint()
  let b5 = ((tr >> 40) & 0xFUL).to_uint()
  let b6 = ((tr >> 48) & 0xFUL).to_uint()
  let b7 = ((tr >> 56) & 0xFUL).to_uint()
  // Basis isomorphism GF(2^8) -> GF(((2^2)^2)^2).
  let t0 = b0 ^ b4
  let t1 = b0 ^ b1 ^ b6
  let t2 = b0 ^ b3 ^ b6
  let t3 = b0 ^ b2 ^ b3 ^ b4 ^ b6 ^ b7
  let t4 = b0 ^ b1 ^ b4
  let t5 = b0 ^ b2 ^ b3 ^ b5 ^ b6 ^ b7
  let t6 = b0 ^ b2 ^ b4 ^ b5
  let t7 = b0 ^ b2 ^ b3 ^ b5 ^ b7
  // GF(((2^2)^2)^2) inverse: norm N = aH*aL ^ nu*(aH ^ aL)^2.
  let s3 = t7 ^ t3
  let s2 = t6 ^ t2
  let s1 = t5 ^ t1
  let s0 = t4 ^ t0
  let ph_t = (t7 ^ t6) & (t3 ^ t2)
  let ph1 = ph_t ^ (t7 & t3)
  let ph0 = ph_t ^ (t6 & t2)
  let pl_t = (t5 ^ t4) & (t1 ^ t0)
  let pl1 = pl_t ^ (t5 & t1)
  let pl0 = pl_t ^ (t4 & t0)
  let ps_a1 = t7 ^ t5
  let ps_a0 = t6 ^ t4
  let ps_b1 = t3 ^ t1
  let ps_b0 = t2 ^ t0
  let ps_t = (ps_a1 ^ ps_a0) & (ps_b1 ^ ps_b0)
  let ps1 = ps_t ^ (ps_a1 & ps_b1)
  let ps0 = ps_t ^ (ps_a0 & ps_b0)
  let psw1 = ps1 ^ ps0
  let n3 = ph1 ^ psw1 ^ s3
  let n2 = ph0 ^ ps1 ^ (s2 ^ s3)
  let n1 = pl1 ^ psw1 ^ (s0 ^ s2)
  let n0 = pl0 ^ ps1 ^ (s1 ^ s3)
  let ns1 = n3 ^ n1
  let ns0 = n2 ^ n0
  let np_t = (n3 ^ n2) & (n1 ^ n0)
  let nn1 = np_t ^ (n3 & n1) ^ ns0 ^ ns1
  let nn0 = np_t ^ (n2 & n0) ^ ns0
  let inh_t = (n1 ^ n0) & (nn0 ^ nn1)
  let in3 = inh_t ^ (n1 & nn0)
  let in2 = inh_t ^ (n0 & nn1)
  let inl_t = (n3 ^ n2) & (nn0 ^ nn1)
  let in1 = inl_t ^ (n3 & nn0)
  let in0 = inl_t ^ (n2 & nn1)
  let rh_t = (t3 ^ t2) & (in3 ^ in2)
  let rh1 = rh_t ^ (t3 & in3)
  let rh0 = rh_t ^ (t2 & in2)
  let rl_t = (t1 ^ t0) & (in1 ^ in0)
  let rl1 = rl_t ^ (t1 & in1)
  let rl0 = rl_t ^ (t0 & in0)
  let rs_b1 = in3 ^ in1
  let rs_b0 = in2 ^ in0
  let rs_t = (ps_b1 ^ ps_b0) & (rs_b1 ^ rs_b0)
  let rs1 = rs_t ^ (ps_b1 & rs_b1)
  let rs0 = rs_t ^ (ps_b0 & rs_b0)
  let rsw1 = rs1 ^ rs0
  let r7 = rh1 ^ rsw1
  let r6 = rh0 ^ rs1
  let r5 = rl1 ^ rsw1
  let r4 = rl0 ^ rs1
  let lh_t = (t7 ^ t6) & (in3 ^ in2)
  let lh1 = lh_t ^ (t7 & in3)
  let lh0 = lh_t ^ (t6 & in2)
  let ll_t = (t5 ^ t4) & (in1 ^ in0)
  let ll1 = ll_t ^ (t5 & in1)
  let ll0 = ll_t ^ (t4 & in0)
  let ls_t = (ps_a1 ^ ps_a0) & (rs_b1 ^ rs_b0)
  let ls1 = ls_t ^ (ps_a1 & rs_b1)
  let ls0 = ls_t ^ (ps_a0 & rs_b0)
  let lsw1 = ls1 ^ ls0
  let r3 = lh1 ^ lsw1
  let r2 = lh0 ^ ls1
  let r1 = ll1 ^ lsw1
  let r0 = ll0 ^ ls1
  // Inverse basis isomorphism + AES affine transform (XOR 0x63).
  let mask = 0xFU
  let o0 = r1 ^ r2 ^ r3 ^ r4 ^ r6 ^ mask
  let o1 = r0 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7 ^ mask
  let o2 = r2 ^ r3 ^ r4 ^ r5 ^ r7
  let o3 = r0 ^ r1 ^ r3
  let o4 = r2 ^ r3 ^ r4 ^ r6 ^ r7
  let o5 = r0 ^ r2 ^ r4 ^ r5 ^ r6 ^ r7 ^ mask
  let o6 = r2 ^ r6 ^ mask
  let o7 = r1 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
  let packed = o0.to_uint64() |
    (o1.to_uint64() << 8) |
    (o2.to_uint64() << 16) |
    (o3.to_uint64() << 24) |
    (o4.to_uint64() << 32) |
    (o5.to_uint64() << 40) |
    (o6.to_uint64() << 48) |
    (o7.to_uint64() << 56)
  transpose8x8(packed).to_uint()
}

///|
/// Packs 4 little-endian column words into 8 row-major bitplanes at
/// `dst[dst_offset .. dst_offset + 8]` using SWAR 8x8 bit transposes.
#cfg(not(target="wasm"))
fn store_round_key_bs(
  dst : FixedArray[UInt32],
  dst_offset : Int32,
  w0 : UInt32,
  w1 : UInt32,
  w2 : UInt32,
  w3 : UInt32,
) -> Unit {
  let lo = (w0 & 0xFFU).to_uint64() |
    ((w1 & 0xFFU).to_uint64() << 8) |
    ((w2 & 0xFFU).to_uint64() << 16) |
    ((w3 & 0xFFU).to_uint64() << 24) |
    (((w0 >> 8) & 0xFFU).to_uint64() << 32) |
    (((w1 >> 8) & 0xFFU).to_uint64() << 40) |
    (((w2 >> 8) & 0xFFU).to_uint64() << 48) |
    (((w3 >> 8) & 0xFFU).to_uint64() << 56)
  let hi = ((w0 >> 16) & 0xFFU).to_uint64() |
    (((w1 >> 16) & 0xFFU).to_uint64() << 8) |
    (((w2 >> 16) & 0xFFU).to_uint64() << 16) |
    (((w3 >> 16) & 0xFFU).to_uint64() << 24) |
    (((w0 >> 24) & 0xFFU).to_uint64() << 32) |
    (((w1 >> 24) & 0xFFU).to_uint64() << 40) |
    (((w2 >> 24) & 0xFFU).to_uint64() << 48) |
    (((w3 >> 24) & 0xFFU).to_uint64() << 56)
  let t_lo = transpose8x8(lo)
  let t_hi = transpose8x8(hi)
  // SAFETY: callers prove `0 <= dst_offset && dst_offset + 8 <= dst.length()`.
  dst.unsafe_set(
    dst_offset,
    (t_lo & 0xFFUL).to_uint() | ((t_hi & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 1,
    ((t_lo >> 8) & 0xFFUL).to_uint() | (((t_hi >> 8) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 2,
    ((t_lo >> 16) & 0xFFUL).to_uint() | (((t_hi >> 16) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 3,
    ((t_lo >> 24) & 0xFFUL).to_uint() | (((t_hi >> 24) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 4,
    ((t_lo >> 32) & 0xFFUL).to_uint() | (((t_hi >> 32) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 5,
    ((t_lo >> 40) & 0xFFUL).to_uint() | (((t_hi >> 40) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 6,
    ((t_lo >> 48) & 0xFFUL).to_uint() | (((t_hi >> 48) & 0xFFUL).to_uint() << 8),
  )
  dst.unsafe_set(
    dst_offset + 7,
    ((t_lo >> 56) & 0xFFUL).to_uint() | (((t_hi >> 56) & 0xFFUL).to_uint() << 8),
  )
}

///|
/// Expands `key` into `(rounds + 1) * 8` bitsliced round-key bitplanes.
#cfg(not(target="wasm"))
fn expand_key_scalar(key : BytesView, rounds : Int32) -> FixedArray[UInt32] {
  let words = expand_key_words(key, rounds, sub_word_scalar)
  let num_keys = rounds + 1
  let round_keys = FixedArray::make(num_keys * 8, 0U)
  for r in 0..<num_keys {
    let base = r * 4
    // SAFETY: `0 <= r < num_keys`, so `0 <= base && base + 3 < words.length()`
    // and `0 <= r * 8 && r * 8 + 8 <= round_keys.length()`.
    store_round_key_bs(
      round_keys,
      r * 8,
      words.unsafe_get(base),
      words.unsafe_get(base + 1),
      words.unsafe_get(base + 2),
      words.unsafe_get(base + 3),
    )
  }
  round_keys
}

///|
/// Stores 8 row-major bitplanes back into a 16-byte column-major block via
/// SWAR 8x8 bit transposes.
#cfg(not(target="wasm"))
#inline
fn store_block_bs(
  block : MutArrayView[Byte],
  q0 : UInt32,
  q1 : UInt32,
  q2 : UInt32,
  q3 : UInt32,
  q4 : UInt32,
  q5 : UInt32,
  q6 : UInt32,
  q7 : UInt32,
) -> Unit {
  let s_lo = (q0 & 0xFFU).to_uint64() |
    ((q1 & 0xFFU).to_uint64() << 8) |
    ((q2 & 0xFFU).to_uint64() << 16) |
    ((q3 & 0xFFU).to_uint64() << 24) |
    ((q4 & 0xFFU).to_uint64() << 32) |
    ((q5 & 0xFFU).to_uint64() << 40) |
    ((q6 & 0xFFU).to_uint64() << 48) |
    ((q7 & 0xFFU).to_uint64() << 56)
  let s_hi = ((q0 >> 8) & 0xFFU).to_uint64() |
    (((q1 >> 8) & 0xFFU).to_uint64() << 8) |
    (((q2 >> 8) & 0xFFU).to_uint64() << 16) |
    (((q3 >> 8) & 0xFFU).to_uint64() << 24) |
    (((q4 >> 8) & 0xFFU).to_uint64() << 32) |
    (((q5 >> 8) & 0xFFU).to_uint64() << 40) |
    (((q6 >> 8) & 0xFFU).to_uint64() << 48) |
    (((q7 >> 8) & 0xFFU).to_uint64() << 56)
  let u_lo = transpose8x8(s_lo)
  let u_hi = transpose8x8(s_hi)
  // SAFETY: callers prove `block.length() == 16`, so indices `0..15` are in bounds.
  block.unsafe_set(0, u_lo.to_byte())
  block.unsafe_set(4, (u_lo >> 8).to_byte())
  block.unsafe_set(8, (u_lo >> 16).to_byte())
  block.unsafe_set(12, (u_lo >> 24).to_byte())
  block.unsafe_set(1, (u_lo >> 32).to_byte())
  block.unsafe_set(5, (u_lo >> 40).to_byte())
  block.unsafe_set(9, (u_lo >> 48).to_byte())
  block.unsafe_set(13, (u_lo >> 56).to_byte())
  block.unsafe_set(2, u_hi.to_byte())
  block.unsafe_set(6, (u_hi >> 8).to_byte())
  block.unsafe_set(10, (u_hi >> 16).to_byte())
  block.unsafe_set(14, (u_hi >> 24).to_byte())
  block.unsafe_set(3, (u_hi >> 32).to_byte())
  block.unsafe_set(7, (u_hi >> 40).to_byte())
  block.unsafe_set(11, (u_hi >> 48).to_byte())
  block.unsafe_set(15, (u_hi >> 56).to_byte())
}

///|
/// Encrypts one 16-byte block in place using bitsliced scalar operations.
#cfg(not(target="wasm"))
fn encrypt_block_scalar(
  round_keys : FixedArray[UInt32],
  rounds : Int32,
  block : MutArrayView[Byte],
) -> Unit {
  // SAFETY: callers prove `block.length() == 16`, so indices `0..15` are in bounds.
  let lo = block.unsafe_get(0).to_uint64() |
    (block.unsafe_get(4).to_uint64() << 8) |
    (block.unsafe_get(8).to_uint64() << 16) |
    (block.unsafe_get(12).to_uint64() << 24) |
    (block.unsafe_get(1).to_uint64() << 32) |
    (block.unsafe_get(5).to_uint64() << 40) |
    (block.unsafe_get(9).to_uint64() << 48) |
    (block.unsafe_get(13).to_uint64() << 56)
  let hi = block.unsafe_get(2).to_uint64() |
    (block.unsafe_get(6).to_uint64() << 8) |
    (block.unsafe_get(10).to_uint64() << 16) |
    (block.unsafe_get(14).to_uint64() << 24) |
    (block.unsafe_get(3).to_uint64() << 32) |
    (block.unsafe_get(7).to_uint64() << 40) |
    (block.unsafe_get(11).to_uint64() << 48) |
    (block.unsafe_get(15).to_uint64() << 56)
  let t_lo = transpose8x8(lo)
  let t_hi = transpose8x8(hi)
  // SAFETY: `rounds` is 10, 12, or 14 and `round_keys.length() == (rounds + 1) * 8`,
  // so `0 <= r * 8 && r * 8 + 7 < round_keys.length()` for every `r` in `0..=rounds`.
  let mut q0 = ((t_lo & 0xFFUL).to_uint() | ((t_hi & 0xFFUL).to_uint() << 8)) ^
    round_keys.unsafe_get(0)
  let mut q1 = (
      ((t_lo >> 8) & 0xFFUL).to_uint() | (((t_hi >> 8) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(1)
  let mut q2 = (
      ((t_lo >> 16) & 0xFFUL).to_uint() |
      (((t_hi >> 16) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(2)
  let mut q3 = (
      ((t_lo >> 24) & 0xFFUL).to_uint() |
      (((t_hi >> 24) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(3)
  let mut q4 = (
      ((t_lo >> 32) & 0xFFUL).to_uint() |
      (((t_hi >> 32) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(4)
  let mut q5 = (
      ((t_lo >> 40) & 0xFFUL).to_uint() |
      (((t_hi >> 40) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(5)
  let mut q6 = (
      ((t_lo >> 48) & 0xFFUL).to_uint() |
      (((t_hi >> 48) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(6)
  let mut q7 = (
      ((t_lo >> 56) & 0xFFUL).to_uint() |
      (((t_hi >> 56) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(7)
  let mask = 0xFFFFU
  for r in 1..<=rounds {
    // SubBytes: GF(2^8) -> GF(((2^2)^2)^2) -> inverse -> affine transform.
    let t0 = q0 ^ q4
    let t1 = q0 ^ q1 ^ q6
    let t2 = q0 ^ q3 ^ q6
    let t3 = q0 ^ q2 ^ q3 ^ q4 ^ q6 ^ q7
    let t4 = q0 ^ q1 ^ q4
    let t5 = q0 ^ q2 ^ q3 ^ q5 ^ q6 ^ q7
    let t6 = q0 ^ q2 ^ q4 ^ q5
    let t7 = q0 ^ q2 ^ q3 ^ q5 ^ q7
    let s3 = t7 ^ t3
    let s2 = t6 ^ t2
    let s1 = t5 ^ t1
    let s0 = t4 ^ t0
    let ph_t = (t7 ^ t6) & (t3 ^ t2)
    let ph1 = ph_t ^ (t7 & t3)
    let ph0 = ph_t ^ (t6 & t2)
    let pl_t = (t5 ^ t4) & (t1 ^ t0)
    let pl1 = pl_t ^ (t5 & t1)
    let pl0 = pl_t ^ (t4 & t0)
    let ps_a1 = t7 ^ t5
    let ps_a0 = t6 ^ t4
    let ps_b1 = t3 ^ t1
    let ps_b0 = t2 ^ t0
    let ps_t = (ps_a1 ^ ps_a0) & (ps_b1 ^ ps_b0)
    let ps1 = ps_t ^ (ps_a1 & ps_b1)
    let ps0 = ps_t ^ (ps_a0 & ps_b0)
    let psw1 = ps1 ^ ps0
    let n3 = ph1 ^ psw1 ^ s3
    let n2 = ph0 ^ ps1 ^ (s2 ^ s3)
    let n1 = pl1 ^ psw1 ^ (s0 ^ s2)
    let n0 = pl0 ^ ps1 ^ (s1 ^ s3)
    let ns1 = n3 ^ n1
    let ns0 = n2 ^ n0
    let np_t = (n3 ^ n2) & (n1 ^ n0)
    let nn1 = np_t ^ (n3 & n1) ^ ns0 ^ ns1
    let nn0 = np_t ^ (n2 & n0) ^ ns0
    let inh_t = (n1 ^ n0) & (nn0 ^ nn1)
    let in3 = inh_t ^ (n1 & nn0)
    let in2 = inh_t ^ (n0 & nn1)
    let inl_t = (n3 ^ n2) & (nn0 ^ nn1)
    let in1 = inl_t ^ (n3 & nn0)
    let in0 = inl_t ^ (n2 & nn1)
    let rh_t = (t3 ^ t2) & (in3 ^ in2)
    let rh1 = rh_t ^ (t3 & in3)
    let rh0 = rh_t ^ (t2 & in2)
    let rl_t = (t1 ^ t0) & (in1 ^ in0)
    let rl1 = rl_t ^ (t1 & in1)
    let rl0 = rl_t ^ (t0 & in0)
    let rs_b1 = in3 ^ in1
    let rs_b0 = in2 ^ in0
    let rs_t = (ps_b1 ^ ps_b0) & (rs_b1 ^ rs_b0)
    let rs1 = rs_t ^ (ps_b1 & rs_b1)
    let rs0 = rs_t ^ (ps_b0 & rs_b0)
    let rsw1 = rs1 ^ rs0
    let r7 = rh1 ^ rsw1
    let r6 = rh0 ^ rs1
    let r5 = rl1 ^ rsw1
    let r4 = rl0 ^ rs1
    let lh_t = (t7 ^ t6) & (in3 ^ in2)
    let lh1 = lh_t ^ (t7 & in3)
    let lh0 = lh_t ^ (t6 & in2)
    let ll_t = (t5 ^ t4) & (in1 ^ in0)
    let ll1 = ll_t ^ (t5 & in1)
    let ll0 = ll_t ^ (t4 & in0)
    let ls_t = (ps_a1 ^ ps_a0) & (rs_b1 ^ rs_b0)
    let ls1 = ls_t ^ (ps_a1 & rs_b1)
    let ls0 = ls_t ^ (ps_a0 & rs_b0)
    let lsw1 = ls1 ^ ls0
    let r3 = lh1 ^ lsw1
    let r2 = lh0 ^ ls1
    let r1 = ll1 ^ lsw1
    let r0 = ll0 ^ ls1
    // ShiftRows applied to SubBytes output.
    let sr0 = shift_rows_plane(r1 ^ r2 ^ r3 ^ r4 ^ r6 ^ mask)
    let sr1 = shift_rows_plane(r0 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7 ^ mask)
    let sr2 = shift_rows_plane(r2 ^ r3 ^ r4 ^ r5 ^ r7)
    let sr3 = shift_rows_plane(r0 ^ r1 ^ r3)
    let sr4 = shift_rows_plane(r2 ^ r3 ^ r4 ^ r6 ^ r7)
    let sr5 = shift_rows_plane(r0 ^ r2 ^ r4 ^ r5 ^ r6 ^ r7 ^ mask)
    let sr6 = shift_rows_plane(r2 ^ r6 ^ mask)
    let sr7 = shift_rows_plane(r1 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7)
    let base = r * 8
    if r < rounds {
      // MixColumns + AddRoundKey.
      let r1_0 = rot_row1(sr0)
      let r1_1 = rot_row1(sr1)
      let r1_2 = rot_row1(sr2)
      let r1_3 = rot_row1(sr3)
      let r1_4 = rot_row1(sr4)
      let r1_5 = rot_row1(sr5)
      let r1_6 = rot_row1(sr6)
      let r1_7 = rot_row1(sr7)
      let d0 = sr0 ^ r1_0
      let d1 = sr1 ^ r1_1
      let d2 = sr2 ^ r1_2
      let d3 = sr3 ^ r1_3
      let d4 = sr4 ^ r1_4
      let d5 = sr5 ^ r1_5
      let d6 = sr6 ^ r1_6
      let d7 = sr7 ^ r1_7
      q0 = d7 ^
        r1_0 ^
        rot_row2(sr0) ^
        rot_row3(sr0) ^
        round_keys.unsafe_get(base)
      q1 = d0 ^
        d7 ^
        r1_1 ^
        rot_row2(sr1) ^
        rot_row3(sr1) ^
        round_keys.unsafe_get(base + 1)
      q2 = d1 ^
        r1_2 ^
        rot_row2(sr2) ^
        rot_row3(sr2) ^
        round_keys.unsafe_get(base + 2)
      q3 = d2 ^
        d7 ^
        r1_3 ^
        rot_row2(sr3) ^
        rot_row3(sr3) ^
        round_keys.unsafe_get(base + 3)
      q4 = d3 ^
        d7 ^
        r1_4 ^
        rot_row2(sr4) ^
        rot_row3(sr4) ^
        round_keys.unsafe_get(base + 4)
      q5 = d4 ^
        r1_5 ^
        rot_row2(sr5) ^
        rot_row3(sr5) ^
        round_keys.unsafe_get(base + 5)
      q6 = d5 ^
        r1_6 ^
        rot_row2(sr6) ^
        rot_row3(sr6) ^
        round_keys.unsafe_get(base + 6)
      q7 = d6 ^
        r1_7 ^
        rot_row2(sr7) ^
        rot_row3(sr7) ^
        round_keys.unsafe_get(base + 7)
    } else {
      q0 = sr0 ^ round_keys.unsafe_get(base)
      q1 = sr1 ^ round_keys.unsafe_get(base + 1)
      q2 = sr2 ^ round_keys.unsafe_get(base + 2)
      q3 = sr3 ^ round_keys.unsafe_get(base + 3)
      q4 = sr4 ^ round_keys.unsafe_get(base + 4)
      q5 = sr5 ^ round_keys.unsafe_get(base + 5)
      q6 = sr6 ^ round_keys.unsafe_get(base + 6)
      q7 = sr7 ^ round_keys.unsafe_get(base + 7)
    }
  }
  store_block_bs(block, q0, q1, q2, q3, q4, q5, q6, q7)
}

///|
/// Decrypts one 16-byte block in place using bitsliced scalar operations
/// (FIPS 197 §5.3 Inverse Cipher).
#cfg(not(target="wasm"))
fn decrypt_block_scalar(
  round_keys : FixedArray[UInt32],
  rounds : Int32,
  block : MutArrayView[Byte],
) -> Unit {
  // SAFETY: callers prove `block.length() == 16`, so indices `0..15` are in bounds.
  let lo = block.unsafe_get(0).to_uint64() |
    (block.unsafe_get(4).to_uint64() << 8) |
    (block.unsafe_get(8).to_uint64() << 16) |
    (block.unsafe_get(12).to_uint64() << 24) |
    (block.unsafe_get(1).to_uint64() << 32) |
    (block.unsafe_get(5).to_uint64() << 40) |
    (block.unsafe_get(9).to_uint64() << 48) |
    (block.unsafe_get(13).to_uint64() << 56)
  let hi = block.unsafe_get(2).to_uint64() |
    (block.unsafe_get(6).to_uint64() << 8) |
    (block.unsafe_get(10).to_uint64() << 16) |
    (block.unsafe_get(14).to_uint64() << 24) |
    (block.unsafe_get(3).to_uint64() << 32) |
    (block.unsafe_get(7).to_uint64() << 40) |
    (block.unsafe_get(11).to_uint64() << 48) |
    (block.unsafe_get(15).to_uint64() << 56)
  let t_lo = transpose8x8(lo)
  let t_hi = transpose8x8(hi)
  let last = rounds * 8
  // SAFETY: `rounds` is 10, 12, or 14 and `round_keys.length() == (rounds + 1) * 8`,
  // so `0 <= r * 8 && r * 8 + 7 < round_keys.length()` for every `r` in `0..=rounds`.
  let mut q0 = ((t_lo & 0xFFUL).to_uint() | ((t_hi & 0xFFUL).to_uint() << 8)) ^
    round_keys.unsafe_get(last)
  let mut q1 = (
      ((t_lo >> 8) & 0xFFUL).to_uint() | (((t_hi >> 8) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 1)
  let mut q2 = (
      ((t_lo >> 16) & 0xFFUL).to_uint() |
      (((t_hi >> 16) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 2)
  let mut q3 = (
      ((t_lo >> 24) & 0xFFUL).to_uint() |
      (((t_hi >> 24) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 3)
  let mut q4 = (
      ((t_lo >> 32) & 0xFFUL).to_uint() |
      (((t_hi >> 32) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 4)
  let mut q5 = (
      ((t_lo >> 40) & 0xFFUL).to_uint() |
      (((t_hi >> 40) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 5)
  let mut q6 = (
      ((t_lo >> 48) & 0xFFUL).to_uint() |
      (((t_hi >> 48) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 6)
  let mut q7 = (
      ((t_lo >> 56) & 0xFFUL).to_uint() |
      (((t_hi >> 56) & 0xFFUL).to_uint() << 8)
    ) ^
    round_keys.unsafe_get(last + 7)
  let mask = 0xFFFFU
  for r = rounds - 1; r >= 0; r = r - 1 {
    // InvShiftRows + undo AES affine constant 0x63.
    let b0 = inv_shift_rows_plane(q0) ^ mask
    let b1 = inv_shift_rows_plane(q1) ^ mask
    let b2 = inv_shift_rows_plane(q2)
    let b3 = inv_shift_rows_plane(q3)
    let b4 = inv_shift_rows_plane(q4)
    let b5 = inv_shift_rows_plane(q5) ^ mask
    let b6 = inv_shift_rows_plane(q6) ^ mask
    let b7 = inv_shift_rows_plane(q7)
    // Inverse linear AES affine + basis isomorphism GF(2^8) -> GF(((2^2)^2)^2).
    let t0 = b1 ^ b2 ^ b3 ^ b5 ^ b6 ^ b7
    let t1 = b2 ^ b6 ^ b7
    let t2 = b3 ^ b5 ^ b7
    let t3 = b1 ^ b5
    let t4 = b0 ^ b1 ^ b2 ^ b5 ^ b7
    let t5 = b2 ^ b3 ^ b4 ^ b5 ^ b6 ^ b7
    let t6 = b3 ^ b5 ^ b6 ^ b7
    let t7 = b0 ^ b2 ^ b4 ^ b6 ^ b7
    // GF(((2^2)^2)^2) inverse.
    let s3 = t7 ^ t3
    let s2 = t6 ^ t2
    let s1 = t5 ^ t1
    let s0 = t4 ^ t0
    let ph_t = (t7 ^ t6) & (t3 ^ t2)
    let ph1 = ph_t ^ (t7 & t3)
    let ph0 = ph_t ^ (t6 & t2)
    let pl_t = (t5 ^ t4) & (t1 ^ t0)
    let pl1 = pl_t ^ (t5 & t1)
    let pl0 = pl_t ^ (t4 & t0)
    let ps_a1 = t7 ^ t5
    let ps_a0 = t6 ^ t4
    let ps_b1 = t3 ^ t1
    let ps_b0 = t2 ^ t0
    let ps_t = (ps_a1 ^ ps_a0) & (ps_b1 ^ ps_b0)
    let ps1 = ps_t ^ (ps_a1 & ps_b1)
    let ps0 = ps_t ^ (ps_a0 & ps_b0)
    let psw1 = ps1 ^ ps0
    let n3 = ph1 ^ psw1 ^ s3
    let n2 = ph0 ^ ps1 ^ (s2 ^ s3)
    let n1 = pl1 ^ psw1 ^ (s0 ^ s2)
    let n0 = pl0 ^ ps1 ^ (s1 ^ s3)
    let ns1 = n3 ^ n1
    let ns0 = n2 ^ n0
    let np_t = (n3 ^ n2) & (n1 ^ n0)
    let nn1 = np_t ^ (n3 & n1) ^ ns0 ^ ns1
    let nn0 = np_t ^ (n2 & n0) ^ ns0
    let inh_t = (n1 ^ n0) & (nn0 ^ nn1)
    let in3 = inh_t ^ (n1 & nn0)
    let in2 = inh_t ^ (n0 & nn1)
    let inl_t = (n3 ^ n2) & (nn0 ^ nn1)
    let in1 = inl_t ^ (n3 & nn0)
    let in0 = inl_t ^ (n2 & nn1)
    let rh_t = (t3 ^ t2) & (in3 ^ in2)
    let rh1 = rh_t ^ (t3 & in3)
    let rh0 = rh_t ^ (t2 & in2)
    let rl_t = (t1 ^ t0) & (in1 ^ in0)
    let rl1 = rl_t ^ (t1 & in1)
    let rl0 = rl_t ^ (t0 & in0)
    let rs_b1 = in3 ^ in1
    let rs_b0 = in2 ^ in0
    let rs_t = (ps_b1 ^ ps_b0) & (rs_b1 ^ rs_b0)
    let rs1 = rs_t ^ (ps_b1 & rs_b1)
    let rs0 = rs_t ^ (ps_b0 & rs_b0)
    let rsw1 = rs1 ^ rs0
    let r7 = rh1 ^ rsw1
    let r6 = rh0 ^ rs1
    let r5 = rl1 ^ rsw1
    let r4 = rl0 ^ rs1
    let lh_t = (t7 ^ t6) & (in3 ^ in2)
    let lh1 = lh_t ^ (t7 & in3)
    let lh0 = lh_t ^ (t6 & in2)
    let ll_t = (t5 ^ t4) & (in1 ^ in0)
    let ll1 = ll_t ^ (t5 & in1)
    let ll0 = ll_t ^ (t4 & in0)
    let ls_t = (ps_a1 ^ ps_a0) & (rs_b1 ^ rs_b0)
    let ls1 = ls_t ^ (ps_a1 & rs_b1)
    let ls0 = ls_t ^ (ps_a0 & rs_b0)
    let lsw1 = ls1 ^ ls0
    let r3 = lh1 ^ lsw1
    let r2 = lh0 ^ ls1
    let r1 = ll1 ^ lsw1
    let r0 = ll0 ^ ls1
    // Inverse basis isomorphism + AddRoundKey.
    let base = r * 8
    let a0 = r0 ^ r1 ^ r4 ^ r5 ^ r7 ^ round_keys.unsafe_get(base)
    let a1 = r0 ^ r4 ^ round_keys.unsafe_get(base + 1)
    let a2 = r0 ^ r1 ^ r3 ^ r4 ^ r6 ^ r7 ^ round_keys.unsafe_get(base + 2)
    let a3 = r0 ^ r1 ^ r2 ^ r4 ^ round_keys.unsafe_get(base + 3)
    let a4 = r1 ^ r4 ^ r5 ^ r7 ^ round_keys.unsafe_get(base + 4)
    let a5 = r1 ^ r3 ^ r4 ^ r7 ^ round_keys.unsafe_get(base + 5)
    let a6 = r5 ^ r7 ^ round_keys.unsafe_get(base + 6)
    let a7 = r0 ^ r2 ^ r5 ^ r6 ^ round_keys.unsafe_get(base + 7)
    if r > 0 {
      // InvMixColumns(a) = MixColumns(a ^ 4 * (a ^ rot_row2(a))).
      let d0 = a0 ^ rot_row2(a0)
      let d1 = a1 ^ rot_row2(a1)
      let d2 = a2 ^ rot_row2(a2)
      let d3 = a3 ^ rot_row2(a3)
      let d4 = a4 ^ rot_row2(a4)
      let d5 = a5 ^ rot_row2(a5)
      let d6 = a6 ^ rot_row2(a6)
      let d7 = a7 ^ rot_row2(a7)
      let x2_0 = d7
      let x2_1 = d0 ^ d7
      let x2_2 = d1
      let x2_3 = d2 ^ d7
      let x2_4 = d3 ^ d7
      let x2_5 = d4
      let x2_6 = d5
      let x2_7 = d6
      let p0 = a0 ^ x2_7
      let p1 = a1 ^ (x2_0 ^ x2_7)
      let p2 = a2 ^ x2_1
      let p3 = a3 ^ (x2_2 ^ x2_7)
      let p4 = a4 ^ (x2_3 ^ x2_7)
      let p5 = a5 ^ x2_4
      let p6 = a6 ^ x2_5
      let p7 = a7 ^ x2_6
      let r1_0 = rot_row1(p0)
      let r1_1 = rot_row1(p1)
      let r1_2 = rot_row1(p2)
      let r1_3 = rot_row1(p3)
      let r1_4 = rot_row1(p4)
      let r1_5 = rot_row1(p5)
      let r1_6 = rot_row1(p6)
      let r1_7 = rot_row1(p7)
      let m0 = p0 ^ r1_0
      let m1 = p1 ^ r1_1
      let m2 = p2 ^ r1_2
      let m3 = p3 ^ r1_3
      let m4 = p4 ^ r1_4
      let m5 = p5 ^ r1_5
      let m6 = p6 ^ r1_6
      let m7 = p7 ^ r1_7
      q0 = m7 ^ r1_0 ^ rot_row2(p0) ^ rot_row3(p0)
      q1 = m0 ^ m7 ^ r1_1 ^ rot_row2(p1) ^ rot_row3(p1)
      q2 = m1 ^ r1_2 ^ rot_row2(p2) ^ rot_row3(p2)
      q3 = m2 ^ m7 ^ r1_3 ^ rot_row2(p3) ^ rot_row3(p3)
      q4 = m3 ^ m7 ^ r1_4 ^ rot_row2(p4) ^ rot_row3(p4)
      q5 = m4 ^ r1_5 ^ rot_row2(p5) ^ rot_row3(p5)
      q6 = m5 ^ r1_6 ^ rot_row2(p6) ^ rot_row3(p6)
      q7 = m6 ^ r1_7 ^ rot_row2(p7) ^ rot_row3(p7)
    } else {
      q0 = a0
      q1 = a1
      q2 = a2
      q3 = a3
      q4 = a4
      q5 = a5
      q6 = a6
      q7 = a7
    }
  }
  store_block_bs(block, q0, q1, q2, q3, q4, q5, q6, q7)
}
