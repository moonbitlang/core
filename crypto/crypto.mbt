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
/// Cryptographic hash algorithm identifier shared across keyed constructions
/// such as `crypto/hmac`, `crypto/hkdf`, and `crypto/pbkdf2`.
#derive(Eq, @builtin.Hash, @debug.Debug)
#non_exhaustive
pub(all) enum Hash {
  /// SHA-1 (20-byte digest, 64-byte block size). Prefer SHA-256 or stronger for
  /// new applications; use SHA-1 only for legacy protocol compatibility.
  Sha1
  /// SHA-256 (32-byte digest, 64-byte block size).
  Sha256
  /// SHA-384 (48-byte digest, 128-byte block size).
  Sha384
  /// SHA-512 (64-byte digest, 128-byte block size).
  Sha512
}
