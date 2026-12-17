# CSV

The CSV encoder and decoder preserve records of different widths by default.
`decode(encode(records)) == records` holds when each record contains at least
one field. An empty list of records is valid.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/encoding/csv",
}
```

Decode CSV text into records and encode records back to CSV:

```mbt check
///|
test "decode and encode csv" {
  let input =
    #|name,age,note
    #|Alice,30,"hello, ""world"""
    #|Bob,25,"multi
    #|line"
  let records = @csv.decode(input)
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

By default, `decode` accepts varying record widths (`fields_per_record=Variable`).
Pass `fields_per_record=Consistent` to require the first record's width throughout
the file or `fields_per_record=Exact(n)` to require exactly `n` fields per record.

This example uses a custom delimiter, comments and leading-space trimming.

```mbt check
///|
test "decode options and crlf encoding" {
  let input = "# header comment\n a; \"b\"; c\n d; e\n"
  let records = @csv.decode(
    input,
    delimiter=';',
    comment='#',
    trim_leading_space=true,
  )
  debug_inspect(
    records,
    content=(
      #|[["a", "b", "c"], ["d", "e"]]
    ),
  )
  inspect(
    @csv.encode(records, delimiter=';', use_crlf=true),
    content="a;b;c\r\nd;e\r\n",
  )
}
```

## Notes and Edge Cases

- **Line endings and lossless round-tripping:** `encode` terminates records with
  LF (`\n`) by default (pass `use_crlf=true` for RFC 4180 CRLF `\r\n` record
  terminators). `decode` accepts both `\r\n` and `\n` record terminators and
  skips blank lines. Inside quoted fields, `\r`, `\n`, and `\r\n` are preserved
  verbatim by both `encode` and `decode`.
- **Empty records** — `encode` aborts on a zero-field record such as the
  inner array in `[[]]` because the decoder skips blank lines.
  `encode` quotes a single-empty-field record
  `[""]` as `"\"\""` (followed by the record terminator) so it round-trips
  through `decode` as `[[""]]` instead of being skipped as a blank line.
- **Whitespace delimiters and `trim_leading_space`:** When
  `trim_leading_space=true`, leading Unicode whitespace (excluding record
  terminators `\n` and `\r\n`) is trimmed before delimiter matching even if
  `delimiter` is itself whitespace (for example, with `delimiter='\t'`,
  `"\tx\n"` decodes as `[["x"]]`).
- **Comments:** Omit `comment` to disable comments; passing an invalid comment
  character (such as `comment='\u{0}'`) or a `comment` equal to `delimiter`
  aborts. Note that `encode` does not know a reader's `comment` character, so a
  first field such as `"#note"` is emitted unquoted and will be skipped if
  re-decoded with `comment='#'`.
- **Validation and diagnostics:** `decode` validates `delimiter` and `comment`
  upfront and `encode` validates `delimiter` upfront (even on empty inputs),
  aborting on invalid configuration. Malformed CSV input raises `Malformed`:
  quote errors report 1-based line numbers and 1-based Unicode scalar columns
  (plus the starting line for multi-line records), and field-count errors report
  the 1-based record line.
