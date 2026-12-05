# MIME

RFC 2045, RFC 2231, and RFC 2616 media type parsing and formatting, following
Go's `mime.ParseMediaType` and `mime.FormatMediaType` semantics.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/mime",
}
```

Parse `Content-Type` and `Content-Disposition` header values into a normalized
media type and parameter map, and format them back:

```mbt check
///|
test "parse and format media type" {
  let (mt, params) = @mime.parse_media_type("Text/Plain; Charset=UTF-8")
  inspect(mt, content="text/plain")
  debug_inspect(params.get("charset"), content="Some(\"UTF-8\")")

  inspect(@mime.format_media_type("TEXT/PLAIN"), content="text/plain")

  let formatted = @mime.format_media_type("multipart/form-data", params={
    "boundary": "foo bar",
    "name": "upload",
  })
  inspect(
    formatted,
    content="multipart/form-data; boundary=\"foo bar\"; name=upload",
  )
}
```

RFC 2231 extended parameters (`key*=utf-8''...`) and continuations
(`key*0*`, `key*1`, ...) are decoded automatically when parsing. When
formatting, values containing non-ASCII characters or control characters other
than tab (`'\t'`) are percent-encoded as UTF-8 (`'\t'` alone stays literal in a
quoted-string and is percent-encoded as `%09` only when another character in
the same value triggers RFC 2231 encoding):

```mbt check
///|
test "rfc2231 utf8 parameters" {
  let formatted = @mime.format_media_type("attachment", params={
    "filename": "数据统计.png",
  })
  inspect(
    formatted,
    content="attachment; filename*=utf-8''%E6%95%B0%E6%8D%AE%E7%BB%9F%E8%AE%A1.png",
  )
  let (mt, params) = @mime.parse_media_type(formatted)
  inspect(mt, content="attachment")
  debug_inspect(params.get("filename"), content="Some(\"数据统计.png\")")
}
```

## Notes and Edge Cases

- **Case normalization:** Both `parse_media_type` and `format_media_type`
  convert media types and parameter names to lowercase while preserving
  parameter value case.
- **Dispositions without a slash:** Single-token values such as `"attachment"`
  or `"form-data"` (RFC 2183 `Content-Disposition`) are accepted by both
  `parse_media_type` and `format_media_type`.
- **Quoted-string escapes:** Following Go's `mime.ParseMediaType`, a backslash
  inside a quoted-string unescapes RFC 2045 `tspecials` (including `\"` and
  `\\`) and is preserved literally before non-`tspecial` characters.
- **RFC 2231 decoding and Unicode strings:** `utf-8` and `us-ascii` extended
  parameters are supported; multi-byte UTF-8 sequences split across
  continuation parts are reassembled before UTF-8 decoding. Because MoonBit
  `String` values are valid Unicode rather than arbitrary byte slices, any
  invalid UTF-8 byte sequences in decoded RFC 2231 parameters are replaced with
  `U+FFFD` (so re-formatting such a value emits `%EF%BF%BD` rather than the
  original invalid bytes).
- **Errors (differences from Go's return signatures):** Invalid media types,
  malformed parameters, or duplicate parameter names with differing values
  raise the abstract error `MimeError`. Unlike Go's `mime.ParseMediaType`
  (which returns a partial media type alongside `ErrInvalidMediaParameter`),
  `parse_media_type` raises `MimeError` without returning a partial media type;
  unlike Go's `mime.FormatMediaType` (which returns `""` on invalid arguments),
  `format_media_type` raises `MimeError`.
