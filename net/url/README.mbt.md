# URL

Package `net/url` parses, validates, constructs, resolves, and formats RFC 3986
URLs (URI references) and `application/x-www-form-urlencoded` query strings.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/net/url",
}
```

## Parsing and Inspecting URLs

`parse` validates a URL or relative reference against RFC 3986 (including
RFC 6874 IPv6 zone literals) and stores every component in its wire
(percent-encoded) form, with `scheme` normalized to ASCII lowercase.

```mbt check
///|
test "parse and inspect" {
  let u = @url.parse(
    "HTTPS://alice:secret@example.com:8443/a/b%20c?lang=mbt&v=1#top",
  )
  debug_inspect(u.scheme, content="Some(\"https\")")
  debug_inspect(u.userinfo, content="Some((\"alice\", Some(\"secret\")))")
  debug_inspect(u.host, content="Some(\"example.com\")")
  debug_inspect(u.port, content="Some(8443)")
  inspect(u.path, content="/a/b%20c")
  debug_inspect(u.query, content="Some(\"lang=mbt&v=1\")")
  debug_inspect(u.fragment, content="Some(\"top\")")
  inspect(
    u.redacted(),
    content="https://alice:xxxxx@example.com:8443/a/b%20c?lang=mbt&v=1#top",
  )
}
```

Because components are stored in wire form and optional components use
`Option`, empty and absent components stay distinct (`http://x?` vs `http://x`,
`http://x#` vs `http://x`, `file:///p` vs `file:/p`), and `parse(u.to_string())`
always round-trips to an equal `Url`.

To decode individual percent-encoded path segments or userinfo values, use
`@encoding/percent.decode`.

## Constructing URLs

Construct a validated `Url` with `@url.Url(...)` (forwarding existing optional
fields with `field?=u.field` when deriving a modified copy):

```mbt check
///|
test "construct" {
  let q = @url.encode_query([("q", "hello world"), ("page", "2")])
  let u = @url.Url(
    scheme="https",
    host="api.example.com",
    path="/search",
    query=q,
  )
  inspect(u, content="https://api.example.com/search?q=hello+world&page=2")
  let cleared = @url.Url(
    scheme?=u.scheme,
    host?=u.host,
    path=u.path,
    fragment="results",
  )
  inspect(cleared, content="https://api.example.com/search#results")
}
```

## Resolving Relative References

`resolve_reference` resolves a URI reference against a base URL according to
RFC 3986 §5.2:

```mbt check
///|
test "resolve reference" {
  let base = @url.parse("https://example.com/a/b/c?x=1")
  let target = base.resolve_reference(@url.parse("../d?y=2#sec"))
  inspect(target, content="https://example.com/a/d?y=2#sec")
}
```

## Query Strings (`application/x-www-form-urlencoded`)

`decode_query` and `encode_query` handle `application/x-www-form-urlencoded`
query strings (where `' '` encodes as `'+'`), preserving parameter order and
duplicate keys. Unencoded `';'` separators, malformed `%XX` escapes, and
invalid UTF-8 sequences raise `Malformed`.

```mbt check
///|
test "query encoding and decoding" {
  let pairs = @url.decode_query("tag=a&q=hello+world&tag=b")
  debug_inspect(
    pairs,
    content="[(\"tag\", \"a\"), (\"q\", \"hello world\"), (\"tag\", \"b\")]",
  )
  inspect(@url.encode_query(pairs), content="tag=a&q=hello+world&tag=b")
}
```

## Notes and Edge Cases

- **Wire-form storage:** All stored fields (`userinfo`, `host`, `port`, `path`,
  `query`, `fragment`) are kept in wire form (including IPv6 brackets in
  `host`, e.g. `Some("[::1]")`); only `scheme` is normalized to ASCII
  lowercase. `Eq` and `Hash` compare wire-form components directly rather than
  performing RFC 3986 §6 equivalence.
- **Credentials in logs:** `Show::to_string` (and `\{u}` string interpolation)
  includes the password so serialization round-trips. Use `u.redacted()` or
  `@debug.Debug` when logging URLs. `redacted()` masks only the password in
  `userinfo`, not tokens in the username or query string.
- **Strict RFC 3986 validation:** Unlike Go's lenient parser, `parse` enforces
  RFC 3986 Appendix A character sets in queries and fragments, rejects
  `IPvFuture` literals (`[v1.x]`), and requires percent-encoded bytes in
  `reg-name` hosts to be valid non-ASCII UTF-8.
- **Ports and numeric hosts:** `port` is parsed as `UInt16?` (`0..=65535`,
  matching `async/socket`). Ports above 65535 are rejected, leading zeros are
  normalized (`:0080` → `Some(80)`), and an empty port (`http://example.com:/`)
  normalizes to `None` per RFC 3986 §6.2.3. Numeric-looking reg-names such as
  `127.1` are kept verbatim.
- **Relative resolution:** `resolve_reference` expects an absolute base URL
  (RFC 3986 §5.2.1), operates on literal `.` / `..` segments without folding
  `%2E`/`%2e`, always takes the fragment from the reference, and inherits the
  base `userinfo` for same-authority targets.
