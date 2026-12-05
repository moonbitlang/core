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
test "escape_string basic and special characters" {
  inspect(@html.escape_string(""), content="")
  inspect(@html.escape_string("hello world"), content="hello world")
  inspect(@html.escape_string("A\ttext\nstring"), content="A\ttext\nstring")
  inspect(@html.escape_string("&"), content="&amp;")
  inspect(@html.escape_string("'"), content="&#39;")
  inspect(@html.escape_string("<"), content="&lt;")
  inspect(@html.escape_string(">"), content="&gt;")
  inspect(@html.escape_string("\""), content="&#34;")
  inspect(
    @html.escape_string("The special characters are: <, >, &, ' and \""),
    content="The special characters are: &lt;, &gt;, &amp;, &#39; and &#34;",
  )
  inspect(
    @html.escape_string("<script>alert(\"a&b'c\")</script>"),
    content="&lt;script&gt;alert(&#34;a&amp;b&#39;c&#34;)&lt;/script&gt;",
  )
  // Characters adjacent to the 5 escaped characters must stay untouched.
  inspect(
    @html.escape_string("!#$%()*+,-./0123456789:;=?@[]^_`{|}~"),
    content="!#$%()*+,-./0123456789:;=?@[]^_`{|}~",
  )
}

///|
test "escape_string unicode and surrogate pairs" {
  inspect(@html.escape_string("中文😀🚀"), content="中文😀🚀")
  inspect(
    @html.escape_string("😀<中文>&\"🚀\"'end'"),
    content="😀&lt;中文&gt;&amp;&#34;🚀&#34;&#39;end&#39;",
  )
}

///|
test "unescape_string Go standard test vectors" {
  inspect(@html.unescape_string(""), content="")
  inspect(@html.unescape_string("A\ttext\nstring"), content="A\ttext\nstring")
  inspect(@html.unescape_string("&amp; &gt; &lt;"), content="& > <")
  inspect(@html.unescape_string("&amp &amp"), content="& &")
  inspect(
    @html.unescape_string("text &gesl; blah"),
    content="text \u{22DB}\u{FE00} blah",
  )
  inspect(@html.unescape_string("Delta = &#916; "), content="Delta = Δ ")
  inspect(
    @html.unescape_string("Lambda = &#x3bb; = &#X3Bb "),
    content="Lambda = λ = λ ",
  )
  inspect(
    @html.unescape_string("&# &#x &#128;43 &copy = &#169f = &#xa9"),
    content="&# &#x €43 © = ©f = ©",
  )
  inspect(@html.unescape_string("Footnote&#x87;"), content="Footnote‡")
  inspect(@html.unescape_string("&"), content="&")
  inspect(@html.unescape_string("text &test"), content="text &test")
  inspect(@html.unescape_string("text &#"), content="text &#")
}

///|
test "unescape_string two-codepoint and non-BMP named entities" {
  inspect(@html.unescape_string("&NotEqualTilde;"), content="\u{2242}\u{0338}")
  inspect(@html.unescape_string("&ThickSpace;"), content="\u{205F}\u{200A}")
  inspect(@html.unescape_string("&fjlig;"), content="fj")
  inspect(@html.unescape_string("&nLt;"), content="\u{226A}\u{20D2}")
  inspect(@html.unescape_string("&nGt;"), content="\u{226B}\u{20D2}")
  inspect(@html.unescape_string("&Afr;"), content="\u{1D504}")
  inspect(@html.unescape_string("&zopf;"), content="\u{1D56B}")
  // Longest HTML5 named entity (31 letters + ';').
  inspect(
    @html.unescape_string("&CounterClockwiseContourIntegral;"),
    content="\u{2233}",
  )
  // Case sensitivity.
  inspect(@html.unescape_string("&Aacute;&aacute;"), content="Áá")
  inspect(@html.unescape_string("&Delta;&delta;"), content="Δδ")
  inspect(
    @html.unescape_string("&AMP;&amp;&LT;&lt;&GT;&gt;&QUOT;&quot;&apos;"),
    content="&&<<>>\"\"'",
  )
}

