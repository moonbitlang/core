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
test "bench parse_media_type simple" (it : @bench.T) {
  let input = "text/plain; charset=utf-8"
  it.bench(fn() {
    let (mt, params) = try! parse_media_type(input)
    it.keep(mt.length() + params.length())
  })
}

///|
test "bench parse_media_type quoted and escaped" (it : @bench.T) {
  let input = "multipart/form-data; boundary=\"----WebKitFormBoundary7MA4YWxk\"; name=\"file\"; filename=\"\\\"report\\\" 2026.pdf\""
  it.bench(fn() {
    let (mt, params) = try! parse_media_type(input)
    it.keep(mt.length() + params.length())
  })
}

///|
test "bench parse_media_type rfc2231 utf8" (it : @bench.T) {
  let input = "attachment; filename=\"fallback.png\"; filename*=UTF-8''%E6%95%B0%E6%8D%AE%E7%BB%9F%E8%AE%A1-%c3%a4-%e2%82%ac.png"
  it.bench(fn() {
    let (mt, params) = try! parse_media_type(input)
    it.keep(mt.length() + params.length())
  })
}

///|
test "bench parse_media_type rfc2231 continuation" (it : @bench.T) {
  let input = "application/x-stuff; title*0*=us-ascii'en'This%20is%20even%20more%20; title*1*=%2A%2A%2Afun%2A%2A%2A%20; title*2=\"isn't it!\""
  it.bench(fn() {
    let (mt, params) = try! parse_media_type(input)
    it.keep(mt.length() + params.length())
  })
}

///|
test "bench format_media_type simple" (it : @bench.T) {
  let params = Map([("charset", "utf-8")])
  it.bench(fn() {
    let out = try! format_media_type("text/plain", params)
    it.keep(out.length())
  })
}

///|
test "bench format_media_type multi quoted" (it : @bench.T) {
  let params = Map([
    ("boundary", "----WebKitFormBoundary7MA4YWxk"),
    ("name", "file"),
    ("filename", "\"report\" 2026.pdf"),
  ])
  it.bench(fn() {
    let out = try! format_media_type("multipart/form-data", params)
    it.keep(out.length())
  })
}

///|
test "bench format_media_type rfc2231 utf8" (it : @bench.T) {
  let params = Map([("filename", "数据统计-ä-€.png")])
  it.bench(fn() {
    let out = try! format_media_type("attachment", params)
    it.keep(out.length())
  })
}
