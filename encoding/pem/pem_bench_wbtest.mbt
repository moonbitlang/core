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
let bench_block_1k : Block = {
  block_type: "CERTIFICATE",
  headers: Map([]),
  bytes: bench_sample_bytes(1024),
}

///|
let bench_block_4k_headers : Block = {
  block_type: "RSA PRIVATE KEY",
  headers: {
    "Proc-Type": "4,ENCRYPTED",
    "DEK-Info": "AES-256-CBC,0123456789ABCDEF0123456789ABCDEF",
  },
  bytes: bench_sample_bytes(4096),
}

///|
let bench_block_64k : Block = {
  block_type: "CERTIFICATE",
  headers: Map([]),
  bytes: bench_sample_bytes(65536),
}

///|
let bench_pem_1k : Bytes = try! encode(bench_block_1k)

///|
let bench_pem_4k_headers : Bytes = try! encode(bench_block_4k_headers)

///|
let bench_pem_64k : Bytes = try! encode(bench_block_64k)

///|
test "bench encode 1 KiB cert" (it : @bench.T) {
  it.bench(fn() { it.keep((try! encode(bench_block_1k)).length()) })
}

///|
test "bench encode 4 KiB key with headers" (it : @bench.T) {
  it.bench(fn() { it.keep((try! encode(bench_block_4k_headers)).length()) })
}

///|
test "bench encode 64 KiB block" (it : @bench.T) {
  it.bench(fn() { it.keep((try! encode(bench_block_64k)).length()) })
}

///|
test "bench decode 1 KiB cert" (it : @bench.T) {
  it.bench(fn() {
    match decode(bench_pem_1k) {
      Some((blk, _)) => it.keep(blk.bytes.length())
      None => it.keep(0)
    }
  })
}

///|
test "bench decode 4 KiB key with headers" (it : @bench.T) {
  it.bench(fn() {
    match decode(bench_pem_4k_headers) {
      Some((blk, _)) => it.keep(blk.bytes.length())
      None => it.keep(0)
    }
  })
}

///|
test "bench decode 64 KiB block" (it : @bench.T) {
  it.bench(fn() {
    match decode(bench_pem_64k) {
      Some((blk, _)) => it.keep(blk.bytes.length())
      None => it.keep(0)
    }
  })
}
