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
let bench_go_cases : Array[(StringView, StringView)] = [
  ("abc", "abc"),
  ("*", "abc"),
  ("*c", "abc"),
  ("a*", "a"),
  ("a*", "abc"),
  ("a*", "ab/c"),
  ("a*/b", "abc/b"),
  ("a*/b", "a/c/b"),
  ("a*b*c*d*e*/f", "axbxcxdxe/f"),
  ("a*b*c*d*e*/f", "axbxcxdxexxx/f"),
  ("a*b*c*d*e*/f", "axbxcxdxe/xxx/f"),
  ("a*b*c*d*e*/f", "axbxcxdxexxx/fff"),
  ("a*b?c*x", "abxbbxdbxebxczzx"),
  ("a*b?c*x", "abxbbxdbxebxczzy"),
  ("ab[c]", "abc"),
  ("ab[b-d]", "abc"),
  ("ab[e-g]", "abc"),
  ("ab[^c]", "abc"),
  ("ab[^b-d]", "abc"),
  ("ab[^e-g]", "abc"),
  ("a\\*b", "a*b"),
  ("a\\*b", "ab"),
  ("a?b", "a☺b"),
  ("a[^a]b", "a☺b"),
  ("a???b", "a☺b"),
  ("a[^a][^a][^a]b", "a☺b"),
  ("[a-ζ]*", "α"),
  ("*[a-ζ]", "A"),
  ("a?b", "a/b"),
  ("a*b", "a/b"),
  ("[\\]a]", "]"),
  ("[\\-]", "-"),
  ("[x\\-]", "x"),
  ("[x\\-]", "-"),
  ("[x\\-]", "z"),
  ("[\\-x]", "x"),
  ("[\\-x]", "-"),
  ("[\\-x]", "a"),
  ("*x", "xxx"),
]

///|
test "bench literal exact match" (it : @bench.T) {
  let pat : StringView = "src/compiler/frontend/parser.mbt"
  let name : StringView = "src/compiler/frontend/parser.mbt"
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench simple suffix wildcard (*.mbt)" (it : @bench.T) {
  let pat : StringView = "src/compiler/frontend/*.mbt"
  let name : StringView = "src/compiler/frontend/typecheck_expr.mbt"
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench multi-star path match" (it : @bench.T) {
  let pat : StringView = "a*b*c*d*e*/f"
  let name : StringView = "axbxcxdxexxx/f"
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench char class + wildcard" (it : @bench.T) {
  let pat : StringView = "a*b[a-z]?c*[0-9]x"
  let name : StringView = "abxbbxdbxebqczz7x"
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench unicode supplementary match" (it : @bench.T) {
  let pat : StringView = "*[😀-😅]?*end"
  let name : StringView = "prefix_αβγ_😂_☺_suffix_end"
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench ReDoS stress (*a*a*a*a*a*a*a*b vs 100 a)" (it : @bench.T) {
  let pat : StringView = "*a*a*a*a*a*a*a*b"
  let name : StringView = "a".repeat(100)
  it.bench(fn() {
    let ok = try! match_glob(pattern=pat, name)
    it.keep(ok)
  })
}

///|
test "bench Go valid matchTests batch (39 cases)" (it : @bench.T) {
  it.bench(fn() {
    let mut hits = 0
    for tc in bench_go_cases {
      let (pat, name) = tc
      if (try! match_posix(pat, name)) {
        hits += 1
      }
    }
    it.keep(hits)
  })
}
