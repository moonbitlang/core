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
/// Controls record width validation in `decode`.
#derive(Eq, Hash, @debug.Debug)
pub(all) enum FieldsPerRecord {
  /// Require every record to match the first record's field count.
  Consistent
  /// Require every record to have exactly the given number of fields.
  Exact(Int32)
  /// Allow records with differing numbers of fields.
  Variable
}

///|
/// Internal classification of a CSV decode or encode failure.
#derive(@debug.Debug)
priv enum ErrorKind {
  InvalidDelimiter
  BareQuote
  Quote
  FieldCount
}

///|
/// Error raised when CSV input is malformed or delimiter options are invalid.
#derive(@debug.Debug)
suberror CsvError {
  CsvError(
    start_line~ : Int32,
    line~ : Int32,
    column~ : Int32,
    kind~ : ErrorKind,
  )
}

///|
pub impl Show for CsvError with fn output(self, logger) {
  let CsvError(start_line~, line~, column~, kind~) = self
  match kind {
    InvalidDelimiter =>
      logger.write_string("csv: invalid field or comment delimiter")
    FieldCount =>
      logger.write_string("record on line \{line}: wrong number of fields")
    BareQuote | Quote => {
      let reason = match kind {
        BareQuote => "bare \" in non-quoted-field"
        _ => "extraneous or missing \" in quoted-field"
      }
      if start_line != line {
        logger.write_string(
          "record on line \{start_line}; parse error on line \{line}, column \{column}: \{reason}",
        )
      } else {
        logger.write_string(
          "parse error on line \{line}, column \{column}: \{reason}",
        )
      }
    }
  }
}

///|
/// Reports whether `ch` is a valid field or comment delimiter (valid
/// non-surrogate Unicode scalar value, non-NUL, not `"`, `\r`, `\n`, or
/// U+FFFD).
fn valid_delim(ch : Char) -> Bool {
  let code = ch.to_int()
  code > 0 &&
  code <= 0x10FFFF &&
  (code < 0xD800 || code > 0xDFFF) &&
  ch != '"' &&
  ch != '\r' &&
  ch != '\n' &&
  ch != '\u{FFFD}'
}

///|
/// Reports whether a UTF-16 code unit represents a Unicode whitespace character
/// (identical to `Char::is_whitespace`, since every Unicode White_Space code
/// point lies in the BMP).
fn is_space_cu(cu : UInt16) -> Bool {
  if cu <= 0x0020 {
    cu == 0x0020 || (cu >= 0x0009 && cu <= 0x000D)
  } else if cu > 0x3000 {
    false
  } else {
    cu == 0x0085 ||
    cu == 0x00A0 ||
    cu == 0x1680 ||
    (cu >= 0x2000 && cu <= 0x200A) ||
    cu == 0x2028 ||
    cu == 0x2029 ||
    cu == 0x202F ||
    cu == 0x205F ||
    cu == 0x3000
  }
}