///|
test "unescape_string legacy and prefix-overlapping entities" {
  inspect(@html.unescape_string("&copy"), content="©")
  inspect(@html.unescape_string("&copy;"), content="©")
  inspect(@html.unescape_string("&copysr;"), content="℗")
  inspect(@html.unescape_string("&copysr"), content="©sr")
  inspect(@html.unescape_string("&copyfoo"), content="©foo")
  inspect(@html.unescape_string("&copyfoo;"), content="©foo;")
  inspect(@html.unescape_string("&notit;"), content="¬it;")
  inspect(@html.unescape_string("&notit"), content="¬it")
  inspect(@html.unescape_string("&notin;"), content="∉")
  inspect(@html.unescape_string("&notin"), content="¬in")
  inspect(@html.unescape_string("&notin1;"), content="¬in1;")
  inspect(@html.unescape_string("&amp=1"), content="&=1")
  inspect(@html.unescape_string("&AMP=1"), content="&=1")
  inspect(@html.unescape_string("&AElig"), content="Æ")
  inspect(@html.unescape_string("&AElig;"), content="Æ")
  inspect(@html.unescape_string("&AElig1;"), content="Æ1;")
  inspect(@html.unescape_string("&Aacute1"), content="Á1")
  inspect(@html.unescape_string("&Aacute1;"), content="Á1;")
  inspect(@html.unescape_string("&apos"), content="&apos")
  inspect(@html.unescape_string("&reg123"), content="®123")
  // Prefix match even when alphanumeric run exceeds 31 chars.
  inspect(
    @html.unescape_string("&copy0123456789012345678901234567890123456789;"),
    content="©0123456789012345678901234567890123456789;",
  )
  // Unmatched run exceeding 31 chars followed by a real entity.
  inspect(
    @html.unescape_string("&xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx&lt;"),
    content="&xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx<",
  )
}

///|
test "unescape_string malformed and boundary ampersands" {
  inspect(@html.unescape_string("a & b & c"), content="a & b & c")
  inspect(@html.unescape_string("&;"), content="&;")
  inspect(@html.unescape_string("&a;"), content="&a;")
  inspect(@html.unescape_string("&a"), content="&a")
  inspect(@html.unescape_string("&123;"), content="&123;")
  inspect(@html.unescape_string("&&lt;"), content="&<")
  inspect(@html.unescape_string("&&&amp;"), content="&&&")
  inspect(@html.unescape_string("&foo&lt;"), content="&foo<")
  inspect(@html.unescape_string("&#&lt;"), content="&#<")
  inspect(@html.unescape_string("&#x&lt;"), content="&#x<")
  inspect(@html.unescape_string("&#X&lt;"), content="&#X<")
  inspect(@html.unescape_string("&amp;lt;"), content="&lt;")
  inspect(@html.unescape_string("&😀;"), content="&😀;")
  inspect(@html.unescape_string("😀&amp;🚀"), content="😀&🚀")
}

///|
test "unescape_string numeric entities and HTML5 replacement table" {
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
    @test.assert_eq(@html.unescape_string("&#\{cp};"), expected)
    @test.assert_eq(
      @html.unescape_string("&#x\{cp.to_string(radix=16)};"),
      expected,
    )
    @test.assert_eq(
      @html.unescape_string("&#X\{cp.to_string(radix=16).to_upper()};"),
      expected,
    )
  }
  // Golden FNV-1a hash over all 0..=255 numeric entities matching Go 1.26.5.
  let mut h = 14695981039346656037UL
  for cp in 0..<=255 {
    let dec = @html.unescape_string("&#\{cp};")
    let hex_lo = @html.unescape_string("&#x\{cp.to_string(radix=16)};")
    let hex_hi = @html.unescape_string(
      "&#X\{cp.to_string(radix=16).to_upper()};",
    )
    @test.assert_eq(dec, hex_lo)
    @test.assert_eq(dec, hex_hi)
    for ch in dec {
      h = (h ^ ch.to_int().to_uint64()) * 1099511628211UL
    }
    h = (h ^ 0xFFFFFFFFUL) * 1099511628211UL
  }
  @test.assert_eq(h, 0x06f4ff2fac2dd75eUL)
  // Zero, surrogates, max valid Unicode, out of range, overflow.
  inspect(@html.unescape_string("&#0;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#x0;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#x7F;"), content="\u{007F}")
  inspect(@html.unescape_string("&#xA0;"), content="\u{00A0}")
  inspect(@html.unescape_string("&#xD7FF;"), content="\u{D7FF}")
  inspect(@html.unescape_string("&#xD800;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#xDBFF;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#xDC00;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#xDFFF;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#xE000;"), content="\u{E000}")
  inspect(@html.unescape_string("&#x1F600;"), content="😀")
  inspect(@html.unescape_string("&#128512;"), content="😀")
  inspect(@html.unescape_string("&#x10FFFF;"), content="\u{10FFFF}")
  inspect(@html.unescape_string("&#x110000;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#99999999999999999999;"), content="\u{FFFD}")
  // Must not wrap 32-bit integers into valid code points.
  inspect(@html.unescape_string("&#4294967361;"), content="\u{FFFD}")
  inspect(@html.unescape_string("&#x100000041;"), content="\u{FFFD}")
  // Leading zeros.
  inspect(@html.unescape_string("&#00000000000000000000065;"), content="A")
  inspect(@html.unescape_string("&#x0000000000000000000041;"), content="A")
  // Single-digit without semicolon & empty numeric references (HTML5 spec).
  inspect(@html.unescape_string("&#9"), content="\t")
  inspect(@html.unescape_string("&#9 "), content="\t ")
  inspect(@html.unescape_string("&#9;"), content="\t")
  inspect(@html.unescape_string("&#x9"), content="\t")
  inspect(@html.unescape_string("&#x9 "), content="\t ")
  inspect(@html.unescape_string("&#;"), content="&#;")
  inspect(@html.unescape_string("&# "), content="&# ")
  inspect(@html.unescape_string("&#x;"), content="&#x;")
  inspect(@html.unescape_string("&#X;"), content="&#X;")
  inspect(@html.unescape_string("&#x "), content="&#x ")
  inspect(@html.unescape_string("&#xg;"), content="&#xg;")
}

