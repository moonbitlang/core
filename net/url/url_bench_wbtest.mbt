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
test "bench parse simple" (it : @bench.T) {
  let input = "https://api.example.com/v1/users/12345"
  it.bench(() => {
    let u = try! parse(input)
    it.keep(u.path.length())
  })
}

///|
test "bench parse full" (it : @bench.T) {
  let input = "https://alice:secret@api.example.com:8443/v1/search/items%20list?q=moonbit+lang&page=2&sort=desc#results"
  it.bench(() => {
    let u = try! parse(input)
    it.keep(u.path.length())
  })
}

///|
test "bench parse ipv6" (it : @bench.T) {
  let input = "https://[2001:db8::1%25eth0]:8443/api/v1/status?ok=1"
  it.bench(() => {
    let u = try! parse(input)
    it.keep(u.path.length())
  })
}

///|
test "bench to_string full" (it : @bench.T) {
  let u = try! parse(
    "https://alice:secret@api.example.com:8443/v1/search/items%20list?q=moonbit+lang&page=2&sort=desc#results",
  )
  it.bench(() => it.keep(u.to_string().length()))
}

///|
test "bench resolve_reference" (it : @bench.T) {
  let base = try! parse("https://example.com/a/b/c/d")
  let reference = try! parse("../../x/./y?q=1#f")
  it.bench(() => {
    let r = base.resolve_reference(reference)
    it.keep(r.path.length())
  })
}

///|
test "bench decode_query simple" (it : @bench.T) {
  let q = "q=moonbit+lang&page=2&sort=desc&filter=active"
  it.bench(() => {
    let pairs = try! decode_query(q)
    it.keep(pairs.length())
  })
}

///|
test "bench decode_query percent" (it : @bench.T) {
  let q = "name=hello+world&path=%2Fusers%2Falice%2Fdocs&lang=%E4%B8%AD%E6%96%87&tag=a%26b"
  it.bench(() => {
    let pairs = try! decode_query(q)
    it.keep(pairs.length())
  })
}

///|
test "bench encode_query" (it : @bench.T) {
  let pairs : ReadOnlyArray[(String, String)] = [
    ("q", "moonbit lang"),
    ("page", "2"),
    ("path", "/users/alice/docs"),
    ("lang", "中文"),
  ]
  it.bench(() => it.keep(encode_query(pairs).length()))
}
