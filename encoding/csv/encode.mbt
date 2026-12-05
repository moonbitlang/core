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
const BACKSLASH_CU : UInt16 = 0x005C

///|
const DOT_CU : UInt16 = 0x002E

///|
/// Reports whether `field` must be enclosed in double quotes when encoded with
/// delimiter `comma`, matching Go's `csv.Writer.fieldNeedsQuotes`.
fn field_needs_quotes(
  field : String,
  comma_is_bmp : Bool,
  comma_cu : UInt16,
  comma_lo : UInt16,
  max_special_cu : UInt16,
) -> Bool {
  let len = field.length()
  if len == 0 {
    return false
  }
  if len == 2 &&
    field.unsafe_get(0) == BACKSLASH_CU &&
    field.unsafe_get(1) == DOT_CU {
    return true
  }
  if is_space_cu(field.unsafe_get(0)) {
    return true
  }
  if comma_is_bmp {
    for i in 0..<len {
      let cu = field.unsafe_get(i)
      if cu <= max_special_cu &&
        (cu == comma_cu || cu == QUOTE_CU || cu == LF_CU || cu == CR_CU) {
        return true
      }
    }
  } else {
    for i in 0..<len {
      let cu = field.unsafe_get(i)
      if cu == QUOTE_CU ||
        cu == LF_CU ||
        cu == CR_CU ||
        (cu == comma_cu && i + 1 < len && field.unsafe_get(i + 1) == comma_lo) {
        return true
      }
    }
  }
  false
}

///|
const MAX_CRLF_PREALLOC : Int64 = 8192L

///|
/// Estimates initial `StringBuilder` capacity in UTF-16 code units.
/// For `use_crlf=true`, bare `'\r'` characters are dropped inside quoted fields,
/// so the estimate is capped at `MAX_CRLF_PREALLOC` and grows on demand.
fn estimate_encode_capacity(
  records : ArrayView[Array[String]],
  comma_len : Int64,
  use_crlf : Bool,
) -> Int32 {
  let nl_len : Int64 = if use_crlf { 2L } else { 1L }
  let max_prealloc : Int64 = if use_crlf {
    MAX_CRLF_PREALLOC
  } else {
    0x3FFFFFFFL
  }
  let mut est : Int64 = 0L
  for record in records {
    let n = record.length()
    if n > 0 {
      est += (n - 1).to_int64() * comma_len
      for field in record {
        est += field.length().to_int64()
      }
    }
    est += nl_len
    if est >= max_prealloc {
      return max_prealloc.to_int()
    }
  }
  est.to_int()
}

///|
/// Encodes records into RFC 4180 CSV text, following Go's
/// `encoding/csv.Writer`.
///
/// - `comma` is the field delimiter (default `','`). It must be a valid
///   Unicode scalar value other than `'\u{0}'`, `'"'`, `'\r'`, `'\n'`, or
///   `'\u{FFFD}'`. `comma` is validated even when `records` is empty.
/// - `use_crlf` (default `false`), when `true`, terminates lines with `"\r\n"`
///   and normalizes line endings inside quoted fields to `"\r\n"` (dropping
///   bare `'\r'`, matching Go's `encoding/csv`).
///
/// Fields containing `comma`, `'"'`, `'\r'`, `'\n'`, starting with Unicode
/// whitespace, or equal to `"\\."` are automatically enclosed in double quotes
/// with embedded `'"'` doubled. Empty fields are not quoted; note that a
/// single-empty-field record `[""]` encodes as a blank line (`"\n"` or
/// `"\r\n"`), which `parse` skips.
pub fn encode(
  records : ArrayView[Array[String]],
  comma~ : Char = ',',
  use_crlf~ : Bool = false,
) -> String raise CsvError {
  if !valid_delim(comma) {
    raise CsvError(start_line=0, line=0, column=0, kind=InvalidDelim)
  }
  if records.length() == 0 {
    return ""
  }
  let comma_code = comma.to_int()
  let comma_is_bmp = comma_code <= 0xFFFF
  let comma_cu : UInt16 = if comma_is_bmp {
    comma_code.to_uint16()
  } else {
    (0xD800 + ((comma_code - 0x10000) >> 10)).to_uint16()
  }
  let comma_lo : UInt16 = if comma_is_bmp {
    0
  } else {
    (0xDC00 + ((comma_code - 0x10000) & 0x3FF)).to_uint16()
  }
  let max_special_cu : UInt16 = if comma_cu > QUOTE_CU {
    comma_cu
  } else {
    QUOTE_CU
  }
  let comma_len : Int64 = if comma_is_bmp { 1L } else { 2L }
  let buf = StringBuilder(
    capacity=estimate_encode_capacity(records, comma_len, use_crlf),
  )
  for record in records {
    for n, field in record {
      if n > 0 {
        buf.write_char(comma)
      }
      if !field_needs_quotes(
          field, comma_is_bmp, comma_cu, comma_lo, max_special_cu,
        ) {
        buf.write_string(field)
        continue
      }
      buf.write_char('"')
      let len = field.length()
      let mut seg_start : Int32 = 0
      for i in 0..<len {
        let cu = field.unsafe_get(i)
        if cu == QUOTE_CU {
          if i > seg_start {
            buf.write_view(field.unsafe_view(start=seg_start, end=i))
          }
          buf.write_string("\"\"")
          seg_start = i + 1
        } else if cu == CR_CU {
          if use_crlf {
            if i > seg_start {
              buf.write_view(field.unsafe_view(start=seg_start, end=i))
            }
            seg_start = i + 1
          }
        } else if cu == LF_CU {
          if use_crlf {
            if i > seg_start {
              buf.write_view(field.unsafe_view(start=seg_start, end=i))
            }
            buf.write_string("\r\n")
            seg_start = i + 1
          }
        }
      }
      if seg_start < len {
        buf.write_view(field.unsafe_view(start=seg_start, end=len))
      }
      buf.write_char('"')
    }
    if use_crlf {
      buf.write_string("\r\n")
    } else {
      buf.write_char('\n')
    }
  }
  buf.to_string()
}
