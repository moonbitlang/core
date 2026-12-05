# CSV

RFC 4180 comma-separated values (CSV) parser and encoder, following Go's
`encoding/csv` semantics.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/encoding/csv",
}
```

Parse CSV text into records and encode records back to CSV:

```mbt check
///|
test "parse and encode csv" {
  let input =
    #|name,age,note
    #|Alice,30,"hello, ""world"""
    #|Bob,25,"multi
    #|line"
  let records = @csv.parse(input)
  debug_inspect(
    records,
    content=(
      #|[
      #|  ["name", "age", "note"],
      #|  ["Alice", "30", "hello, \"world\""],
      #|  ["Bob", "25", "multi\nline"],
      #|]
    ),
  )
  let encoded = @csv.encode(records)
  inspect(
    encoded,
    content=(
      #|name,age,note
      #|Alice,30,"hello, ""world"""
      #|Bob,25,"multi
      #|line"
      #|
    ),
  )
}
```

Custom delimiters, comments, leading-space trimming, lazy quotes, and variable
record widths are configured via optional parameters:

```mbt check
///|
test "parse options and crlf encoding" {
  let input = "# header comment\n a; \"b\"; c\n d; e\n"
  let records = @csv.parse(
    input,
    comma=';',
    comment='#',
    fields_per_record=-1,
    trim_leading_space=true,
  )
  debug_inspect(
    records,
    content=(
      #|[["a", "b", "c"], ["d", "e"]]
    ),
  )
  inspect(
    @csv.encode(records, comma=';', use_crlf=true),
    content="a;b;c\r\nd;e\r\n",
  )
}
```

## Notes and Edge Cases

- **Line endings:** `encode` uses LF (`\n`) by default (pass `use_crlf=true`
  for RFC 4180 CRLF `\r\n` record terminators). When `use_crlf=true`, embedded
  `\n` inside quoted fields is written as `\r\n` and bare `\r` characters are
  dropped (matching Go's `encoding/csv.Writer`). `parse` normalizes all `\r\n`
  sequences to `\n`, including inside multi-line quoted fields, and drops a
  single trailing `\r` at EOF.
- **Blank lines and single-empty-field records:** Empty fields are not quoted
  by `encode`, so a single-empty-field record `[""]` (or empty record `[]`)
  encodes as `"\n"` (or `"\r\n"`), which `parse` skips as a blank line
  (`parse(encode([[""]])) == []`).
- **Whitespace delimiters and `trim_leading_space`:** When
  `trim_leading_space=true`, leading Unicode whitespace is trimmed before
  delimiter matching even if `comma` is itself whitespace (for example, with
  `comma='\t'`, `"\tx\n"` parses as `[["x"]]`, matching Go's `encoding/csv`).
- **Comments:** Omit `comment` to disable comments; passing `comment='\u{0}'`
  raises `CsvError`. Note that `encode` does not know a reader's `comment`
  character, so a first field such as `"#note"` is emitted unquoted and will be
  skipped if reparsed with `comment='#'`.
- **Validation and diagnostics:** `parse` validates `comma` and `comment`
  upfront, and `encode` validates `comma` upfront, even on empty inputs. Quote
  errors report 1-based line numbers and 1-based Unicode character columns
  (plus the starting line for multi-line records); field-count errors report
  the 1-based record line; invalid delimiter errors report no position.
