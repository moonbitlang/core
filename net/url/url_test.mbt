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
fn assert_malformed_msg(
  expected : String,
  f : () -> Unit raise @url.Malformed,
) -> Unit raise {
  try {
    f()
    fail("expected Malformed error: " + expected)
  } catch {
    err => assert_eq(err.to_string(), expected)
  }
}

///|
test "parse basic URLs and round-trip" {
  let cases : ReadOnlyArray[(String, String)] = [
    ("http://www.example.com", "http://www.example.com"),
    ("HTTP://www.example.com/", "http://www.example.com/"),
    (
      "https://example.com:8443/file%20one%26two?q=go+language#sec%201", "https://example.com:8443/file%20one%26two?q=go+language#sec%201",
    ),
    ("ftp://webmaster@www.example.com/", "ftp://webmaster@www.example.com/"),
    (
      "ftp://john%20doe:p%40ss@www.example.com/", "ftp://john%20doe:p%40ss@www.example.com/",
    ),
    ("http://@example.com/", "http://@example.com/"),
    ("http://user:@example.com/", "http://user:@example.com/"),
    ("http://:secret@example.com/", "http://:secret@example.com/"),
    ("http://user:a:b@example.com/", "http://user:a:b@example.com/"),
    ("http://www.example.com/?", "http://www.example.com/?"),
    ("http://www.example.com/#", "http://www.example.com/#"),
    ("http://www.example.com/?#", "http://www.example.com/?#"),
    ("http://www.example.com/?foo=bar?", "http://www.example.com/?foo=bar?"),
    ("http:www.example.com/?q=1", "http:www.example.com/?q=1"),
    ("http:%2f%2fwww.example.com/?q=1", "http:%2f%2fwww.example.com/?q=1"),
    ("MaIlTo:webmaster@example.org", "mailto:webmaster@example.org"),
    ("mailto:/webmaster@example.org", "mailto:/webmaster@example.org"),
    ("mailto:?subject=hi", "mailto:?subject=hi"),
    (
      "magnet:?xt=urn:btih:c12fe1c06bba254a9dc9f519b335aa7c1367a88a&dn", "magnet:?xt=urn:btih:c12fe1c06bba254a9dc9f519b335aa7c1367a88a&dn",
    ),
    ("file:///home/adg/rabbits", "file:///home/adg/rabbits"),
    ("file:///C:/FooBar/Baz.txt", "file:///C:/FooBar/Baz.txt"),
    ("file:/etc/hosts", "file:/etc/hosts"),
    ("//foo", "//foo"),
    ("//user@foo/path?a=b", "//user@foo/path?a=b"),
    ("///threeslashes", "///threeslashes"),
    ("//", "//"),
    ("", ""),
    ("/", "/"),
    ("a/b/c", "a/b/c"),
    ("cache_object/:foo/bar", "cache_object/:foo/bar"),
    ("/foo?query=http://bad", "/foo?query=http://bad"),
    ("?a=1", "?a=1"),
    ("#frag", "#frag"),
    ("http://192.168.0.1/", "http://192.168.0.1/"),
    ("http://192.168.0.1:8080/", "http://192.168.0.1:8080/"),
    ("http://192.168.0.2:/foo", "http://192.168.0.2/foo"),
    ("http://[fe80::1]/", "http://[fe80::1]/"),
    ("http://[fe80::1]:8080/", "http://[fe80::1]:8080/"),
    (
      "http://[2b01:e34:ef40:7730:8e70:5aff:fefe:edac]:/foo", "http://[2b01:e34:ef40:7730:8e70:5aff:fefe:edac]/foo",
    ),
    ("http://[fe80::1%25en0]/", "http://[fe80::1%25en0]/"),
    ("http://[fe80::1%25en0]:8080/", "http://[fe80::1%25en0]:8080/"),
    (
      "http://[fe80::1%25%65%6e%301-._~]:8080/", "http://[fe80::1%25%65%6e%301-._~]:8080/",
    ),
    (
      "tcp://[2020::2020:20:2020:2020%25Windows%20Loves%20Spaces]:2020", "tcp://[2020::2020:20:2020:2020%25Windows%20Loves%20Spaces]:2020",
    ),
    ("https://[::ffff:192.0.2.1]:443/p", "https://[::ffff:192.0.2.1]:443/p"),
    (
      "http://hello.%E4%B8%96%E7%95%8C.com/foo", "http://hello.%E4%B8%96%E7%95%8C.com/foo",
    ),
    (
      "http://%C3%A9.%F0%9F%8C%99.example/foo", "http://%C3%A9.%F0%9F%8C%99.example/foo",
    ),
    (
      "http://rest.rsc.io/foo%2fbar/baz%2Fquux?alt=media", "http://rest.rsc.io/foo%2fbar/baz%2Fquux?alt=media",
    ),
    ("http://example.com//foo", "http://example.com//foo"),
    ("scheme://!$&'()*+,;=hello!:1/path", "scheme://!$&'()*+,;=hello!:1/path"),
    ("http://host/!$&'()*+,;=:@hello", "http://host/!$&'()*+,;=:@hello"),
    ("a+b-c.1://host", "a+b-c.1://host"),
  ]
  for pair in cases {
    let (raw, expected) = pair
    let u = @url.parse(raw)
    assert_eq(u.to_string(), expected)
    let reparsed = @url.parse(u.to_string())
    assert_eq(reparsed, u)
  }
}

