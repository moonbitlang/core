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
fn make_plain_records(rows : Int32) -> Array[Array[String]] {
  let records : Array[Array[String]] = Array(capacity=rows)
  for i in 0..<rows {
    records.push([
      "user_\{i}",
      "Alice Smith",
      "alice\{i}@example.com",
      "Engineering",
      "San Francisco",
      "2026-12-05",
      "12345.67",
      "active",
    ])
  }
  records
}

///|
fn make_quoted_records(rows : Int32) -> Array[Array[String]] {
  let records : Array[Array[String]] = Array(capacity=rows)
  for i in 0..<rows {
    records.push([
      "id_\{i}",
      "Smith, \"Alice\"",
      "note with, comma and \"quotes\" #\{i}",
      "line1\nline2",
      " plain leading space",
      "2026-12-05",
    ])
  }
  records
}

///|
test "bench decode 1000 rows plain (8 cols)" (it : @bench.T) {
  let data = try! encode(make_plain_records(1000))
  it.bench(fn() {
    let rows = try! decode(data)
    it.keep(rows.length())
  })
}

///|
test "bench decode 1000 rows quoted (6 cols)" (it : @bench.T) {
  let data = try! encode(make_quoted_records(1000))
  it.bench(fn() {
    let rows = try! decode(data)
    it.keep(rows.length())
  })
}

///|
test "bench encode 1000 rows plain (8 cols)" (it : @bench.T) {
  let records = make_plain_records(1000)
  it.bench(fn() {
    let text = try! encode(records)
    it.keep(text.length())
  })
}

///|
test "bench encode 1000 rows quoted (6 cols)" (it : @bench.T) {
  let records = make_quoted_records(1000)
  it.bench(fn() {
    let text = try! encode(records)
    it.keep(text.length())
  })
}
