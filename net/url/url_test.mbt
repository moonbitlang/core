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
test "RFC 3986 section 5.4 normal and abnormal resolution vectors (all 42)" {
  let base = @url.Url::parse("http://a/b/c/d;p?q")
  let vectors : ReadOnlyArray[(String, String)] = [
    // Section 5.4.1 Normal Examples (23 vectors)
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
    // Section 5.4.2 Abnormal Examples (19 vectors)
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
  assert_eq(vectors.length(), 42)
  for entry in vectors {
    let (ref_str, expected) = entry
    let ref_url = @url.Url::parse(ref_str)
    let got = base.resolve(ref_url).to_string()
    assert_eq(got, expected)
  }
}

///|
test "additional resolution edge cases and authority boundary preservation" {
  let base = @url.Url::parse("http://a/b/c?q=1#old")
  // RFC 3986 §5.2.2: base fragment is never inherited; explicit empty '#' is kept.
  inspect(base.resolve(@url.Url::parse("")), content="http://a/b/c?q=1")
  inspect(base.resolve(@url.Url::parse("#")), content="http://a/b/c?q=1#")
  inspect(base.resolve(@url.Url::parse("#new")), content="http://a/b/c?q=1#new")
  // Trailing empty query overrides base query.
  inspect(base.resolve(@url.Url::parse("?")), content="http://a/b/c?")
  // Empty base path with authority gets leading '/'.
  let empty_path_base = @url.Url::parse("http://a")
  inspect(empty_path_base.resolve(@url.Url::parse("b")), content="http://a/b")
  inspect(empty_path_base.resolve(@url.Url::parse("./b")), content="http://a/b")
  inspect(
    empty_path_base.resolve(@url.Url::parse("../b")),
    content="http://a/b",
  )
  // Dot segments inside absolute and network-path refs.
  inspect(
    base.resolve(@url.Url::parse("http://x/y/../z")),
    content="http://x/z",
  )
  inspect(
    base.resolve(@url.Url::parse("//x/a/b/c/./../../g")),
    content="http://x/a/g",
  )
  inspect(base.resolve(@url.Url::parse("/./a/../b")), content="http://a/b")
  inspect(
    base.resolve(@url.Url::parse("/a/b/c/./../../g")),
    content="http://a/a/g",
  )
  // Encoded slash %2F stays a single segment during dot-segment removal.
  inspect(base.resolve(@url.Url::parse("/a%2Fb/../c")), content="http://a/c")
  inspect(
    @url.Url::parse("http://a/b%2Fc/d").resolve(@url.Url::parse("e")),
    content="http://a/b%2Fc/e",
  )
  // RFC 3986 §3.3 authority boundary preservation: dot-segment removal on a
  // no-authority URL producing "//name/path" MUST NOT serialize as an authority.
  let no_auth = @url.Url::parse("file:/a").resolve(
    @url.Url::parse("/.//name/path"),
  )
  inspect(no_auth.host(), content="")
  inspect(no_auth.path(), content="//name/path")
  inspect(no_auth.to_string(), content="file:/.//name/path")
  let reparsed_no_auth = @url.Url::parse(no_auth.to_string())
  inspect(reparsed_no_auth.scheme(), content="file")
  inspect(reparsed_no_auth.host(), content="")
  inspect(reparsed_no_auth.path(), content="/.//name/path")
  // Same protection for scheme-less base without authority.
  let rel_no_auth = @url.Url::parse("/a").resolve(
    @url.Url::parse("/.//name/path"),
  )
  inspect(rel_no_auth.to_string(), content="/.//name/path")
  inspect(@url.Url::parse(rel_no_auth.to_string()).host(), content="")
  // Rootless and scheme-without-authority bases.
  inspect(
    @url.Url::parse("mailto:user@example.com").resolve(
      @url.Url::parse("?subject=hi"),
    ),
    content="mailto:user@example.com?subject=hi",
  )
  inspect(
    @url.Url::parse("mailto:user@example.com").resolve(@url.Url::parse("#f")),
    content="mailto:user@example.com#f",
  )
  inspect(
    @url.Url::parse("file:/a/b/c").resolve(@url.Url::parse("d")),
    content="file:/a/b/d",
  )
  inspect(
    @url.Url::parse("file:///a/b/c").resolve(@url.Url::parse("d")),
    content="file:///a/b/d",
  )
}

///|
test "parse basic components and scheme normalization" {
  let u = @url.Url::parse(
    "HTTP+TLS-1.0://ExAmPlE.CoM:8080/Path/To/File?k=v#Sec",
  )
  inspect(u.scheme(), content="http+tls-1.0")
  inspect(u.host(), content="ExAmPlE.CoM:8080")
  inspect(u.hostname(), content="ExAmPlE.CoM")
  inspect(u.port(), content="8080")
  inspect(u.path(), content="/Path/To/File")
  inspect(u.raw_query(), content="k=v")
  inspect(u.fragment(), content="Sec")
  inspect(
    u.to_string(),
    content="http+tls-1.0://ExAmPlE.CoM:8080/Path/To/File?k=v#Sec",
  )
  // Empty port
  let empty_port = @url.Url::parse("http://example.com:/path")
  inspect(empty_port.host(), content="example.com:")
  inspect(empty_port.hostname(), content="example.com")
  inspect(empty_port.port(), content="")
  inspect(empty_port.to_string(), content="http://example.com:/path")
  // Trailing empty query and trailing empty fragment preserved per RFC 3986 §5.3
  inspect(
    @url.Url::parse("https://example.com?").to_string(),
    content="https://example.com?",
  )
  inspect(
    @url.Url::parse("https://example.com#").to_string(),
    content="https://example.com#",
  )
  inspect(
    @url.Url::parse("https://example.com?#").to_string(),
    content="https://example.com?#",
  )
  assert_not_eq(
    @url.Url::parse("https://example.com#"),
    @url.Url::parse("https://example.com"),
  )
  // Special forms
  inspect(@url.Url::parse("*").path(), content="*")
  inspect(@url.Url::parse("*").to_string(), content="*")
  inspect(@url.Url::parse("").to_string(), content="")
  inspect(
    @url.Url::parse("file:///etc/hosts").to_string(),
    content="file:///etc/hosts",
  )
  inspect(
    @url.Url::parse("file:/etc/hosts").to_string(),
    content="file:/etc/hosts",
  )
  inspect(
    @url.Url::parse("mailto:user@example.com?subject=hi").path(),
    content="user@example.com",
  )
  inspect(
    @url.Url::parse("mailto:user@example.com?subject=hi").to_string(),
    content="mailto:user@example.com?subject=hi",
  )
  inspect(
    @url.Url::parse("urn:isbn:0451450523").to_string(),
    content="urn:isbn:0451450523",
  )
  inspect(@url.Url::parse("./this:that").to_string(), content="./this:that")
}

///|
test "parse IPv6 hosts and RFC 6874 zone identifiers" {
  let u1 = @url.Url::parse("http://[::1]:8080/path")
  inspect(u1.host(), content="[::1]:8080")
  inspect(u1.hostname(), content="::1")
  inspect(u1.port(), content="8080")
  inspect(u1.to_string(), content="http://[::1]:8080/path")

  let u2 = @url.Url::parse("http://[::]/")
  inspect(u2.hostname(), content="::")
  inspect(u2.port(), content="")

  let u3 = @url.Url::parse("http://[fe80::1%25en0]:8080/path")
  inspect(u3.host(), content="[fe80::1%en0]:8080")
  inspect(u3.hostname(), content="fe80::1%en0")
  inspect(u3.port(), content="8080")
  inspect(u3.to_string(), content="http://[fe80::1%25en0]:8080/path")

  let u4 = @url.Url::parse("http://[fe80::1%25eth%200]/path")
  inspect(u4.host(), content="[fe80::1%eth 0]")
  inspect(u4.hostname(), content="fe80::1%eth 0")
  inspect(u4.to_string(), content="http://[fe80::1%25eth%200]/path")

  let u5 = @url.Url::parse("http://[::ffff:192.0.2.1]:80/path")
  inspect(u5.hostname(), content="::ffff:192.0.2.1")
  inspect(u5.port(), content="80")

  let u6 = @url.Url::parse("http://[::1]:/path")
  inspect(u6.host(), content="[::1]:")
  inspect(u6.hostname(), content="::1")
  inspect(u6.port(), content="")
  inspect(u6.to_string(), content="http://[::1]:/path")

  let u7 = @url.Url::parse("http://[1:2:3:4:5:6:7:8]/")
  inspect(u7.hostname(), content="1:2:3:4:5:6:7:8")

  let u8 = @url.Url::parse("http://[0:0:0:0:0:0:192.0.2.1]/")
  inspect(u8.hostname(), content="0:0:0:0:0:0:192.0.2.1")

  // Non-ASCII percent-encoded host (IDN UTF-8) and RFC 3986 §6.2.2.2 unreserved pct-encoded reg-name
  let u9 = @url.Url::parse("http://%E4%B8%AD.com/")
  inspect(u9.host(), content="中.com")
  inspect(u9.to_string(), content="http://%E4%B8%AD.com/")

  let u_pct_unres = @url.Url::parse("demo://%65xample.org/")
  inspect(u_pct_unres.host(), content="example.org")
  inspect(u_pct_unres.to_string(), content="demo://example.org/")

  // Escaped %25 inside zone round-trips cleanly
  let u10 = @url.Url::parse("http://[fe80::1%25en0%251]/")
  inspect(u10.hostname(), content="fe80::1%en0%1")
  inspect(u10.to_string(), content="http://[fe80::1%25en0%251]/")
}

///|
test "parse userinfo variants" {
  let u1 = @url.Url::parse("http://user:pass@example.com/path")
  inspect(u1.username(), content="user")
  debug_inspect(u1.password(), content="Some(\"pass\")")
  inspect(u1.to_string(), content="http://user:pass@example.com/path")

  let u2 = @url.Url::parse("http://user:@example.com/path")
  inspect(u2.username(), content="user")
  debug_inspect(u2.password(), content="Some(\"\")")
  inspect(u2.to_string(), content="http://user:@example.com/path")

  let u3 = @url.Url::parse("http://user@example.com/path")
  inspect(u3.username(), content="user")
  debug_inspect(u3.password(), content="None")
  inspect(u3.to_string(), content="http://user@example.com/path")

  let u4 = @url.Url::parse("http://@example.com/path")
  inspect(u4.username(), content="")
  debug_inspect(u4.password(), content="None")
  inspect(u4.to_string(), content="http://@example.com/path")

  let u5 = @url.Url::parse("http://:pass@example.com/path")
  inspect(u5.username(), content="")
  debug_inspect(u5.password(), content="Some(\"pass\")")
  inspect(u5.to_string(), content="http://:pass@example.com/path")

  let u6 = @url.Url::parse("http://u%3An:p%40ss@example.com/path")
  inspect(u6.username(), content="u:n")
  debug_inspect(u6.password(), content="Some(\"p@ss\")")
  inspect(u6.to_string(), content="http://u%3An:p%40ss@example.com/path")

  // Unescaped '@' in password (LastIndex behavior)
  let u7 = @url.Url::parse("http://username:p@ssword@google.com/path")
  inspect(u7.username(), content="username")
  debug_inspect(u7.password(), content="Some(\"p@ssword\")")
  inspect(u7.to_string(), content="http://username:p%40ssword@google.com/path")

  // Space in path/userinfo uses %20, '+' stays literal '+'
  let u8 = @url.Url::parse("http://a+b%20c@example.com/a+b%20c#x+y%20z")
  inspect(u8.username(), content="a+b c")
  inspect(u8.path(), content="/a+b c")
  inspect(u8.fragment(), content="x+y z")
  inspect(u8.to_string(), content="http://a+b%20c@example.com/a+b%20c#x+y%20z")

  // Reserved-character escapes in userinfo are preserved through parse, Eq, and to_string
  let u9 = @url.Url::parse("demo://al%3Bice:p%3Bss@h/")
  inspect(u9.username(), content="al;ice")
  debug_inspect(u9.password(), content="Some(\"p;ss\")")
  inspect(u9.to_string(), content="demo://al%3Bice:p%3Bss@h/")
  assert_not_eq(u9, @url.Url::parse("demo://al;ice:p;ss@h/"))
  let u10 = @url.Url::parse("demo://al%3Bice@h/")
  inspect(u10.to_string(), content="demo://al%3Bice@h/")
  assert_not_eq(u10, @url.Url::parse("demo://al;ice@h/"))

  // Literal ':' in password (RFC 3986 §3.2.1) stays distinct from '%3A'
  let u11 = @url.Url::parse("demo://u:p:q@h/")
  let u12 = @url.Url::parse("demo://u:p%3Aq@h/")
  debug_inspect(u11.password(), content="Some(\"p:q\")")
  debug_inspect(u12.password(), content="Some(\"p:q\")")
  inspect(u11.to_string(), content="demo://u:p:q@h/")
  inspect(u12.to_string(), content="demo://u:p%3Aq@h/")
  assert_not_eq(u11, u12)
  debug_inspect(u11, content="<Url: \"demo://u:xxxxx@h/\">")
  // Literal ':' alongside unescaped '@' in password preserves ':' and escapes '@'
  let u13 = @url.Url::parse("demo://u:p:q@r@h/")
  debug_inspect(u13.password(), content="Some(\"p:q@r\")")
  inspect(u13.to_string(), content="demo://u:p:q%40r@h/")
}

///|
test "parse preserves non-canonical encoded paths and fragments" {
  let u1 = @url.Url::parse("http://example.com/a%2Fb/c")
  inspect(u1.path(), content="/a/b/c")
  inspect(u1.to_string(), content="http://example.com/a%2Fb/c")
  assert_not_eq(u1, @url.Url::parse("http://example.com/a/b/c"))

  // Literal non-ASCII or space alongside %2F preserves %2F segment boundary!
  let u_mixed = @url.Url::parse("/a%2Fb/é")
  inspect(u_mixed.path(), content="/a/b/é")
  inspect(u_mixed.to_string(), content="/a%2Fb/%C3%A9")
  inspect(
    @url.Url::parse("http://a/x").resolve(u_mixed).to_string(),
    content="http://a/a%2Fb/%C3%A9",
  )

  // Encoded reserved character %2A stays %2A, while literal '*' stays '*'.
  let u_star_enc = @url.Url::parse("%2A")
  inspect(u_star_enc.path(), content="*")
  inspect(u_star_enc.to_string(), content="%2A")
  assert_not_eq(u_star_enc, @url.Url::parse("*"))

  // Unescaped spaces normalize to %20 and compare equal to %20 form.
  let u2 = @url.Url::parse("http://example.com/a b")
  inspect(u2.path(), content="/a b")
  inspect(u2.to_string(), content="http://example.com/a%20b")
  assert_eq(u2, @url.Url::parse("http://example.com/a%20b"))

  let u3 = @url.Url::parse("http://example.com/#a%2Fb")
  inspect(u3.fragment(), content="a/b")
  inspect(u3.to_string(), content="http://example.com/#a%2Fb")
}

///|
test "parse rejects malformed URLs" {
  let bad : ReadOnlyArray[String] = [
    "://missing-scheme", "a_b:c", "http://example.com/a\u{00}b", "http://example.com/a\u{1f}b",
    "http://example.com/a\u{7f}b", "http://example.com/#a\nb", "http://example.com/a%2",
    "http://example.com/a%ZZ", "http://example.com/%C0%AF", "http://example.com/#%ED%A0%80",
    "http://example.com:abc/", "http://example.com:80:90/", "https://example.com:80:90/",
    "//h:1:2", "postgres://h1:5432,h2:5432/db", "http://example.com]/", "http://a<b>c/",
    "http://a\"b/", "http://example.com%20/", "http://part%25name/", "http://bad host/",
    "http://[127.0.0.1]/", "http://[]/", "http://[::1/", "http://foo[::1]/", "http://[::1]extra/",
    "http://[::1]:abc/", "http://[::1]]/", "http://[:1]/", "http://[1:]/", "http://[:::]/",
    "http://[1::2::3]/", "http://[12345::1]/", "http://[1:2:3:4:5:6:7]/", "http://[1:2:3:4:5:6:7:8:9]/",
    "http://[1:2:3:4:5:6:7::8]/", "http://[::ffff:192.0.2.01]/", "http://[::ffff:256.0.2.1]/",
    "http://[0:0:0:0:0:0::192.0.2.1]/", "http://[fe80::1%25]/", "http://[fe80::1%en0]/",
    "http://[fe80::1%25中]/", "http://[fe80::1%25%E4%B8%AD]/", "http://[fe80::1%25en!0]/",
    "http://[fe80::1%25%21]/", "http://[fe80::1%25en0%0A]/", "http://[fe80::1%25en0]]/",
    "http://[v1.fe80::a+en1]/", "http://bad user@example.com/", "http://user%ZZ@example.com/",
  ]
  for s in bad {
    let ok = try {
      ignore(@url.Url::parse(s))
      true
    } catch {
      err => {
        assert_true(err.to_string().has_prefix("net/url: "))
        false
      }
    }
    assert_false(ok)
  }
}

///|
test "parse_query and Values operations and UTF-8 lexicographic sort" {
  let v = @url.parse_query(
    "&&a=1&b=hello+world%2Bmore&a=2&empty=&flag&=%E4%B8%AD%E6%96%87&eq=x=y&semi=1%3B2&&",
  )
  debug_inspect(v.get("a"), content="Some(\"1\")")
  debug_inspect(v.get_all("a"), content="<ArrayView: [\"1\", \"2\"]>")
  debug_inspect(v.get("b"), content="Some(\"hello world+more\")")
  debug_inspect(v.get("empty"), content="Some(\"\")")
  debug_inspect(v.get("flag"), content="Some(\"\")")
  debug_inspect(v.get(""), content="Some(\"中文\")")
  debug_inspect(v.get("eq"), content="Some(\"x=y\")")
  debug_inspect(v.get("semi"), content="Some(\"1;2\")")
  debug_inspect(v.get("missing"), content="None")
  debug_inspect(v.get_all("missing"), content="<ArrayView: []>")
  assert_true(v.has("flag"))
  assert_false(v.has("missing"))

  // UTF-8 lexicographic key order ("empty" before "eq", "aa" before "z").
  inspect(
    v.encode(),
    content="=%E4%B8%AD%E6%96%87&a=1&a=2&b=hello+world%2Bmore&empty=&eq=x%3Dy&flag=&semi=1%3B2",
  )
  inspect(@url.parse_query("z=2&aa=1").encode(), content="aa=1&z=2")

  // Non-BMP key (U+1F600) sorts AFTER BMP U+FF01 (UTF-8 bytewise order, not UTF-16).
  let non_bmp = @url.Values()
  non_bmp.set("😀", "1")
  non_bmp.set("\u{FF01}", "2")
  inspect(non_bmp.encode(), content="%EF%BC%81=2&%F0%9F%98%80=1")

  // Mutation and equality
  let v2 = @url.Values()
  inspect(v2.encode(), content="")
  v2.add("z", "1")
  v2.add("a", "first")
  v2.add("a", "second")
  v2.set("z", "replaced")
  inspect(v2.encode(), content="a=first&a=second&z=replaced")
  v2.remove("z")
  assert_false(v2.has("z"))
  inspect(v2.encode(), content="a=first&a=second")
  assert_eq(v2, @url.parse_query("a=first&a=second"))

  // Full ASCII escaping table check against Go 1.26.5 url.QueryEscape
  let all_ascii = @url.Values()
  all_ascii.set("k", " !\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~AZaz09")
  inspect(
    all_ascii.encode(),
    content="k=+%21%22%23%24%25%26%27%28%29%2A%2B%2C-.%2F%3A%3B%3C%3D%3E%3F%40%5B%5C%5D%5E_%60%7B%7C%7D~AZaz09",
  )

  // Url::query delegates cleanly
  let u = @url.Url::parse("https://example.com/s?x=1+2&y=a%2Bb")
  let q = u.query()
  debug_inspect(q.get("x"), content="Some(\"1 2\")")
  debug_inspect(q.get("y"), content="Some(\"a+b\")")
}

///|
test "parse_query rejects semicolons and malformed escapes" {
  let bad_queries : ReadOnlyArray[String] = [
    "a=1;b=2", "a=1&b=2;c=3", "a=%ZZ", "a=1&b=%2", "%2G=1", "a=%C0%AF", "a=%ED%A0%80",
  ]
  for q in bad_queries {
    let ok = try {
      ignore(@url.parse_query(q))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "Url constructor building, presence preservation, and validation" {
  let u = @url.Url(
    scheme="HTTPS",
    username="u:a@b",
    password="p:a@b",
    host="[fe80::1%en0]:8443",
    path="a b/c",
    raw_query="x=1+2",
    fragment="sec 1",
  )
  inspect(
    u.to_string(),
    content="https://u%3Aa%40b:p%3Aa%40b@[fe80::1%25en0]:8443/a%20b/c?x=1+2#sec%201",
  )
  assert_eq(@url.Url::parse(u.to_string()), u)

  // Empty component presence round-trips cleanly
  let file_url = @url.Url(scheme="file", host="", path="/etc/hosts")
  inspect(file_url.to_string(), content="file:///etc/hosts")
  assert_eq(@url.Url::parse("file:///etc/hosts"), file_url)

  let empty_user = @url.Url(host="h", username="")
  inspect(empty_user.to_string(), content="//@h")
  assert_eq(@url.Url::parse("//@h"), empty_user)

  let trailing_qf = @url.Url(
    scheme="https",
    host="h",
    raw_query="",
    fragment="",
  )
  inspect(trailing_qf.to_string(), content="https://h?#")
  assert_eq(@url.Url::parse("https://h?#"), trailing_qf)

  // Star query URL matches parsed representation
  assert_eq(@url.Url(path="*", raw_query="x"), @url.Url::parse("*?x"))

  // Relative path with colon in first segment normalizes to "./..." and round-trips
  let rel_colon = @url.Url(path="this:that")
  inspect(rel_colon.path(), content="./this:that")
  inspect(rel_colon.to_string(), content="./this:that")
  assert_eq(@url.Url::parse(rel_colon.to_string()), rel_colon)

  // Invalid inputs to Url::Url
  let bad_builds : ReadOnlyArray[() -> @url.Url raise @url.UrlError] = [
    () => Url(scheme=""),
    () => Url(scheme="1http"),
    () => Url(scheme="ht_tp"),
    () => Url(scheme="http", host="a:80:90"),
    () => Url(host="a:80:90"),
    () => Url(host="bad host"),
    () => Url(host="part%name"),
    () => Url(host="[127.0.0.1]"),
    () => Url(host="[fe80::1%]"),
    () => Url(host="[fe80::1%中]"),
    () => Url(host="[fe80::1%en!0]"),
    () => Url(path="//no-authority"),
    () => Url(raw_query="a=1#bad"),
    () => Url(raw_query="a=\n"),
  ]
  for f in bad_builds {
    let ok = try {
      ignore(f())
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "non-zero StringView offsets" {
  let padded_url = "<<<https://user:pw@[::1]:8080/a%20b/c?k=1+2&m=a%2Bb#frag>>>"
  let url_view = padded_url[3:padded_url.length() - 3]
  let u = @url.Url::parse(url_view)
  inspect(
    u.to_string(),
    content="https://user:pw@[::1]:8080/a%20b/c?k=1+2&m=a%2Bb#frag",
  )
  inspect(u.hostname(), content="::1")
  inspect(u.port(), content="8080")
  inspect(u.path(), content="/a b/c")

  let padded_q = "###k=hello+world%2B1&x=%E4%B8%AD+a%2Bb###"
  let q_view = padded_q[3:padded_q.length() - 3]
  let vals = @url.parse_query(q_view)
  debug_inspect(vals.get("k"), content="Some(\"hello world+1\")")
  debug_inspect(vals.get("x"), content="Some(\"中 a+b\")")
}

///|
test "promoted equal and Debug output with password redaction" {
  let u1 = @url.Url::parse("https://example.com/a")
  let u2 = @url.Url(scheme="HTTPS", host="example.com", path="/a")
  assert_true(u1.equal(u2))
  let with_pw = @url.Url::parse("https://alice:secret@example.com/a")
  debug_inspect(with_pw, content="<Url: \"https://alice:xxxxx@example.com/a\">")
  let v1 = @url.parse_query("a=1&b=2")
  let v2 = @url.Values()
  v2.set("b", "2")
  v2.set("a", "1")
  assert_true(v1.equal(v2))
  try {
    ignore(@url.Url::parse("://bad"))
    fail("expected UrlError")
  } catch {
    err => inspect(err.to_string(), content="net/url: missing protocol scheme")
  }
}
