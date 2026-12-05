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

// Vector-permute SIMD (`V128`) AES implementation for `wasm` using
// Hamburg-style in-basis (`vpaes`) inversion in GF((2^4)^2).
//
// Encryption keeps the 16-byte state in the GF((2^4)^2) normal basis `phi`
// across all rounds, fusing SubBytes output mapping, ShiftRows, MixColumns,
// and the next round's basis transform into parallel 1-register `i8x16_swizzle`
// operations. Decryption does the same for the FIPS 197 §5.3.5 Equivalent
// Inverse Cipher in the `psi = phi o A^-1` basis. At the source level, every
// byte substitution avoids secret-dependent memory lookups and branches; on
// `wasm`, register-only execution requires a runtime that lowers
// `i8x16.swizzle` to hardware SIMD rather than a branching interpreter.
//
// TODO(perf): Revisit enabling this `V128` vpaes path on `native` once `#cfg`
// supports arch/feature gating (ARM64 NEON `vqtbl1q_u8` / x86-64 SSSE3
// `pshufb`). Today `native` stays on `aes_scalar.mbt` because `moonbit_simd.h`
// falls back to a branching scalar loop for `i8x16_swizzle` on x86-64 without
// `-mssse3` (or with `-DMOONBIT_NATIVE_NO_SYS_HEADER`). On ARM64 native,
// enabling `vpaes` (or future hardware AES-CE / AES-NI intrinsics) would
// substantially close the gap with Go's `crypto/aes`.

///|
/// Basis isomorphism `phi`: GF(2^8) -> GF((2^4)^2) normal basis, low nibble.
#cfg(target="wasm")
#inline
fn v128_ipt_lo() -> V128 {
  @simd.i8x16_const(
    0x00, 0x11, 0x9b, 0x8a, 0x73, 0x62, 0xe8, 0xf9, 0xd9, 0xc8, 0x42, 0x53, 0xaa,
    0xbb, 0x31, 0x20,
  )
}

///|
/// Basis isomorphism `phi`: GF(2^8) -> GF((2^4)^2) normal basis, high nibble.
#cfg(target="wasm")
#inline
fn v128_ipt_hi() -> V128 {
  @simd.i8x16_const(
    0x00, 0x8b, 0xb6, 0x3d, 0x03, 0x88, 0xb5, 0x3e, 0xf1, 0x7a, 0x47, 0xcc, 0xf2,
    0x79, 0x44, 0xcf,
  )
}

///|
/// Inverse-cipher basis isomorphism `psi = phi o A^-1`, low nibble.
#cfg(target="wasm")
#inline
fn v128_inv_ipt_lo() -> V128 {
  @simd.i8x16_const(
    0x00, 0x41, 0x09, 0x48, 0x7e, 0x3f, 0x77, 0x36, 0x13, 0x52, 0x1a, 0x5b, 0x6d,
    0x2c, 0x64, 0x25,
  )
}

///|
/// Inverse-cipher basis isomorphism `psi = phi o A^-1`, high nibble.
#cfg(target="wasm")
#inline
fn v128_inv_ipt_hi() -> V128 {
  @simd.i8x16_const(
    0x00, 0x34, 0xcb, 0xff, 0xe1, 0xd5, 0x2a, 0x1e, 0xd4, 0xe0, 0x1f, 0x2b, 0x35,
    0x01, 0xfe, 0xca,
  )
}

///|
/// Maps z in GF(2^4) to nu * z^2 for normal-basis norm computation.
#cfg(target="wasm")
#inline
fn v128_nu_sq() -> V128 {
  @simd.i8x16_const(
    0x00, 0x0b, 0x0a, 0x01, 0x0e, 0x05, 0x04, 0x0f, 0x0d, 0x06, 0x07, 0x0c, 0x03,
    0x08, 0x09, 0x02,
  )
}

///|
/// Discrete logarithm in GF(2^4)* (0..14), with log(0) = 0x40 sentinel.
#cfg(target="wasm")
#inline
fn v128_log() -> V128 {
  @simd.i8x16_const(
    0x40, 0x00, 0x01, 0x04, 0x02, 0x08, 0x05, 0x0a, 0x03, 0x0e, 0x09, 0x07, 0x06,
    0x0d, 0x0b, 0x0c,
  )
}

///|
/// `(log(x) - 15) mod 256` so `(li + lk) mod 15 = min_u(li + lk, li_m15 + lk)`
/// uses two independent additions feeding one unsigned minimum.
#cfg(target="wasm")
#inline
fn v128_log_m15() -> V128 {
  @simd.i8x16_const(
    0x31, 0xf1, 0xf2, 0xf5, 0xf3, 0xf9, 0xf6, 0xfb, 0xf4, 0xff, 0xfa, 0xf8, 0xf7,
    0xfe, 0xfc, 0xfd,
  )
}

