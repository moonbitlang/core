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
fn bench_sample_bytes(n : Int32) -> Bytes {
  Bytes::makei(n, i => ((i * 73 + 19) & 0xFF).to_byte())
}

///|
let bench_bytes_1k : Bytes = bench_sample_bytes(1024)

///|
let bench_bytes_4k : Bytes = bench_sample_bytes(4096)

///|
let bench_bytes_64k : Bytes = bench_sample_bytes(65536)

///|
let bench_pem_1k : Bytes = encode("CERTIFICATE", bench_bytes_1k)

///|
let bench_pem_4k : Bytes = encode("PRIVATE KEY", bench_bytes_4k)

///|
let bench_pem_64k : Bytes = encode("CERTIFICATE", bench_bytes_64k)

///|
test "bench encode 1 KiB cert" (it : @bench.T) {
  it.bench(fn() { it.keep(encode("CERTIFICATE", bench_bytes_1k).length()) })
}

///|
test "bench encode 4 KiB key" (it : @bench.T) {
  it.bench(fn() { it.keep(encode("PRIVATE KEY", bench_bytes_4k).length()) })
}

///|
test "bench encode 64 KiB block" (it : @bench.T) {
  it.bench(fn() { it.keep(encode("CERTIFICATE", bench_bytes_64k).length()) })
}

///|
test "bench decode 1 KiB cert" (it : @bench.T) {
  it.bench(fn() {
    let blocks = try! decode(bench_pem_1k)
    it.keep(blocks[0].bytes.length())
  })
}

///|
test "bench decode 4 KiB key" (it : @bench.T) {
  it.bench(fn() {
    let blocks = try! decode(bench_pem_4k)
    it.keep(blocks[0].bytes.length())
  })
}

///|
test "bench decode 64 KiB block" (it : @bench.T) {
  it.bench(fn() {
    let blocks = try! decode(bench_pem_64k)
    it.keep(blocks[0].bytes.length())
  })
}
