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
const X25519_KEY_LEN : Int32 = 32

///|
let zero_32 : Bytes = Bytes::make(X25519_KEY_LEN, b'\x00')

///|
/// Error raised when an ECDH key is invalid, random key generation fails, or a
/// key exchange produces an invalid shared secret (such as an all-zero X25519
/// result from a low-order peer public key).
#derive(@debug.Debug)
suberror EcdhError {
  EcdhError(String)
}

///|
pub impl Show for EcdhError with fn to_string(self) {
  let EcdhError(msg) = self
  msg
}

///|
/// Elliptic curve used for Diffie-Hellman key exchange.
#non_exhaustive
#derive(Eq, Hash, @debug.Debug)
pub(all) enum Curve {
  /// X25519 over Curve25519 (RFC 7748, Section 5).
  X25519
}

///|
/// An ECDH private key.
struct PrivateKey {
  curve : Curve
  bytes : Bytes
  mut pub_key : PublicKey?
}

///|
/// An ECDH public key.
struct PublicKey {
  curve : Curve
  bytes : Bytes
}

///|
pub impl Eq for PublicKey with fn equal(self, other) {
  self.curve == other.curve && self.bytes == other.bytes
}

///|
pub impl Hash for PublicKey with fn hash_combine(self, hasher) {
  hasher.combine(self.curve)
  hasher.combine(self.bytes)
}

///|
pub impl @debug.Debug for PublicKey with fn to_repr(self) {
  @debug.Repr::opaque_("PublicKey", Repr((self.curve, self.bytes)))
}

///|
/// Decode a `PrivateKey` for `curve` from its raw byte encoding.
///
/// For `X25519`, `key` must be exactly 32 bytes. The original unclamped bytes
/// are preserved by `PrivateKey::to_bytes`; RFC 7748 scalar clamping is applied
/// internally when deriving a public key or shared secret.
///
/// Raises `EcdhError` if `key` does not have a valid length for `curve`.
pub fn PrivateKey::from_bytes(
  curve : Curve,
  key : BytesView,
) -> PrivateKey raise EcdhError {
  match curve {
    X25519 => {
      if key.length() != X25519_KEY_LEN {
        raise EcdhError(
          "ecdh: invalid X25519 private key length: expected 32 bytes, got \{key.length()}",
        )
      }
      { curve, bytes: key.to_owned(), pub_key: None, }
    }
  }
}

///|
/// Generate a random `PrivateKey` for `curve` using the platform's
/// cryptographically secure random source (`@env.rand`).
///
/// Raises `EcdhError` if platform entropy is unavailable or fails.
pub fn PrivateKey::generate(curve : Curve) -> PrivateKey raise EcdhError {
  match curve {
    X25519 =>
      match @env.rand(X25519_KEY_LEN) {
        Some(bytes) if bytes.length() == X25519_KEY_LEN =>
          { curve, bytes, pub_key: None, }
        _ => raise EcdhError("ecdh: platform random source unavailable")
      }
  }
}

///|
/// Return the elliptic curve associated with this private key.
pub fn PrivateKey::curve(self : PrivateKey) -> Curve {
  self.curve
}

///|
/// Derive the `PublicKey` corresponding to this private key.
pub fn PrivateKey::public_key(self : PrivateKey) -> PublicKey {
  match self.pub_key {
    Some(pk) => pk
    None => {
      let pk : PublicKey = match self.curve {
        X25519 =>
          {
            curve: self.curve,
            bytes: x25519_scalar_mult(self.bytes, x25519_basepoint),
          }
      }
      self.pub_key = Some(pk)
      pk
    }
  }
}

///|
/// Return the raw byte encoding of this private key.
///
/// For `X25519`, this returns the 32-byte key as originally provided or
/// generated (without scalar clamping).
pub fn PrivateKey::to_bytes(self : PrivateKey) -> Bytes {
  self.bytes
}

///|
/// Perform an ECDH key exchange with `remote` and return the shared secret.
///
/// For `X25519`, computes the 32-byte shared secret per RFC 7748 Section 6.1
/// and checks in constant time that the result is not all zeros, raising
/// `EcdhError` if `remote` is a low-order point or uses a different curve.
///
/// Callers should pass the returned shared secret through a key derivation
/// function (such as `moonbitlang/core/crypto/hkdf`) before using it as a
/// symmetric key.
pub fn PrivateKey::ecdh(
  self : PrivateKey,
  remote : PublicKey,
) -> Bytes raise EcdhError {
  if self.curve != remote.curve {
    raise EcdhError("ecdh: private key and public key curves do not match")
  }
  match self.curve {
    X25519 => {
      let secret = x25519_scalar_mult(self.bytes, remote.bytes)
      if @subtle.constant_time_compare(secret, zero_32) == 1 {
        raise EcdhError("ecdh: bad X25519 remote ECDH input: low order point")
      }
      secret
    }
  }
}

///|
/// Decode a `PublicKey` for `curve` from its raw byte encoding.
///
/// For `X25519`, `key` must be exactly 32 bytes. Adversarially chosen low-order
/// public keys are accepted here and rejected during `PrivateKey::ecdh`,
/// matching RFC 7748 Section 6.1.
///
/// Raises `EcdhError` if `key` does not have a valid length for `curve`.
pub fn PublicKey::from_bytes(
  curve : Curve,
  key : BytesView,
) -> PublicKey raise EcdhError {
  match curve {
    X25519 => {
      if key.length() != X25519_KEY_LEN {
        raise EcdhError(
          "ecdh: invalid X25519 public key length: expected 32 bytes, got \{key.length()}",
        )
      }
      { curve, bytes: key.to_owned(), }
    }
  }
}

///|
/// Return the elliptic curve associated with this public key.
pub fn PublicKey::curve(self : PublicKey) -> Curve {
  self.curve
}

///|
/// Return the raw byte encoding of this public key.
pub fn PublicKey::to_bytes(self : PublicKey) -> Bytes {
  self.bytes
}
