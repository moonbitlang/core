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
/// Cached receiver-bound intrinsic `%TypedArray%` and `Number` helpers captured
/// at package initialization for JS `BytesView` validation so subclass
/// overrides (such as Node's `Buffer.slice` or `Symbol.species`), proxies,
/// `ArrayBuffer` prototype chains, and later mutations to `Function.prototype.call`,
/// `%TypedArray%.prototype.indexOf`, or `Number.isSafeInteger` cannot bypass
/// view brand or liveness checks.
#cfg(target="js")
#external
priv type JsIntrinsics

///|
/// Snapshot of a validated JS `BytesView`'s `{ buf, start, len }` captured once
/// inside a `try/catch` so foreign view getters are never re-read outside the
/// handler or observed with inconsistent values across multi-pass hashing.
#cfg(target="js")
#external
priv type JsCapturedView

///|
#cfg(target="js")
extern "js" fn js_capture_intrinsics() -> JsIntrinsics =
  #|() => {
  #|  const taProto = Object.getPrototypeOf(Uint8Array.prototype);
  #|  const call = Function.prototype.call;
  #|  const taTag = call.bind(
  #|    Object.getOwnPropertyDescriptor(taProto, Symbol.toStringTag).get,
  #|  );
  #|  const taIndexOf = call.bind(taProto.indexOf);
  #|  const taLen = call.bind(
  #|    Object.getOwnPropertyDescriptor(taProto, "length").get,
  #|  );
  #|  const isSafeInt = Number.isSafeInteger;
  #|  return Object.freeze({
  #|    taTag,
  #|    taCheckLive: (b) => taIndexOf(b, 0, Infinity),
  #|    taLen,
  #|    isSafeInt,
  #|  });
  #|}

///|
#cfg(target="js")
let js_intrinsics : JsIntrinsics = js_capture_intrinsics()

///|
/// Capture and validate `v`'s raw JS `[v.start, v.end)` endpoints once under
/// `try/catch`. Requires `v.buf` to be a genuine `Uint8Array` (including Node
/// `Buffer` and cross-realm `Uint8Array`, verified via the bound intrinsic
/// `%TypedArray%[@@toStringTag]` brand getter; proxies and non-`Uint8Array`
/// views fail closed) and checks liveness via read-only bound intrinsic
/// `%TypedArray%.prototype.indexOf(0, Infinity)` (which checks
/// `ValidateTypedArray` / `IsTypedArrayOutOfBounds` directly on internal slots
/// in O(1) without mutating immutable `ArrayBuffer`s, walking `ArrayBuffer`
/// prototype chains, invoking `Symbol.species`/subclass hooks, or dispatching
/// through mutable `.call`). Returns a handle with `len = -1` on failure.
#cfg(target="js")
extern "js" fn js_capture_view(
  intr : JsIntrinsics,
  v : BytesView,
) -> JsCapturedView =
  #|(intr, v) => {
  #|  try {
  #|    const b = v.buf;
  #|    const s = v.start;
  #|    const e = v.end;
  #|    if (b == null || !intr.isSafeInt(s) || !intr.isSafeInt(e)) {
  #|      return { b: null, s: 0, len: -1 };
  #|    }
  #|    if (s < 0 || e < s || e - s > 0x7fffffff) {
  #|      return { b: null, s: 0, len: -1 };
  #|    }
  #|    if (intr.taTag(b) !== "Uint8Array") {
  #|      return { b: null, s: 0, len: -1 };
  #|    }
  #|    intr.taCheckLive(b);
  #|    const curLen = intr.taLen(b);
  #|    if (!intr.isSafeInt(curLen) || curLen < 0 || e > curLen) {
  #|      return { b: null, s: 0, len: -1 };
  #|    }
  #|    return { b, s, len: (e - s) | 0 };
  #|  } catch {
  #|    return { b: null, s: 0, len: -1 };
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_captured_len(cap : JsCapturedView) -> Int32 =
  #|(cap) => cap.len

///|
/// Copy `len` bytes from a previously captured genuine `Uint8Array` at relative
/// offset `rel_off` into `dst[0 .. len]`, rechecking liveness per chunk via
/// read-only bound intrinsic `%TypedArray%.prototype.indexOf` without touching
/// caller properties or prototype chains.
#cfg(target="js")
extern "js" fn js_copy_captured_chunk(
  intr : JsIntrinsics,
  dst : FixedArray[Byte],
  cap : JsCapturedView,
  rel_off : Int32,
  len : Int32,
) -> Bool =
  #|(intr, dst, cap, relOff, len) => {
  #|  try {
  #|    const src = cap.b;
  #|    const s = cap.s;
  #|    const total = cap.len;
  #|    if (src == null || total < 0 || relOff < 0 || len < 0 || relOff + len > total) {
  #|      return false;
  #|    }
  #|    if (intr.taTag(src) !== "Uint8Array") return false;
  #|    intr.taCheckLive(src);
  #|    const curLen = intr.taLen(src);
  #|    if (!intr.isSafeInt(curLen) || curLen < 0 || s + total > curLen) {
  #|      return false;
  #|    }
  #|    const base = s + relOff;
  #|    for (let i = 0; i < len; i++) {
  #|      dst[i] = src[base + i];
  #|    }
  #|    return true;
  #|  } catch {
  #|    return false;
  #|  }
  #|}

