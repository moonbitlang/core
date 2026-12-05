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
fn make_sha512_bench_bytes(size : Int32) -> Bytes {
  Bytes::makei(size, i => ((i * 73 + i / 19) & 0xFF).to_byte())
}

///|
test "bench sum512 64B" (it : @bench.T) {
  let data = make_sha512_bench_bytes(64)
  it.bench(fn() { it.keep(@sha512.sum512(data)) })
}

///|
test "bench sum512 1KiB" (it : @bench.T) {
  let data = make_sha512_bench_bytes(1024)
  it.bench(fn() { it.keep(@sha512.sum512(data)) })
}

///|
test "bench sum512 64KiB offset 0" (it : @bench.T) {
  let data = make_sha512_bench_bytes(65536)
  it.bench(fn() { it.keep(@sha512.sum512(data)) })
}

///|
test "bench sum512 64KiB offset 1" (it : @bench.T) {
  let raw = make_sha512_bench_bytes(65537)
  let data = raw[1:]
  it.bench(fn() { it.keep(@sha512.sum512(data)) })
}
