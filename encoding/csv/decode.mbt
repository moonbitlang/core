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
const QUOTE_CU : UInt16 = 0x0022

///|
const LF_CU : UInt16 = 0x000A

///|
const CR_CU : UInt16 = 0x000D

///|
const MAX_INIT_ROW_CAP : Int32 = 256

///|
/// Computes the 1-based Unicode character column immediately after `prefix`.
/// Called only on error paths; counts unpaired surrogates as one column each
/// without aborting.
fn column_of(prefix : StringView) -> Int32 {
  let mut col : Int32 = 1
  for _ in prefix {
    col += 1
  }
  col
}

///|
/// Computes the 1-based Unicode character column of `offset` relative to
/// `line_view`. Called only on error paths.
fn column_at(line_view : StringView, offset : Int32) -> Int32 {
  let (prefix, _) = line_view.split_at(offset - line_view.start_offset())
  column_of(prefix)
}

///|
#inline
fn view_to_string(view : StringView) -> String {
  if view.is_empty() {
    ""
  } else {
    view.to_owned()
  }
}

///|
#inline
fn push_quoted_field(
  record : Array[String],
  buf : StringBuilder,
  use_buf : Bool,
  seg_chunk : StringView,
) -> Unit {
  if use_buf {
    if !seg_chunk.is_empty() {
      buf.write_view(seg_chunk)
    }
    record.push(buf.to_string())
  } else {
    record.push(view_to_string(seg_chunk))
  }
}

///|
/// Trims leading Unicode whitespace from a field without consuming `\n` or
/// `\r\n` record terminators.
fn trim_leading_field_space(s : StringView) -> StringView {
  let len = s.length()
  let mut i : Int32 = 0
  while i < len {
    let cu = s[i]
    if cu == LF_CU ||
      (cu == CR_CU && i + 1 < len && s[i + 1] == LF_CU) ||
      !is_space_cu(cu) {
      break
    }
    i += 1
  }
  if i == 0 {
    s
  } else {
    s.split_at(i).1
  }
}

