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
test "bench pbkdf2 sha256 4096 32B" (it : @bench.T) {
  let password = b"correct horse battery staple"
  let salt = b"0123456789abcdef"
  it.bench(fn() {
    let dk = try! @pbkdf2.key(Sha256, password~, salt~, iter=4096, key_len=32)
    it.keep(dk)
  })
}

///|
test "bench pbkdf2 sha512 4096 32B" (it : @bench.T) {
  let password = b"correct horse battery staple"
  let salt = b"0123456789abcdef"
  it.bench(fn() {
    let dk = try! @pbkdf2.key(Sha512, password~, salt~, iter=4096, key_len=32)
    it.keep(dk)
  })
}

///|
test "bench pbkdf2 sha1 4096 32B" (it : @bench.T) {
  let password = b"correct horse battery staple"
  let salt = b"0123456789abcdef"
  it.bench(fn() {
    let dk = try! @pbkdf2.key(Sha1, password~, salt~, iter=4096, key_len=32)
    it.keep(dk)
  })
}

///|
test "bench pbkdf2 sha384 4096 32B" (it : @bench.T) {
  let password = b"correct horse battery staple"
  let salt = b"0123456789abcdef"
  it.bench(fn() {
    let dk = try! @pbkdf2.key(Sha384, password~, salt~, iter=4096, key_len=32)
    it.keep(dk)
  })
}