///|
test "parse distinguishes empty vs absent components" {
  let no_q = @url.parse("http://x")
  let empty_q = @url.parse("http://x?")
  debug_inspect(no_q.query, content="None")
  debug_inspect(empty_q.query, content="Some(\"\")")
  assert_true(no_q != empty_q)

  let empty_f = @url.parse("http://x#")
  debug_inspect(no_q.fragment, content="None")
  debug_inspect(empty_f.fragment, content="Some(\"\")")
  assert_true(no_q != empty_f)

  let empty_u = @url.parse("http://@x")
  debug_inspect(no_q.userinfo, content="None")
  debug_inspect(empty_u.userinfo, content="Some((\"\", None))")
  assert_true(no_q != empty_u)

  let empty_p = @url.parse("http://u:@x")
  debug_inspect(empty_p.userinfo, content="Some((\"u\", Some(\"\")))")
  assert_true(empty_p != @url.parse("http://u@x"))

  let with_empty_host = @url.parse("file:///p")
  let without_host = @url.parse("file:/p")
  debug_inspect(with_empty_host.host, content="Some(\"\")")
  debug_inspect(with_empty_host.port, content="None")
  debug_inspect(without_host.host, content="None")
  debug_inspect(without_host.port, content="None")
  assert_true(with_empty_host != without_host)

  // Pattern matching on read-only Url fields
  guard empty_p
    is { scheme: Some("http"), host: Some("x"), port: None, path: "", .. } else {
    fail("expected Url pattern match")
  }
}

///|
test "parse host and port" {
  let cases : ReadOnlyArray[(String, String?, UInt16?)] = [
    ("http://foo.com:80", Some("foo.com"), Some(80)),
    ("http://foo.com:0", Some("foo.com"), Some(0)),
    ("http://foo.com:65535", Some("foo.com"), Some(65535)),
    ("http://foo.com:0000080", Some("foo.com"), Some(80)),
    ("http://foo.com", Some("foo.com"), None),
    ("http://foo.com:", Some("foo.com"), None),
    ("http://FOO.COM", Some("FOO.COM"), None),
    ("http://1.2.3.4:80", Some("1.2.3.4"), Some(80)),
    ("http://127.1:00080/a", Some("127.1"), Some(80)),
    ("http://[1:2:3:4::]:80", Some("[1:2:3:4::]"), Some(80)),
    ("http://[::1]:80", Some("[::1]"), Some(80)),
    ("http://[::1]", Some("[::1]"), None),
    ("http://[::1]:", Some("[::1]"), None),
    ("http://[fe80::1%25en0]:8080/", Some("[fe80::1%25en0]"), Some(8080)),
    ("file:///etc/hosts", Some(""), None),
    ("mailto:a@b", None, None),
  ]
  for item in cases {
    let (raw, want_host, want_port) = item
    let u = @url.parse(raw)
    assert_eq(u.host, want_host)
    assert_eq(u.port, want_port)
  }
}

