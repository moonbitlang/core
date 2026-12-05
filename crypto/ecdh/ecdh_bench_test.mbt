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
test "bench x25519 public_key" (it : @bench.T) {
  let raw = try! @hex.decode(
    "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
  )
  it.bench(fn() {
    let sk = try! @ecdh.PrivateKey::from_bytes(X25519, raw)
    it.keep(sk.public_key())
  })
}

///|
test "bench x25519 ecdh" (it : @bench.T) {
  let sk = try! @ecdh.PrivateKey::from_bytes(
    X25519,
    try! @hex.decode(
      "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
    ),
  )
  let pk = try! @ecdh.PublicKey::from_bytes(
    X25519,
    try! @hex.decode(
      "de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f",
    ),
  )
  it.bench(fn() {
    let secret = try! sk.ecdh(pk)
    it.keep(secret)
  })
}
