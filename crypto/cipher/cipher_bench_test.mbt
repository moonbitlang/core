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
fn make_bench_bytes(size : Int32) -> Bytes {
  Bytes::makei(size, i => ((i * 73 + i / 19) & 0xFF).to_byte())
}

///|
/// Fast 16-byte toy block cipher to isolate pure `Gcm` (GHASH + GCTR) overhead.
priv struct BenchZeroBlock {}

///|
impl @cipher.Block for BenchZeroBlock with fn block_size(_self) {
  16
}

///|
impl @cipher.Block for BenchZeroBlock with fn encrypt_block(_self, block) {
  // Minimal non-zero permutation so H is non-trivial
  block[0] = block[0] ^ b'\x66'
  block[15] = block[15] ^ b'\x2e'
}

///|
test "bench gcm seal (ghash+gctr) 64B" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = make_bench_bytes(64)
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench gcm seal (ghash+gctr) 1KiB" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = make_bench_bytes(1024)
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench gcm seal (ghash+gctr) 64KiB" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let pt = make_bench_bytes(65536)
  it.bench(fn() { it.keep(try! gcm.seal(nonce~, pt, aad~)) })
}

///|
test "bench gcm open (ghash+gctr) 64B" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let ct = gcm.seal(nonce~, make_bench_bytes(64), aad~)
  it.bench(fn() { it.keep(try! gcm.open(nonce~, ct, aad~)) })
}

///|
test "bench gcm open (ghash+gctr) 1KiB" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let ct = gcm.seal(nonce~, make_bench_bytes(1024), aad~)
  it.bench(fn() { it.keep(try! gcm.open(nonce~, ct, aad~)) })
}

///|
test "bench gcm open (ghash+gctr) 64KiB" (it : @bench.T) {
  let gcm = @cipher.Gcm(BenchZeroBlock::{ })
  let nonce = Bytes::make(12, b'\x01')
  let aad = Bytes::make(16, b'\xAA')
  let ct = gcm.seal(nonce~, make_bench_bytes(65536), aad~)
  it.bench(fn() { it.keep(try! gcm.open(nonce~, ct, aad~)) })
}

///|
test "bench ctr xor_key_stream 64KiB" (it : @bench.T) {
  let iv = Bytes::make(16, b'\x01')
  let buf = make_bench_bytes(65536).to_fixedarray()
  let ctr = @cipher.Ctr(BenchZeroBlock::{ }, iv~)
  it.bench(fn() {
    ctr.xor_key_stream(buf.mut_view())
    it.keep(buf[0])
  })
}