///|
test "parse rejects malformed URLs with expected reasons" {
  let invalid : ReadOnlyArray[(String, String)] = [
    // Control characters
    ("http://foo.com/?foo\nbar", "net/url: invalid control character in URL"),
    ("http\r://foo.com/", "net/url: invalid control character in URL"),
    ("http://foo\u{007f}.com/", "net/url: invalid control character in URL"),
    ("http://foo.com/\u{0000}", "net/url: invalid control character in URL"),
    ("://foo.com\n", "net/url: invalid control character in URL"),
    ("http://foo.com:99999/a\nb", "net/url: invalid control character in URL"),
    ("http://user^@foo.com/\n", "net/url: invalid control character in URL"),
    (
      "http://user^:pass@foo.com/\n", "net/url: invalid control character in URL",
    ),
    ("1a:b\n", "net/url: invalid control character in URL"),
    // Missing scheme / invalid first-segment colon
    ("://foo.com", "net/url: missing protocol scheme"),
    (":foo", "net/url: missing protocol scheme"),
    (" http://foo.com", "net/url: invalid path"),
    ("ht tp://foo.com", "net/url: invalid path"),
    ("1http://foo.com", "net/url: invalid path"),
    ("cache_object://foo", "net/url: invalid path"),
    ("cache_object:foo", "net/url: invalid path"),
    ("cache_object:foo/bar", "net/url: invalid path"),
    // Userinfo errors
    ("http://user^:pass@foo.com/", "net/url: invalid userinfo"),
    ("http://user@bad@foo.com/", "net/url: invalid host"),
    ("http://user%zz@foo.com/", "net/url: invalid percent-encoding escape"),
    // Host & IP-literal errors
    ("http://[::1]:namedport", "net/url: invalid port after host"),
    ("http://x:namedport", "net/url: invalid port after host"),
    ("http://example.com:65536/", "net/url: invalid port after host"),
    (
      "http://example.com:99999999999999999999/", "net/url: invalid port after host",
    ),
    ("http://[::1]:65536/", "net/url: invalid port after host"),
    ("http://[::1]a", "net/url: invalid port after host"),
    ("http://[::1]%23", "net/url: invalid port after host"),
    ("http://[::1]:%38%30", "net/url: invalid port after host"),
    ("http://[%10::1]", "net/url: invalid IP-literal in host"),
    ("http://%41:8080/", "net/url: invalid percent-encoding escape"),
    ("http://%25/", "net/url: invalid percent-encoding escape"),
    ("http://%FF/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%C0%AF/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%C2/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%C2a/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%C2%C2/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%E0%80%AF/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    ("http://%ED%A0%80/", "net/url: invalid UTF-8 in percent-encoded sequence"),
    (
      "http://%F0%80%80%AF/", "net/url: invalid UTF-8 in percent-encoded sequence",
    ),
    (
      "http://%F4%90%80%80/", "net/url: invalid UTF-8 in percent-encoded sequence",
    ),
    ("http://%C2%41/", "net/url: invalid percent-encoding escape"),
    ("http://%C2%zz/", "net/url: invalid percent-encoding escape"),
    ("http://a b.com/", "net/url: invalid host"),
    ("http://[192.168.0.1]/", "net/url: invalid IP-literal in host"),
    ("http://[192.168.0.1]:8080/", "net/url: invalid IP-literal in host"),
    ("http://[::ffff:192.168.0.1000]/", "net/url: invalid IP-literal in host"),
    ("http://[not-an-ip]/", "net/url: invalid IP-literal in host"),
    ("http://[v1.fe]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1%foo]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1%25]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1%25en 0]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1%25%0A]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1%25%zz]/", "net/url: invalid IP-literal in host"),
    ("http://[fe80::1", "net/url: invalid IP-literal in host"),
    ("http://fe80::1]/", "net/url: invalid port after host"),
    ("http://[test.com]/", "net/url: invalid IP-literal in host"),
    ("http://example.com[::1]", "net/url: invalid IP-literal in host"),
    ("http://.[::1]", "net/url: invalid IP-literal in host"),
    ("https://1:2:3:4:5:6:7:8", "net/url: invalid port after host"),
    ("https://example.com:80:", "net/url: invalid port after host"),
    ("https://[1:2:3:4:5:6:7:8:9]", "net/url: invalid IP-literal in host"),
    ("https://[1::1::1]", "net/url: invalid IP-literal in host"),
    ("https://[1:2:3:]", "net/url: invalid IP-literal in host"),
    ("https://[:1]", "net/url: invalid IP-literal in host"),
    ("https://[0:0::test.com]:80", "net/url: invalid IP-literal in host"),
    ("http://[1:2x]/", "net/url: invalid IP-literal in host"),
    ("http://[bad%25en0]/", "net/url: invalid IP-literal in host"),
    ("http://hello.世界.com/foo", "net/url: invalid host"),
    ("http://example.com/🌙", "net/url: invalid path"),
    // Path, query, fragment errors
    ("http://example.com/a b", "net/url: invalid path"),
    ("http://example.com/a%2", "net/url: invalid percent-encoding escape"),
    ("http://example.com/a%zz", "net/url: invalid percent-encoding escape"),
    ("http://example.com/?a b", "net/url: invalid query"),
    ("http://example.com/?a%zz", "net/url: invalid percent-encoding escape"),
    ("http://example.com/#a b", "net/url: invalid fragment"),
    ("http://example.com/#a#b", "net/url: invalid fragment"),
    ("http://example.com/#a%2", "net/url: invalid percent-encoding escape"),
  ]
  for pair in invalid {
    let (raw, expected) = pair
    assert_malformed_msg(expected, () => ignore(@url.parse(raw)))
  }
}

///|
test "Url constructor invariants" {
  let u = @url.Url(
    scheme="HTTPS",
    userinfo=("alice", Some("s3cr3t")),
    host="example.com",
    port=443,
    path="/a/b",
    query="x=1",
    fragment="top",
  )
  inspect(u, content="https://alice:s3cr3t@example.com:443/a/b?x=1#top")
  assert_eq(u, @url.parse(u.to_string()))

  // Derive modified copies via Url(...) with optional field forwarding
  let u2 = @url.Url(
    scheme?=u.scheme,
    userinfo?=u.userinfo,
    host?=u.host,
    port?=u.port,
    path=u.path,
    query="y=2",
  )
  inspect(u2, content="https://alice:s3cr3t@example.com:443/a/b?y=2")

  let u3 = @url.Url(
    scheme?=u2.scheme,
    host?=u2.host,
    port?=u2.port,
    path="/v2",
    query?=u2.query,
  )
  inspect(u3, content="https://example.com:443/v2?y=2")

  let u4 = @url.Url(path=u3.path)
  inspect(u4, content="/v2")

  // Constructing with userinfo or port but no host fails
  assert_malformed_msg("net/url: userinfo requires a host", () => {
    ignore(@url.Url(userinfo=("a", None)))
  })
  assert_malformed_msg("net/url: port requires a host", () => {
    ignore(@url.Url(port=8080))
  })
  // Setting host on a relative path fails
  let rel = @url.parse("a/b")
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(host="example.com", path=rel.path))
  })
  // Constructing with ':' in username fails
  assert_malformed_msg("net/url: invalid userinfo", () => {
    ignore(@url.Url(userinfo=("a:b", None), host="example.com"))
  })
  // Bad hosts in constructor (including embedded `:port`)
  assert_malformed_msg("net/url: invalid host", () => {
    ignore(@url.Url(host="a/b"))
  })
  assert_malformed_msg("net/url: invalid host", () => {
    ignore(@url.Url(host="u@h"))
  })
  assert_malformed_msg("net/url: invalid host", () => {
    ignore(@url.Url(host="1:2"))
  })
  assert_malformed_msg("net/url: invalid IP-literal in host", () => {
    ignore(@url.Url(host="[::1"))
  })
  assert_malformed_msg("net/url: invalid IP-literal in host", () => {
    ignore(@url.Url(host="[::1]:80"))
  })
  assert_malformed_msg("net/url: invalid host", () => {
    ignore(@url.Url(host="a\nb"))
  })
  let ipv6_url = @url.Url(scheme="http", host="[::1]", port=8080, path="/")
  inspect(ipv6_url, content="http://[::1]:8080/")
  let port0_url = @url.Url(scheme="http", host="example.com", port=0, path="/")
  inspect(port0_url, content="http://example.com:0/")
  // Non-empty relative path with host fails
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(scheme="http", host="example.com", path="search"))
  })
  // Path starting with "//" without host fails (prevents authority smuggling)
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(path="//evil.com"))
  })
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(scheme="http", path="//evil.com"))
  })
  // First segment with ':' without scheme fails
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(path="this:that"))
  })
  // Second segment with ':' without scheme is allowed
  let ok_rel = @url.Url(path="here/this:that")
  inspect(ok_rel, content="here/this:that")
  assert_eq(ok_rel, @url.parse("here/this:that"))
  // Empty or invalid schemes and components in constructor
  assert_malformed_msg("net/url: invalid scheme", () => {
    ignore(@url.Url(scheme=""))
  })
  assert_malformed_msg("net/url: invalid scheme", () => {
    ignore(@url.Url(scheme="1http"))
  })
  assert_malformed_msg("net/url: invalid scheme", () => {
    ignore(@url.Url(scheme="ht_tp"))
  })
  assert_malformed_msg("net/url: invalid IP-literal in host", () => {
    ignore(@url.Url(host="[bad]"))
  })
  assert_malformed_msg("net/url: invalid path", () => {
    ignore(@url.Url(path="/a b"))
  })
  assert_malformed_msg("net/url: invalid query", () => {
    ignore(@url.Url(query="a b"))
  })
  assert_malformed_msg("net/url: invalid fragment", () => {
    ignore(@url.Url(fragment="a b"))
  })
  // Parsing a non-zero-offset StringView slice
  let padded = "xxxhttps://example.com:8080/a?b=1#cxxx"
  let sliced = @url.parse(padded[3:35])
  inspect(sliced, content="https://example.com:8080/a?b=1#c")
  // Show::output writes full URL to a Logger
  let out_buf = StringBuilder()
  Show::output(u, out_buf)
  assert_eq(
    out_buf.to_string(),
    "https://alice:s3cr3t@example.com:443/a/b?x=1#top",
  )
}

