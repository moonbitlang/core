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
fn make_map(pairs : ArrayView[(String, String)]) -> Map[String, String] {
  Map(pairs)
}

///|
test "parse_media_type Go stdlib corpus" {
  // Complete parseMediaTypeTests corpus from Go 1.26.5 mime/mediatype_test.go.
  let name_foo = make_map([("name", "foo")])
  let cases : ReadOnlyArray[(String, String, Map[String, String])] = [
    ("form-data; name=\"foo\"", "form-data", name_foo),
    (" form-data ; name=foo", "form-data", name_foo),
    ("FORM-DATA;name=\"foo\"", "form-data", name_foo),
    (" FORM-DATA ; name=\"foo\"", "form-data", name_foo),
    (
      "form-data; key=value;  blah=\"value\";name=\"foo\" ",
      "form-data",
      make_map([("key", "value"), ("blah", "value"), ("name", "foo")]),
    ),
    ("foo; key=val1; key=the-key-appears-again-which-is-bogus", "", Map([])),
    // From RFC 2231:
    (
      "application/x-stuff; title*=us-ascii'en-us'This%20is%20%2A%2A%2Afun%2A%2A%2A",
      "application/x-stuff",
      make_map([("title", "This is ***fun***")]),
    ),
    (
      "message/external-body; access-type=URL; URL*0=\"ftp://\";URL*1=\"cs.utk.edu/pub/moore/bulk-mailer/bulk-mailer.tar\"",
      "message/external-body",
      make_map([
        ("access-type", "URL"),
        ("url", "ftp://cs.utk.edu/pub/moore/bulk-mailer/bulk-mailer.tar"),
      ]),
    ),
    (
      "application/x-stuff; title*0*=us-ascii'en'This%20is%20even%20more%20; title*1*=%2A%2A%2Afun%2A%2A%2A%20; title*2=\"isn't it!\"",
      "application/x-stuff",
      make_map([("title", "This is even more ***fun*** isn't it!")]),
    ),
    // Tests from http://greenbytes.de/tech/tc2231/
    ("attachment", "attachment", Map([])),
    ("ATTACHMENT", "attachment", Map([])),
    (
      "attachment; filename=\"foo.html\"",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    (
      "attachment; filename=\"0000000000111111111122222\"",
      "attachment",
      make_map([("filename", "0000000000111111111122222")]),
    ),
    (
      "attachment; filename=\"00000000001111111111222222222233333\"",
      "attachment",
      make_map([("filename", "00000000001111111111222222222233333")]),
    ),
    (
      "attachment; filename=\"f\\oo.html\"",
      "attachment",
      make_map([("filename", "f\\oo.html")]),
    ),
    (
      "attachment; filename=\"\\\"quoting\\\" tested.html\"",
      "attachment",
      make_map([("filename", "\"quoting\" tested.html")]),
    ),
    (
      "attachment; filename=\"Here's a semicolon;.html\"",
      "attachment",
      make_map([("filename", "Here's a semicolon;.html")]),
    ),
    (
      "attachment; foo=\"bar\"; filename=\"foo.html\"",
      "attachment",
      make_map([("foo", "bar"), ("filename", "foo.html")]),
    ),
    (
      "attachment; foo=\"\\\"\\\\\";filename=\"foo.html\"",
      "attachment",
      make_map([("foo", "\"\\"), ("filename", "foo.html")]),
    ),
    (
      "attachment; FILENAME=\"foo.html\"",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    (
      "attachment; filename=foo.html",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    (
      "attachment; filename=foo.html ;",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    (
      "attachment; filename='foo.html'",
      "attachment",
      make_map([("filename", "'foo.html'")]),
    ),
    (
      "attachment; filename=\"foo-ä.html\"",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename=\"foo-Ã¤.html\"",
      "attachment",
      make_map([("filename", "foo-Ã¤.html")]),
    ),
    (
      "attachment; filename=\"foo-%41.html\"",
      "attachment",
      make_map([("filename", "foo-%41.html")]),
    ),
    (
      "attachment; filename=\"50%.html\"",
      "attachment",
      make_map([("filename", "50%.html")]),
    ),
    (
      "attachment; filename=\"foo-%\\41.html\"",
      "attachment",
      make_map([("filename", "foo-%\\41.html")]),
    ),
    (
      "attachment; name=\"foo-%41.html\"",
      "attachment",
      make_map([("name", "foo-%41.html")]),
    ),
    (
      "attachment; name=\"ä-%41.html\"",
      "attachment",
      make_map([("name", "ä-%41.html")]),
    ),
    (
      "attachment; filename=\"foo-%c3%a4-%e2%82%ac.html\"",
      "attachment",
      make_map([("filename", "foo-%c3%a4-%e2%82%ac.html")]),
    ),
    (
      "attachment; filename =\"foo.html\"",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    // Invalid cases (expected "" triggers error check)
    ("filename=foo.html", "", Map([])),
    ("x=y; filename=foo.html", "", Map([])),
    ("\"foo; filename=bar;baz\"; filename=qux", "", Map([])),
    ("filename=foo.html, filename=bar.html", "", Map([])),
    ("; filename=foo.html", "", Map([])),
    (": inline; attachment; filename=foo.html", "", Map([])),
    ("inline; attachment; filename=foo.html", "", Map([])),
    ("attachment; inline; filename=foo.html", "", Map([])),
    ("attachment; filename=\"foo.html\".txt", "", Map([])),
    ("attachment; filename=\"bar", "", Map([])),
    ("attachment; filename=foo\"bar;baz\"qux", "", Map([])),
    (
      "attachment; filename=foo.html, attachment; filename=bar.html",
      "",
      Map([]),
    ),
    ("attachment; foo=foo filename=bar", "", Map([])),
    ("attachment; filename=bar foo=foo", "", Map([])),
    ("attachment filename=bar", "", Map([])),
    ("filename=foo.html; attachment", "", Map([])),
    (
      "attachment; xfilename=foo.html",
      "attachment",
      make_map([("xfilename", "foo.html")]),
    ),
    (
      "attachment; creation-date=\"Wed, 12 Feb 1997 16:29:51 -0500\"",
      "attachment",
      make_map([("creation-date", "Wed, 12 Feb 1997 16:29:51 -0500")]),
    ),
    (
      "attachment; modification-date=\"Wed, 12 Feb 1997 16:29:51 -0500\"",
      "attachment",
      make_map([("modification-date", "Wed, 12 Feb 1997 16:29:51 -0500")]),
    ),
    ("foobar", "foobar", Map([])),
    (
      "attachment; example=\"filename=example.txt\"",
      "attachment",
      make_map([("example", "filename=example.txt")]),
    ),
    (
      "attachment; filename*=UTF-8''foo-%c3%a4-%e2%82%ac.html",
      "attachment",
      make_map([("filename", "foo-ä-€.html")]),
    ),
    ("attachment; filename*=''foo-%c3%a4-%e2%82%ac.html", "attachment", Map([])),
    (
      "attachment; filename*=UTF-8''foo-a%cc%88.html",
      "attachment",
      make_map([("filename", "foo-a\u{0308}.html")]),
    ),
    (
      "attachment; filename*= UTF-8''foo-%c3%a4.html",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename* =UTF-8''foo-%c3%a4.html",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename*=\"UTF-8''foo-%c3%a4.html\"",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    ("attachment; filename*=\"foo%20bar.html\"", "attachment", Map([])),
    ("attachment; filename*=UTF-8'foo-%c3%a4.html", "attachment", Map([])),
    ("attachment; filename*=UTF-8''foo%", "attachment", Map([])),
    ("attachment; filename*=UTF-8''f%oo.html", "attachment", Map([])),
    (
      "attachment; filename*=UTF-8''A-%2541.html",
      "attachment",
      make_map([("filename", "A-%41.html")]),
    ),
    (
      "attachment; filename*0=\"foo.\"; filename*1=\"html\"",
      "attachment",
      make_map([("filename", "foo.html")]),
    ),
    (
      "attachment; filename*0*=UTF-8''foo-%c3%a4; filename*1=\".html\"",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename*0=\"foo\"; filename*01=\"bar\"",
      "attachment",
      make_map([("filename", "foo")]),
    ),
    (
      "attachment; filename*0=\"foo\"; filename*2=\"bar\"",
      "attachment",
      make_map([("filename", "foo")]),
    ),
    (
      "attachment; filename*1=\"foo.\"; filename*2=\"html\"",
      "attachment",
      Map([]),
    ),
    (
      "attachment; filename*1=\"bar\"; filename*0=\"foo\"",
      "attachment",
      make_map([("filename", "foobar")]),
    ),
    (
      "attachment; filename=\"foo-ae.html\"; filename*=UTF-8''foo-%c3%a4.html",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename*=UTF-8''foo-%c3%a4.html; filename=\"foo-ae.html\"",
      "attachment",
      make_map([("filename", "foo-ä.html")]),
    ),
    (
      "attachment; filename*0*=ISO-8859-15''euro-sign%3d%a4; filename*=ISO-8859-1''currency-sign%3d%a4",
      "attachment",
      Map([]),
    ),
    (
      "attachment; foobar=x; filename=\"foo.html\"",
      "attachment",
      make_map([("foobar", "x"), ("filename", "foo.html")]),
    ),
    // Direct UTF-8 in quoted strings
    (
      "form-data; firstname=\"Брэд\"; lastname=\"Фицпатрик\"",
      "form-data",
      make_map([("firstname", "Брэд"), ("lastname", "Фицпатрик")]),
    ),
    // Empty quoted value
    ("foo; bar=\"\"", "foo", make_map([("bar", "")])),
    // MSIE intranet mode backslashes
    (
      "form-data; name=\"file\"; filename=\"C:\\dev\\go\\robots.txt\"",
      "form-data",
      make_map([("name", "file"), ("filename", "C:\\dev\\go\\robots.txt")]),
    ),
    (
      "form-data; name=\"file\"; filename=\"C:\\新建文件夹\\中文第二次测试.mp4\"",
      "form-data",
      make_map([
        ("name", "file"),
        ("filename", "C:\\新建文件夹\\中文第二次测试.mp4"),
      ]),
    ),
    // Go issue #46323: trailing semicolon with newlines
    (
      "message/external-body; access-type=URL;\n\t\tURL*0=\"ftp://\";\n\t\tURL*1=\"cs.utk.edu/pub/moore/bulk-mailer/bulk-mailer.tar\";",
      "message/external-body",
      make_map([
        ("access-type", "URL"),
        ("url", "ftp://cs.utk.edu/pub/moore/bulk-mailer/bulk-mailer.tar"),
      ]),
    ),
    // Go issue #48866: equal duplicate params allowed
    (
      "text; charset=utf-8; charset=utf-8; format=fixed",
      "text",
      make_map([("charset", "utf-8"), ("format", "fixed")]),
    ),
    (
      "text; charset=utf-8; format=flowed; charset=utf-8",
      "text",
      make_map([("charset", "utf-8"), ("format", "flowed")]),
    ),
    // Go issue #76236: '{' and '}' are token chars
    (
      "attachment; filename={file}.png",
      "attachment",
      make_map([("filename", "{file}.png")]),
    ),
  ]
  for tc in cases {
    let (input, want_mt, want_params) = tc
    if want_mt == "" {
      let failed = try {
        let _ = @mime.parse_media_type(input)
        false
      } catch {
        _ => true
      }
      assert_true(failed)
    } else {
      let (mt, params) = @mime.parse_media_type(input)
      assert_eq(mt, want_mt)
      assert_eq(params, want_params)
    }
  }
}

///|
test "parse_media_type bogus error messages match Go" {
  let cases : ReadOnlyArray[(String, String)] = [
    ("", "mime: no media type"),
    ("   ", "mime: no media type"),
    ("bogus ;=========", "mime: invalid media parameter"),
    (
      "application/pdf; x-mac-type=\"3F3F3F3F\"; x-mac-creator=\"3F3F3F3F\" name=\"a.pdf\";",
      "mime: invalid media parameter",
    ),
    ("bogus/<script>alert</script>", "mime: expected token after slash"),
    (
      "bogus/bogus<script>alert</script>", "mime: unexpected content after media subtype",
    ),
    ("\"attachment\"", "mime: no media type"),
    ("attachment; filename=foo,bar.html", "mime: invalid media parameter"),
    ("attachment; ;filename=foo", "mime: invalid media parameter"),
    ("attachment; filename=foo bar.html", "mime: invalid media parameter"),
    (
      "attachment; filename=\"foo.html\"; filename=\"bar.html\"", "mime: duplicate parameter name",
    ),
    ("attachment; filename=foo[1](2).html", "mime: invalid media parameter"),
    ("attachment; filename=foo-ä.html", "mime: invalid media parameter"),
    ("attachment; filename=foo-Ã¤.html", "mime: invalid media parameter"),
    (
      "attachment; filename *=UTF-8''foo-%c3%a4.html", "mime: invalid media parameter",
    ),
    ("text / plain", "mime: expected slash after first token"),
    ("text/", "mime: expected token after slash"),
    ("/plain", "mime: no media type"),
    ("text/plain/extra", "mime: unexpected content after media subtype"),
    ("text/plain; a=\"line1\nline2\"", "mime: invalid media parameter"),
    ("text/plain; a=\"line1\rline2\"", "mime: invalid media parameter"),
    ("text/plain; a=\"\\\n\"", "mime: invalid media parameter"),
    ("text/plain; a=", "mime: invalid media parameter"),
    ("text/plain; ;", "mime: invalid media parameter"),
    (
      "attachment; filename*0=\"a\"; filename*0=\"b\"", "mime: duplicate parameter name",
    ),
    (
      "attachment; filename*=UTF-8''a; filename*=UTF-8''b", "mime: duplicate parameter name",
    ),
  ]
  for tc in cases {
    let (input, want_err) = tc
    let got_err = try {
      let _ = @mime.parse_media_type(input)
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(got_err, want_err)
  }
}

///|
test "parse_media_type RFC 2231 edge cases" {
  // Multi-byte UTF-8 character split across continuation pieces.
  let (mt1, p1) = @mime.parse_media_type(
    "attachment; filename*0*=UTF-8''%E4; filename*1*=%B8%AD",
  )
  inspect(mt1, content="attachment")
  debug_inspect(p1.get("filename"), content="Some(\"中\")")

  // 4-byte emoji split across continuation pieces.
  let (mt2, p2) = @mime.parse_media_type(
    "attachment; filename*0*=utf-8'en'%F0%9F; filename*1*=%98%80.png",
  )
  inspect(mt2, content="attachment")
  debug_inspect(p2.get("filename"), content="Some(\"😀.png\")")

  // Bad percent escape in *1* skips that piece, matching Go (including
  // transactional rollback when valid bytes precede the malformed escape).
  let (_, p3) = @mime.parse_media_type(
    "attachment; filename*0*=UTF-8''ok; filename*1*=%ZZ",
  )
  debug_inspect(p3.get("filename"), content="Some(\"ok\")")
  let (_, p3b) = @mime.parse_media_type(
    "attachment; filename*0*=UTF-8''ok; filename*1*=prefix%20%ZZ",
  )
  debug_inspect(p3b.get("filename"), content="Some(\"ok\")")
  let (_, p3c) = @mime.parse_media_type(
    "attachment; filename*0*=UTF-8''ok; filename*1*=prefix%20%2",
  )
  debug_inspect(p3c.get("filename"), content="Some(\"ok\")")
  let (_, p3d) = @mime.parse_media_type(
    "attachment; filename*0*=UTF-8''prefix%20%ZZ; filename*1=tail",
  )
  debug_inspect(p3d.get("filename"), content="Some(\"tail\")")

  // Unsupported charset in *0* yields empty string, matching Go.
  let (_, p4) = @mime.parse_media_type(
    "attachment; filename*0*=ISO-8859-15''euro",
  )
  debug_inspect(p4.get("filename"), content="Some(\"\")")

  // Single-part with no '%' hits fast path.
  let (_, p5) = @mime.parse_media_type(
    "attachment; filename*=utf-8'en'plain.txt",
  )
  debug_inspect(p5.get("filename"), content="Some(\"plain.txt\")")

  // Literal non-ASCII mixed with percent escapes in quoted RFC 2231 value.
  let (_, p6) = @mime.parse_media_type(
    "attachment; filename*=\"UTF-8''foo-ä-%20.html\"",
  )
  debug_inspect(p6.get("filename"), content="Some(\"foo-ä- .html\")")

  // Invalid UTF-8 bytes in RFC 2231 decode lossily to U+FFFD.
  let (_, p7) = @mime.parse_media_type("attachment; filename*=UTF-8''%FF")
  debug_inspect(p7.get("filename"), content="Some(\"\u{FFFD}\")")

  // Empty base name before '*'.
  let (_, p8) = @mime.parse_media_type("text/plain; *=utf-8''abc")
  debug_inspect(p8.get(""), content="Some(\"abc\")")

  // Fallback param preserved when single-part '*' has invalid charset.
  let (_, p9) = @mime.parse_media_type(
    "attachment; filename=\"fallback.txt\"; filename*=ISO-8859-1''bad",
  )
  debug_inspect(p9.get("filename"), content="Some(\"fallback.txt\")")

  // Equal duplicate continuation pieces are allowed.
  let (_, p10) = @mime.parse_media_type(
    "attachment; filename*0=\"a\"; filename*0=\"a\"; filename*1=\"b\"",
  )
  debug_inspect(p10.get("filename"), content="Some(\"ab\")")

  // Unsupported same-length charset (UTF-7) is ignored.
  let (_, p11) = @mime.parse_media_type("attachment; filename*=UTF-7''abc")
  debug_inspect(p11.get("filename"), content="None")

  // Plain continuation with non-ASCII BMP and astral characters.
  let (_, p12) = @mime.parse_media_type(
    "attachment; filename*0=\"中文\"; filename*1=\"😀\"",
  )
  debug_inspect(p12.get("filename"), content="Some(\"中文😀\")")

  // Quoted RFC 2231 charset with U+0130 (İ) lowercases to us-ascii, matching Go.
  let (_, p13) = @mime.parse_media_type(
    "attachment; x*=\"US-ASC\u{0130}\u{0130}''ok\"",
  )
  debug_inspect(p13.get("x"), content="Some(\"ok\")")
}

///|
test "parse_media_type quoted escapes and whitespace" {
  // Backslash before tspecials unescapes; before space/letter stays literal.
  let (_, p1) = @mime.parse_media_type(
    "text/plain; a=\"\\;\\(\\)\\<\\>\\@\\,\\:\\\\\\\"\\/\\[\\]\\?\\=\"; b=\"\\ \\a\"",
  )
  debug_inspect(p1.get("a"), content="Some(\";()<>@,:\\\\\\\"/[]?=\")")
  debug_inspect(p1.get("b"), content="Some(\"\\\\ \\\\a\")")

  // Tab inside quoted-string is preserved.
  let (_, p2) = @mime.parse_media_type("text/plain; a=\"hello\tworld\"")
  debug_inspect(p2.get("a"), content="Some(\"hello\\tworld\")")

  // Unicode whitespace (NBSP U+00A0, IDEOGRAPHIC SPACE U+3000) trimmed.
  let (mt3, p3) = @mime.parse_media_type(
    "\u{00A0}Text/Plain\u{3000};\u{00A0}Charset\u{00A0}=\u{00A0}utf-8\u{3000};\u{00A0}",
  )
  inspect(mt3, content="text/plain")
  debug_inspect(p3.get("charset"), content="Some(\"utf-8\")")

  // All 25 Unicode White_Space code points are trimmed; near-miss non-spaces are not.
  let spaces : ReadOnlyArray[Char] = [
    '\t', '\n', '\u{000B}', '\u{000C}', '\r', ' ', '\u{0085}', '\u{00A0}', '\u{1680}',
    '\u{2000}', '\u{2001}', '\u{2002}', '\u{2003}', '\u{2004}', '\u{2005}', '\u{2006}',
    '\u{2007}', '\u{2008}', '\u{2009}', '\u{200A}', '\u{2028}', '\u{2029}', '\u{202F}',
    '\u{205F}', '\u{3000}',
  ]
  for sp in spaces {
    let s = sp.to_string()
    let (mt, ps) = @mime.parse_media_type(
      "\{s}Text/Plain\{s};\{s}a\{s}=\{s}b\{s};\{s}",
    )
    assert_eq(mt, "text/plain")
    assert_eq(ps.get("a"), Some("b"))
  }
  for non_sp in ['\u{180E}', '\u{200B}', '\u{FEFF}'] {
    let ns = non_sp.to_string()
    let err = try {
      let _ = @mime.parse_media_type("\{ns}text/plain")
      "ok"
    } catch {
      e => e.to_string()
    }
    assert_eq(err, "mime: no media type")
  }

  // Non-ASCII character above U+3000 is not whitespace or token char.
  let cjk_err = try {
    let _ = @mime.parse_media_type("中文/plain")
    "ok"
  } catch {
    err => err.to_string()
  }
  inspect(cjk_err, content="mime: no media type")

  // Go 1.26.5 ParseMediaType lowercases the base before validating tokens:
  // U+212A (Kelvin sign) -> 'k' and U+0130 (İ) -> 'i'.
  let (kelvin_mt, _) = @mime.parse_media_type("\u{212A}/plain")
  inspect(kelvin_mt, content="k/plain")
  let (dotted_i_mt, _) = @mime.parse_media_type("text/pla\u{0130}n")
  inspect(dotted_i_mt, content="text/plain")
}

///|
test "format_media_type Go stdlib corpus and round-trip" {
  // Complete formatTests corpus from Go 1.26.5 mime/mediatype_test.go.
  let cases : ReadOnlyArray[(String, Map[String, String], String)] = [
    ("noslash", make_map([("X", "Y")]), "noslash; x=Y"),
    ("foo bar/baz", Map([]), ""),
    ("foo/bar baz", Map([]), ""),
    (
      "attachment",
      make_map([("filename", "ĄĄŽŽČČŠŠ")]),
      "attachment; filename*=utf-8''%C4%84%C4%84%C5%BD%C5%BD%C4%8C%C4%8C%C5%A0%C5%A0",
    ),
    (
      "attachment",
      make_map([("filename", "ÁÁÊÊÇÇÎÎ")]),
      "attachment; filename*=utf-8''%C3%81%C3%81%C3%8A%C3%8A%C3%87%C3%87%C3%8E%C3%8E",
    ),
    (
      "attachment",
      make_map([("filename", "数据统计.png")]),
      "attachment; filename*=utf-8''%E6%95%B0%E6%8D%AE%E7%BB%9F%E8%AE%A1.png",
    ),
    ("foo/BAR", Map([]), "foo/bar"),
    ("foo/BAR", make_map([("X", "Y")]), "foo/bar; x=Y"),
    (
      "foo/BAR",
      make_map([("space", "With space")]),
      "foo/bar; space=\"With space\"",
    ),
    (
      "foo/BAR",
      make_map([("quote", "With \"quote")]),
      "foo/bar; quote=\"With \\\"quote\"",
    ),
    (
      "foo/BAR",
      make_map([("bslash", "With \\backslash")]),
      "foo/bar; bslash=\"With \\\\backslash\"",
    ),
    (
      "foo/BAR",
      make_map([("both", "With \\backslash and \"quote")]),
      "foo/bar; both=\"With \\\\backslash and \\\"quote\"",
    ),
    ("foo/BAR", make_map([("", "empty attribute")]), ""),
    ("foo/BAR", make_map([("bad attribute", "baz")]), ""),
    (
      "foo/BAR",
      make_map([("nonascii", "not an ascii character: ä")]),
      "foo/bar; nonascii*=utf-8''not%20an%20ascii%20character%3A%20%C3%A4",
    ),
    (
      "foo/BAR",
      make_map([("ctl", "newline: \n nil: \u{0000}")]),
      "foo/bar; ctl*=utf-8''newline%3A%20%0A%20nil%3A%20%00",
    ),
    (
      "foo/bar",
      make_map([("a", "av"), ("b", "bv"), ("c", "cv")]),
      "foo/bar; a=av; b=bv; c=cv",
    ),
    ("foo/bar", make_map([("0", "'"), ("9", "'")]), "foo/bar; 0='; 9='"),
    ("foo", make_map([("bar", "")]), "foo; bar=\"\""),
  ]
  for tc in cases {
    let (typ, params, want) = tc
    if want == "" {
      let failed = try {
        let _ = @mime.format_media_type(typ, params~)
        false
      } catch {
        _ => true
      }
      assert_true(failed)
    } else {
      let got = @mime.format_media_type(typ, params~)
      assert_eq(got, want)
      // Verify round-trip with parse_media_type.
      let (parsed_typ, parsed_params) = @mime.parse_media_type(got)
      assert_eq(parsed_typ, typ.to_lower())
      for k, v in params {
        assert_eq(parsed_params.get(k.to_lower()), Some(v))
      }
    }
  }
}

///|
test "format_media_type edge cases and errors" {
  // Omitting optional params formats just the lowercased media type.
  inspect(@mime.format_media_type("TEXT/PLAIN"), content="text/plain")
  inspect(@mime.format_media_type("Attachment"), content="attachment")

  // Tab stays quoted-string (not RFC 2231), matching Go.
  debug_inspect(
    @mime.format_media_type("text/plain", params={ "a": "hello\tworld" }),
    content="\"text/plain; a=\\\"hello\\tworld\\\"\"",
  )

  // Tab combined with a character needing encoding becomes %09.
  inspect(
    @mime.format_media_type("text/plain", params={ "a": "a\t😀" }),
    content="text/plain; a*=utf-8''a%09%F0%9F%98%80",
  )

  // DEL (0x7F) triggers RFC 2231 encoding.
  inspect(
    @mime.format_media_type("text/plain", params={ "a": "x\u{007F}y" }),
    content="text/plain; a*=utf-8''x%7Fy",
  )

  // Emoji (surrogate pair in UTF-16) encodes to 4-byte UTF-8 and round-trips.
  let emoji_fmt = @mime.format_media_type("attachment", params={
    "filename": "hi-😀-*'%!.txt",
  })
  inspect(
    emoji_fmt,
    content="attachment; filename*=utf-8''hi-%F0%9F%98%80-%2A%27%25!.txt",
  )
  let (emt, ep) = @mime.parse_media_type(emoji_fmt)
  inspect(emt, content="attachment")
  debug_inspect(ep.get("filename"), content="Some(\"hi-😀-*'%!.txt\")")

  // Lexicographic (not shortlex) sorting of multiple parameters regardless of
  // key length or insertion order.
  inspect(
    @mime.format_media_type("TEXT/HTML", params={
      "z": "1",
      "aa": "2",
      "boundary": "b",
      "name": "n",
    }),
    content="text/html; aa=2; boundary=b; name=n; z=1",
  )

  // Duplicate case-differing keys follow Go's sort-and-lowercase behavior.
  inspect(
    @mime.format_media_type("text/plain", params={ "x": "2", "X": "1" }),
    content="text/plain; x=1; x=2",
  )

  // Error cases for format_media_type (including U+212A / U+0130 since
  // Go's FormatMediaType validates tokens before lowercasing).
  let bad_types : ReadOnlyArray[String] = [
    "", "text/", "/plain", "a/b/c", "text /plain", "text/plain;", "ä/plain", "\u{212A}/plain",
    "text/pla\u{0130}n",
  ]
  for bt in bad_types {
    let msg = try {
      let _ = @mime.format_media_type(bt)
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(msg, "mime: invalid media type")
  }

  let bad_keys : ReadOnlyArray[String] = [
    "", "bad key", "a/b", "a=b", "a;b", "näme",
  ]
  for bk in bad_keys {
    let msg = try {
      let _ = @mime.format_media_type("text/plain", params=Map([(bk, "v")]))
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(msg, "mime: invalid parameter name")
  }
}

///|
test "non-zero StringView offsets" {
  let padded = ">>>TEXT/PLAIN; Charset=\"utf-8\"; Name=\"a\\\"b\"<<<"
  let slice = padded.exact_view(start=3, end=padded.length() - 3)
  let (mt, params) = @mime.parse_media_type(slice)
  inspect(mt, content="text/plain")
  debug_inspect(params.get("charset"), content="Some(\"utf-8\")")
  debug_inspect(params.get("name"), content="Some(\"a\\\"b\")")

  // Non-zero offset with leading/trailing whitespace on base, RFC 2231 %XX,
  // and trailing semicolon.
  let padded2 = ">>>  TEXT/PLAIN  ; x*=UTF-8''a%20b ; <<<"
  let slice2 = padded2.exact_view(start=3, end=padded2.length() - 3)
  let (mt2, params2) = @mime.parse_media_type(slice2)
  inspect(mt2, content="text/plain")
  debug_inspect(params2.get("x"), content="Some(\"a b\")")

  let padded_type = "###Application/JSON###"
  let type_slice = padded_type.exact_view(start=3, end=padded_type.length() - 3)
  inspect(
    @mime.format_media_type(type_slice, params={ "charset": "utf-8" }),
    content="application/json; charset=utf-8",
  )
  inspect(
    @mime.format_media_type(type_slice, params={}),
    content="application/json",
  )
  inspect(@mime.format_media_type(type_slice), content="application/json")
}

///|
test "MimeError Show and Debug" {
  let err_show = try {
    let _ = @mime.parse_media_type("")
    ""
  } catch {
    err => "\{err}"
  }
  inspect(err_show, content="mime: no media type")

  let err_debug = try {
    let _ = @mime.format_media_type("bad/type/extra")
    ""
  } catch {
    err => @debug.to_string(err)
  }
  inspect(err_debug, content="InvalidMediaType")
}

///|
test "unpaired UTF-16 surrogates do not panic" {
  let lead = String::from_array([(0xD800).unsafe_to_char()])
  let trail = String::from_array([(0xDC00).unsafe_to_char()])

  // Invalid media types with lone surrogates raise MimeError without panicking.
  let bad_parse_types : ReadOnlyArray[(String, String)] = [
    (trail, "mime: no media type"),
    (lead, "mime: no media type"),
    ("\{trail}; a=b", "mime: no media type"),
    ("\{lead}; a=b", "mime: no media type"),
    ("text/\{trail}", "mime: expected token after slash"),
    ("text/\{lead}", "mime: expected token after slash"),
    ("text\{lead}/plain", "mime: expected slash after first token"),
    ("text/plain\{trail}", "mime: unexpected content after media subtype"),
    ("text/plain; \{trail}=b", "mime: invalid media parameter"),
    ("text/plain; a=\{trail}", "mime: invalid media parameter"),
    ("text/plain; a=\{lead}", "mime: invalid media parameter"),
    ("text/plain; a=b; \{trail}", "mime: invalid media parameter"),
    ("text/plain; a=\"\{lead}\r\"", "mime: invalid media parameter"),
    ("text/plain; a=\"\{lead}\n\"", "mime: invalid media parameter"),
  ]
  for tc in bad_parse_types {
    let (input, want_err) = tc
    let got_err = try {
      let _ = @mime.parse_media_type(input)
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(got_err, want_err)
  }

  // Quoted-string values containing lone surrogates parse without panicking.
  let (mt1, p1) = @mime.parse_media_type(
    "text/plain; a=\"\{trail}\"; b=\"x\\\{trail}y\"; c=\"\{lead}z\"; d=\"\\\{lead}\"; e=\"\\\"\{trail}\"; f=\"\{lead}\"; g=2",
  )
  inspect(mt1, content="text/plain")
  assert_eq(p1.get("a"), Some(trail))
  assert_eq(p1.get("b"), Some("x\\\{trail}y"))
  assert_eq(p1.get("c"), Some("\{lead}z"))
  assert_eq(p1.get("d"), Some("\\\{lead}"))
  assert_eq(p1.get("e"), Some("\"\{trail}"))
  assert_eq(p1.get("f"), Some(lead))
  assert_eq(p1.get("g"), Some("2"))

  // RFC 2231 extended values containing lone surrogates parse safely.
  let (_, p2) = @mime.parse_media_type(
    "attachment; a*=\"utf-8'\{trail}'ok\"; b*=\"utf-8''\{trail}\"; c*=\"utf-8''%20\{trail}\"; d*=\"\{trail}''bad\"; e*=\"utf-8''%\{trail}\"; f*=\"utf-8''\{trail}%20\"; g*=\"utf-8'\{lead}'ok\"; h*0=\"\{lead}\"",
  )
  debug_inspect(p2.get("a"), content="Some(\"ok\")")
  assert_eq(p2.get("b"), Some(trail))
  debug_inspect(p2.get("c"), content="Some(\" \u{FFFD}\")")
  debug_inspect(p2.get("d"), content="None")
  debug_inspect(p2.get("e"), content="None")
  debug_inspect(p2.get("f"), content="Some(\"\u{FFFD} \")")
  debug_inspect(p2.get("g"), content="Some(\"ok\")")
  debug_inspect(p2.get("h"), content="Some(\"\u{FFFD}\")")

  // format_media_type rejects lone surrogates in type and param names.
  for bt in [trail, lead, "text/\{trail}", "\{trail}/plain"] {
    let msg = try {
      let _ = @mime.format_media_type(bt)
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(msg, "mime: invalid media type")
  }
  for bk in [trail, lead] {
    let msg = try {
      let _ = @mime.format_media_type("text/plain", params=Map([(bk, "v")]))
      "ok"
    } catch {
      err => err.to_string()
    }
    assert_eq(msg, "mime: invalid parameter name")
  }

  // format_media_type encodes lone surrogates in values as U+FFFD (%EF%BF%BD).
  inspect(
    @mime.format_media_type("text/plain", params={ "a": lead }),
    content="text/plain; a*=utf-8''%EF%BF%BD",
  )
  inspect(
    @mime.format_media_type("text/plain", params={ "a": trail }),
    content="text/plain; a*=utf-8''%EF%BF%BD",
  )
  inspect(
    @mime.format_media_type("text/plain", params={ "a": "\{lead}x" }),
    content="text/plain; a*=utf-8''%EF%BF%BDx",
  )
  inspect(
    @mime.format_media_type("text/plain", params={
      "a": "\{lead}\{lead}\{trail}",
    }),
    content="text/plain; a*=utf-8''%EF%BF%BD%F0%90%80%80",
  )
}
