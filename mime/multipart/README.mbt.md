# MIME Multipart

RFC 2046 / RFC 7578 MIME multipart (`multipart/form-data`) parser and writer,
mirroring Go's `mime/multipart` semantics.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/mime/multipart",
}
```

Write form fields and file uploads, then parse them back:

```mbt check
///|
test "write and parse multipart form-data" {
  let encoded = @multipart.write(
    [
      @multipart.Part::form_field(name="user", value="Alice"),
      @multipart.Part::form_file(
        name="avatar",
        filename="photo.png",
        content_type="image/png",
        body=b"\x89PNG\r\n\x1a\n",
      ),
    ],
    boundary="boundary123",
  )
  let parsed = @multipart.parse(encoded, boundary="boundary123")
  inspect(parsed.length(), content="2")
  inspect(parsed[0].form_name(), content="user")
  inspect(parsed[0].file_name(), content="")
  inspect(parsed[0].body(), content="b\"Alice\"")
  inspect(parsed[1].form_name(), content="avatar")
  inspect(parsed[1].file_name(), content="photo.png")
  debug_inspect(
    parsed[1].headers().get("Content-Type"),
    content="Some(\"image/png\")",
  )
  inspect(parsed[1].body(), content="b\"\\x89PNG\\x0d\\x0a\\x1a\\x0a\"")
}
```

Custom MIME parts with arbitrary headers can be constructed with `Part::Part`:

```mbt check
///|
test "custom part headers and raw parsing" {
  let raw = b"preamble ignored\r\n--sep\r\ncontent-type: text/plain\r\nx-note: line1\r\n  line2\r\n\r\nhello\r\n--sep--\r\nepilogue ignored"
  let parts = @multipart.parse(raw, boundary="sep")
  inspect(parts.length(), content="1")
  debug_inspect(
    parts[0].headers().get("Content-Type"),
    content="Some(\"text/plain\")",
  )
  debug_inspect(
    parts[0].headers().get("X-Note"),
    content="Some(\"line1 line2\")",
  )
  inspect(parts[0].body(), content="b\"hello\"")
}
```

## Notes and Edge Cases

- **Header keys and values:** Header keys are normalized to canonical MIME
  casing (for example, `"Content-Disposition"`, `"Content-Type"`, `"Foo-Bar"`),
  matching Go's `mime/multipart`. Header names must be valid RFC 7230 tokens
  (spaces before `:` are rejected), and header values must be valid UTF-8
  without control characters other than HTAB. Folded continuation lines are
  unfolded cleanly (collapsing whitespace-only continuation lines). Repeated
  headers with the same name are preserved internally so `form_name()`,
  `file_name()`, and `write()` keep Go `mime/multipart` behavior, while
  `Part::headers()` joins repeated values with `", "`.
- **Zero-copy raw bodies:** `parse` returns raw `BytesView` slices directly into
  the input buffer without implicit `quoted-printable` decoding (matching Go's
  `Reader.NextRawPart`).
- **Filenames:** `Part::file_name` decodes quoted-string escapes as well as RFC
  2231 `filename*` and multi-section continuations for receiver compatibility
  (discarding malformed continuations so any plain `filename` fallback is
  preserved), and strips POSIX `/` directory prefixes per RFC 7578 section 4.2.
  In accordance with RFC 7578 section 4.2, `Part::form_file` emits plain
  quoted `filename="..."` rather than `filename*`.
- **Line endings and empty messages:** `write` always emits CRLF (`\r\n`)
  delimiters and lexicographically sorted header keys, and writes
  `"--<boundary>--\r\n"` for an empty part list. `parse` accepts both CRLF and
  LF-only multipart streams (determined from the first opening boundary line;
  an initial `--<boundary>--` terminated by CRLF, LF, or EOF yields zero parts)
  and optional trailing LWSP transport padding on boundary lines.
- **Validation, boundaries, and limits:** Both `parse` and `write` enforce RFC
  2046 boundary validation (`1..=70` valid ASCII bytes, not ending in space).
  Because `write` copies part bodies verbatim, callers must choose a boundary
  such that `--<boundary>` does not appear on a line by itself or as the prefix
  of a line in any part body (RFC 2046 section 5.1.1). `write` rejects invalid
  header names, unpaired UTF-16 surrogates, and control characters (CR, LF, NUL,
  CTLs) in header values. `parse` defaults `max_parts` to `1000` and limits
  headers to `10000` entries and `10 MiB` per part.