///|
test "parse rejects unpaired UTF-16 surrogates without panicking" {
  let lead = String::from_array([(0xD800).unsafe_to_char()])
  let trail = String::from_array([(0xDC00).unsafe_to_char()])
  let cases : ReadOnlyArray[(String, String)] = [
    (trail, "net/url: invalid path"),
    (lead, "net/url: invalid path"),
    ("http://" + trail, "net/url: invalid host"),
    ("http://[" + trail + "]/", "net/url: invalid IP-literal in host"),
    ("http://[" + lead + "]/", "net/url: invalid IP-literal in host"),
    ("http://[1:" + trail + "]/", "net/url: invalid IP-literal in host"),
    ("http://[::1%25" + trail + "]/", "net/url: invalid IP-literal in host"),
    ("http://[::1]" + trail, "net/url: invalid port after host"),
    ("http://[::1]:" + trail, "net/url: invalid port after host"),
    ("http://" + trail + "@example.com/", "net/url: invalid userinfo"),
    ("http://a:" + trail, "net/url: invalid port after host"),
    ("http:" + trail, "net/url: invalid path"),
    ("http://a/x" + trail, "net/url: invalid path"),
    ("http://a/?" + trail, "net/url: invalid query"),
    ("http://a/#" + trail, "net/url: invalid fragment"),
  ]
  for pair in cases {
    let (raw, expected) = pair
    assert_malformed_msg(expected, () => ignore(@url.parse(raw)))
  }
  // Unpaired surrogates in encode_query are replaced with U+FFFD (%EF%BF%BD).
  inspect(@url.encode_query([("k", lead)]), content="k=%EF%BF%BD")
  inspect(@url.encode_query([("k", trail)]), content="k=%EF%BF%BD")
  inspect(
    @url.encode_query([("k", lead + lead + trail)]),
    content="k=%EF%BF%BD%F0%90%80%80",
  )
}

