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
test "encode basic and special characters" {
  inspect(@html.encode(""), content="")
  inspect(@html.encode("hello world"), content="hello world")
  inspect(@html.encode("A\ttext\nstring"), content="A\ttext\nstring")
  inspect(@html.encode("&"), content="&amp;")
  inspect(@html.encode("'"), content="&#39;")
  inspect(@html.encode("<"), content="&lt;")
  inspect(@html.encode(">"), content="&gt;")
  inspect(@html.encode("\""), content="&#34;")
  inspect(
    @html.encode("The special characters are: <, >, &, ' and \""),
    content="The special characters are: &lt;, &gt;, &amp;, &#39; and &#34;",
  )
  inspect(
    @html.encode("<script>alert(\"a&b'c\")</script>"),
    content="&lt;script&gt;alert(&#34;a&amp;b&#39;c&#34;)&lt;/script&gt;",
  )
  // Characters adjacent to the 5 escaped characters must stay untouched.
  inspect(
    @html.encode("!#$%()*+,-./0123456789:;=?@[]^_`{|}~"),
    content="!#$%()*+,-./0123456789:;=?@[]^_`{|}~",
  )
}

///|
test "encode unicode and surrogate pairs" {
  inspect(@html.encode("中文😀🚀"), content="中文😀🚀")
  inspect(
    @html.encode("😀<中文>&\"🚀\"'end'"),
    content="😀&lt;中文&gt;&amp;&#34;🚀&#34;&#39;end&#39;",
  )
}

///|
test "decode Go standard test vectors" {
  inspect(@html.decode(""), content="")
  inspect(@html.decode("A\ttext\nstring"), content="A\ttext\nstring")
  inspect(@html.decode("&amp; &gt; &lt;"), content="& > <")
  inspect(@html.decode("&amp &amp"), content="& &")
  inspect(
    @html.decode("text &gesl; blah"),
    content="text \u{22DB}\u{FE00} blah",
  )
  inspect(@html.decode("Delta = &#916; "), content="Delta = Δ ")
  inspect(
    @html.decode("Lambda = &#x3bb; = &#X3Bb "),
    content="Lambda = λ = λ ",
  )
  inspect(
    @html.decode("&# &#x &#128;43 &copy = &#169f = &#xa9"),
    content="&# &#x €43 © = ©f = ©",
  )
  inspect(@html.decode("Footnote&#x87;"), content="Footnote‡")
  inspect(@html.decode("&"), content="&")
  inspect(@html.decode("text &test"), content="text &test")
  inspect(@html.decode("text &#"), content="text &#")
}

///|
test "decode two-codepoint and non-BMP named entities" {
  inspect(@html.decode("&NotEqualTilde;"), content="\u{2242}\u{0338}")
  inspect(@html.decode("&ThickSpace;"), content="\u{205F}\u{200A}")
  inspect(@html.decode("&fjlig;"), content="fj")
  inspect(@html.decode("&nLt;"), content="\u{226A}\u{20D2}")
  inspect(@html.decode("&nGt;"), content="\u{226B}\u{20D2}")
  inspect(@html.decode("&Afr;"), content="\u{1D504}")
  inspect(@html.decode("&zopf;"), content="\u{1D56B}")
  // Longest HTML5 named entity (31 letters + ';').
  inspect(@html.decode("&CounterClockwiseContourIntegral;"), content="\u{2233}")
  // Case sensitivity.
  inspect(@html.decode("&Aacute;&aacute;"), content="Áá")
  inspect(@html.decode("&Delta;&delta;"), content="Δδ")
  inspect(
    @html.decode("&AMP;&amp;&LT;&lt;&GT;&gt;&QUOT;&quot;&apos;"),
    content="&&<<>>\"\"'",
  )
}

///|
test "decode legacy and prefix-overlapping entities" {
  inspect(@html.decode("&copy"), content="©")
  inspect(@html.decode("&copy;"), content="©")
  inspect(@html.decode("&copysr;"), content="℗")
  inspect(@html.decode("&copysr"), content="©sr")
  inspect(@html.decode("&copyfoo"), content="©foo")
  inspect(@html.decode("&copyfoo;"), content="©foo;")
  inspect(@html.decode("&notit;"), content="¬it;")
  inspect(@html.decode("&notit"), content="¬it")
  inspect(@html.decode("&notin;"), content="∉")
  inspect(@html.decode("&notin"), content="¬in")
  inspect(@html.decode("&notin1;"), content="¬in1;")
  inspect(@html.decode("&amp=1"), content="&=1")
  inspect(@html.decode("&AMP=1"), content="&=1")
  inspect(@html.decode("&AElig"), content="Æ")
  inspect(@html.decode("&AElig;"), content="Æ")
  inspect(@html.decode("&AElig1;"), content="Æ1;")
  inspect(@html.decode("&Aacute1"), content="Á1")
  inspect(@html.decode("&Aacute1;"), content="Á1;")
  inspect(@html.decode("&apos"), content="&apos")
  inspect(@html.decode("&reg123"), content="®123")
  // Prefix match even when alphanumeric run exceeds 31 chars.
  inspect(
    @html.decode("&copy0123456789012345678901234567890123456789;"),
    content="©0123456789012345678901234567890123456789;",
  )
  // Unmatched run exceeding 31 chars followed by a real entity.
  inspect(
    @html.decode("&xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx&lt;"),
    content="&xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx<",
  )
}

