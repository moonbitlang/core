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
const BENCH_BOUNDARY : String = "----MoonBitMultipartBenchmarkBoundary9876543210"

///|
fn make_form_parts(count : Int32) -> Array[Part] {
  let parts : Array[Part] = Array(capacity=count)
  for i in 0..<count {
    parts.push(
      Part::form_field(
        name="field_\{i}",
        value="value_number_\{i}_with_typical_http_form_payload",
      ),
    )
  }
  parts
}

///|
fn make_binary_upload_parts(
  file_count : Int32,
  file_size : Int32,
) -> Array[Part] {
  let payload = FixedArray::make(file_size, b'\x00')
  for i in 0..<file_size {
    payload[i] = ((i * 31 + 17) & 0xFF).to_byte()
  }
  let payload_bytes = Bytes::from_array(payload)
  let parts : Array[Part] = Array(capacity=file_count + 2)
  parts.push(Part::form_field(name="title", value="Benchmark Upload"))
  parts.push(Part::form_field(name="author", value="MoonBit"))
  for i in 0..<file_count {
    parts.push(
      Part::form_file(
        name="file_\{i}",
        filename="attachment_\{i}.bin",
        content_type="application/octet-stream",
        body=payload_bytes,
      ),
    )
  }
  parts
}

///|
test "bench parse 50 form fields" (it : @bench.T) {
  let data = try! encode(make_form_parts(50), boundary=BENCH_BOUNDARY)
  it.bench(fn() {
    let parts = try! parse(data, boundary=BENCH_BOUNDARY)
    it.keep(parts.length())
  })
}

///|
test "bench encode 50 form fields" (it : @bench.T) {
  let parts = make_form_parts(50)
  it.bench(fn() {
    let out = try! encode(parts, boundary=BENCH_BOUNDARY)
    it.keep(out.length())
  })
}

///|
test "bench parse 4 x 64KiB binary files" (it : @bench.T) {
  let data = try! encode(
    make_binary_upload_parts(4, 65536),
    boundary=BENCH_BOUNDARY,
  )
  it.bench(fn() {
    let parts = try! parse(data, boundary=BENCH_BOUNDARY)
    it.keep(parts.length())
  })
}

///|
test "bench encode 4 x 64KiB binary files" (it : @bench.T) {
  let parts = make_binary_upload_parts(4, 65536)
  it.bench(fn() {
    let out = try! encode(parts, boundary=BENCH_BOUNDARY)
    it.keep(out.length())
  })
}
