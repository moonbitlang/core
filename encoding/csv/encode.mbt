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
/// Reports whether `field` must be enclosed in double quotes when encoded with
/// `delimiter`.
fn field_needs_quotes(
  field : String,
  delim_is_bmp : Bool,
  delim_cu : UInt16,
  delim_lo : UInt16,
  max_special_cu : UInt16,
) -> Bool {
  let len = field.length()
  if len == 0 {
    return false
  }
  if is_space_cu(field.unsafe_get(0)) {
    return true
  }
  if delim_is_bmp {
    for i in 0..<len {
      let cu = field.unsafe_get(i)
      if cu <= max_special_cu &&
        (cu == delim_cu || cu == QUOTE_CU || cu == LF_CU || cu == CR_CU) {
        return true
      }
    }
  } else {
    for i in 0..<len {
      let cu = field.unsafe_get(i)
      if cu == QUOTE_CU ||
        cu == LF_CU ||
        cu == CR_CU ||
        (cu == delim_cu && i + 1 < len && field.unsafe_get(i + 1) == delim_lo) {
        return true
      }
    }
  }
  false
}

///|
/// Estimates initial `StringBuilder` capacity in UTF-16 code units.
fn estimate_encode_capacity(
  records : ArrayView[Array[String]],
  delim_len : Int64,
  use_crlf : Bool,
) -> Int32 {
  let nl_len : Int64 = if use_crlf { 2L } else { 1L }
  let max_prealloc : Int64 = 0x3FFFFFFFL
  let mut est : Int64 = 0L
  for record in records {
    let n = record.length()
    if n == 1 && record[0].length() == 0 {
      est += 2L
    } else if n > 0 {
      est += (n - 1).to_int64() * delim_len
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
/// Encodes records into RFC 4180 CSV text.
///
/// - `delimiter` is the field separator (default `','`). It must be a valid
///   Unicode scalar value other than `'\u{0}'`, `'"'`, `'\r'`, `'\n'`, or
///   `'\u{FFFD}'`. `delimiter` is validated even when `records` is empty.
/// - `use_crlf` (default `false`), when `true`, terminates each record with
///   `"\r\n"` instead of `"\n"`. Line endings and carriage returns inside
///   fields are always preserved verbatim inside quotes so `decode(encode(r))`
///   round-trips losslessly.
///
/// Fields containing `delimiter`, `'"'`, `'\r'`, `'\n'`, or starting with
/// Unicode whitespace are enclosed in double quotes with embedded `'"'`
/// doubled. A single-empty-field record `[""]` is encoded as `"\"\""` (plus
/// record terminator) so it round-trips through `decode` instead of being
/// skipped as a blank line.
pub fn encode(
  records : ArrayView[Array[String]],
  delimiter~ : Char = ',',
  use_crlf~ : Bool = false,
) -> String raise CsvError {
  if !valid_delim(delimiter) {
    raise CsvError(start_line=0, line=0, column=0, kind=InvalidDelimiter)
  }
  if records.length() == 0 {
    return ""
  }
  let delim_code = delimiter.to_int()
  let delim_is_bmp = delim_code <= 0xFFFF
  let delim_cu : UInt16 = if delim_is_bmp {
    delim_code.to_uint16()
  } else {
    (0xD800 + ((delim_code - 0x10000) >> 10)).to_uint16()
  }
  let delim_lo : UInt16 = if delim_is_bmp {
    0
  } else {
    (0xDC00 + ((delim_code - 0x10000) & 0x3FF)).to_uint16()
  }
  let max_special_cu : UInt16 = if delim_cu > QUOTE_CU {
    delim_cu
  } else {
    QUOTE_CU
  }
  let delim_len : Int64 = if delim_is_bmp { 1L } else { 2L }
  let buf = StringBuilder(
    capacity=estimate_encode_capacity(records, delim_len, use_crlf),
  )
  for record in records {
    if record.length() == 1 && record[0].length() == 0 {
      buf.write_string("\"\"")
    } else {
      for n, field in record {
        if n > 0 {
          buf.write_char(delimiter)
        }
        if !field_needs_quotes(
            field, delim_is_bmp, delim_cu, delim_lo, max_special_cu,
          ) {
          buf.write_string(field)
          continue
        }
        buf.write_char('"')
        let len = field.length()
        let mut seg_start : Int32 = 0
        for i in 0..<len {
          if field.unsafe_get(i) == QUOTE_CU {
            if i > seg_start {
              buf.write_view(field.unsafe_view(start=seg_start, end=i))
            }
            buf.write_string("\"\"")
            seg_start = i + 1
          }
        }
        if seg_start < len {
          buf.write_view(field.unsafe_view(start=seg_start, end=len))
        }
        buf.write_char('"')
      }
    }
    if use_crlf {
      buf.write_string("\r\n")
    } else {
      buf.write_char('\n')
    }
  }
  buf.to_string()
}
