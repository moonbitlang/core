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
fn make_ascii_corpus() -> FixedArray[Char] {
  let sample = "The quick brown fox jumps over the lazy dog! 0123456789\t\nKey=Status "
  let chars = sample.to_array()
  let n = chars.length()
  FixedArray::makei(1024, fn(i) { chars[i % n] })
}

///|
fn make_mixed_unicode_corpus() -> FixedArray[Char] {
  let sample = "Hello, 世界! Σigma ß µ ÿ À Жё ٠١٢\u{3000}😀\u{0301} ǅ K ſ 𐐀 𞤀 0123\t\n"
  let chars = sample.to_array()
  let n = chars.length()
  FixedArray::makei(1024, fn(i) { chars[i % n] })
}

///|
test "bench is_letter ascii (1024 chars)" (it : @bench.T) {
  let data = make_ascii_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      if is_letter(c) {
        acc += 1
      }
    }
    it.keep(acc)
  })
}

///|
test "bench is_letter mixed unicode (1024 chars)" (it : @bench.T) {
  let data = make_mixed_unicode_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      if is_letter(c) {
        acc += 1
      }
    }
    it.keep(acc)
  })
}

///|
test "bench is_space ascii (1024 chars)" (it : @bench.T) {
  let data = make_ascii_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      if is_space(c) {
        acc += 1
      }
    }
    it.keep(acc)
  })
}

///|
test "bench is_space mixed unicode (1024 chars)" (it : @bench.T) {
  let data = make_mixed_unicode_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      if is_space(c) {
        acc += 1
      }
    }
    it.keep(acc)
  })
}

///|
test "bench to_lower ascii (1024 chars)" (it : @bench.T) {
  let data = make_ascii_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      acc += to_lower(c).to_int()
    }
    it.keep(acc)
  })
}

///|
test "bench to_lower mixed unicode (1024 chars)" (it : @bench.T) {
  let data = make_mixed_unicode_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      acc += to_lower(c).to_int()
    }
    it.keep(acc)
  })
}

///|
test "bench simple_fold ascii (1024 chars)" (it : @bench.T) {
  let data = make_ascii_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      acc += simple_fold(c).to_int()
    }
    it.keep(acc)
  })
}

///|
test "bench simple_fold mixed unicode (1024 chars)" (it : @bench.T) {
  let data = make_mixed_unicode_corpus()
  it.bench(fn() {
    let mut acc = 0
    for c in data {
      acc += simple_fold(c).to_int()
    }
    it.keep(acc)
  })
}