///|
test "decode malformed and boundary ampersands" {
  inspect(@html.decode("a & b & c"), content="a & b & c")
  inspect(@html.decode("&;"), content="&;")
  inspect(@html.decode("&a;"), content="&a;")
  inspect(@html.decode("&a"), content="&a")
  inspect(@html.decode("&123;"), content="&123;")
  inspect(@html.decode("&&lt;"), content="&<")
  inspect(@html.decode("&&&amp;"), content="&&&")
  inspect(@html.decode("&foo&lt;"), content="&foo<")
  inspect(@html.decode("&#&lt;"), content="&#<")
  inspect(@html.decode("&#x&lt;"), content="&#x<")
  inspect(@html.decode("&#X&lt;"), content="&#X<")
  inspect(@html.decode("&amp;lt;"), content="&lt;")
  inspect(@html.decode("&😀;"), content="&😀;")
  inspect(@html.decode("😀&amp;🚀"), content="😀&🚀")
}

///|
test "decode numeric entities and HTML5 replacement table" {
  // All 32 Windows-1252 replacements (0x80..0x9F) in decimal and hex.
  let expected_w1252 : ReadOnlyArray[Char] = [
    '\u{20AC}', '\u{0081}', '\u{201A}', '\u{0192}', '\u{201E}', '\u{2026}', '\u{2020}',
    '\u{2021}', '\u{02C6}', '\u{2030}', '\u{0160}', '\u{2039}', '\u{0152}', '\u{008D}',
    '\u{017D}', '\u{008F}', '\u{0090}', '\u{2018}', '\u{2019}', '\u{201C}', '\u{201D}',
    '\u{2022}', '\u{2013}', '\u{2014}', '\u{02DC}', '\u{2122}', '\u{0161}', '\u{203A}',
    '\u{0153}', '\u{009D}', '\u{017E}', '\u{0178}',
  ]
  for i in 0..<32 {
    let cp = 0x80 + i
    let expected = expected_w1252[i].to_string()
    @test.assert_eq(@html.decode("&#\{cp};"), expected)
    @test.assert_eq(@html.decode("&#x\{cp.to_string(radix=16)};"), expected)
    @test.assert_eq(
      @html.decode("&#X\{cp.to_string(radix=16).to_upper()};"),
      expected,
    )
  }
  // Golden FNV-1a hash over all 0..=255 numeric entities matching Go 1.26.5.
  let mut h = 14695981039346656037UL
  for cp in 0..<=255 {
    let dec = @html.decode("&#\{cp};")
    let hex_lo = @html.decode("&#x\{cp.to_string(radix=16)};")
    let hex_hi = @html.decode("&#X\{cp.to_string(radix=16).to_upper()};")
    @test.assert_eq(dec, hex_lo)
    @test.assert_eq(dec, hex_hi)
    for ch in dec {
      h = (h ^ ch.to_int().to_uint64()) * 1099511628211UL
    }
    h = (h ^ 0xFFFFFFFFUL) * 1099511628211UL
  }
  @test.assert_eq(h, 0x06f4ff2fac2dd75eUL)
  // Zero, surrogates, max valid Unicode, out of range, overflow.
  inspect(@html.decode("&#0;"), content="\u{FFFD}")
  inspect(@html.decode("&#x0;"), content="\u{FFFD}")
  inspect(@html.decode("&#x7F;"), content="\u{007F}")
  inspect(@html.decode("&#xA0;"), content="\u{00A0}")
  inspect(@html.decode("&#xD7FF;"), content="\u{D7FF}")
  inspect(@html.decode("&#xD800;"), content="\u{FFFD}")
  inspect(@html.decode("&#xDBFF;"), content="\u{FFFD}")
  inspect(@html.decode("&#xDC00;"), content="\u{FFFD}")
  inspect(@html.decode("&#xDFFF;"), content="\u{FFFD}")
  inspect(@html.decode("&#xE000;"), content="\u{E000}")
  inspect(@html.decode("&#x1F600;"), content="😀")
  inspect(@html.decode("&#128512;"), content="😀")
  inspect(@html.decode("&#x10FFFF;"), content="\u{10FFFF}")
  inspect(@html.decode("&#x110000;"), content="\u{FFFD}")
  inspect(@html.decode("&#99999999999999999999;"), content="\u{FFFD}")
  // Must not wrap 32-bit integers into valid code points.
  inspect(@html.decode("&#4294967361;"), content="\u{FFFD}")
  inspect(@html.decode("&#x100000041;"), content="\u{FFFD}")
  // Leading zeros.
  inspect(@html.decode("&#00000000000000000000065;"), content="A")
  inspect(@html.decode("&#x0000000000000000000041;"), content="A")
  // Single-digit without semicolon & empty numeric references (HTML5 spec).
  inspect(@html.decode("&#9"), content="\t")
  inspect(@html.decode("&#9 "), content="\t ")
  inspect(@html.decode("&#9;"), content="\t")
  inspect(@html.decode("&#x9"), content="\t")
  inspect(@html.decode("&#x9 "), content="\t ")
  inspect(@html.decode("&#;"), content="&#;")
  inspect(@html.decode("&# "), content="&# ")
  inspect(@html.decode("&#x;"), content="&#x;")
  inspect(@html.decode("&#X;"), content="&#X;")
  inspect(@html.decode("&#x "), content="&#x ")
  inspect(@html.decode("&#xg;"), content="&#xg;")
}