///|
test "round-trip unescape_string(escape_string(s)) == s" {
  let cases : ReadOnlyArray[String] = [
    "", "abc def", "a & b", "a&amp;b", "a &amp b", "&quot;", "\"", "\"<&>\"", "&quot;&lt;&amp;&gt;&quot;",
    "3&5==1 && 0<1, \"0&lt;1\", a+acute=&aacute;", "The special characters are: <, >, &, ' and \"",
    "😀 <tag attr=\"'&'\">中文 &copy; &#x1F600;</tag>", "&#0; &#xD800; &NotEqualTilde; &nLt;",
  ]
  for s in cases {
    @test.assert_eq(@html.unescape_string(@html.escape_string(s)), s)
  }
  // All ASCII characters 0..=127.
  let all_ascii = StringBuilder()
  for i in 0..<=127 {
    all_ascii.write_char(i.unsafe_to_char())
  }
  let ascii_str = all_ascii.to_string()
  @test.assert_eq(
    @html.unescape_string(@html.escape_string(ascii_str)),
    ascii_str,
  )
}

///|
test "non-zero StringView slices" {
  let raw = "<<hello & \"world\">>"
  // Clean slice inside string containing special chars outside bounds.
  inspect(@html.escape_string(raw[2:7]), content="hello")
  // Slice with special chars starting at non-zero offset.
  inspect(@html.escape_string(raw[2:17]), content="hello &amp; &#34;world&#34;")
  // Unescape on sub-views with entities right at view boundaries.
  let src = "xx&amp;&lt;&apos;&copy;yy"
  inspect(@html.unescape_string(src[0:2]), content="xx")
  inspect(@html.unescape_string(src[2:7]), content="&")
  inspect(@html.unescape_string(src[2:6]), content="&") // "&amp" (legacy)
  inspect(@html.unescape_string(src[3:7]), content="amp;")
  inspect(@html.unescape_string(src[7:10]), content="<") // "&lt" (legacy)
  inspect(@html.unescape_string(src[11:16]), content="&apos") // "&apos" (not legacy)
  inspect(@html.unescape_string(src[11:17]), content="'") // "&apos;"
  inspect(@html.unescape_string(src[17:22]), content="©") // "&copy" (legacy)
  inspect(@html.unescape_string(src[17:23]), content="©") // "&copy;"
  // Non-zero slice containing numeric reference truncated before semicolon.
  let num_src = "zz&#x1F600;zz"
  inspect(@html.unescape_string(num_src[2:10]), content="😀")
  inspect(@html.unescape_string(num_src[2:11]), content="😀")
  // Surrogate pair preserved in non-zero view.
  let emoji_src = "😀&amp;🚀"
  inspect(@html.unescape_string(emoji_src[2:]), content="&🚀")
  inspect(@html.escape_string(emoji_src[2:]), content="&amp;amp;🚀")
  // Non-zero views with unpaired surrogates at view boundaries (starts on a
  // low surrogate and ends on a high surrogate, with special chars / entities
  // in between) must preserve raw UTF-16 code units verbatim.
  let raw_surr = "x😀&y🚀Z"
  let esc_surr = @html.escape_string(raw_surr.unsafe_view(start=2, end=6))
  @test.assert_eq(esc_surr.length(), 8)
  @test.assert_eq(esc_surr.unsafe_get(0), 0xDE00)
  @test.assert_eq(esc_surr.unsafe_view(start=1, end=7), "&amp;y")
  @test.assert_eq(esc_surr.unsafe_get(7), 0xD83D)
  let unesc_surr = @html.unescape_string(esc_surr)
  @test.assert_eq(unesc_surr.length(), 4)
  @test.assert_eq(unesc_surr.unsafe_get(0), 0xDE00)
  @test.assert_eq(unesc_surr.unsafe_view(start=1, end=3), "&y")
  @test.assert_eq(unesc_surr.unsafe_get(3), 0xD83D)
  // Clean single-unit lone surrogate views hit the fast path cleanly.
  let lone_hi = @html.escape_string(raw_surr.unsafe_view(start=1, end=2))
  @test.assert_eq(lone_hi.length(), 1)
  @test.assert_eq(lone_hi.unsafe_get(0), 0xD83D)
  let lone_lo = @html.unescape_string(raw_surr.unsafe_view(start=2, end=3))
  @test.assert_eq(lone_lo.length(), 1)
  @test.assert_eq(lone_lo.unsafe_get(0), 0xDE00)
}
