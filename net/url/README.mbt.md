# URL

Package `net/url` implements RFC 3986 URL parsing, construction, relative
reference resolution (§5.2), recomposition (§5.3), and
`application/x-www-form-urlencoded` query parsing and encoding.

## Parsing URLs

Use `@url.Url::parse` to parse absolute URLs and relative URI references.
Schemes are normalized to lowercase, percent-encoded components are decoded as
UTF-8, and IPv6 literals (including RFC 6874 zone identifiers) are validated.

```mbt check
///|
test "parse" {
  let u = @url.Url::parse(
    "HTTPS://alice:s%3Aecret@[2001:db8::1]:8443/v1/hello%20world?q=moon+bit&lang=en#top",
  )
  inspect(u.scheme(), content="https")
  inspect(u.username(), content="alice")
  debug_inspect(u.password(), content="Some(\"s:ecret\")")
  inspect(u.host(), content="[2001:db8::1]:8443")
  inspect(u.hostname(), content="2001:db8::1")
  inspect(u.port(), content="8443")
  inspect(u.path(), content="/v1/hello world")
  inspect(u.raw_query(), content="q=moon+bit&lang=en")
  inspect(u.fragment(), content="top")
  inspect(
    u.to_string(),
    content="https://alice:s%3Aecret@[2001:db8::1]:8443/v1/hello%20world?q=moon+bit&lang=en#top",
  )
}
```

## Building URLs and Query Strings

Use `@url.Values` to build UTF-8 lexicographically sorted
`application/x-www-form-urlencoded` query strings (encoding spaces as `+`), and
`@url.Url` to assemble a URL from optional components. Passing an empty string
preserves component presence (for example, `host=""` creates an empty authority
`//`, `raw_query=""` keeps a trailing `?`, and `fragment=""` keeps a trailing
`#`).

```mbt check
///|
test "build" {
  let q = @url.Values()
  q.set("q", "hello world")
  q.add("tag", "moonbit")
  q.add("tag", "url+rfc")
  inspect(q.encode(), content="q=hello+world&tag=moonbit&tag=url%2Brfc")
  let u = @url.Url(
    scheme="https",
    host="example.com",
    path="/search",
    raw_query=q.encode(),
    fragment="results",
  )
  inspect(
    u.to_string(),
    content="https://example.com/search?q=hello+world&tag=moonbit&tag=url%2Brfc#results",
  )
}
```

## Parsing Query Parameters

Call `u.query()` or `@url.parse_query` to decode query parameters. Spaces
encoded as `+` and `%20` both decode to `' '`, while `%2B` decodes to `'+'`.

```mbt check
///|
test "query" {
  let vals = @url.parse_query("q=a+b%2Bc&tag=one&tag=two&empty")
  debug_inspect(vals.get("q"), content="Some(\"a b+c\")")
  debug_inspect(vals.get_all("tag"), content="<ArrayView: [\"one\", \"two\"]>")
  debug_inspect(vals.get("empty"), content="Some(\"\")")
  inspect(vals.has("missing"), content="false")
}
```

## Resolving Relative References

`base.resolve(ref_url)` resolves a relative or absolute URI reference against a
base URL per RFC 3986 §5.2, normalizing `.` and `..` dot-segments.

```mbt check
///|
test "resolve" {
  let base = @url.Url::parse("https://example.com/a/b/c")
  let resolved = base.resolve(@url.Url::parse("../d/./e?x=1#sec"))
  inspect(resolved.to_string(), content="https://example.com/a/d/e?x=1#sec")
}
```

## Specification Notes

- **RFC 3986 & RFC 6874**: Control characters (`< 0x20` or `0x7F`) are rejected
  anywhere in the URL, including fragments. Bracketed hosts accept IPv6
  literals with optional RFC 6874 zone identifiers (unreserved ASCII plus
  escaped `%25` and `%20`); IPvFuture literals are not supported. Non-bracketed
  hosts (`reg-name`) allow percent-encoded UTF-8 bytes and unreserved ASCII
  octets (e.g. `%65` → `e`). Authority parsing splits userinfo at the last `@`
  (tolerating unescaped `@` inside passwords and re-encoding it as `%40`).
- **Differences from Go `net/url`**:
  - Empty `#` delimiters are preserved on parse and resolve per RFC 3986 §5.3,
    and `Url::resolve` never inherits the base URL's fragment (§5.2.2).
  - Scheme-prefixed rootless paths (such as `mailto:user@example.com`) are
    stored in `path()` with no authority rather than a separate `Opaque` field,
    and `///path` parses as an empty authority with path `/path` (§3).
  - Multiple colons in non-bracketed hosts are rejected uniformly across all
    schemes (§3.2.2).
  - `parse_query` and `Url::query` raise `UrlError` on the first malformed pair
    (unescaped `;`, invalid `%XX`, or invalid UTF-8) instead of returning
    partial maps or silently discarding errors. `Values::encode` follows Go's
    unreserved percent-encoding set (`*` → `%2A`, `~` literal, space → `+`).
  - `Url::parse` and `Url::to_string` preserve `raw_query()` verbatim without
    percent-decoding or re-encoding; call `u.query()` or `parse_query()` to
    parse and validate form parameters.
