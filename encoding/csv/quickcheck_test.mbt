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
/// Decodes a flat `Bytes` stream into arbitrary non-empty CSV records with
/// independent row widths (1..=5) and field lengths (0..=15) across every
/// column, including single-empty-field rows `[""]`, bare `\r`, `\n`, `\r\n`,
/// quotes, whitespace, and non-BMP characters.
fn bytes_to_records(stream : Bytes) -> Array[Array[String]] {
  let alphabet : ReadOnlyArray[Char] = [
    'a', 'b', ',', '"', '\n', '\r', ' ', '\t', ';', '|', '\\', '.', '#', '£', '€',
    '😀', '😁',
  ]
  let len = stream.length()
  let mut idx = 0
  let records : Array[Array[String]] = []
  while idx < len {
    let ncols = stream[idx].to_int() % 5 + 1
    idx += 1
    let row : Array[String] = Array(capacity=ncols)
    for _ in 0..<ncols {
      if idx >= len {
        row.push("")
        continue
      }
      let flen = stream[idx].to_int() % 16
      idx += 1
      let sb = StringBuilder(capacity=flen)
      for _ in 0..<flen {
        if idx >= len {
          break
        }
        sb.write_char(alphabet[stream[idx].to_int() % alphabet.length()])
        idx += 1
      }
      row.push(sb.to_string())
    }
    records.push(row)
  }
  records
}

///|
test "quickcheck: decode(encode(records)) round-trips losslessly with LF" {
  let mut saw_nonempty_first = false
  let mut saw_single_empty = false
  @quickcheck.check(
    (stream : Bytes) => {
      let records = bytes_to_records(stream)
      for row in records {
        if row[0].length() > 0 {
          saw_nonempty_first = true
        }
        if row.length() == 1 && row[0].length() == 0 {
          saw_single_empty = true
        }
      }
      let encoded = @csv.encode(records)
      let decoded = @csv.decode(encoded, fields_per_record=Variable)
      decoded == records
    },
    count=300,
  )
  @test.assert_eq(saw_nonempty_first, true)
  @test.assert_eq(saw_single_empty, true)
}

///|
test "quickcheck: decode(encode(records)) round-trips losslessly with CRLF" {
  @quickcheck.check(
    (stream : Bytes) => {
      let records = bytes_to_records(stream)
      let encoded = @csv.encode(records, use_crlf=true)
      let decoded = @csv.decode(encoded, fields_per_record=Variable)
      decoded == records
    },
    count=300,
  )
}

///|
test "quickcheck: decode(encode(records)) round-trips losslessly with custom delimiters" {
  let delimiters : ReadOnlyArray[Char] = [';', '\t', '|', '£', '€', '😀']
  @quickcheck.check(
    (input : (Int32, Bytes)) => {
      let (idx, stream) = input
      let delimiter = delimiters[(idx & 0x7FFFFFFF) % delimiters.length()]
      let records = bytes_to_records(stream)
      let encoded = @csv.encode(records, delimiter~)
      let decoded = @csv.decode(encoded, delimiter~, fields_per_record=Variable)
      decoded == records
    },
    count=300,
  )
}
