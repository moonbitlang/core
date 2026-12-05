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
/// Computes the 1-based Unicode character column of `offset` relative to
/// `line_start`. Called only on error paths.
fn column_at(base : String, line_start : Int32, offset : Int32) -> Int32 {
  let mut col : Int32 = 1
  let mut i = line_start
  while i < offset {
    let cu = base.unsafe_get(i)
    if cu >= 0xD800 &&
      cu <= 0xDBFF &&
      i + 1 < offset &&
      base.unsafe_get(i + 1) >= 0xDC00 &&
      base.unsafe_get(i + 1) <= 0xDFFF {
      i += 2
    } else {
      i += 1
    }
    col += 1
  }
  col
}

///|
/// Reports whether `base[at..]` begins with the field delimiter.
#inline
fn matches_comma(
  base : String,
  at : Int32,
  content_end : Int32,
  comma_is_bmp : Bool,
  comma_cu : UInt16,
  comma_lo : UInt16,
) -> Bool {
  if comma_is_bmp {
    at < content_end && base.unsafe_get(at) == comma_cu
  } else {
    at + 1 < content_end &&
    base.unsafe_get(at) == comma_cu &&
    base.unsafe_get(at + 1) == comma_lo
  }
}

///|
/// Reads the next logical line starting at `pos < end`, normalizing `\r\n` to
/// `\n` and dropping a trailing `\r` at EOF (matching Go's `encoding/csv`).
/// Returns `(content_end, has_nl, next_pos)`.
#inline
fn scan_line(base : String, pos : Int32, end : Int32) -> (Int32, Bool, Int32) {
  let mut i = pos
  while i < end && base.unsafe_get(i) != LF_CU {
    i += 1
  }
  let has_nl = i < end
  let next_pos = if has_nl { i + 1 } else { end }
  let content_end = if i > pos && base.unsafe_get(i - 1) == CR_CU {
    i - 1
  } else {
    i
  }
  (content_end, has_nl, next_pos)
}

