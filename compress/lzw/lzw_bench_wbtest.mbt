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
fn make_bench_text_64k() -> Bytes {
  let phrase = b"The quick brown fox jumps over the lazy dog. Lempel-Ziv-Welch (LZW) variable-width dictionary compression in MoonBit.\n"
  let n = 65536
  let buf = FixedArray::make(n, b'\x00')
  let plen = phrase.length()
  for i in 0..<n {
    buf[i] = phrase[i % plen]
  }
  Bytes::from_array(buf)
}

///|
fn make_bench_binary_64k() -> Bytes {
  let n = 65536
  let buf = FixedArray::make(n, b'\x00')
  let mut state : UInt32 = 0x12345678U
  for i in 0..<n {
    if (i & 3) == 0 {
      state = state ^ (state << 13)
      state = state ^ (state >> 17)
      state = state ^ (state << 5)
    }
    buf[i] = ((state >> ((i & 3) * 8)) & 0xFFU).to_byte()
  }
  Bytes::from_array(buf)
}

///|
test "bench compress 64KiB text Lsb" (it : @bench.T) {
  let data = make_bench_text_64k()
  it.bench(fn() {
    let out = try! compress(data, order=Lsb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench compress 64KiB text Msb" (it : @bench.T) {
  let data = make_bench_text_64k()
  it.bench(fn() {
    let out = try! compress(data, order=Msb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench decompress 64KiB text Lsb" (it : @bench.T) {
  let compressed = try! compress(make_bench_text_64k(), order=Lsb, lit_width=8)
  it.bench(fn() {
    let out = try! decompress(compressed, order=Lsb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench decompress 64KiB text Msb" (it : @bench.T) {
  let compressed = try! compress(make_bench_text_64k(), order=Msb, lit_width=8)
  it.bench(fn() {
    let out = try! decompress(compressed, order=Msb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench compress 64KiB binary Lsb" (it : @bench.T) {
  let data = make_bench_binary_64k()
  it.bench(fn() {
    let out = try! compress(data, order=Lsb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench compress 64KiB binary Msb" (it : @bench.T) {
  let data = make_bench_binary_64k()
  it.bench(fn() {
    let out = try! compress(data, order=Msb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench decompress 64KiB binary Lsb" (it : @bench.T) {
  let compressed = try! compress(
    make_bench_binary_64k(),
    order=Lsb,
    lit_width=8,
  )
  it.bench(fn() {
    let out = try! decompress(compressed, order=Lsb, lit_width=8)
    it.keep(out.length())
  })
}

///|
test "bench decompress 64KiB binary Msb" (it : @bench.T) {
  let compressed = try! compress(
    make_bench_binary_64k(),
    order=Msb,
    lit_width=8,
  )
  it.bench(fn() {
    let out = try! decompress(compressed, order=Msb, lit_width=8)
    it.keep(out.length())
  })
}
