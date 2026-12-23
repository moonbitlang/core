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
fn make_bench_archive(num_files : Int32, file_size : Int32) -> Archive {
  let archive = Archive()
  let payload = Bytes::make(file_size, b'A')
  for i in 0..<num_files {
    archive.insert(
      Entry(
        name="dir/file_\{i}.bin",
        data=payload,
        mode=0o644,
        mtime=1700000000L + i.to_int64(),
      ),
    )
  }
  archive
}

///|
test "bench write 100 x 4 KiB files (400 KiB)" (it : @bench.T) {
  let archive = make_bench_archive(100, 4096)
  it.bench(fn() {
    let out = try! write(archive)
    it.keep(out.length())
  })
}

///|
test "bench read_all 100 x 4 KiB files (400 KiB)" (it : @bench.T) {
  let raw = try! write(make_bench_archive(100, 4096))
  it.bench(fn() {
    let archive = try! read_all(raw)
    it.keep(archive.entries().length())
  })
}

///|
test "bench write 1000 x 512 B small files" (it : @bench.T) {
  let archive = make_bench_archive(1000, 512)
  it.bench(fn() {
    let out = try! write(archive)
    it.keep(out.length())
  })
}

///|
test "bench read_all 1000 x 512 B small files" (it : @bench.T) {
  let raw = try! write(make_bench_archive(1000, 512))
  it.bench(fn() {
    let archive = try! read_all(raw)
    it.keep(archive.entries().length())
  })
}
