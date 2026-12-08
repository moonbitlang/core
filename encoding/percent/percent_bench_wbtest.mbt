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
test "bench decode" (b : @bench.T) {
  let plain_short = "application-name_v1.2.3~beta"
  let plain_long = "unreserved-segment_0123456789.~".repeat(16)
  let sparse = "Application%20Support%2FMy%20Documents%2Freport%20final.pdf"
  let dense_utf8 = "%E4%B8%AD%E6%96%87%F0%9F%8C%99".repeat(16)
  let lossy_malformed = "100%25%20ready%2%41%zz%C3%A9%80".repeat(8)
  b.bench(name="decode plain short", fn() { b.keep(try! decode(plain_short)) })
  b.bench(name="decode plain long", fn() { b.keep(try! decode(plain_long)) })
  b.bench(name="decode sparse escapes", fn() { b.keep(try! decode(sparse)) })
  b.bench(name="decode dense utf8", fn() { b.keep(try! decode(dense_utf8)) })
  b.bench(name="decode_lossy plain long", fn() {
    b.keep(decode_lossy(plain_long))
  })
  b.bench(name="decode_lossy malformed", fn() {
    b.keep(decode_lossy(lossy_malformed))
  })
}

///|
test "bench decode_to_bytes" (b : @bench.T) {
  let plain_long = "unreserved-segment_0123456789.~".repeat(16)
  let sparse = "Application%20Support%2FMy%20Documents%2Freport%20final.pdf"
  let dense = "%E4%B8%AD%E6%96%87%FF%00%F0%9F%8C%99".repeat(16)
  b.bench(name="decode_to_bytes plain long", fn() {
    b.keep(try! decode_to_bytes(plain_long))
  })
  b.bench(name="decode_to_bytes sparse", fn() {
    b.keep(try! decode_to_bytes(sparse))
  })
  b.bench(name="decode_to_bytes dense", fn() {
    b.keep(try! decode_to_bytes(dense))
  })
}

///|
test "bench encode" (b : @bench.T) {
  let plain_short = "application-name_v1.2.3~beta"
  let plain_long = "unreserved-segment_0123456789.~".repeat(16)
  let mixed_ascii = "Application Support/My Documents/report final?a=1&b=2#top"
  let unicode = "中文测试🌙café_123".repeat(16)
  b.bench(name="encode plain short", fn() { b.keep(encode(plain_short)) })
  b.bench(name="encode plain long", fn() { b.keep(encode(plain_long)) })
  b.bench(name="encode mixed ascii", fn() { b.keep(encode(mixed_ascii)) })
  b.bench(name="encode unicode", fn() { b.keep(encode(unicode)) })
}
