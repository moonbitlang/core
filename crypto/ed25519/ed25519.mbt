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
const SEED_SIZE : Int32 = 32

///|
const PUBLIC_KEY_SIZE : Int32 = 32

///|
const SIGNATURE_SIZE : Int32 = 64

///|
/// Error raised by Ed25519 key parsing and generation.
#derive(@debug.Debug)
suberror Ed25519Error {
  Ed25519Error(String)
}

///|
pub impl Show for Ed25519Error with fn to_string(self) {
  let Ed25519Error(msg) = self
  msg
}

///|
/// An Ed25519 public key (32-byte canonical compressed Edwards25519 point).
struct PublicKey {
  bytes : Bytes
  neg_point : ExtendedPoint
}

///|
pub impl Eq for PublicKey with fn equal(self, other) {
  self.bytes == other.bytes
}

///|
pub impl Hash for PublicKey with fn hash_combine(self, hasher) {
  hasher.combine(self.bytes)
}

///|
pub impl @debug.Debug for PublicKey with fn to_repr(self) {
  @debug.Repr::opaque_("PublicKey", Repr(self.bytes))
}

///|
/// Parse a 32-byte RFC 8032 §5.1.3 canonical compressed Edwards25519 public key.
///
/// Raises `Ed25519Error` if `bytes.length() != 32`, if the encoded `y`
/// coordinate is non-canonical (`y >= 2^255 - 19`), if `x == 0` with sign bit
/// `1`, or if the encoding does not represent a point on Edwards25519.
/// Canonical low-order (torsion) points, including the identity point, are
/// accepted per RFC 8032 §5.1.3.
pub fn PublicKey::from_bytes(bytes : BytesView) -> PublicKey raise Ed25519Error {
  if bytes.length() != PUBLIC_KEY_SIZE {
    raise Ed25519Error("ed25519: invalid public key length")
  }
  let owned = bytes.to_owned()
  let point = match ExtendedPoint::from_bytes_canonical(owned) {
    Some(p) => p
    None => raise Ed25519Error("ed25519: invalid public key encoding")
  }
  { bytes: owned, neg_point: point.negate(), }
}

///|
/// Return the canonical 32-byte RFC 8032 encoding of this public key.
pub fn PublicKey::to_bytes(self : PublicKey) -> Bytes {
  self.bytes
}

///|
/// Verify an RFC 8032 Ed25519 signature over `message`.
///
/// Returns `false` if `signature.length() != 64`, if `S >= L` (non-canonical
/// scalar), or if the cofactor-less verification equation
/// `[S]B - [k]A == R` with `k = SHA-512(R || A || message) mod L` does not
/// match `signature[0:32]` byte-for-byte (which also rejects any non-canonical
/// `R` encoding).
///
/// This enforces strict non-malleable cofactor-less verification and is not
/// ZIP-215 compatible. Verification operates on public inputs and is
/// variable-time.
pub fn PublicKey::verify(
  self : PublicKey,
  message : BytesView,
  signature~ : BytesView,
) -> Bool {
  if signature.length() != SIGNATURE_SIZE {
    return false
  }
  let r_sig = signature[0:32]
  let s_sig = signature[32:64]
  if (s_sig[31].to_int() & 0xE0) != 0 || !sc_is_canonical(s_sig) {
    return false
  }
  let kh = @sha512.Sha512()
  kh.update(r_sig)
  kh.update(self.bytes)
  kh.update(message)
  let k = sc_reduce(kh.finish())
  let r_calc = ExtendedPoint::var_time_double_scalar_base_mult(
    k.unsafe_reinterpret_as_bytes(),
    self.neg_point,
    s_sig,
  )
  let r_bytes = r_calc.to_bytes()
  @subtle.constant_time_compare(r_bytes, r_sig) == 1
}

///|
/// An Ed25519 private key derived from a 32-byte RFC 8032 seed.
///
/// Field, scalar, and basepoint-selection operations in key derivation and
/// signing use fixed-schedule branchless arithmetic on `native` and `wasm`;
/// the `js` target is best-effort and not strictly constant-time. Because
/// MoonBit memory is garbage-collected, key material is not automatically
/// zeroized on drop.
struct PrivateKey {
  seed : Bytes
  public_key : PublicKey
  scalar : Bytes
  prefix : Bytes
}

///|
/// Derive an Ed25519 private key from a 32-byte RFC 8032 seed.
///
/// Raises `Ed25519Error` if `seed.length() != 32`.
pub fn PrivateKey::from_seed(seed : BytesView) -> PrivateKey raise Ed25519Error {
  if seed.length() != SEED_SIZE {
    raise Ed25519Error("ed25519: invalid seed length")
  }
  let seed_bytes = seed.to_owned()
  let digest = @sha512.sum512(seed_bytes)
  // RFC 8032 §5.1.5 clamped scalar reduced mod L (equivalent for [a]B since B
  // has order L and S is computed mod L).
  let scalar = sc_from_clamped(digest[0:32]).unsafe_reinterpret_as_bytes()
  let pub_bytes = ExtendedPoint::scalar_base_mult(scalar).to_bytes()
  // Decode canonical public key once (normalized Z = 1) so `public_key()` is
  // O(1) and never exposes projective coordinates from secret scalar mult.
  let public_key = match ExtendedPoint::from_bytes_canonical(pub_bytes) {
    Some(point) => { bytes: pub_bytes, neg_point: point.negate(), }
    None => abort("ed25519: internal public key encoding")
  }
  let prefix = digest[32:64].to_owned()
  { seed: seed_bytes, public_key, scalar, prefix, }
}

///|
/// Generate a new Ed25519 private key using 32 bytes from the platform CSPRNG
/// (`@env.rand`).
///
/// Raises `Ed25519Error` if OS entropy is unavailable (for example on
/// `wasm-gc` or JS hosts without `globalThis.crypto`).
pub fn PrivateKey::generate() -> PrivateKey raise Ed25519Error {
  match @env.rand(SEED_SIZE) {
    Some(seed) => PrivateKey::from_seed(seed)
    None => raise Ed25519Error("ed25519: failed to generate random seed")
  }
}

///|
/// Return the public key corresponding to this private key.
pub fn PrivateKey::public_key(self : PrivateKey) -> PublicKey {
  self.public_key
}

///|
/// Return the 32-byte RFC 8032 seed of this private key.
pub fn PrivateKey::seed(self : PrivateKey) -> Bytes {
  self.seed
}

///|
/// Sign `message` deterministically according to RFC 8032 Ed25519 and return
/// the 64-byte signature `R || S`.
pub fn PrivateKey::sign(self : PrivateKey, message : BytesView) -> Bytes {
  let rh = @sha512.Sha512()
  rh.update(self.prefix)
  rh.update(message)
  let r = sc_reduce(rh.finish()).unsafe_reinterpret_as_bytes()
  let r_bytes = ExtendedPoint::scalar_base_mult(r).to_bytes()
  let kh = @sha512.Sha512()
  kh.update(r_bytes)
  kh.update(self.public_key.bytes)
  kh.update(message)
  let k = sc_reduce(kh.finish()).unsafe_reinterpret_as_bytes()
  let s_arr = sc_muladd(k, self.scalar, r)
  let sig = FixedArray::make(SIGNATURE_SIZE, b'\x00')
  for i = 0; i < 32; i = i + 1 {
    sig[i] = r_bytes[i]
    sig[32 + i] = s_arr[i]
  }
  sig.unsafe_reinterpret_as_bytes()
}
