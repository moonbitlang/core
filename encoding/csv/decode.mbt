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
fn matches_delim(
  base : String,
  at : Int32,
  end : Int32,
  delim_is_bmp : Bool,
  delim_cu : UInt16,
  delim_lo : UInt16,
) -> Bool {
  if delim_is_bmp {
    at < end && base.unsafe_get(at) == delim_cu
  } else {
    at + 1 < end &&
    base.unsafe_get(at) == delim_cu &&
    base.unsafe_get(at + 1) == delim_lo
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
  let mut has_comment = false
  let mut comment_is_bmp = true
  let mut comment_cu : UInt16 = 0
  let mut comment_lo : UInt16 = 0
  if comment is Some(ch) {
    if ch == delimiter || !valid_delim(ch) {
      abort("encoding/csv: invalid comment delimiter")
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
  let delim_len : Int32 = if delim_is_bmp { 1 } else { 2 }
  let base = input.data()
  let mut pos = input.start_offset()
  let end = pos + input.length()
  let mut line_num : Int32 = 0
  let mut expected_fields : Int32? = match fields_per_record {
    Exact(n) => Some(n)
    Consistent | Variable => None
  }
  let records : Array[Array[String]] = []
  let buf = StringBuilder()
  while pos < end {
    let mut line_start = pos
    line_num += 1
    // Skip blank lines (`\n` or `\r\n`).
    let first_cu = base.unsafe_get(pos)
    if first_cu == LF_CU {
      pos += 1
      continue
    }
    if first_cu == CR_CU && pos + 1 < end && base.unsafe_get(pos + 1) == LF_CU {
      pos += 2
      continue
    }
    // Skip comment lines (matched before `trim_leading_space`).
    if has_comment {
      let is_comment = if comment_is_bmp {
        first_cu == comment_cu
      } else {
        pos + 1 < end &&
        first_cu == comment_cu &&
        base.unsafe_get(pos + 1) == comment_lo
      }
      if is_comment {
        let mut i = pos
        while i < end && base.unsafe_get(i) != LF_CU {
          i += 1
        }
        pos = if i < end { i + 1 } else { end }
        continue
      }
    }
    let start_line = line_num
    // Bound initial reservation so a large caller-supplied `Exact(n)` cannot
    // exhaust memory on a short input before width validation runs.
    let init_cap = match expected_fields {
      Some(n) if n > 0 => n.min(end - pos + 1).min(MAX_INIT_ROW_CAP)
      _ => 0
    }
    let record : Array[String] = if init_cap > 0 {
      Array(capacity=init_cap)
    } else {
      []
    }
    let mut cur = pos
    parse_fields~: while true {
      if trim_leading_space {
        while cur < end {
          let cu = base.unsafe_get(cur)
          if cu == LF_CU ||
            (cu == CR_CU && cur + 1 < end && base.unsafe_get(cur + 1) == LF_CU) ||
            !is_space_cu(cu) {
            break
          }
          cur += 1
        }
      }
      if cur >= end || base.unsafe_get(cur) != QUOTE_CU {
        // Non-quoted field.
        let field_start = cur
        let mut i = cur
        let mut hit_delim = false
        let mut next_pos = end
        if delim_is_bmp {
          if !lazy_quotes {
            while i < end {
              let cu = base.unsafe_get(i)
              if cu == delim_cu {
                hit_delim = true
                break
              }
              if cu == LF_CU {
                next_pos = i + 1
                break
              }
              if cu == CR_CU && i + 1 < end && base.unsafe_get(i + 1) == LF_CU {
                next_pos = i + 2
                break
              }
              if cu == QUOTE_CU {
                raise Malformed(
                  start_line~,
                  line=line_num,
                  column=column_at(base, line_start, i),
                  kind=BareQuote,
                )
              }
              i += 1
            }
          } else {
            while i < end {
              let cu = base.unsafe_get(i)
              if cu == delim_cu {
                hit_delim = true
                break
              }
              if cu == LF_CU {
                next_pos = i + 1
                break
              }
              if cu == CR_CU && i + 1 < end && base.unsafe_get(i + 1) == LF_CU {
                next_pos = i + 2
                break
              }
              i += 1
            }
          }
        } else {
          while i < end {
            let cu = base.unsafe_get(i)
            if cu == delim_cu &&
              i + 1 < end &&
              base.unsafe_get(i + 1) == delim_lo {
              hit_delim = true
              break
            }
            if cu == LF_CU {
              next_pos = i + 1
              break
            }
            if cu == CR_CU && i + 1 < end && base.unsafe_get(i + 1) == LF_CU {
              next_pos = i + 2
              break
            }
            if !lazy_quotes && cu == QUOTE_CU {
              raise Malformed(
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
        if hit_delim {
          cur = i + delim_len
          continue parse_fields~
        }
        pos = next_pos
        break parse_fields~
      } else {
        // Quoted field fast path: preserves embedded `\r`, `\n`, and `\r\n`
        // verbatim without copying when there are no escaped quotes.
        cur += 1
        let seg_start = cur
        let mut i = cur
        while i < end {
          let cu = base.unsafe_get(i)
          if cu == QUOTE_CU {
            break
          }
          if cu == LF_CU {
            line_num += 1
            line_start = i + 1
          }
          i += 1
        }
        if i >= end {
          if !lazy_quotes {
            raise Malformed(
              start_line~,
              line=line_num,
              column=column_at(base, line_start, end),
              kind=Quote,
            )
          }
          record.push(
            if seg_start == end {
              ""
            } else {
              base.unsafe_substring(start=seg_start, end~)
            },
          )
          pos = end
          break parse_fields~
        }
        let after = i + 1
        if after == end {
          record.push(
            if seg_start == i {
              ""
            } else {
              base.unsafe_substring(start=seg_start, end=i)
            },
          )
          pos = end
          break parse_fields~
        }
        let after_cu = base.unsafe_get(after)
        if after_cu == LF_CU {
          record.push(
            if seg_start == i {
              ""
            } else {
              base.unsafe_substring(start=seg_start, end=i)
            },
          )
          pos = after + 1
          break parse_fields~
        }
        if after_cu == CR_CU &&
          after + 1 < end &&
          base.unsafe_get(after + 1) == LF_CU {
          record.push(
            if seg_start == i {
              ""
            } else {
              base.unsafe_substring(start=seg_start, end=i)
            },
          )
          pos = after + 2
          break parse_fields~
        }
        if matches_delim(base, after, end, delim_is_bmp, delim_cu, delim_lo) {
          record.push(
            if seg_start == i {
              ""
            } else {
              base.unsafe_substring(start=seg_start, end=i)
            },
          )
          cur = after + delim_len
          continue parse_fields~
        }
        let is_doubled = after_cu == QUOTE_CU
        if !is_doubled && !lazy_quotes {
          raise Malformed(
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
        // Continuation loop for quoted fields containing escaped or lazy quotes.
        while true {
          let mut j = cur
          while j < end {
            let cu = base.unsafe_get(j)
            if cu == QUOTE_CU {
              break
            }
            if cu == LF_CU {
              line_num += 1
              line_start = j + 1
            }
            j += 1
          }
          if j >= end {
            if !lazy_quotes {
              raise Malformed(
                start_line~,
                line=line_num,
                column=column_at(base, line_start, end),
                kind=Quote,
              )
            }
            if end > cur {
              buf.write_view(base.unsafe_view(start=cur, end~))
            }
            record.push(buf.to_string())
            pos = end
            break parse_fields~
          }
          let after = j + 1
          if after == end {
            if j > cur {
              buf.write_view(base.unsafe_view(start=cur, end=j))
            }
            record.push(buf.to_string())
            pos = end
            break parse_fields~
          }
          let after_cu = base.unsafe_get(after)
          if after_cu == LF_CU {
            if j > cur {
              buf.write_view(base.unsafe_view(start=cur, end=j))
            }
            record.push(buf.to_string())
            pos = after + 1
            break parse_fields~
          }
          if after_cu == CR_CU &&
            after + 1 < end &&
            base.unsafe_get(after + 1) == LF_CU {
            if j > cur {
              buf.write_view(base.unsafe_view(start=cur, end=j))
            }
            record.push(buf.to_string())
            pos = after + 2
            break parse_fields~
          }
          if matches_delim(base, after, end, delim_is_bmp, delim_cu, delim_lo) {
            if j > cur {
              buf.write_view(base.unsafe_view(start=cur, end=j))
            }
            record.push(buf.to_string())
            cur = after + delim_len
            continue parse_fields~
          }
          let is_doubled = after_cu == QUOTE_CU
          if !is_doubled && !lazy_quotes {
            raise Malformed(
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