///|
test "redacted and Debug hide password" {
  let u = @url.parse("https://alice:topsecret@example.com/path?a=1#frag")
  inspect(u.redacted(), content="https://alice:xxxxx@example.com/path?a=1#frag")
  debug_inspect(
    u,
    content="Url(\"https://alice:xxxxx@example.com/path?a=1#frag\")",
  )

  let no_pass = @url.parse("https://alice@example.com/path")
  inspect(no_pass.redacted(), content="https://alice@example.com/path")
  debug_inspect(no_pass, content="Url(\"https://alice@example.com/path\")")

  let empty_user = @url.parse("https://:secret@example.com/path")
  inspect(empty_user.redacted(), content="https://:xxxxx@example.com/path")

  let empty_pass = @url.parse("https://alice:@example.com/path")
  inspect(empty_pass.redacted(), content="https://alice:xxxxx@example.com/path")

  let no_user = @url.parse("https://example.com/path")
  inspect(no_user.redacted(), content="https://example.com/path")
}

///|
test "resolve_reference RFC 3986 section 5.4 normal and abnormal examples" {
  let base = @url.parse("http://a/b/c/d;p?q")
  let cases : ReadOnlyArray[(String, String)] = [
    // RFC 3986 §5.4.1 Normal Examples
    ("g:h", "g:h"),
    ("g", "http://a/b/c/g"),
    ("./g", "http://a/b/c/g"),
    ("g/", "http://a/b/c/g/"),
    ("/g", "http://a/g"),
    ("//g", "http://g"),
    ("?y", "http://a/b/c/d;p?y"),
    ("g?y", "http://a/b/c/g?y"),
    ("#s", "http://a/b/c/d;p?q#s"),
    ("g#s", "http://a/b/c/g#s"),
    ("g?y#s", "http://a/b/c/g?y#s"),
    (";x", "http://a/b/c/;x"),
    ("g;x", "http://a/b/c/g;x"),
    ("g;x?y#s", "http://a/b/c/g;x?y#s"),
    ("", "http://a/b/c/d;p?q"),
    (".", "http://a/b/c/"),
    ("./", "http://a/b/c/"),
    ("..", "http://a/b/"),
    ("../", "http://a/b/"),
    ("../g", "http://a/b/g"),
    ("../..", "http://a/"),
    ("../../", "http://a/"),
    ("../../g", "http://a/g"),
    // RFC 3986 §5.4.2 Abnormal Examples
    ("../../../g", "http://a/g"),
    ("../../../../g", "http://a/g"),
    ("/./g", "http://a/g"),
    ("/../g", "http://a/g"),
    ("g.", "http://a/b/c/g."),
    (".g", "http://a/b/c/.g"),
    ("g..", "http://a/b/c/g.."),
    ("..g", "http://a/b/c/..g"),
    ("./../g", "http://a/b/g"),
    ("./g/.", "http://a/b/c/g/"),
    ("g/./h", "http://a/b/c/g/h"),
    ("g/../h", "http://a/b/c/h"),
    ("g;x=1/./y", "http://a/b/c/g;x=1/y"),
    ("g;x=1/../y", "http://a/b/c/y"),
    ("g?y/./x", "http://a/b/c/g?y/./x"),
    ("g?y/../x", "http://a/b/c/g?y/../x"),
    ("g#s/./x", "http://a/b/c/g#s/./x"),
    ("g#s/../x", "http://a/b/c/g#s/../x"),
    ("http:g", "http:g"),
  ]
  for pair in cases {
    let (rel_str, expected) = pair
    let resolved = base.resolve_reference(@url.parse(rel_str))
    assert_eq(resolved.to_string(), expected)
    assert_eq(@url.parse(resolved.to_string()), resolved)
  }
}

