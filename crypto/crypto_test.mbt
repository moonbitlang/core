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
  inspect(sha1.hash() == @crypto.Sha1.hash(), content="true")
  let sizes : Map[@crypto.Hash, Int32] = Map([
    (Sha1, 20),
    (Sha256, 32),
    (Sha384, 48),
    (Sha512, 64),
  ])
  @debug.debug_inspect(sizes.get(Sha256), content="Some(32)")
  @debug.debug_inspect(sizes.get(Sha512), content="Some(64)")
}

///|
test "Hash is shared across hmac, hkdf, and pbkdf2" {
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for h in hashes {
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
  // Bare constructors resolve from the expected `@crypto.Hash` parameter type,
  // and canonical `@crypto.*` bindings unify with `@crypto.Hash`.
  let sha256 = @crypto.Sha256
  let sha384 = @crypto.Sha384
  @test.assert_eq(
    @hmac.sum(Sha256, key=b"k", b"msg"),
    @hmac.sum(sha256, key=b"k", b"msg"),
  )
  @test.assert_eq(
    @hkdf.extract(Sha384, secret=b"msg", salt=b"k"),
    @hkdf.extract(sha384, secret=b"msg", salt=b"k"),
  )
}
