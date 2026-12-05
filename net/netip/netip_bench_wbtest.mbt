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
test "bench Addr::parse v4" (it : @bench.T) {
  it.bench(fn() {
    let addr = try! Addr::parse("192.168.140.255")
    it.keep(addr)
  })
}

///|
test "bench Addr::parse v6" (it : @bench.T) {
  it.bench(fn() {
    let addr = try! Addr::parse("2001:db8:85a3::8a2e:370:7334")
    it.keep(addr)
  })
}

///|
test "bench Addr::parse v6 full" (it : @bench.T) {
  it.bench(fn() {
    let addr = try! Addr::parse("fd7a:115c:a1e0:ab12:4843:cd96:626b:430b")
    it.keep(addr)
  })
}

///|
test "bench Addr::to_string v4" (it : @bench.T) {
  let addr = try! Addr::parse("192.168.140.255")
  it.bench(fn() {
    let s = addr.to_string()
    it.keep(s)
  })
}

///|
test "bench Addr::to_string v6" (it : @bench.T) {
  let addr = try! Addr::parse("2001:db8:85a3::8a2e:370:7334")
  it.bench(fn() {
    let s = addr.to_string()
    it.keep(s)
  })
}

///|
test "bench Prefix::parse v4" (it : @bench.T) {
  it.bench(fn() {
    let p = try! Prefix::parse("192.168.140.0/24")
    it.keep(p)
  })
}

///|
test "bench Prefix::parse v6" (it : @bench.T) {
  it.bench(fn() {
    let p = try! Prefix::parse("2001:db8:85a3::/48")
    it.keep(p)
  })
}

///|
test "bench Prefix::contains v4" (it : @bench.T) {
  let p = try! Prefix::parse("192.168.140.0/24")
  let a = try! Addr::parse("192.168.140.255")
  it.bench(fn() { it.keep(p.contains(a)) })
}

///|
test "bench Prefix::contains v6" (it : @bench.T) {
  let p = try! Prefix::parse("2001:db8:85a3::/48")
  let a = try! Addr::parse("2001:db8:85a3::8a2e:370:7334")
  it.bench(fn() { it.keep(p.contains(a)) })
}