///|
test "round-trip decode(encode(s)) == s" {
  let cases : ReadOnlyArray[String] = [
    "", "abc def", "a & b", "a&amp;b", "a &amp b", "&quot;", "\"", "\"<&>\"", "&quot;&lt;&amp;&gt;&quot;",
    "3&5==1 && 0<1, \"0&lt;1\", a+acute=&aacute;", "The special characters are: <, >, &, ' and \"",
    "😀 <tag attr=\"'&'\">中文 &copy; &#x1F600;</tag>", "&#0; &#xD800; &NotEqualTilde; &nLt;",
  ]
  for s in cases {
    @test.assert_eq(@html.decode(@html.encode(s)), s)
  }
  // All ASCII characters 0..=127.
  let all_ascii = StringBuilder()
  for i in 0..<=127 {
    all_ascii.write_char(i.unsafe_to_char())
  }
  let ascii_str = all_ascii.to_string()
  @test.assert_eq(@html.decode(@html.encode(ascii_str)), ascii_str)
}

///|
test "non-zero StringView slices" {
  let raw = "<<hello & \"world\">>"
  // Clean slice inside string containing special chars outside bounds.
  inspect(@html.encode(raw[2:7]), content="hello")
  // Slice with special chars starting at non-zero offset.
  inspect(@html.encode(raw[2:17]), content="hello &amp; &#34;world&#34;")
  // Unescape on sub-views with entities right at view boundaries.
  let src = "xx&amp;&lt;&apos;&copy;yy"
  inspect(@html.decode(src[0:2]), content="xx")
  inspect(@html.decode(src[2:7]), content="&")
  inspect(@html.decode(src[2:6]), content="&") // "&amp" (legacy)
  inspect(@html.decode(src[3:7]), content="amp;")
  inspect(@html.decode(src[7:10]), content="<") // "&lt" (legacy)
  inspect(@html.decode(src[11:16]), content="&apos") // "&apos" (not legacy)
  inspect(@html.decode(src[11:17]), content="'") // "&apos;"
  inspect(@html.decode(src[17:22]), content="©") // "&copy" (legacy)
  inspect(@html.decode(src[17:23]), content="©") // "&copy;"
  // Non-zero slice containing numeric reference truncated before semicolon.
  let num_src = "zz&#x1F600;zz"
  inspect(@html.decode(num_src[2:10]), content="😀")
  inspect(@html.decode(num_src[2:11]), content="😀")
  // Surrogate pair preserved in non-zero view.
  let emoji_src = "😀&amp;🚀"
  inspect(@html.decode(emoji_src[2:]), content="&🚀")
  inspect(@html.encode(emoji_src[2:]), content="&amp;amp;🚀")
  // Non-zero views with unpaired surrogates at view boundaries (starts on a
  // low surrogate and ends on a high surrogate, with special chars / entities
  // in between) must preserve raw UTF-16 code units verbatim.
  let raw_surr = "x😀&y🚀Z"
  let esc_surr = @html.encode(raw_surr.unsafe_view(start=2, end=6))
  @test.assert_eq(esc_surr.length(), 8)
  @test.assert_eq(esc_surr.unsafe_get(0), 0xDE00)
  @test.assert_eq(esc_surr.unsafe_view(start=1, end=7), "&amp;y")
  @test.assert_eq(esc_surr.unsafe_get(7), 0xD83D)
  let unesc_surr = @html.decode(esc_surr)
  @test.assert_eq(unesc_surr.length(), 4)
  @test.assert_eq(unesc_surr.unsafe_get(0), 0xDE00)
  @test.assert_eq(unesc_surr.unsafe_view(start=1, end=3), "&y")
  @test.assert_eq(unesc_surr.unsafe_get(3), 0xD83D)
  // Clean single-unit lone surrogate views hit the fast path cleanly.
  let lone_hi = @html.encode(raw_surr.unsafe_view(start=1, end=2))
  @test.assert_eq(lone_hi.length(), 1)
  @test.assert_eq(lone_hi.unsafe_get(0), 0xD83D)
  let lone_lo = @html.decode(raw_surr.unsafe_view(start=2, end=3))
  @test.assert_eq(lone_lo.length(), 1)
  @test.assert_eq(lone_lo.unsafe_get(0), 0xDE00)
}