///|
/// Parses RFC 4180 CSV data into records of fields, following Go's
/// `encoding/csv` semantics.
///
/// - `comma` is the field delimiter (default `','`). It must be a valid
///   Unicode scalar value other than `'\u{0}'`, `'"'`, `'\r'`, `'\n'`, or
///   `'\u{FFFD}'`.
/// - `comment`, when provided, causes lines starting with that character
///   (without leading whitespace) to be ignored. Omit `comment` to disable
///   comment handling; passing `'\u{0}'` explicitly raises `CsvError`. It must
///   be a valid delimiter and must differ from `comma`.
/// - `fields_per_record` controls record width checking (default `0`):
///   - `0`: require every record to match the first record's field count;
///   - `> 0`: require every record to have exactly `fields_per_record` fields;
///   - `< 0`: allow variable numbers of fields per record.
/// - `lazy_quotes` (default `false`), when `true`, allows quotes in unquoted
///   fields and non-doubled quotes in quoted fields.
/// - `trim_leading_space` (default `false`), when `true`, trims leading
///   Unicode whitespace from each field before delimiter matching, even if
///   `comma` is itself whitespace.
///
/// Blank lines are skipped, `\r\n` sequences (including inside multi-line
/// quoted fields) are normalized to `\n`, and a single trailing `\r` at EOF
/// is dropped. Quote errors report 1-based line numbers and 1-based Unicode
/// character columns (plus the starting line for multi-line records);
/// field-count errors report the 1-based record line; invalid delimiter errors
/// report no position.
pub fn parse(
  input : StringView,
  comma~ : Char = ',',
  comment? : Char,
  fields_per_record~ : Int32 = 0,
  lazy_quotes~ : Bool = false,
  trim_leading_space~ : Bool = false,
) -> Array[Array[String]] raise CsvError {
  if !valid_delim(comma) {
    raise CsvError(start_line=0, line=0, column=0, kind=InvalidDelim)
  }
  let mut has_comment = false
  let mut comment_is_bmp = true
  let mut comment_cu : UInt16 = 0
  let mut comment_lo : UInt16 = 0
  if comment is Some(ch) {
    if ch == comma || !valid_delim(ch) {
      raise CsvError(start_line=0, line=0, column=0, kind=InvalidDelim)
    }
    has_comment = true
    let code = ch.to_int()
    if code <= 0xFFFF {
      comment_cu = code.to_uint16()
    } else {
      comment_is_bmp = false
      let v = code - 0x10000
      comment_cu = (0xD800 + (v >> 10)).to_uint16()
      comment_lo = (0xDC00 + (v & 0x3FF)).to_uint16()
    }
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
  let comma_len : Int32 = if comma_is_bmp { 1 } else { 2 }
  let base = input.data()
  let mut pos = input.start_offset()
  let end = pos + input.length()
  let mut line_num : Int32 = 0
  let mut expected_fields = fields_per_record
  let records : Array[Array[String]] = []
  let buf = StringBuilder()
  while pos < end {
    let mut line_start = pos
    let (ce, nl, np) = scan_line(base, pos, end)
    let mut content_end = ce
    let mut has_nl = nl
    pos = np
    line_num += 1
    if has_comment {
      let is_comment = if comment_is_bmp {
        line_start < content_end && base.unsafe_get(line_start) == comment_cu
      } else {
        line_start + 1 < content_end &&
        base.unsafe_get(line_start) == comment_cu &&
        base.unsafe_get(line_start + 1) == comment_lo
      }
      if is_comment {
        continue
      }
    }
    if line_start == content_end {
      continue
    }
    let start_line = line_num
    // Bound initial reservation so a large caller-supplied `fields_per_record`
    // cannot exhaust memory on a short input before width validation runs.
    let init_cap = if expected_fields > 0 {
      let line_bound = content_end - line_start + 1
      expected_fields.min(line_bound).min(MAX_INIT_ROW_CAP)
    } else {
      0
    }
    let record : Array[String] = if init_cap > 0 {
      Array(capacity=init_cap)
    } else {
      []
    }
    let mut cur = line_start
    parse_fields~: while true {
      if trim_leading_space {
        while cur < content_end && is_space_cu(base.unsafe_get(cur)) {
          cur += 1
        }
      }
      if cur >= content_end || base.unsafe_get(cur) != QUOTE_CU {
        // Non-quoted field.
        let field_start = cur
        let mut i = cur
        let mut hit_comma = false
        if comma_is_bmp {
          if !lazy_quotes {
            while i < content_end {
              let cu = base.unsafe_get(i)
              if cu == comma_cu {
                hit_comma = true
                break
              }
              if cu == QUOTE_CU {
                raise CsvError(
                  start_line~,
                  line=line_num,
                  column=column_at(base, line_start, i),
                  kind=BareQuote,
                )
              }
              i += 1
            }
          } else {
            while i < content_end {
              if base.unsafe_get(i) == comma_cu {
                hit_comma = true
                break
              }
              i += 1
            }
          }
        } else {
          while i < content_end {
            let cu = base.unsafe_get(i)
            if cu == comma_cu &&
              i + 1 < content_end &&
              base.unsafe_get(i + 1) == comma_lo {
              hit_comma = true
              break
            }
            if !lazy_quotes && cu == QUOTE_CU {
              raise CsvError(
                start_line~,
                line=line_num,
                column=column_at(base, line_start, i),
                kind=BareQuote,
              )
            }
            i += 1
          }
        }
        record.push(
          if field_start == i {
            ""
          } else {
            base.unsafe_substring(start=field_start, end=i)
          },
        )
        if hit_comma {
          cur = i + comma_len
          continue parse_fields~
        }
        break parse_fields~
      } else {
        // Quoted field fast path: single line without escapes or lazy quotes.
        cur += 1
        let seg_start = cur
        let mut i = cur
        while i < content_end && base.unsafe_get(i) != QUOTE_CU {
          i += 1
        }
        let mut j = content_end
        if i < content_end {
          let after = i + 1
          if after == content_end {
            record.push(
              if seg_start == i {
                ""
              } else {
                base.unsafe_substring(start=seg_start, end=i)
              },
            )
            break parse_fields~
          }
          if matches_comma(
              base, after, content_end, comma_is_bmp, comma_cu, comma_lo,
            ) {
            record.push(
              if seg_start == i {
                ""
              } else {
                base.unsafe_substring(start=seg_start, end=i)
              },
            )
            cur = after + comma_len
            continue parse_fields~
          }
          let is_doubled = base.unsafe_get(after) == QUOTE_CU
          if !is_doubled && !lazy_quotes {
            raise CsvError(
              start_line~,
              line=line_num,
              column=column_at(base, line_start, i),
              kind=Quote,
            )
          }
          buf.reset()
          if i > seg_start {
            buf.write_view(base.unsafe_view(start=seg_start, end=i))
          }
          buf.write_char('"')
          cur = if is_doubled { after + 1 } else { after }
          j = cur
          while j < content_end && base.unsafe_get(j) != QUOTE_CU {
            j += 1
          }
        } else {
          // No closing quote on the starting line; fall into the unified
          // continuation loop with `j == content_end` and `cur == seg_start`.
          buf.reset()
        }
        // Unified continuation loop for quoted fields with escapes, lazy
        // quotes, or embedded newlines. All strict-mode error checks run
        // before copying the current segment into `buf`.
        while true {
          if j < content_end {
            let after = j + 1
            if after == content_end {
              if j > cur {
                buf.write_view(base.unsafe_view(start=cur, end=j))
              }
              record.push(buf.to_string())
              break parse_fields~
            }
            if matches_comma(
                base, after, content_end, comma_is_bmp, comma_cu, comma_lo,
              ) {
              if j > cur {
                buf.write_view(base.unsafe_view(start=cur, end=j))
              }
              record.push(buf.to_string())
              cur = after + comma_len
              continue parse_fields~
            }
            let is_doubled = base.unsafe_get(after) == QUOTE_CU
            if !is_doubled && !lazy_quotes {
              raise CsvError(
                start_line~,
                line=line_num,
                column=column_at(base, line_start, j),
                kind=Quote,
              )
            }
            if j > cur {
              buf.write_view(base.unsafe_view(start=cur, end=j))
            }
            buf.write_char('"')
            cur = if is_doubled { after + 1 } else { after }
          } else if has_nl {
            if pos < end {
              let (next_ce, next_nl, next_np) = scan_line(base, pos, end)
              if pos == next_ce && !next_nl {
                // Trailing bare '\r' at EOF dropped to empty line.
                if !lazy_quotes {
                  raise CsvError(
                    start_line~,
                    line=line_num,
                    column=column_at(base, line_start, content_end) + 1,
                    kind=Quote,
                  )
                }
                if content_end > cur {
                  buf.write_view(base.unsafe_view(start=cur, end=content_end))
                }
                buf.write_char('\n')
                pos = next_np
                line_num += 1
                record.push(buf.to_string())
                break parse_fields~
              }
              if content_end > cur {
                buf.write_view(base.unsafe_view(start=cur, end=content_end))
              }
              buf.write_char('\n')
              line_start = pos
              content_end = next_ce
              has_nl = next_nl
              pos = next_np
              line_num += 1
              cur = line_start
            } else {
              if !lazy_quotes {
                raise CsvError(
                  start_line~,
                  line=line_num,
                  column=column_at(base, line_start, content_end) + 1,
                  kind=Quote,
                )
              }
              if content_end > cur {
                buf.write_view(base.unsafe_view(start=cur, end=content_end))
              }
              buf.write_char('\n')
              record.push(buf.to_string())
              break parse_fields~
            }
          } else {
            if !lazy_quotes {
              raise CsvError(
                start_line~,
                line=line_num,
                column=column_at(base, line_start, content_end),
                kind=Quote,
              )
            }
            if content_end > cur {
              buf.write_view(base.unsafe_view(start=cur, end=content_end))
            }
            record.push(buf.to_string())
            break parse_fields~
          }
          j = cur
          while j < content_end && base.unsafe_get(j) != QUOTE_CU {
            j += 1
          }
        }
      }
    }
    if expected_fields > 0 {
      if record.length() != expected_fields {
        raise CsvError(start_line~, line=start_line, column=1, kind=FieldCount)
      }
    } else if expected_fields == 0 {
      expected_fields = record.length()
    }
    records.push(record)
  }
  records
}
