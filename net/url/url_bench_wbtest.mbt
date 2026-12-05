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
let bench_url_str : String = "https://user:pass@api.example.com:8443/v1/projects/42/items/hello%20world?page=2&limit=50&filter=status+active&tag=a%2Bb#section-3"

///|
let bench_url_parsed : Url = try! Url::parse(bench_url_str)

///|
let bench_base_url : Url = try! Url::parse(
  "https://api.example.com/v1/projects/42/items/detail",
)

///|
let bench_ref_url : Url = try! Url::parse("../../99/./summary?expand=true#top")

///|
let bench_query_str : String = "page=2&limit=50&filter=status+active&tag=a%2Bb&sort=created_at&dir=desc&q=moonbit+url+parser"

///|
let bench_values : Values = try! parse_query(bench_query_str)

///|
test "bench Url::parse" (it : @bench.T) {
  it.bench(fn() {
    let u = try! Url::parse(bench_url_str)
    it.keep(u.host().length())
  })
}

///|
test "bench Url::to_string" (it : @bench.T) {
  it.bench(fn() { it.keep(bench_url_parsed.to_string().length()) })
}

///|
test "bench Url::resolve" (it : @bench.T) {
  it.bench(fn() {
    it.keep(bench_base_url.resolve(bench_ref_url).path().length())
  })
}

///|
test "bench parse_query" (it : @bench.T) {
  it.bench(fn() {
    let v = try! parse_query(bench_query_str)
    it.keep(v.has("q"))
  })
}

///|
test "bench Values::encode" (it : @bench.T) {
  it.bench(fn() { it.keep(bench_values.encode().length()) })
}
