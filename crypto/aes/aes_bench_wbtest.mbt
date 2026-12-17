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
test "bench aes128 encrypt 256 blocks (4 KiB)" (it : @bench.T) {
  let cipher = try! Cipher(key=Bytes::make(16, b'\x42'))
  let block = FixedArray::make(16, b'\x11')
  it.bench(fn() {
    for _ in 0..<256 {
      cipher.encrypt_block(block.mut_view())
    }
    it.keep(block[0])
  })
}

///|
test "bench aes128 decrypt 256 blocks (4 KiB)" (it : @bench.T) {
  let cipher = try! Cipher(key=Bytes::make(16, b'\x42'))
  let block = FixedArray::make(16, b'\x11')
  it.bench(fn() {
    for _ in 0..<256 {
      cipher.decrypt_block(block.mut_view())
    }
    it.keep(block[0])
  })
}

///|
test "bench aes256 encrypt 256 blocks (4 KiB)" (it : @bench.T) {
  let cipher = try! Cipher(key=Bytes::make(32, b'\x42'))
  let block = FixedArray::make(16, b'\x11')
  it.bench(fn() {
    for _ in 0..<256 {
      cipher.encrypt_block(block.mut_view())
    }
    it.keep(block[0])
  })
}

///|
test "bench aes256 decrypt 256 blocks (4 KiB)" (it : @bench.T) {
  let cipher = try! Cipher(key=Bytes::make(32, b'\x42'))
  let block = FixedArray::make(16, b'\x11')
  it.bench(fn() {
    for _ in 0..<256 {
      cipher.decrypt_block(block.mut_view())
    }
    it.keep(block[0])
  })
}

///|
test "bench aes128-gcm seal 64 B" (it : @bench.T) {
  let gcm = try! Gcm(key=Bytes::make(16, b'\x42'))
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = Bytes::makei(64, i => (i & 0xFF).to_byte())
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench aes128-gcm seal 4 KiB" (it : @bench.T) {
  let gcm = try! Gcm(key=Bytes::make(16, b'\x42'))
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = Bytes::makei(4096, i => (i & 0xFF).to_byte())
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench aes128-gcm seal 64 KiB" (it : @bench.T) {
  let gcm = try! Gcm(key=Bytes::make(16, b'\x42'))
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = Bytes::makei(65536, i => (i & 0xFF).to_byte())
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench aes128-gcm open 4 KiB" (it : @bench.T) {
  let gcm = try! Gcm(key=Bytes::make(16, b'\x42'))
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let ct = try! gcm.seal(
    nonce~,
    Bytes::makei(4096, i => (i & 0xFF).to_byte()),
    aad~,
  )
  it.bench(fn() { it.keep(try! gcm.open(nonce~, ct, aad~)) })
}

///|
test "bench aes128-ctr xor_key_stream 4 KiB" (it : @bench.T) {
  let ctr = try! Ctr(key=Bytes::make(16, b'\x42'), iv=Bytes::make(16, b'\x01'))
  let buf = FixedArray::make(4096, b'\x11')
  it.bench(fn() {
    ctr.xor_key_stream(buf.mut_view())
    it.keep(buf[0])
  })
}

///|
test "bench aes128-ctr xor_key_stream 64 KiB" (it : @bench.T) {
  let ctr = try! Ctr(key=Bytes::make(16, b'\x42'), iv=Bytes::make(16, b'\x01'))
  let buf = FixedArray::make(65536, b'\x11')
  it.bench(fn() {
    ctr.xor_key_stream(buf.mut_view())
    it.keep(buf[0])
  })
}
