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
test "Hash Eq and Debug" {
  let sha1 : @crypto.Hash = Sha1
  let sha256 : @crypto.Hash = Sha256
  let sha384 : @crypto.Hash = Sha384
  let sha512 : @crypto.Hash = Sha512
  inspect(sha1 == Sha1, content="true")
  inspect(sha256.equal(Sha256), content="true")
  inspect(sha1 == sha256, content="false")
  inspect(sha256 == sha384, content="false")
  inspect(sha384 == sha512, content="false")
  inspect(@debug.to_string(sha1), content="Sha1")
  inspect(@debug.to_string(sha256), content="Sha256")
  inspect(@debug.to_string(sha384), content="Sha384")
  inspect(@debug.to_string(sha512), content="Sha512")
}

///|
test "Hash is shared across hmac, hkdf, and pbkdf2" {
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for h in hashes {
    let as_hmac : @hmac.Hash = h
    let as_hkdf : @hkdf.Hash = h
    let as_pbkdf2 : @pbkdf2.Hash = h
    @test.assert_eq(as_hmac, as_hkdf)
    @test.assert_eq(as_hkdf, as_pbkdf2)
    let tag = @hmac.sum(h, key=b"k", b"msg")
    let prk = @hkdf.extract(h, secret=b"msg", salt=b"k")
    @test.assert_eq(prk, tag)
    let dk = @pbkdf2.key(
      h,
      password=b"k",
      salt=b"salt",
      iter=1,
      key_len=tag.length(),
    )
    @test.assert_eq(dk.length(), tag.length())
  }
  // Verify re-exported type-qualified constructors and canonical `@crypto.*`
  // constructors unify as the same `@crypto.Hash` type.
  let from_hmac = @hmac.Hash::Sha1
  let from_hkdf = @hkdf.Hash::Sha256
  let from_pbkdf2 = @pbkdf2.Hash::Sha384
  let from_root = @crypto.Sha512
  @test.assert_eq(from_hmac, Sha1)
  @test.assert_eq(from_hkdf, Sha256)
  @test.assert_eq(from_pbkdf2, Sha384)
  @test.assert_eq(from_root, Sha512)
}