///|
test "decode unpaired surrogates in lexmatch and entity boundaries" {
  let hi = "😀".unsafe_view(start=0, end=1).to_owned() // lone 0xD83D
  let lo = "😀".unsafe_view(start=1, end=2).to_owned() // lone 0xDE00
  // Lone surrogates directly after &, #, #x, digits, named/legacy/unknown entities, and ;.
  let cases : ReadOnlyArray[(String, String)] = [
    ("&" + hi + "&lt;", "&" + hi + "<"),
    ("&" + lo + "&lt;", "&" + lo + "<"),
    ("&#" + hi + "&lt;", "&#" + hi + "<"),
    ("&#" + lo + "&lt;", "&#" + lo + "<"),
    ("&#x" + hi + "&lt;", "&#x" + hi + "<"),
    ("&#x" + lo + "&lt;", "&#x" + lo + "<"),
    ("&#65" + hi + "&lt;", "A" + hi + "<"),
    ("&#65" + lo + "&lt;", "A" + lo + "<"),
    ("&#x41" + hi + "&lt;", "A" + hi + "<"),
    ("&#x41" + lo + "&lt;", "A" + lo + "<"),
    ("&copy" + hi + "&lt;", "©" + hi + "<"),
    ("&copy" + lo + "&lt;", "©" + lo + "<"),
    ("&foo" + hi + "&lt;", "&foo" + hi + "<"),
    ("&foo" + lo + "&lt;", "&foo" + lo + "<"),
    ("&amp;" + hi, "&" + hi),
    ("&amp;" + lo, "&" + lo),
    (hi + "&amp;" + lo, hi + "&" + lo),
    (lo + "&amp;" + hi, lo + "&" + hi),
    // Trailing lone surrogate after unmatched ampersand (no buffer allocated).
    ("&" + hi, "&" + hi),
    ("&" + lo, "&" + lo),
    ("&foo" + hi, "&foo" + hi),
    ("&foo" + lo, "&foo" + lo),
  ]
  for pair in cases {
    let (input, expected) = pair
    @test.assert_eq(@html.decode(input), expected)
  }
  // Direct decode on a non-zero unsafe_view whose boundary lone surrogates have
  // their matching halves immediately outside the view in the backing string.
  let paired_backing = "😀&amp;🚀"
  let sliced_surr = @html.decode(paired_backing.unsafe_view(start=1, end=8))
  @test.assert_eq(sliced_surr.length(), 3)
  @test.assert_eq(sliced_surr.unsafe_get(0), 0xDE00)
  @test.assert_eq(sliced_surr.unsafe_get(1), 0x26)
  @test.assert_eq(sliced_surr.unsafe_get(2), 0xD83D)
  // Additional spec boundary cases.
  inspect(@html.decode("&#0x41;"), content="\u{FFFD}x41;")
  inspect(@html.decode("&amp;;"), content="&;")
  inspect(@html.decode("&#65;;"), content="A;")
  inspect(@html.decode("&lt;&"), content="<&")
  inspect(
    @html.decode("&CounterClockwiseContourIntegral1;"),
    content="&CounterClockwiseContourIntegral1;",
  )
  inspect(@html.decode("&zz;"), content="&zz;")
  inspect(@html.decode("&zz"), content="&zz")
  inspect(@html.decode("&#1114111;"), content="\u{10FFFF}")
  inspect(@html.decode("&#1114112;"), content="\u{FFFD}")
  inspect(@html.decode("&nbsp;"), content="\u{00A0}")
  inspect(@html.decode("&nbsp"), content="\u{00A0}")
}
