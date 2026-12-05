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
/// Decodes a flat `Bytes` stream into arbitrary CSV records with independent
/// row widths (1..=5) and field lengths (0..=15) across every column, including
/// non-empty first fields and single-field rows.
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
    // Go's `encoding/csv` encodes `[""]` as a blank line `"\n"` which `parse`
    // skips; exclude single-empty-field rows from round-trip equality.
    if row.length() == 1 && row[0] == "" {
      continue
    }
    records.push(row)
  }
  records
}

///|
/// Normalizes `\r\n` to `\n`, matching `parse` on LF-encoded records.
fn normalize_crlf(s : String) -> String {
  let sb = StringBuilder(capacity=s.length())
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i)
    if cu == 0x000D && i + 1 < len && s.unsafe_get(i + 1) == 0x000A {
      sb.write_char('\n')
      i += 2
    } else if cu >= 0xD800 &&
      cu <= 0xDBFF &&
      i + 1 < len &&
      s.unsafe_get(i + 1) >= 0xDC00 &&
      s.unsafe_get(i + 1) <= 0xDFFF {
      sb.write_view(s.unsafe_view(start=i, end=i + 2))
      i += 2
    } else {
      sb.write_view(s.unsafe_view(start=i, end=i + 1))
      i += 1
    }
  }
  sb.to_string()
}

///|
/// Strips all `\r` code units, matching `parse(encode(..., use_crlf=true))`
/// where `encode` drops bare `\r` and turns `\n` into `\r\n`, and `parse`
/// normalizes `\r\n` back to `\n`.
fn strip_cr(s : String) -> String {
  let sb = StringBuilder(capacity=s.length())
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i)
    if cu == 0x000D {
      i += 1
    } else if cu >= 0xD800 &&
      cu <= 0xDBFF &&
      i + 1 < len &&
      s.unsafe_get(i + 1) >= 0xDC00 &&
      s.unsafe_get(i + 1) <= 0xDFFF {
      sb.write_view(s.unsafe_view(start=i, end=i + 2))
      i += 2
    } else {
      sb.write_view(s.unsafe_view(start=i, end=i + 1))
      i += 1
    }
  }
  sb.to_string()
}

///|
test "quickcheck: parse(encode(records)) round-trips with LF" {
  let mut saw_nonempty_first = false
  let mut saw_single_field = false
  @quickcheck.check(
    (stream : Bytes) => {
      let records = bytes_to_records(stream)
      for row in records {
        if row[0].length() > 0 {
          saw_nonempty_first = true
        }
        if row.length() == 1 {
          saw_single_field = true
        }
      }
      let encoded = @csv.encode(records)
      let decoded = @csv.parse(encoded, fields_per_record=-1)
      let expected = records.map(row => row.map(normalize_crlf))
      decoded == expected
    },
    count=300,
  )
  @test.assert_eq(saw_nonempty_first, true)
  @test.assert_eq(saw_single_field, true)
}

///|
test "quickcheck: parse(encode(records)) round-trips with CRLF" {
  @quickcheck.check(
    (stream : Bytes) => {
      let records = bytes_to_records(stream)
      let encoded = @csv.encode(records, use_crlf=true)
      let decoded = @csv.parse(encoded, fields_per_record=-1)
      let expected = records.map(row => row.map(strip_cr))
      decoded == expected
    },
    count=300,
  )
}

///|
test "quickcheck: parse(encode(records)) round-trips with custom delimiters" {
  let delimiters : ReadOnlyArray[Char] = [';', '\t', '|', '£', '€', '😀']
  @quickcheck.check(
    (input : (Int32, Bytes)) => {
      let (idx, stream) = input
      let comma = delimiters[(idx & 0x7FFFFFFF) % delimiters.length()]
      let records = bytes_to_records(stream)
      let encoded = @csv.encode(records, comma~)
      let decoded = @csv.parse(encoded, comma~, fields_per_record=-1)
      let expected = records.map(row => row.map(normalize_crlf))
      decoded == expected
    },
    count=300,
  )
}
