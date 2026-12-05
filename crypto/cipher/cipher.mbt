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
/// Error raised by cipher mode constructors and authenticated decryption.
#derive(@debug.Debug)
suberror CipherError {
  CipherError(String)
}

///|
pub impl Show for CipherError with fn to_string(self) {
  let CipherError(msg) = self
  msg
}

///|
/// A block cipher operating on fixed-size blocks (for example, 16-byte AES).
///
/// Counter-based modes (`Gcm` and `Ctr`) require only forward block encryption.
pub(open) trait Block {
  /// Return the cipher's block size in bytes.
  fn block_size(Self) -> Int32
  /// Encrypt a single block in place. The view length equals `block_size()`.
  fn encrypt_block(Self, MutArrayView[Byte]) -> Unit
}