///|
test "resolve_reference additional edge cases" {
  let cases : ReadOnlyArray[(String, String, String)] = [
    ("http://foo.com", ".", "http://foo.com/"),
    ("http://foo.com", "bar", "http://foo.com/bar"),
    ("http://foo.com/bar", "http://foo.com//baz", "http://foo.com//baz"),
    (
      "http://foo.com/bar", "http://foo.com///baz/quux", "http://foo.com///baz/quux",
    ),
    (
      "https://a.test/p?old#prev", "//b.test/x?key=1#part", "https://b.test/x?key=1#part",
    ),
    (
      "https://a.test/p?old#prev", "/x?key=1#part", "https://a.test/x?key=1#part",
    ),
    ("https://foo.com/bar?a=b", "//bar.com/quux", "https://bar.com/quux"),
    (
      "http://foo.com/1/2%2f/3%2f4/5", "./a%2f../b/../c", "http://foo.com/1/2%2f/3%2f4/a%2f../c",
    ),
    ("https://a/b/c/d;p?q#s", "?", "https://a/b/c/d;p?"),
    // RFC 3986 §5.2.2: fragment is always taken from reference (not base).
    ("https://a/b/c#old", "", "https://a/b/c"),
    ("https://a/b/c#old", "#", "https://a/b/c#"),
    ("https://a/b/c#old", "#new", "https://a/b/c#new"),
    // Non-authority base URLs
    ("http:opaque?x=y#zzz", "?a=b#frag", "http:opaque?a=b#frag"),
    ("http:opaque?x=y#zzz", "https:/foo?a=b#frag", "https:/foo?a=b#frag"),
    // Percent-encoded dots are kept in wire form (not folded into literal '.')
    ("http://a/b/c", "%2E%2E/%2E%2E/etc", "http://a/b/%2E%2E/%2E%2E/etc"),
    // Invariant preservation when base has no authority or scheme
    ("foo:/a", ".//evil.com", "foo:/.//evil.com"),
    ("a/b", "../b:c", "/b:c"),
    ("a", "./b:c", "./b:c"),
    // Base paths containing dot segments merged with relative references
    ("http://a/b/./c", "d", "http://a/b/d"),
    ("http://a/b/../c", "d", "http://a/d"),
    ("http://a/b/./c", "../d", "http://a/d"),
    ("http://a/b/../c", ".", "http://a/"),
    ("http://a//c", "..", "http://a/"),
    ("./c", "d", "d"),
    ("../c", "d", "d"),
    ("a/../c", "d", "/d"),
  ]
  for item in cases {
    let (base_s, ref_s, expected) = item
    let resolved = @url.parse(base_s).resolve_reference(@url.parse(ref_s))
    assert_eq(resolved.to_string(), expected)
    assert_eq(@url.parse(resolved.to_string()), resolved)
  }
}

