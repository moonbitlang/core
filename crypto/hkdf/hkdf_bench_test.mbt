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
fn make_hkdf_bench_bytes(size : Int32, seed : Int32) -> Bytes {
  Bytes::makei(size, i => ((i * 73 + seed) & 0xff).to_byte())
}

///|
test "bench hkdf-sha256 extract 32B" (it : @bench.T) {
  let secret = make_hkdf_bench_bytes(32, 11)
  let salt = make_hkdf_bench_bytes(32, 23)
  it.bench(fn() { it.keep(@hkdf.extract(Sha256, secret~, salt~)) })
}

///|
test "bench hkdf-sha256 extract 256B" (it : @bench.T) {
  let secret = make_hkdf_bench_bytes(256, 11)
  let salt = make_hkdf_bench_bytes(32, 23)
  it.bench(fn() { it.keep(@hkdf.extract(Sha256, secret~, salt~)) })
}

///|
test "bench hkdf-sha256 extract 257B" (it : @bench.T) {
  let secret = make_hkdf_bench_bytes(257, 11)
  let salt = make_hkdf_bench_bytes(32, 23)
  it.bench(fn() { it.keep(@hkdf.extract(Sha256, secret~, salt~)) })
}

///|
test "bench hkdf-sha256 expand 32B" (it : @bench.T) {
  let prk = make_hkdf_bench_bytes(32, 37)
  let info = make_hkdf_bench_bytes(16, 53)
  it.bench(fn() {
    let okm = try! @hkdf.expand(Sha256, pseudorandom_key=prk, info~, key_len=32)
    it.keep(okm)
  })
}

///|
test "bench hkdf-sha256 expand 128B" (it : @bench.T) {
  let prk = make_hkdf_bench_bytes(32, 37)
  let info = make_hkdf_bench_bytes(16, 53)
  it.bench(fn() {
    let okm = try! @hkdf.expand(
      Sha256,
      pseudorandom_key=prk,
      info~,
      key_len=128,
    )
    it.keep(okm)
  })
}

///|
test "bench hkdf-sha256 expand info 256B" (it : @bench.T) {
  let prk = make_hkdf_bench_bytes(32, 37)
  let info = make_hkdf_bench_bytes(256, 53)
  it.bench(fn() {
    let okm = try! @hkdf.expand(Sha256, pseudorandom_key=prk, info~, key_len=32)
    it.keep(okm)
  })
}

///|
test "bench hkdf-sha256 expand info 257B" (it : @bench.T) {
  let prk = make_hkdf_bench_bytes(32, 37)
  let info = make_hkdf_bench_bytes(257, 53)
  it.bench(fn() {
    let okm = try! @hkdf.expand(Sha256, pseudorandom_key=prk, info~, key_len=32)
    it.keep(okm)
  })
}

///|
test "bench hkdf-sha256 key 32B" (it : @bench.T) {
  let secret = make_hkdf_bench_bytes(32, 11)
  let salt = make_hkdf_bench_bytes(32, 23)
  let info = make_hkdf_bench_bytes(16, 53)
  it.bench(fn() {
    let okm = try! @hkdf.key(Sha256, secret~, salt~, info~, key_len=32)
    it.keep(okm)
  })
}

///|
test "bench hkdf-sha512 key 64B" (it : @bench.T) {
  let secret = make_hkdf_bench_bytes(32, 11)
  let salt = make_hkdf_bench_bytes(32, 23)
  let info = make_hkdf_bench_bytes(16, 53)
  it.bench(fn() {
    let okm = try! @hkdf.key(Sha512, secret~, salt~, info~, key_len=64)
    it.keep(okm)
  })
}