///|
/// Antilogarithm g^e in GF(2^4)* for e in 0..14 (lane 15 unused).
#cfg(target="wasm")
#inline
fn v128_exp() -> V128 {
  @simd.i8x16_const(
    0x01, 0x02, 0x04, 0x08, 0x03, 0x06, 0x0c, 0x0b, 0x05, 0x0a, 0x07, 0x0e, 0x0f,
    0x0d, 0x09, 0x00,
  )
}

///|
/// Negative discrete logarithm `(-log(x)) mod 15` in GF(2^4)*, with 0 -> 0x40.
#cfg(target="wasm")
#inline
fn v128_inv_log() -> V128 {
  @simd.i8x16_const(
    0x40, 0x00, 0x0e, 0x0b, 0x0d, 0x07, 0x0a, 0x05, 0x0c, 0x01, 0x06, 0x08, 0x09,
    0x02, 0x04, 0x03,
  )
}

///|
/// `(inv_log(x) - 15) mod 256` for parallel mod-15 reduction.
#cfg(target="wasm")
#inline
fn v128_inv_log_m15() -> V128 {
  @simd.i8x16_const(
    0x31, 0xf1, 0xff, 0xfc, 0xfe, 0xf8, 0xfb, 0xf6, 0xfd, 0xf2, 0xf7, 0xf9, 0xfa,
    0xf3, 0xf5, 0xf4,
  )
}

///|
/// Final-round encryption output map: `L(phi^-1(exp(s)))`, low nibble.
#cfg(target="wasm")
#inline
fn v128_opt_exp_lo() -> V128 {
  @simd.i8x16_const(
    0xd0, 0x17, 0x7a, 0xd2, 0xc7, 0x6d, 0xa8, 0x15, 0xaa, 0xc5, 0xbd, 0xbf, 0x6f,
    0x78, 0x02, 0x00,
  )
}

///|
/// Final-round encryption output map: `L(phi^-1(exp(s)))`, high nibble.
#cfg(target="wasm")
#inline
fn v128_opt_exp_hi() -> V128 {
  @simd.i8x16_const(
    0xcf, 0xa5, 0xd1, 0xe4, 0x6a, 0x74, 0x35, 0x8e, 0x1e, 0x41, 0xbb, 0x90, 0x5f,
    0xfa, 0x2b, 0x00,
  )
}

///|
/// Final-round decryption output map: `phi^-1(exp(s))`, low nibble.
#cfg(target="wasm")
#inline
fn v128_inv_opt_exp_lo() -> V128 {
  @simd.i8x16_const(
    0x13, 0x53, 0xb9, 0x87, 0x40, 0xea, 0x3e, 0xc7, 0xaa, 0xd4, 0xf9, 0x6d, 0x7e,
    0x2d, 0x94, 0x00,
  )
}

///|
/// Final-round decryption output map: `phi^-1(exp(s))`, high nibble.
#cfg(target="wasm")
#inline
fn v128_inv_opt_exp_hi() -> V128 {
  @simd.i8x16_const(
    0x12, 0x0f, 0x59, 0xd7, 0x1d, 0x56, 0x8e, 0xca, 0x4b, 0xd8, 0x44, 0x81, 0x93,
    0x9c, 0xc5, 0x00,
  )
}

///|
/// In-basis encryption round map: `phi(1 * L(phi^-1(exp(s))))`, low nibble.
#cfg(target="wasm")
#inline
fn v128_enc_m1_lo() -> V128 {
  @simd.i8x16_const(
    0x79, 0x72, 0x7c, 0xe2, 0x0b, 0x0e, 0x9e, 0xe9, 0x05, 0x90, 0x77, 0xec, 0x95,
    0xe7, 0x9b, 0x00,
  )
}

///|
/// In-basis encryption round map: `phi(1 * L(phi^-1(exp(s))))`, high nibble.
#cfg(target="wasm")
#inline
fn v128_enc_m1_hi() -> V128 {
  @simd.i8x16_const(
    0xd2, 0x25, 0x68, 0x37, 0xf7, 0x4d, 0x5f, 0xc0, 0xba, 0x12, 0x9f, 0x7a, 0xa8,
    0x8d, 0xe5, 0x00,
  )
}