///|
test "encode_query and decode_query component edge cases" {
  let cases : ReadOnlyArray[(String, String)] = [
    ("", ""),
    ("abc", "abc"),
    ("one two", "one+two"),
    ("10%", "10%25"),
    (
      "Фотки собак", "%D0%A4%D0%BE%D1%82%D0%BA%D0%B8+%D1%81%D0%BE%D0%B1%D0%B0%D0%BA",
    ),
    ("中文🌙", "%E4%B8%AD%E6%96%87%F0%9F%8C%99"),
    (
      " ?&=#+%!<>#\"{}|\\^[]`☺\t:/@$'()*,;", "+%3F%26%3D%23%2B%25%21%3C%3E%23%22%7B%7D%7C%5C%5E%5B%5D%60%E2%98%BA%09%3A%2F%40%24%27%28%29%2A%2C%3B",
    ),
  ]
  for pair in cases {
    let (plain, encoded) = pair
    assert_eq(@url.encode_query([("k", plain)]), "k=" + encoded)
    assert_eq(@url.decode_query("k=" + encoded), [("k", plain)])
  }
  debug_inspect(
    @url.decode_query("k=1%41%4a%6F&m=a+b%20c"),
    content="[(\"k\", \"1AJo\"), (\"m\", \"a b c\")]",
  )
  // Valid UTF-8 boundary sequences in decode_query
  let utf8_valid : ReadOnlyArray[(String, String)] = [
    ("%00", "\u{0000}"),
    ("%7F", "\u{007F}"),
    ("%C2%80", "\u{0080}"),
    ("%DF%BF", "\u{07FF}"),
    ("%E0%A0%80", "\u{0800}"),
    ("%ED%9F%BF", "\u{D7FF}"),
    ("%EE%80%80", "\u{E000}"),
    ("%EF%BF%BF", "\u{FFFF}"),
    ("%F0%90%80%80", "\u{10000}"),
    ("%F4%8F%BF%BF", "\u{10FFFF}"),
  ]
  for pair in utf8_valid {
    let (encoded, expected) = pair
    assert_eq(@url.decode_query("k=" + encoded), [("k", expected)])
  }
  // Malformed escapes and invalid UTF-8 raise Malformed
  let bad : ReadOnlyArray[(String, String)] = [
    ("k=%", "net/url: invalid percent-encoding escape"),
    ("k=%a", "net/url: invalid percent-encoding escape"),
    ("k=%1", "net/url: invalid percent-encoding escape"),
    ("k=123%45%6", "net/url: invalid percent-encoding escape"),
    ("k=%zzzzz", "net/url: invalid percent-encoding escape"),
    ("k=%80", "net/url: invalid percent-encoding escape"),
    ("k=%BF", "net/url: invalid percent-encoding escape"),
    ("k=%FF", "net/url: invalid percent-encoding escape"),
    ("k=%C0%80", "net/url: invalid percent-encoding escape"),
    ("k=%C0%AF", "net/url: invalid percent-encoding escape"),
    ("k=%C1%BF", "net/url: invalid percent-encoding escape"),
    ("k=%C2", "net/url: invalid percent-encoding escape"),
    ("k=%C2a", "net/url: invalid percent-encoding escape"),
    ("k=%C2+", "net/url: invalid percent-encoding escape"),
    ("k=%C2%41", "net/url: invalid percent-encoding escape"),
    ("k=%C2%7F", "net/url: invalid percent-encoding escape"),
    ("k=%C2%C0", "net/url: invalid percent-encoding escape"),
    ("k=%E4%B8", "net/url: invalid percent-encoding escape"),
    ("k=%E0%80%AF", "net/url: invalid percent-encoding escape"),
    ("k=%E0%9F%BF", "net/url: invalid percent-encoding escape"),
    ("k=%ED%A0%80", "net/url: invalid percent-encoding escape"),
    ("k=%ED%BF%BF", "net/url: invalid percent-encoding escape"),
    ("k=%F0%9F%8C", "net/url: invalid percent-encoding escape"),
    ("k=%F0%80%80%AF", "net/url: invalid percent-encoding escape"),
    ("k=%F0%8F%BF%BF", "net/url: invalid percent-encoding escape"),
    ("k=%F4%90%80%80", "net/url: invalid percent-encoding escape"),
    ("k=%F5%80%80%80", "net/url: invalid percent-encoding escape"),
  ]
  for pair in bad {
    let (q, expected) = pair
    assert_malformed_msg(expected, () => ignore(@url.decode_query(q)))
  }
}