///|
/// Unconditionally copy `v` into a freshly allocated `Bytes` buffer of exact
/// length `expected` so caller backing storage (including full-buffer views or
/// foreign mutable JS views) can never alias internal key material. Returns
/// `None` if the view is invalid (detached/out-of-bounds/non-Uint8Array/
/// unrepresentable length), its length != `expected`, or a foreign JS read fails.
#cfg(target="js")
fn copy_exact_view_safe(v : BytesView, expected : Int32) -> Bytes? {
  let cap = js_capture_view(js_intrinsics, v)
  if js_captured_len(cap) != expected {
    return None
  }
  let out = FixedArray::make(expected, b'\x00')
  if expected > 0 &&
    !js_copy_captured_chunk(js_intrinsics, out, cap, 0, expected) {
    return None
  }
  Some(out.unsafe_reinterpret_as_bytes())
}

///|
#cfg(not(target="js"))
fn copy_exact_view_safe(v : BytesView, expected : Int32) -> Bytes? {
  if v.length() != expected {
    return None
  }
  let out = FixedArray::make(expected, b'\x00')
  for i = 0; i < expected; i = i + 1 {
    out[i] = v[i]
  }
  Some(out.unsafe_reinterpret_as_bytes())
}

///|
fn copy_owned(b : Bytes) -> Bytes {
  let len = b.length()
  let out = FixedArray::make(len, b'\x00')
  for i = 0; i < len; i = i + 1 {
    out[i] = b[i]
  }
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Feed a previously captured message handle into `h` without writing any
/// cache properties onto the caller's JS backing buffer (using at most 4 KiB
/// of temporary scratch memory and rechecking liveness per chunk).
#cfg(target="js")
fn sha512_update_captured(h : @sha512.Sha512, cap : JsCapturedView) -> Bool {
  let total = js_captured_len(cap)
  if total < 0 {
    return false
  }
  if total == 0 {
    return js_copy_captured_chunk(
      js_intrinsics,
      FixedArray::make(0, b'\x00'),
      cap,
      0,
      0,
    )
  }
  let chunk_cap = if total < 4096 { total } else { 4096 }
  let chunk = FixedArray::make(chunk_cap, b'\x00')
  let mut off = 0
  while off < total {
    let rem = total - off
    let n = if rem < chunk_cap { rem } else { chunk_cap }
    if !js_copy_captured_chunk(js_intrinsics, chunk, cap, off, n) {
      return false
    }
    h.update(chunk.unsafe_reinterpret_as_bytes()[0:n])
    off = off + n
  }
  true
}

///|
#cfg(target="js")
fn sha512_update_msg_safe(h : @sha512.Sha512, message : BytesView) -> Bool {
  let cap = js_capture_view(js_intrinsics, message)
  if js_captured_len(cap) < 0 {
    return false
  }
  sha512_update_captured(h, cap)
}

///|
#cfg(not(target="js"))
fn sha512_update_msg_safe(h : @sha512.Sha512, message : BytesView) -> Bool {
  h.update(message)
  true
}

///|
/// Parse a 32-byte RFC 8032 §5.1.3 canonical compressed Edwards25519 public key.
///
/// Raises `Ed25519Error` if `bytes.length() != 32`, if the view's backing
/// buffer was detached or shrunk so the range is out of bounds, if the encoded
/// `y` coordinate is non-canonical (`y >= 2^255 - 19`), if `x == 0` with sign
/// bit `1`, or if the encoding does not represent a point on Edwards25519.
///
/// Canonical low-order (torsion) points on the curve, including the identity
/// point, are accepted as valid Edwards25519 encodings per RFC 8032 §5.1.3.
/// Unlike Go's legacy `ref10`-compatible `crypto/ed25519.Verify`, which accepts
/// non-canonical public key encodings (`y >= p` or `x == 0, sign == 1`),
/// `PublicKey::from_bytes` strictly enforces canonical point decoding.
pub fn PublicKey::from_bytes(bytes : BytesView) -> PublicKey raise Ed25519Error {
  let owned = match copy_exact_view_safe(bytes, PUBLIC_KEY_SIZE) {
    Some(b) => b
    None => raise Ed25519Error("ed25519: invalid public key length")
  }
  let point = match ExtendedPoint::from_bytes_canonical(owned) {
    Some(p) => p
    None => raise Ed25519Error("ed25519: invalid public key encoding")
  }
  { bytes: owned, neg_point: point.negate(), }
}

///|
/// Return the canonical 32-byte RFC 8032 encoding of this public key.
pub fn PublicKey::to_bytes(self : PublicKey) -> Bytes {
  copy_owned(self.bytes)
}

///|
/// Verify an RFC 8032 Ed25519 signature over `message`.
///
/// Returns `false` (never panics) if `signature.length() != 64`, if `message`
/// or `signature` references a detached or out-of-bounds JS backing buffer or
/// fails a foreign read, if `S >= L` (non-canonical scalar), if `R` is not a
/// canonical Edwards25519 point encoding, or if the cofactor-less verification
/// equation `[S]B - [k]A == R` with `k = SHA-512(R || A || message) mod L`
/// does not match `signature[0:32]` byte-for-byte.
///
/// This matches Go 1.26.5 `crypto/ed25519.Verify` on all canonical public keys
/// and the cofactor-less equation in RFC 8032 §6 (whereas RFC 8032 Appendix A
/// clears the cofactor), rejecting non-canonical `R` encodings and low-order
/// residue. Note that reducing `k mod L` can differ from RFC 8032 §5.1.7's
/// literal unreduced-hash equation on public keys with a nonzero torsion
/// component (both low-order and mixed-order points).
///
/// `signature` is validated (length, `S < L`, and canonical `R` point encoding)
/// and snapshotted before `message` is accessed. These no-panic and
/// validation-order guarantees apply to already-constructed `BytesView` values
/// (in JS FFI, implicit `Bytes -> BytesView` coercion reads `buf.length` at the
/// call site before entering `verify`, so bindings accepting untrusted raw JS
/// values should validate them before constructing a `BytesView`). Foreign
/// callers passing a shared or mutable buffer must keep `message` stable for
/// the duration of the call. Verification inputs are public; verification is
/// variable-time.
pub fn PublicKey::verify(
  self : PublicKey,
  message~ : BytesView,
  signature~ : BytesView,
) -> Bool {
  let sig = match copy_exact_view_safe(signature, SIGNATURE_SIZE) {
    Some(s) => s
    None => return false
  }
  let r_sig = sig[0:32]
  let s_sig = sig[32:64]
  if (s_sig[31].to_int() & 0xE0) != 0 ||
    !sc_is_canonical(s_sig) ||
    ExtendedPoint::from_bytes_canonical(r_sig) is None {
    return false
  }
  let kh = @sha512.Sha512()
  kh.update(r_sig)
  kh.update(self.bytes)
  if !sha512_update_msg_safe(kh, message) {
    return false
  }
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
/// signing use fixed-schedule branchless arithmetic; end-to-end timing
/// resistance also depends on `@sha512` and the target runtime (on JS,
/// `@sha512` uses `UInt64`/JS `BigInt`, and compiled arithmetic calls JS
/// runtime intrinsics such as `Math.imul` and `Math.floor`, so JS signing
/// assumes trusted runtime intrinsics in the same realm).
struct PrivateKey {
  seed : Bytes
  pub_bytes : Bytes
  scalar : Bytes
  prefix : Bytes
}

///|
/// Derive an Ed25519 private key from a 32-byte RFC 8032 seed.
///
/// Raises `Ed25519Error` if `seed.length() != 32` or if the view's backing
/// buffer was detached or shrunk so the range is out of bounds.
pub fn PrivateKey::from_seed(seed : BytesView) -> PrivateKey raise Ed25519Error {
  let seed_bytes = match copy_exact_view_safe(seed, SEED_SIZE) {
    Some(b) => b
    None => raise Ed25519Error("ed25519: invalid seed length")
  }
  let digest = @sha512.sum512(seed_bytes)
  let scalar_arr = sc_from_clamped(digest[0:32])
  let scalar = scalar_arr.unsafe_reinterpret_as_bytes()
  let pub_bytes = ExtendedPoint::scalar_base_mult(scalar).to_bytes()
  let prefix = digest[32:64].to_owned()
  { seed: seed_bytes, pub_bytes, scalar, prefix, }
}

///|
#cfg(target="js")
extern "js" fn js_try_call(f : () -> Unit) -> Bool =
  #|(f) => {
  #|  try {
  #|    f();
  #|    return true;
  #|  } catch {
  #|    return false;
  #|  }
  #|}

///|
#cfg(target="js")
fn rand_seed_bytes() -> Bytes? {
  let mut res : Bytes? = None
  if js_try_call(fn() { res = @env.rand(SEED_SIZE) }) {
    res
  } else {
    None
  }
}

///|
#cfg(not(target="js"))
fn rand_seed_bytes() -> Bytes? {
  @env.rand(SEED_SIZE)
}

///|
/// Generate a new Ed25519 private key using 32 bytes from the platform CSPRNG
/// (`@env.rand`).
///
/// Raises `Ed25519Error` if OS entropy is unavailable (for example, on
/// `wasm-gc` or JS hosts where `globalThis.crypto` is missing or throws).
pub fn PrivateKey::generate() -> PrivateKey raise Ed25519Error {
  match rand_seed_bytes() {
    Some(seed) => PrivateKey::from_seed(seed)
    None => raise Ed25519Error("ed25519: failed to generate random seed")
  }
}

///|
/// Return an independent canonical public key handle corresponding to this
/// private key (decoded from canonical public bytes with normalized `Z = 1`,
/// never exposing projective coordinates from secret scalar multiplication).
pub fn PrivateKey::public_key(self : PrivateKey) -> PublicKey {
  let owned = copy_owned(self.pub_bytes)
  match ExtendedPoint::from_bytes_canonical(owned) {
    Some(point) => { bytes: owned, neg_point: point.negate(), }
    None => abort("ed25519: internal public key encoding")
  }
}

///|
/// Return the 32-byte RFC 8032 seed of this private key.
pub fn PrivateKey::seed(self : PrivateKey) -> Bytes {
  copy_owned(self.seed)
}

///|
#cfg(target="js")
fn PrivateKey::sign_hash_two_passes(
  self : PrivateKey,
  message : BytesView,
) -> (Bytes, Bytes, Bytes) {
  let cap = js_capture_view(js_intrinsics, message)
  if js_captured_len(cap) < 0 {
    abort("ed25519: invalidated message view")
  }
  let rh = @sha512.Sha512()
  rh.update(self.prefix)
  if !sha512_update_captured(rh, cap) {
    abort("ed25519: invalidated message view")
  }
  let r = sc_reduce(rh.finish()).unsafe_reinterpret_as_bytes()
  let r_bytes = ExtendedPoint::scalar_base_mult(r).to_bytes()
  let kh = @sha512.Sha512()
  kh.update(r_bytes)
  kh.update(self.pub_bytes)
  if !sha512_update_captured(kh, cap) {
    abort("ed25519: invalidated message view")
  }
  let k = sc_reduce(kh.finish()).unsafe_reinterpret_as_bytes()
  (r, r_bytes, k)
}

///|
#cfg(not(target="js"))
fn PrivateKey::sign_hash_two_passes(
  self : PrivateKey,
  message : BytesView,
) -> (Bytes, Bytes, Bytes) {
  let rh = @sha512.Sha512()
  rh.update(self.prefix)
  rh.update(message)
  let r = sc_reduce(rh.finish()).unsafe_reinterpret_as_bytes()
  let r_bytes = ExtendedPoint::scalar_base_mult(r).to_bytes()
  let kh = @sha512.Sha512()
  kh.update(r_bytes)
  kh.update(self.pub_bytes)
  kh.update(message)
  let k = sc_reduce(kh.finish()).unsafe_reinterpret_as_bytes()
  (r, r_bytes, k)
}

///|
/// Sign `message` deterministically according to RFC 8032 Ed25519 and return
/// the 64-byte signature `R || S`.
///
/// Ed25519 hashes `message` in two independent passes (nonce derivation and
/// challenge computation). Immutable MoonBit `Bytes` automatically guarantee a
/// valid, stable range. Foreign callers passing shared or mutable memory (for
/// example via JS FFI) must pass a valid, non-detached range and keep `message`
/// stable across both passes: concurrent mutation of `message` during signing
/// can reuse the deterministic nonce `R` with different challenges `k` and
/// disclose the signing scalar. Bindings that accept shared memory from an
/// untrusted writer should copy `message` into a single private snapshot before
/// calling `sign`. `sign` aborts if a foreign caller passes an invalidated
/// (detached, out-of-bounds, or non-`Uint8Array`) `BytesView`.
pub fn PrivateKey::sign(self : PrivateKey, message : BytesView) -> Bytes {
  let (r, r_bytes, k) = self.sign_hash_two_passes(message)
  let s_arr = sc_muladd(k, self.scalar, r)
  let sig = FixedArray::make(SIGNATURE_SIZE, b'\x00')
  for i = 0; i < 32; i = i + 1 {
    sig[i] = r_bytes[i]
    sig[32 + i] = s_arr[i]
  }
  sig.unsafe_reinterpret_as_bytes()
}