///|
/// Decodes RFC 4180 CSV text into records of fields.
///
/// - `delimiter` is the field separator (default `','`). It must be a valid
///   Unicode scalar value other than `'\u{0}'`, `'"'`, `'\r'`, `'\n'`, or
///   `'\u{FFFD}'`. Aborts if `delimiter` is invalid (even on empty input).
/// - `comment`, when provided, causes lines starting with that character
///   (without leading whitespace) to be ignored. Omit `comment` to disable
///   comment handling; passing an invalid delimiter character (such as
///   `'\u{0}'`) or a `comment` equal to `delimiter` aborts.
/// - `fields_per_record` controls record width checking (default
///   `Consistent`):
///   - `Consistent`: require every record to match the first record's field
///     count;
///   - `Exact(n)`: require every record to have exactly `n` fields;
///   - `Variable`: allow records with differing numbers of fields.
/// - `lazy_quotes` (default `false`), when `true`, allows quotes in unquoted
///   fields and non-doubled or unclosed quotes in quoted fields.
/// - `trim_leading_space` (default `false`), when `true`, trims leading
///   Unicode whitespace (excluding record terminators `\n` and `\r\n`) from
///   each field before delimiter matching, even if `delimiter` is itself
///   whitespace.
///
/// Blank lines (`\n` or `\r\n`) are skipped. Record terminators may be `\r\n`
/// or `\n`, while line endings and carriage returns inside quoted fields are
/// preserved verbatim. Raises `Malformed` on invalid quoting or record width
/// mismatches: quote errors report 1-based line numbers and 1-based Unicode
/// scalar columns (plus the starting line for multi-line records), and
/// field-count errors report the 1-based record line.
pub fn decode(
  input : StringView,
  delimiter~ : Char = ',',
  comment? : Char,
  fields_per_record~ : FieldsPerRecord = Consistent,
  lazy_quotes~ : Bool = false,
  trim_leading_space~ : Bool = false,
) -> Array[Array[String]] raise Malformed {
  if !valid_delim(delimiter) {
    abort("encoding/csv: invalid field delimiter")
  }
  let comment_str : StringView? = match comment {
    None => None
    Some(ch) => {
      if ch == delimiter || !valid_delim(ch) {
        abort("encoding/csv: invalid comment delimiter")
      }
      Some(ch.to_string())
    }
  }
  let is_comma = delimiter == ','
  let delim_str : StringView = if is_comma {
    ","
  } else {
    delimiter.to_string()
  }
  let delim_len = delim_str.length()
  let delim_is_bmp = delim_len == 1
  let delim_cu = delim_str[0]
  let delim_lo : UInt16 = if delim_is_bmp { 0 } else { delim_str[1] }
  let mut rest = input
  let mut line_num : Int32 = 0
  let mut expected_fields : Int32? = match fields_per_record {
    Exact(n) => Some(n)
    Consistent | Variable => None
  }
  let records : Array[Array[String]] = []
  let buf = StringBuilder()
  while !rest.is_empty() {
    line_num += 1
    // Skip blank lines (`\n` or `\r\n`).
    match rest {
      ['\n', .. next] | [.. "\r\n", .. next] => {
        rest = next
        continue
      }
      _ => ()
    }
    // Skip comment lines (matched before `trim_leading_space`).
    if comment_str is Some(c_str) && rest.strip_prefix(c_str) is Some(after_c) {
      rest = lexmatch after_c {
        (re"\n", before=_, after=next) => next
        _ => ""
      }
      continue
    }
    let start_line = line_num
    let mut line_view = rest
    // Bound initial reservation so a large caller-supplied `Exact(n)` cannot
    // exhaust memory on a short input before width validation runs.
    let init_cap = match expected_fields {
      Some(n) if n > 0 => {
        let max_fields = rest.length().min(MAX_INIT_ROW_CAP - 1) + 1
        n.min(max_fields)
      }
      _ => 0
    }
    let record : Array[String] = if init_cap > 0 {
      Array(capacity=init_cap)
    } else {
      []
    }
    let mut cur = rest
    parse_fields~: while true {
      if trim_leading_space {
        cur = trim_leading_field_space(cur)
      }
      match cur {
        ['"', .. after_open] => {
          // Quoted field: preserves embedded `\r`, `\n`, and `\r\n` verbatim,
          // using `buf` lazily only when escaped or lazy quotes split the field.
          let mut scan = after_open
          let mut seg = after_open
          let mut use_buf = false
          while true {
            lexmatch scan {
              (re"[\"\n]" as sep, before=chunk, after=after) =>
                if sep == '\n' {
                  line_num += 1
                  line_view = after
                  scan = after
                } else {
                  let quote_offset = scan.start_offset() + chunk.length()
                  let seg_chunk = if seg.start_offset() == scan.start_offset() {
                    chunk
                  } else {
                    seg.split_at(quote_offset - seg.start_offset()).0
                  }
                  match after {
                    [',', .. next] if is_comma => {
                      push_quoted_field(record, buf, use_buf, seg_chunk)
                      cur = next
                      continue parse_fields~
                    }
                    ['"', .. next] => {
                      if !use_buf {
                        buf.reset()
                        use_buf = true
                      }
                      if !seg_chunk.is_empty() {
                        buf.write_view(seg_chunk)
                      }
                      buf.write_char('"')
                      scan = next
                      seg = next
                    }
                    ['\n', .. next] | [.. "\r\n", .. next] => {
                      push_quoted_field(record, buf, use_buf, seg_chunk)
                      rest = next
                      break parse_fields~
                    }
                    [] => {
                      push_quoted_field(record, buf, use_buf, seg_chunk)
                      rest = ""
                      break parse_fields~
                    }
                    _ if !is_comma &&
                      after.strip_prefix(delim_str) is Some(next) => {
                      push_quoted_field(record, buf, use_buf, seg_chunk)
                      cur = next
                      continue parse_fields~
                    }
                    _ => {
                      if !lazy_quotes {
                        raise Malformed(
                          start_line~,
                          line=line_num,
                          column=column_at(line_view, quote_offset),
                          kind=Quote,
                        )
                      }
                      if !use_buf {
                        buf.reset()
                        use_buf = true
                      }
                      if !seg_chunk.is_empty() {
                        buf.write_view(seg_chunk)
                      }
                      buf.write_char('"')
                      scan = after
                      seg = after
                    }
                  }
                }
              _ => {
                if !lazy_quotes {
                  raise Malformed(
                    start_line~,
                    line=line_num,
                    column=column_of(line_view),
                    kind=Quote,
                  )
                }
                push_quoted_field(record, buf, use_buf, seg)
                rest = ""
                break parse_fields~
              }
            }
          }
        }
        _ =>
          // Non-quoted field.
          if is_comma {
            if !lazy_quotes {
              lexmatch cur {
                (re"[,\n\"]|\r\n" as sep, before=field, after=next) =>
                  match sep {
                    [','] => {
                      record.push(view_to_string(field))
                      cur = next
                      continue parse_fields~
                    }
                    ['"'] =>
                      raise Malformed(
                        start_line~,
                        line=line_num,
                        column=column_at(
                          line_view,
                          cur.start_offset() + field.length(),
                        ),
                        kind=BareQuote,
                      )
                    _ => {
                      record.push(view_to_string(field))
                      rest = next
                      break parse_fields~
                    }
                  }
                _ => {
                  record.push(view_to_string(cur))
                  rest = ""
                  break parse_fields~
                }
              }
            } else {
              lexmatch cur {
                (re"[,\n]|\r\n" as sep, before=field, after=next) =>
                  match sep {
                    [','] => {
                      record.push(view_to_string(field))
                      cur = next
                      continue parse_fields~
                    }
                    _ => {
                      record.push(view_to_string(field))
                      rest = next
                      break parse_fields~
                    }
                  }
                _ => {
                  record.push(view_to_string(cur))
                  rest = ""
                  break parse_fields~
                }
              }
            }
          } else {
            let len = cur.length()
            let mut i : Int32 = 0
            let mut hit_delim = false
            let mut next_rest : StringView = ""
            while i < len {
              let cu = cur[i]
              if cu == delim_cu &&
                (delim_is_bmp || (i + 1 < len && cur[i + 1] == delim_lo)) {
                hit_delim = true
                break
              }
              if cu == LF_CU {
                next_rest = cur.split_at(i + 1).1
                break
              }
              if cu == CR_CU && i + 1 < len && cur[i + 1] == LF_CU {
                next_rest = cur.split_at(i + 2).1
                break
              }
              if !lazy_quotes && cu == QUOTE_CU {
                raise Malformed(
                  start_line~,
                  line=line_num,
                  column=column_at(line_view, cur.start_offset() + i),
                  kind=BareQuote,
                )
              }
              i += 1
            }
            record.push(view_to_string(cur.split_at(i).0))
            if hit_delim {
              cur = cur.split_at(i + delim_len).1
              continue parse_fields~
            }
            rest = next_rest
            break parse_fields~
          }
      }
    }
    match expected_fields {
      Some(n) =>
        if record.length() != n {
          raise Malformed(
            start_line~,
            line=start_line,
            column=1,
            kind=FieldCount,
          )
        }
      None =>
        if fields_per_record is Consistent {
          expected_fields = Some(record.length())
        }
    }
    records.push(record)
  }
  records
}