///|
test "encode_query and decode_query" {
  debug_inspect(@url.decode_query(""), content="[]")
  debug_inspect(@url.decode_query("&&"), content="[]")
  debug_inspect(
    @url.decode_query("a=1&b=2&a=banana&flag&=empty&k=v=w"),
    content=(
      #|[
      #|  ("a", "1"),
      #|  ("b", "2"),
      #|  ("a", "banana"),
      #|  ("flag", ""),
      #|  ("", "empty"),
      #|  ("k", "v=w"),
      #|]
    ),
  )
  debug_inspect(
    @url.decode_query("ascii=%3Ckey%3A+0x90%3E&a=%3B&a%3Bb=1"),
    content="[(\"ascii\", \"<key: 0x90>\"), (\"a\", \";\"), (\"a;b\", \"1\")]",
  )
  inspect(
    @url.encode_query([("q", "dogs"), ("q", "&"), ("q", "7"), ("oe", "utf8")]),
    content="q=dogs&q=%26&q=7&oe=utf8",
  )
  inspect(@url.encode_query([]), content="")

  debug_inspect(
    @url.decode_query("a+b=1&c%2Bd=2"),
    content="[(\"a b\", \"1\"), (\"c+d\", \"2\")]",
  )

  // Semicolon separator and bad escapes are rejected
  let bad_queries : ReadOnlyArray[(String, String)] = [
    ("a=1;b=2", "net/url: invalid semicolon separator in query"),
    ("a;b=1", "net/url: invalid semicolon separator in query"),
    (";", "net/url: invalid semicolon separator in query"),
    ("a=1;", "net/url: invalid semicolon separator in query"),
    ("a=1&;", "net/url: invalid semicolon separator in query"),
    (";a=1&b=2", "net/url: invalid semicolon separator in query"),
    ("%gh&%ij", "net/url: invalid percent-encoding escape"),
    ("k=%zz", "net/url: invalid percent-encoding escape"),
    ("k=%FF", "net/url: invalid percent-encoding escape"),
  ]
  for pair in bad_queries {
    let (q, expected) = pair
    assert_malformed_msg(expected, () => ignore(@url.decode_query(q)))
  }
}

///|
test "interop with encoding/percent" {
  let u = @url.parse(
    "https://alice%40org:p%3Ass@example.com/a%2Fb/hello%20world",
  )
  inspect(u.path, content="/a%2Fb/hello%20world")
  inspect(@percent.decode(u.path), content="/a/b/hello world")
  match u.userinfo {
    Some((user, Some(pass))) => {
      inspect(@percent.decode(user), content="alice@org")
      inspect(@percent.decode(pass), content="p:ss")
    }
    _ => fail("expected userinfo")
  }
}

///|
test "Eq, Hash, and Malformed Show" {
  let u1 = @url.parse("HTTP://example.com/a")
  let u2 = @url.parse("http://example.com/a")
  assert_eq(u1, u2)
  assert_eq(u1.hash(), u2.hash())
  assert_true(u1.equal(u2))

  let m : Map[@url.Url, Int32] = Map([])
  m[u1] = 42
  debug_inspect(m.get(u2), content="Some(42)")

  // Exercise Show::to_string on Malformed errors
  let bad_inputs : ReadOnlyArray[String] = [
    "http://a\nb", "://a", "http://u^@a", "http://a b", "http://[::1", "http://a:bad",
    "http://a/x y", "http://a/%zz", "http://a/?x y", "http://a/#x y",
  ]
  for s in bad_inputs {
    try {
      ignore(@url.parse(s))
      fail("expected error for " + s)
    } catch {
      err => assert_true(err.to_string().has_prefix("net/url: "))
    }
  }
  try {
    ignore(@url.Url(scheme=""))
    fail("expected InvalidScheme")
  } catch {
    err => {
      inspect(err, content="net/url: invalid scheme")
      debug_inspect(err, content="InvalidScheme")
    }
  }
  try {
    ignore(@url.Url(userinfo=("a", None)))
    fail("expected UserinfoWithoutHost")
  } catch {
    err => inspect(err, content="net/url: userinfo requires a host")
  }
  try {
    ignore(@url.decode_query("a=1;b=2"))
    fail("expected InvalidQuerySemicolon")
  } catch {
    err => inspect(err, content="net/url: invalid semicolon separator in query")
  }
  try {
    ignore(@url.parse("http://%FF/"))
    fail("expected InvalidUtf8")
  } catch {
    err =>
      inspect(err, content="net/url: invalid UTF-8 in percent-encoded sequence")
  }
}