///|
/// In-basis encryption round map: `phi(2 * L(phi^-1(exp(s))))`, low nibble.
#cfg(target="wasm")
#inline
fn v128_enc_m2_lo() -> V128 {
  @simd.i8x16_const(
    0x9f, 0x87, 0xbc, 0xec, 0x18, 0x3b, 0x50, 0xf4, 0x23, 0x6b, 0xa4, 0xd7, 0x48,
    0xcf, 0x73, 0x00,
  )
}

///|
/// In-basis encryption round map: `phi(2 * L(phi^-1(exp(s))))`, high nibble.
#cfg(target="wasm")
#inline
fn v128_enc_m2_hi() -> V128 {
  @simd.i8x16_const(
    0x93, 0x99, 0x04, 0xf3, 0x0a, 0x9d, 0xf7, 0xf9, 0x97, 0x6a, 0x0e, 0x6e, 0xfd,
    0x64, 0x60, 0x00,
  )
}

///|
/// In-basis decryption round maps: `psi(c * phi^-1(exp(s)))` for
/// `c in {0x09, 0x0b, 0x0d, 0x0e}`.
#cfg(target="wasm")
#inline
fn v128_dec_m9_lo() -> V128 {
  @simd.i8x16_const(
    0x8f, 0xe6, 0x77, 0x49, 0x69, 0x91, 0x3e, 0x20, 0xf8, 0xaf, 0x1e, 0xd8, 0x57,
    0xb1, 0xc6, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_m9_hi() -> V128 {
  @simd.i8x16_const(
    0xdd, 0x28, 0x29, 0xc0, 0xf5, 0x01, 0xe9, 0x35, 0xf4, 0xe8, 0xdc, 0xc1, 0x1c,
    0x34, 0x1d, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_mb_lo() -> V128 {
  @simd.i8x16_const(
    0x33, 0x8e, 0x0f, 0x42, 0xbd, 0x81, 0x4d, 0xff, 0x3c, 0xcc, 0xb2, 0xc3, 0xf0,
    0x7e, 0x71, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_mb_hi() -> V128 {
  @simd.i8x16_const(
    0x68, 0x78, 0x0b, 0xd4, 0x10, 0x73, 0xdf, 0xc4, 0x63, 0xac, 0x1b, 0xa7, 0xcf,
    0xb7, 0xbc, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_md_lo() -> V128 {
  @simd.i8x16_const(
    0x03, 0x05, 0x7f, 0x98, 0x06, 0x7a, 0xe7, 0x9e, 0x7c, 0x9d, 0x79, 0xe2, 0xe1,
    0xe4, 0x9b, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_md_hi() -> V128 {
  @simd.i8x16_const(
    0x2f, 0xba, 0x12, 0x9f, 0x95, 0xa8, 0x8d, 0x0a, 0x3d, 0x25, 0x87, 0x37, 0x18,
    0xa2, 0xb0, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_me_lo() -> V128 {
  @simd.i8x16_const(
    0xc3, 0xf0, 0x7e, 0x71, 0x33, 0x8e, 0x0f, 0x42, 0xbd, 0x81, 0x4d, 0xff, 0x3c,
    0xcc, 0xb2, 0x00,
  )
}

///|
#cfg(target="wasm")
#inline
fn v128_dec_me_hi() -> V128 {
  @simd.i8x16_const(
    0xa7, 0xcf, 0xb7, 0xbc, 0x68, 0x78, 0x0b, 0xd4, 0x10, 0x73, 0xdf, 0xc4, 0x63,
    0xac, 0x1b, 0x00,
  )
}

///|
/// Fused ShiftRows + MixColumns column-rotation 1-register swizzle masks.
#cfg(target="wasm")
#inline
fn v128_sr_r0() -> V128 {
  @simd.i8x16_const(0, 5, 10, 15, 4, 9, 14, 3, 8, 13, 2, 7, 12, 1, 6, 11)
}

///|
#cfg(target="wasm")
#inline
fn v128_sr_r1() -> V128 {
  @simd.i8x16_const(5, 10, 15, 0, 9, 14, 3, 4, 13, 2, 7, 8, 1, 6, 11, 12)
}

///|
#cfg(target="wasm")
#inline
fn v128_sr_r2() -> V128 {
  @simd.i8x16_const(10, 15, 0, 5, 14, 3, 4, 9, 2, 7, 8, 13, 6, 11, 12, 1)
}

///|
#cfg(target="wasm")
#inline
fn v128_sr_r3() -> V128 {
  @simd.i8x16_const(15, 0, 5, 10, 3, 4, 9, 14, 7, 8, 13, 2, 11, 12, 1, 6)
}

///|
/// Fused InvShiftRows + InvMixColumns column-rotation 1-register swizzle masks.
#cfg(target="wasm")
#inline
fn v128_isr_r0() -> V128 {
  @simd.i8x16_const(0, 13, 10, 7, 4, 1, 14, 11, 8, 5, 2, 15, 12, 9, 6, 3)
}

///|
#cfg(target="wasm")
#inline
fn v128_isr_r1() -> V128 {
  @simd.i8x16_const(13, 10, 7, 0, 1, 14, 11, 4, 5, 2, 15, 8, 9, 6, 3, 12)
}

///|
#cfg(target="wasm")
#inline
fn v128_isr_r2() -> V128 {
  @simd.i8x16_const(10, 7, 0, 13, 14, 11, 4, 1, 2, 15, 8, 5, 6, 3, 12, 9)
}

///|
#cfg(target="wasm")
#inline
fn v128_isr_r3() -> V128 {
  @simd.i8x16_const(7, 0, 13, 10, 11, 4, 1, 14, 15, 8, 5, 2, 3, 12, 9, 6)
}

///|
/// Maps 16 bytes into the encryption GF((2^4)^2) normal basis `phi`.
#cfg(target="wasm")
#inline
fn to_phi_v128(state : V128) -> V128 {
  let lo = @simd.v128_and_(state, @simd.i8x16_splat(0x0f))
  let hi = @simd.i8x16_shr_u(state, 4)
  @simd.v128_xor(
    @simd.i8x16_swizzle(v128_ipt_lo(), lo),
    @simd.i8x16_swizzle(v128_ipt_hi(), hi),
  )
}

///|
/// Maps 16 bytes into the decryption basis `psi = phi o A^-1`.
#cfg(target="wasm")
#inline
fn to_psi_v128(state : V128) -> V128 {
  let lo = @simd.v128_and_(state, @simd.i8x16_splat(0x0f))
  let hi = @simd.i8x16_shr_u(state, 4)
  @simd.v128_xor(
    @simd.i8x16_swizzle(v128_inv_ipt_lo(), lo),
    @simd.i8x16_swizzle(v128_inv_ipt_hi(), hi),
  )
}

///|
/// Constant-time FIPS 197 `SubBytes` on all 16 lanes of `state` (used for key
/// expansion `SubWord` and whitebox testing).
#cfg(target="wasm")
fn sub_bytes_v128(state : V128) -> V128 {
  let mapped = to_phi_v128(state)
  let k = @simd.v128_and_(mapped, @simd.i8x16_splat(0x0f))
  let i = @simd.i8x16_shr_u(mapped, 4)
  let nu_sq = @simd.i8x16_swizzle(v128_nu_sq(), @simd.v128_xor(i, k))
  let log_tbl = v128_log()
  let li = @simd.i8x16_swizzle(log_tbl, i)
  let li_m = @simd.i8x16_swizzle(v128_log_m15(), i)
  let lk = @simd.i8x16_swizzle(log_tbl, k)
  let s_ik = @simd.i8x16_min_u(
    @simd.i8x16_add(li, lk),
    @simd.i8x16_add(li_m, lk),
  )
  let norm = @simd.v128_xor(nu_sq, @simd.i8x16_swizzle(v128_exp(), s_ik))
  let il = @simd.i8x16_swizzle(v128_inv_log(), norm)
  let il_m = @simd.i8x16_swizzle(v128_inv_log_m15(), norm)
  let s_hi = @simd.i8x16_min_u(
    @simd.i8x16_add(lk, il),
    @simd.i8x16_add(lk, il_m),
  )
  let s_lo = @simd.i8x16_min_u(
    @simd.i8x16_add(li, il),
    @simd.i8x16_add(li, il_m),
  )
  let out = @simd.v128_xor(
    @simd.i8x16_swizzle(v128_opt_exp_lo(), s_lo),
    @simd.i8x16_swizzle(v128_opt_exp_hi(), s_hi),
  )
  @simd.v128_xor(out, @simd.i8x16_splat(0x63))
}

///|
/// Multiplies each byte lane by `x` (0x02) in GF(2^8) modulo x^8+x^4+x^3+x+1.
#cfg(target="wasm")
#inline
fn xtime_v128(v : V128) -> V128 {
  @simd.v128_xor(
    @simd.i8x16_shl(v, 1),
    @simd.v128_and_(@simd.i8x16_shr_s(v, 7), @simd.i8x16_splat(0x1b)),
  )
}

///|
/// FIPS 197 `MixColumns` on a standard-basis 16-byte state (used to derive
/// Equivalent Inverse Cipher round keys during key expansion).
#cfg(target="wasm")
#inline
fn mix_columns_v128(s : V128) -> V128 {
  let r1 = @simd.i8x16_swizzle(
    s,
    @simd.i8x16_const(1, 2, 3, 0, 5, 6, 7, 4, 9, 10, 11, 8, 13, 14, 15, 12),
  )
  let r2 = @simd.i8x16_swizzle(
    s,
    @simd.i8x16_const(2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13),
  )
  let r3 = @simd.i8x16_swizzle(
    s,
    @simd.i8x16_const(3, 0, 1, 2, 7, 4, 5, 6, 11, 8, 9, 10, 15, 12, 13, 14),
  )
  let xt = xtime_v128(@simd.v128_xor(s, r1))
  @simd.v128_xor(@simd.v128_xor(xt, r1), @simd.v128_xor(r2, r3))
}

///|
/// FIPS 197 `InvMixColumns` on a standard-basis 16-byte state using
/// `InvMixColumns(s) = MixColumns(s ^ 4 * (s ^ rot2(s)))`.
#cfg(target="wasm")
fn inv_mix_columns_v128(s : V128) -> V128 {
  let r2 = @simd.i8x16_swizzle(
    s,
    @simd.i8x16_const(2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13),
  )
  let u = xtime_v128(xtime_v128(@simd.v128_xor(s, r2)))
  mix_columns_v128(@simd.v128_xor(s, u))
}

///|
/// Packs 4 little-endian 32-bit words into a `V128`.
#cfg(target="wasm")
#inline
fn pack_u32x4_v128(w0 : UInt32, w1 : UInt32, w2 : UInt32, w3 : UInt32) -> V128 {
  let lo = w0.to_uint64() | (w1.to_uint64() << 32)
  let hi = w2.to_uint64() | (w3.to_uint64() << 32)
  @simd.i64x2_replace_lane(@simd.i64x2_splat(lo), hi, 1)
}

///|
/// Constant-time `SubWord` on a 32-bit word via `sub_bytes_v128`.
#cfg(target="wasm")
fn sub_word_v128(w : UInt32) -> UInt32 {
  @simd.i32x4_extract_lane(sub_bytes_v128(@simd.i32x4_splat(w)), 0)
}

///|
/// Expands `key` into pre-transformed encryption (`phi`-basis) and Equivalent
/// Inverse Cipher decryption (`psi`-basis) `V128` round keys.
#cfg(target="wasm")
fn expand_key_v128(
  key : BytesView,
  rounds : Int32,
) -> (FixedArray[V128], FixedArray[V128]) {
  let words = expand_key_words(key, rounds, sub_word_v128)
  let num_keys = rounds + 1
  let zero = @simd.i64x2_splat(0UL)
  let enc_keys = FixedArray::make(num_keys, zero)
  let dec_keys = FixedArray::make(num_keys, zero)
  let phi_63 = @simd.i8x16_splat(0x3f)
  let psi_63 = @simd.i8x16_splat(0x62)
  let c63 = @simd.i8x16_splat(0x63)
  // SAFETY: `rounds` is 10, 12, or 14, `words.length() == (rounds + 1) * 4`,
  // and `enc_keys.length() == dec_keys.length() == rounds + 1`, so all indices
  // in `0..=rounds` and `0..<words.length()` are in bounds.
  let rk0 = pack_u32x4_v128(
    words.unsafe_get(0),
    words.unsafe_get(1),
    words.unsafe_get(2),
    words.unsafe_get(3),
  )
  let rkn = pack_u32x4_v128(
    words.unsafe_get(rounds * 4),
    words.unsafe_get(rounds * 4 + 1),
    words.unsafe_get(rounds * 4 + 2),
    words.unsafe_get(rounds * 4 + 3),
  )
  enc_keys.unsafe_set(0, to_phi_v128(rk0))
  enc_keys.unsafe_set(rounds, @simd.v128_xor(rkn, c63))
  dec_keys.unsafe_set(0, @simd.v128_xor(to_psi_v128(rkn), psi_63))
  dec_keys.unsafe_set(rounds, rk0)
  for r in 1..<rounds {
    let base = r * 4
    let rk = pack_u32x4_v128(
      words.unsafe_get(base),
      words.unsafe_get(base + 1),
      words.unsafe_get(base + 2),
      words.unsafe_get(base + 3),
    )
    // Fold phi(0x63) into middle encryption round keys.
    enc_keys.unsafe_set(r, @simd.v128_xor(to_phi_v128(rk), phi_63))
    // Equivalent Inverse Cipher middle keys: psi(InvMixColumns(rk[r])) ^ psi(0x63).
    dec_keys.unsafe_set(
      rounds - r,
      @simd.v128_xor(to_psi_v128(inv_mix_columns_v128(rk)), psi_63),
    )
  }
  (enc_keys, dec_keys)
}

///|
/// Loads 16 bytes from `block` into a `V128` without unaligned loads.
#cfg(target="wasm")
#inline
fn load_block_v128(block : MutArrayView[Byte]) -> V128 {
  // SAFETY: callers prove `block.length() == 16`, so indices `0..15` are in bounds.
  let lo = block.unsafe_get(0).to_uint64() |
    (block.unsafe_get(1).to_uint64() << 8) |
    (block.unsafe_get(2).to_uint64() << 16) |
    (block.unsafe_get(3).to_uint64() << 24) |
    (block.unsafe_get(4).to_uint64() << 32) |
    (block.unsafe_get(5).to_uint64() << 40) |
    (block.unsafe_get(6).to_uint64() << 48) |
    (block.unsafe_get(7).to_uint64() << 56)
  let hi = block.unsafe_get(8).to_uint64() |
    (block.unsafe_get(9).to_uint64() << 8) |
    (block.unsafe_get(10).to_uint64() << 16) |
    (block.unsafe_get(11).to_uint64() << 24) |
    (block.unsafe_get(12).to_uint64() << 32) |
    (block.unsafe_get(13).to_uint64() << 40) |
    (block.unsafe_get(14).to_uint64() << 48) |
    (block.unsafe_get(15).to_uint64() << 56)
  @simd.i64x2_replace_lane(@simd.i64x2_splat(lo), hi, 1)
}

///|
/// Stores a `V128` into 16 bytes of `block` without unaligned stores.
#cfg(target="wasm")
#inline
fn store_block_v128(block : MutArrayView[Byte], state : V128) -> Unit {
  let lo = @simd.i64x2_extract_lane(state, 0)
  let hi = @simd.i64x2_extract_lane(state, 1)
  // SAFETY: callers prove `block.length() == 16`, so indices `0..15` are in bounds.
  block.unsafe_set(0, lo.to_byte())
  block.unsafe_set(1, (lo >> 8).to_byte())
  block.unsafe_set(2, (lo >> 16).to_byte())
  block.unsafe_set(3, (lo >> 24).to_byte())
  block.unsafe_set(4, (lo >> 32).to_byte())
  block.unsafe_set(5, (lo >> 40).to_byte())
  block.unsafe_set(6, (lo >> 48).to_byte())
  block.unsafe_set(7, (lo >> 56).to_byte())
  block.unsafe_set(8, hi.to_byte())
  block.unsafe_set(9, (hi >> 8).to_byte())
  block.unsafe_set(10, (hi >> 16).to_byte())
  block.unsafe_set(11, (hi >> 24).to_byte())
  block.unsafe_set(12, (hi >> 32).to_byte())
  block.unsafe_set(13, (hi >> 40).to_byte())
  block.unsafe_set(14, (hi >> 48).to_byte())
  block.unsafe_set(15, (hi >> 56).to_byte())
}

///|
/// Encrypts one 16-byte block in place using fused in-basis `V128` vpaes.
#cfg(target="wasm")
fn encrypt_block_v128(
  enc_keys : FixedArray[V128],
  rounds : Int32,
  block : MutArrayView[Byte],
) -> Unit {
  let mask_0f = @simd.i8x16_splat(0x0f)
  let nu_sq_tbl = v128_nu_sq()
  let log_tbl = v128_log()
  let log_m15_tbl = v128_log_m15()
  let exp_tbl = v128_exp()
  let inv_log_tbl = v128_inv_log()
  let inv_log_m15_tbl = v128_inv_log_m15()
  let m1_lo = v128_enc_m1_lo()
  let m1_hi = v128_enc_m1_hi()
  let m2_lo = v128_enc_m2_lo()
  let m2_hi = v128_enc_m2_hi()
  let sr0 = v128_sr_r0()
  let sr1 = v128_sr_r1()
  let sr2 = v128_sr_r2()
  let sr3 = v128_sr_r3()
  // SAFETY: `rounds` is 10, 12, or 14 and `enc_keys.length() == rounds + 1`,
  // so every index `0..=rounds` is in bounds.
  let mut state = @simd.v128_xor(
    to_phi_v128(load_block_v128(block)),
    enc_keys.unsafe_get(0),
  )
  for r in 1..<rounds {
    let k = @simd.v128_and_(state, mask_0f)
    let i = @simd.i8x16_shr_u(state, 4)
    let nu_sq = @simd.i8x16_swizzle(nu_sq_tbl, @simd.v128_xor(i, k))
    let li = @simd.i8x16_swizzle(log_tbl, i)
    let li_m = @simd.i8x16_swizzle(log_m15_tbl, i)
    let lk = @simd.i8x16_swizzle(log_tbl, k)
    let s_ik = @simd.i8x16_min_u(
      @simd.i8x16_add(li, lk),
      @simd.i8x16_add(li_m, lk),
    )
    let norm = @simd.v128_xor(nu_sq, @simd.i8x16_swizzle(exp_tbl, s_ik))
    let il = @simd.i8x16_swizzle(inv_log_tbl, norm)
    let il_m = @simd.i8x16_swizzle(inv_log_m15_tbl, norm)
    let s_hi = @simd.i8x16_min_u(
      @simd.i8x16_add(lk, il),
      @simd.i8x16_add(lk, il_m),
    )
    let s_lo = @simd.i8x16_min_u(
      @simd.i8x16_add(li, il),
      @simd.i8x16_add(li, il_m),
    )
    let v1 = @simd.v128_xor(
      @simd.i8x16_swizzle(m1_lo, s_lo),
      @simd.i8x16_swizzle(m1_hi, s_hi),
    )
    let v2 = @simd.v128_xor(
      @simd.i8x16_swizzle(m2_lo, s_lo),
      @simd.i8x16_swizzle(m2_hi, s_hi),
    )
    let c0 = @simd.i8x16_swizzle(v2, sr0)
    let c1a = @simd.i8x16_swizzle(v1, sr1)
    let c1b = @simd.i8x16_swizzle(v2, sr1)
    let c2 = @simd.i8x16_swizzle(v1, sr2)
    let c3 = @simd.i8x16_swizzle(v1, sr3)
    state = @simd.v128_xor(
      @simd.v128_xor(@simd.v128_xor(c0, c1a), @simd.v128_xor(c1b, c2)),
      @simd.v128_xor(c3, enc_keys.unsafe_get(r)),
    )
  }
  // Final round: SubBytes -> ShiftRows -> AddRoundKey (exiting `phi` basis).
  let k = @simd.v128_and_(state, mask_0f)
  let i = @simd.i8x16_shr_u(state, 4)
  let nu_sq = @simd.i8x16_swizzle(nu_sq_tbl, @simd.v128_xor(i, k))
  let li = @simd.i8x16_swizzle(log_tbl, i)
  let li_m = @simd.i8x16_swizzle(log_m15_tbl, i)
  let lk = @simd.i8x16_swizzle(log_tbl, k)
  let s_ik = @simd.i8x16_min_u(
    @simd.i8x16_add(li, lk),
    @simd.i8x16_add(li_m, lk),
  )
  let norm = @simd.v128_xor(nu_sq, @simd.i8x16_swizzle(exp_tbl, s_ik))
  let il = @simd.i8x16_swizzle(inv_log_tbl, norm)
  let il_m = @simd.i8x16_swizzle(inv_log_m15_tbl, norm)
  let s_hi = @simd.i8x16_min_u(
    @simd.i8x16_add(lk, il),
    @simd.i8x16_add(lk, il_m),
  )
  let s_lo = @simd.i8x16_min_u(
    @simd.i8x16_add(li, il),
    @simd.i8x16_add(li, il_m),
  )
  let out = @simd.v128_xor(
    @simd.i8x16_swizzle(v128_opt_exp_lo(), s_lo),
    @simd.i8x16_swizzle(v128_opt_exp_hi(), s_hi),
  )
  state = @simd.v128_xor(
    @simd.i8x16_swizzle(out, sr0),
    enc_keys.unsafe_get(rounds),
  )
  store_block_v128(block, state)
}

///|
/// Decrypts one 16-byte block in place using fused in-basis `V128` vpaes
/// (FIPS 197 §5.3.5 Equivalent Inverse Cipher).
#cfg(target="wasm")
fn decrypt_block_v128(
  dec_keys : FixedArray[V128],
  rounds : Int32,
  block : MutArrayView[Byte],
) -> Unit {
  let mask_0f = @simd.i8x16_splat(0x0f)
  let nu_sq_tbl = v128_nu_sq()
  let log_tbl = v128_log()
  let log_m15_tbl = v128_log_m15()
  let exp_tbl = v128_exp()
  let inv_log_tbl = v128_inv_log()
  let inv_log_m15_tbl = v128_inv_log_m15()
  let m9_lo = v128_dec_m9_lo()
  let m9_hi = v128_dec_m9_hi()
  let mb_lo = v128_dec_mb_lo()
  let mb_hi = v128_dec_mb_hi()
  let md_lo = v128_dec_md_lo()
  let md_hi = v128_dec_md_hi()
  let me_lo = v128_dec_me_lo()
  let me_hi = v128_dec_me_hi()
  let isr0 = v128_isr_r0()
  let isr1 = v128_isr_r1()
  let isr2 = v128_isr_r2()
  let isr3 = v128_isr_r3()
  // SAFETY: `rounds` is 10, 12, or 14 and `dec_keys.length() == rounds + 1`,
  // so every index `0..=rounds` is in bounds.
  let mut state = @simd.v128_xor(
    to_psi_v128(load_block_v128(block)),
    dec_keys.unsafe_get(0),
  )
  for r in 1..<rounds {
    let k = @simd.v128_and_(state, mask_0f)
    let i = @simd.i8x16_shr_u(state, 4)
    let nu_sq = @simd.i8x16_swizzle(nu_sq_tbl, @simd.v128_xor(i, k))
    let li = @simd.i8x16_swizzle(log_tbl, i)
    let li_m = @simd.i8x16_swizzle(log_m15_tbl, i)
    let lk = @simd.i8x16_swizzle(log_tbl, k)
    let s_ik = @simd.i8x16_min_u(
      @simd.i8x16_add(li, lk),
      @simd.i8x16_add(li_m, lk),
    )
    let norm = @simd.v128_xor(nu_sq, @simd.i8x16_swizzle(exp_tbl, s_ik))
    let il = @simd.i8x16_swizzle(inv_log_tbl, norm)
    let il_m = @simd.i8x16_swizzle(inv_log_m15_tbl, norm)
    let s_hi = @simd.i8x16_min_u(
      @simd.i8x16_add(lk, il),
      @simd.i8x16_add(lk, il_m),
    )
    let s_lo = @simd.i8x16_min_u(
      @simd.i8x16_add(li, il),
      @simd.i8x16_add(li, il_m),
    )
    let ve = @simd.v128_xor(
      @simd.i8x16_swizzle(me_lo, s_lo),
      @simd.i8x16_swizzle(me_hi, s_hi),
    )
    let vb = @simd.v128_xor(
      @simd.i8x16_swizzle(mb_lo, s_lo),
      @simd.i8x16_swizzle(mb_hi, s_hi),
    )
    let vd = @simd.v128_xor(
      @simd.i8x16_swizzle(md_lo, s_lo),
      @simd.i8x16_swizzle(md_hi, s_hi),
    )
    let v9 = @simd.v128_xor(
      @simd.i8x16_swizzle(m9_lo, s_lo),
      @simd.i8x16_swizzle(m9_hi, s_hi),
    )
    let c0 = @simd.i8x16_swizzle(ve, isr0)
    let c1 = @simd.i8x16_swizzle(vb, isr1)
    let c2 = @simd.i8x16_swizzle(vd, isr2)
    let c3 = @simd.i8x16_swizzle(v9, isr3)
    state = @simd.v128_xor(
      @simd.v128_xor(@simd.v128_xor(c0, c1), @simd.v128_xor(c2, c3)),
      dec_keys.unsafe_get(r),
    )
  }
  // Final round: InvSubBytes -> InvShiftRows -> AddRoundKey (exiting `psi` basis).
  let k = @simd.v128_and_(state, mask_0f)
  let i = @simd.i8x16_shr_u(state, 4)
  let nu_sq = @simd.i8x16_swizzle(nu_sq_tbl, @simd.v128_xor(i, k))
  let li = @simd.i8x16_swizzle(log_tbl, i)
  let li_m = @simd.i8x16_swizzle(log_m15_tbl, i)
  let lk = @simd.i8x16_swizzle(log_tbl, k)
  let s_ik = @simd.i8x16_min_u(
    @simd.i8x16_add(li, lk),
    @simd.i8x16_add(li_m, lk),
  )
  let norm = @simd.v128_xor(nu_sq, @simd.i8x16_swizzle(exp_tbl, s_ik))
  let il = @simd.i8x16_swizzle(inv_log_tbl, norm)
  let il_m = @simd.i8x16_swizzle(inv_log_m15_tbl, norm)
  let s_hi = @simd.i8x16_min_u(
    @simd.i8x16_add(lk, il),
    @simd.i8x16_add(lk, il_m),
  )
  let s_lo = @simd.i8x16_min_u(
    @simd.i8x16_add(li, il),
    @simd.i8x16_add(li, il_m),
  )
  let out = @simd.v128_xor(
    @simd.i8x16_swizzle(v128_inv_opt_exp_lo(), s_lo),
    @simd.i8x16_swizzle(v128_inv_opt_exp_hi(), s_hi),
  )
  state = @simd.v128_xor(
    @simd.i8x16_swizzle(out, isr0),
    dec_keys.unsafe_get(rounds),
  )
  store_block_v128(block, state)
}
