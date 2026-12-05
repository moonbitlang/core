# HTML

Package `html` provides HTML5 text escaping and unescaping (`escape_string` and
`unescape_string`). Its API is modeled on Go's `html` package while following
WHATWG HTML5 rules for edge cases where Go 1.26.5 diverges: `&nLt;` and `&nGt;`
are decoded, single-digit numeric references without a semicolon such as `&#9`
are decoded, digitless references such as `&#x;` are preserved literally, and
overflowing numeric references such as `&#4294967361;` saturate to `U+FFFD`
instead of wrapping 32-bit integers.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/html",
}
```

## Escaping

`escape_string` escapes the five HTML-significant characters `&`, `'`, `<`, `>`,
and `"` as `&amp;`, `&#39;`, `&lt;`, `&gt;`, and `&#34;`. Inputs that contain
none of these characters are returned directly without building an intermediate
buffer.

```mbt check
///|
test "escape_string" {
  inspect(
    @html.escape_string("<p>\"Tom & Jerry's\"</p>"),
    content="&lt;p&gt;&#34;Tom &amp; Jerry&#39;s&#34;&lt;/p&gt;",
  )
  inspect(@html.escape_string("plain text"), content="plain text")
}
```

## Unescaping

`unescape_string` decodes all WHATWG HTML5 named character references (including
two-codepoint references such as `&NotEqualTilde;` and legacy references without
a trailing semicolon such as `&copy`), decimal (`&#916;`) and hexadecimal
(`&#x1F600;`) numeric references, and HTML5 numeric replacement rules
(`0x80..0x9F` Windows-1252 mappings, plus `0`, surrogates, and out-of-range
values replaced by `U+FFFD`).

`unescape_string(escape_string(s)) == s` always holds, though the converse does
not.

```mbt check
///|
test "unescape_string" {
  inspect(
    @html.unescape_string("&lt;a&gt; &amp; &aacute; &#916; &#x1F600; &copy"),
    content="<a> & á Δ 😀 ©",
  )
  inspect(
    @html.unescape_string("&NotEqualTilde; &notit; &notin;"),
    content="\u{2242}\u{0338} ¬it; ∉",
  )
  let raw = "<div title=\"a & b\">'hello'</div>"
  inspect(@html.unescape_string(@html.escape_string(raw)), content=raw)
}
```
