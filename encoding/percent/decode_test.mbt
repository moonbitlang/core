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
/// `decode(text)`'s error, or `None` when decoding succeeds.
fn malformed_input(text : StringView) -> @percent.Malformed? {
  try @percent.decode(text) catch {
    err => Some(err)
  } noraise {
    _ => None
  }
}

///|
/// `decode_to_bytes(text)`'s error, or `None` when decoding succeeds.
fn malformed_bytes(text : StringView) -> @percent.Malformed? {
  try @percent.decode_to_bytes(text) catch {
    err => Some(err)
  } noraise {
    _ => None
  }
}

///|
test "decode well-formed input" {
  inspect(@percent.decode(""), content="")
  inspect(@percent.decode("plain"), content="plain")
  inspect(
    @percent.decode("Application%20Support"),
    content="Application Support",
  )
  inspect(@percent.decode("%2F%3F%23%26%3D%3A"), content="/?#&=:")
  inspect(@percent.decode("%00"), content="\u{0}")
  inspect(@percent.decode("100%25"), content="100%")
  // Hexadecimal digits in either case.
  inspect(
    @percent.decode("%e4%b8%ad%E6%96%87%F0%9F%8C%99"),
    content="中文🌙",
  )
  // Escapes decode exactly once.
  inspect(@percent.decode("%2520"), content="%20")
  inspect(@percent.decode("a%20b%2520"), content="a b%20")
  // Form encoding is not applied: `+` stays `+`.
  inspect(@percent.decode("a+b%2Bc"), content="a+b+c")
  // A byte order mark is kept, whether escaped or literal.
  inspect(
    @percent.decode("%EF%BB%BFx%EF%BB%BF\u{FEFF}"),
    content="\u{FEFF}x\u{FEFF}\u{FEFF}",
  )
}

///|
test "literal characters pass through beside escapes" {
  inspect(@percent.decode("中文%20🌙"), content="中文 🌙")
  inspect(@percent.decode("é%C3%A9é"), content="ééé")
  // Non-ASCII lookalikes are not hexadecimal digits.
  @debug.debug_inspect(
    malformed_input("%Ａ0"),
    content=(
      #|Some(Malformed(<StringView: "%Ａ0">))
    ),
  )
  // An escape run ends at a literal character, even mid-sequence.
  @debug.debug_inspect(
    malformed_input("%C3é"),
    content=(
      #|Some(Malformed(<StringView: "%C3é">))
    ),
  )
}

///|
test "literal unpaired surrogates are preserved" {
  let high = (0xD800).unsafe_to_char()
  let low = (0xDC00).unsafe_to_char()
  for
    text in [
      String::from_array([high]),
      String::from_array([low]),
      String::from_array([low, high]),
      String::from_array([high, high, low]),
      String::from_array([high, low]),
    ] {
    assert_eq(@percent.decode(text), text)
    assert_eq(@percent.decode_lossy(text), text)
    let mixed = String::from_array([high, '%', '2', '0', low])
    let expected = String::from_array([high, ' ', low])
    assert_eq(@percent.decode(mixed), expected)
    assert_eq(@percent.decode_lossy(mixed), expected)
  }
  // Unpaired surrogates immediately after `%`, `%X`, or `%XX` must never panic.
  for
    malformed in [
      String::from_array(['%', high]),
      String::from_array(['%', low]),
      String::from_array(['%', '2', high]),
      String::from_array(['%', '2', low]),
    ] {
    assert_true(malformed_input(malformed) is Some(_))
    assert_true(malformed_bytes(malformed) is Some(_))
    assert_eq(@percent.decode_lossy(malformed), malformed)
  }
  let after_valid = String::from_array(['%', '2', '0', high])
  assert_eq(@percent.decode(after_valid), String::from_array([' ', high]))
  let after_valid_low = String::from_array(['%', '2', '0', low])
  assert_eq(@percent.decode(after_valid_low), String::from_array([' ', low]))
  let low_then_high = String::from_array([low, '%', '2', '0', high])
  let low_then_high_expected = String::from_array([low, ' ', high])
  assert_eq(@percent.decode(low_then_high), low_then_high_expected)
  assert_eq(@percent.decode_lossy(low_then_high), low_then_high_expected)
  let after_utf8_bad = String::from_array([
    '%', 'C', '3', '%', 'A', '9', '%', high,
  ])
  assert_true(malformed_input(after_utf8_bad) is Some(_))
  assert_eq(
    @percent.decode_lossy(after_utf8_bad),
    String::from_array(['é', '%', high]),
  )
  // Split-surrogate views must preserve the exposed surrogate without panicking.
  let pair = String::from_array([high, low])
  assert_eq(
    @percent.decode(pair.unsafe_view(start=0, end=1)),
    String::from_array([high]),
  )
  assert_eq(
    @percent.decode(pair.unsafe_view(start=1, end=2)),
    String::from_array([low]),
  )
  let escaped_pair = String::from_array(['%', '2', '0', high, low])
  assert_eq(
    @percent.decode(escaped_pair.unsafe_view(start=0, end=4)),
    String::from_array([' ', high]),
  )
  assert_eq(
    @percent.decode_lossy(escaped_pair.unsafe_view(start=0, end=4)),
    String::from_array([' ', high]),
  )
}

///|
test "views with a nonzero offset and a truncated escape at the view end" {
  let text = "xx%20y%41"
  inspect(@percent.decode(text[2:]), content=" yA")
  inspect(@percent.decode(text[2:5]), content=" ")
  // The digit after the view must not be read.
  @debug.debug_inspect(
    malformed_input(text[2:4]),
    content=(
      #|Some(Malformed(<StringView: "%2">))
    ),
  )
  inspect(@percent.decode_lossy(text[2:4]), content="%2")
  @debug.debug_inspect(
    malformed_input(text[6:8]),
    content=(
      #|Some(Malformed(<StringView: "%4">))
    ),
  )
}

///|
test "malformed escapes and escaped UTF-8 raise" {
  for
    malformed in [
      "%", "%2", "%zz", "%0g", "%g0", "%%41", "%2%41", "%80", "%BF", "%C0%AF", "%C1%BF",
      "%C2", "%C2x%A0", "%E0%80%AF", "%E1%80", "%E1%80%41", "%E2x%82%AC", "%ED%A0%80",
      "%ED%BF%BF", "%E2%82", "%F0%80%80%AF", "%F4%90%80%80", "%F5%80%80%80", "%FF",
    ] {
    let input = "prefix%20\{malformed}%20suffix"
    try @percent.decode(input) catch {
      _ => ()
    } noraise {
      decoded => fail("decoded \{input} as \{decoded}")
    }
  }
}

///|
test "Malformed payload, Debug, and Show rendering" {
  let text = "ab%zzcd"
  try {
    let _ = @percent.decode(text[1:])
    panic()
  } catch {
    err => {
      @debug.debug_inspect(
        err,
        content=(
          #|Malformed(<StringView: "b%zzcd">)
        ),
      )
      inspect(err, content="encoding/percent: malformed percent-encoded input")
      inspect(
        err.to_string(),
        content="encoding/percent: malformed percent-encoded input",
      )
    }
  }
}

///|
test "decode_lossy keeps a malformed % and resumes right after it" {
  inspect(@percent.decode_lossy("%"), content="%")
  inspect(@percent.decode_lossy("%2"), content="%2")
  inspect(@percent.decode_lossy("%zz"), content="%zz")
  inspect(@percent.decode_lossy("%%41"), content="%A")
  inspect(@percent.decode_lossy("%2%41"), content="%2A")
  inspect(@percent.decode_lossy("a%20b%zz"), content="a b%zz")
  inspect(@percent.decode_lossy("%41%zz%42"), content="A%zzB")
  inspect(@percent.decode_lossy("100%"), content="100%")
  inspect(@percent.decode_lossy("%%%"), content="%%%")
}

///|
test "decode_lossy replaces invalid escaped UTF-8 with U+FFFD" {
  inspect(@percent.decode_lossy("%80"), content="\u{FFFD}")
  inspect(@percent.decode_lossy("%E1%80"), content="\u{FFFD}")
  inspect(
    @percent.decode_lossy("%ED%A0%80"),
    content="\u{FFFD}\u{FFFD}\u{FFFD}",
  )
  inspect(@percent.decode_lossy("%C0%AF"), content="\u{FFFD}\u{FFFD}")
  inspect(
    @percent.decode_lossy("%F4%90%80%80"),
    content="\u{FFFD}\u{FFFD}\u{FFFD}\u{FFFD}",
  )
  inspect(@percent.decode_lossy("%C3é"), content="\u{FFFD}é")
  inspect(
    @percent.decode_lossy("%E2x%82%AC"),
    content="\u{FFFD}x\u{FFFD}\u{FFFD}",
  )
  inspect(@percent.decode_lossy("%E1%80%41"), content="\u{FFFD}A")
  // Bytes before a malformed escape are still decoded as their own run.
  inspect(@percent.decode_lossy("%C3%A9%zz%C3"), content="é%zz\u{FFFD}")
  inspect(@percent.decode_lossy("%C3%zz%A9"), content="\u{FFFD}%zz\u{FFFD}")
  inspect(@percent.decode_lossy("%C3%2%41"), content="\u{FFFD}%2A")
  inspect(@percent.decode_lossy("%20%2%41"), content=" %2A")
  inspect(@percent.decode_lossy("%C3%"), content="\u{FFFD}%")
  inspect(@percent.decode_lossy("%20%"), content=" %")
  inspect(@percent.decode_lossy("%41%%42"), content="A%B")
  inspect(@percent.decode_lossy("%C3%%A9"), content="\u{FFFD}%\u{FFFD}")
  inspect(@percent.decode_lossy("%20%E1%80%41"), content=" \u{FFFD}A")
  // Strict decode rejecting invalid UTF-8 and malformed escapes.
  assert_true(malformed_input("%80") is Some(_))
  assert_true(malformed_input("%C0%AF") is Some(_))
  assert_true(malformed_input("%ED%A0%80") is Some(_))
  assert_true(malformed_input("%41%2") is Some(_))
  assert_true(malformed_input("%C3%A9%2%41") is Some(_))
  assert_true(malformed_input("%F0") is Some(_))
  assert_true(malformed_input("%F0%9F") is Some(_))
  assert_true(malformed_input("%F0%9F%8C") is Some(_))
  assert_true(malformed_input("%F0%9F%8C%41") is Some(_))
  assert_true(malformed_input("%F0%80%80%AF") is Some(_))
  // Truncated / mixed multi-byte UTF-8 runs in decode_lossy.
  inspect(@percent.decode_lossy("%F0"), content="\u{FFFD}")
  inspect(@percent.decode_lossy("%F0%9F"), content="\u{FFFD}")
  inspect(@percent.decode_lossy("%F0%9F%8C"), content="\u{FFFD}")
  inspect(@percent.decode_lossy("%F0%9F%8C%41"), content="\u{FFFD}A")
  inspect(
    @percent.decode_lossy("%F0%9F%8C%F0%9F%8C%99"),
    content="\u{FFFD}🌙",
  )
  inspect(@percent.decode_lossy("%E4%B8%E4%B8%AD"), content="\u{FFFD}中")
  inspect(@percent.decode_lossy("%C3%C3%A9"), content="\u{FFFD}é")
  inspect(@percent.decode_lossy("%C3%A9%80%41"), content="é\u{FFFD}A")
  inspect(@percent.decode_lossy("%E4%B8%2"), content="\u{FFFD}%2")
  inspect(@percent.decode_lossy("%E4%B8%zz"), content="\u{FFFD}%zz")
  inspect(
    @percent.decode_lossy("%E0%80%80%41"),
    content="\u{FFFD}\u{FFFD}\u{FFFD}A",
  )
  inspect(
    @percent.decode_lossy("%ED%A0%80%41"),
    content="\u{FFFD}\u{FFFD}\u{FFFD}A",
  )
  inspect(
    @percent.decode_lossy("%F0%80%80%AF"),
    content="\u{FFFD}\u{FFFD}\u{FFFD}\u{FFFD}",
  )
  // Leading ASCII escapes followed by UTF-8 bytes in the same escape run.
  inspect(@percent.decode("%20%C3%A9"), content=" é")
  inspect(@percent.decode("a%20%C3%A9b"), content="a éb")
  inspect(@percent.decode("%25%20x"), content="% x")
  assert_true(malformed_input("a%20%C3b") is Some(_))
  inspect(@percent.decode_lossy("a%20%C3b"), content="a \u{FFFD}b")
  inspect(@percent.decode_lossy("a%20%E1%80%41b"), content="a \u{FFFD}Ab")
  // Fast paths on nonzero-offset views.
  let plain_outer = "xxplainyy"
  inspect(@percent.decode(plain_outer[2:7]), content="plain")
  inspect(@percent.decode_lossy(plain_outer[2:7]), content="plain")
  let run_outer = "xx%E4%B8%ADyy"
  inspect(@percent.decode(run_outer[2:11]), content="中")
  let bad_outer = "xx%80yy"
  inspect(@percent.decode_lossy(bad_outer[2:5]), content="\u{FFFD}")
}

///|
test "decode_lossy agrees with decode on well-formed input" {
  for
    text in [
      "", "plain", "Application%20Support", "%e4%b8%ad%E6%96%87%F0%9F%8C%99", "中文%20🌙",
      "a+b%2Bc", "%2520", "%EF%BB%BFx%EF%BB%BF", "%00", "%2F%3F%23%26%3D%3A",
    ] {
    assert_eq(@percent.decode_lossy(text), @percent.decode(text))
  }
}

///|
test "round trip" {
  for
    text in [
      "", "Application Support", "中文🌙", "a+b/c?d#e&f=g", "100%", "\u{0}\u{7F}\u{80}\u{7FF}\u{800}\u{D7FF}\u{E000}\u{FFFF}\u{10000}\u{10FFFF}",
      "\u{FEFF}BOM", "%zz",
    ] {
    assert_eq(@percent.decode(@percent.encode(text)), text)
  }
  for code in 0..<128 {
    let text = code.unsafe_to_char().to_string()
    assert_eq(@percent.decode(@percent.encode(text)), text)
  }
}

///|
test "decode_to_bytes" {
  // Escapes become raw bytes without UTF-8 validation.
  inspect(@percent.decode_to_bytes("%C3%28"), content="b\"\\xc3(\"")
  // Literal characters are appended as UTF-8.
  inspect(@percent.decode_to_bytes("a%20b"), content="b\"a b\"")
  inspect(@percent.decode_to_bytes("%2520"), content="b\"%20\"")
  inspect(@percent.decode_to_bytes("caf%C3%A9"), content="b\"caf\\xc3\\xa9\"")
  // encode_bytes inverts decode_to_bytes exactly, even for non-UTF-8 bytes.
  let payload = b"\x00\xff\xc3\x28 a~"
  inspect(
    @percent.decode_to_bytes(@percent.encode_bytes(payload)),
    content=(
      #|b"\x00\xff\xc3( a~"
    ),
  )
}

///|
test "decode_to_bytes literal UTF-8 across escape boundaries" {
  inspect(
    @percent.decode_to_bytes("é%00中文%FF🌙"),
    content="b\"\\xc3\\xa9\\x00\\xe4\\xb8\\xad\\xe6\\x96\\x87\\xff\\xf0\\x9f\\x8c\\x99\"",
  )
  let text = "prefixé%20🌙suffix"
  inspect(
    @percent.decode_to_bytes(text[6:12]),
    content="b\"\\xc3\\xa9 \\xf0\\x9f\\x8c\\x99\"",
  )
}

///|
test "decode_to_bytes malformed input" {
  // A % not followed by two hexadecimal digits is malformed.
  @debug.debug_inspect(
    malformed_bytes("%G0"),
    content=(
      #|Some(Malformed(<StringView: "%G0">))
    ),
  )
  @debug.debug_inspect(
    malformed_bytes("%2"),
    content=(
      #|Some(Malformed(<StringView: "%2">))
    ),
  )
  @debug.debug_inspect(
    malformed_bytes("a%"),
    content=(
      #|Some(Malformed(<StringView: "a%">))
    ),
  )
  @debug.debug_inspect(
    malformed_bytes("%41%2"),
    content=(
      #|Some(Malformed(<StringView: "%41%2">))
    ),
  )
  @debug.debug_inspect(
    malformed_bytes("%41%zz"),
    content=(
      #|Some(Malformed(<StringView: "%41%zz">))
    ),
  )
  @debug.debug_inspect(
    malformed_bytes("%41%"),
    content=(
      #|Some(Malformed(<StringView: "%41%">))
    ),
  )
  let outer = "xx%41%2yy"
  @debug.debug_inspect(
    malformed_bytes(outer[2:7]),
    content=(
      #|Some(Malformed(<StringView: "%41%2">))
    ),
  )
}

///|
test "decode_to_bytes replaces unpaired surrogates with U+FFFD" {
  let high = (0xD800).unsafe_to_char()
  let low = (0xDC00).unsafe_to_char()
  inspect(
    @percent.decode_to_bytes(String::from_array([high])),
    content="b\"\\xef\\xbf\\xbd\"",
  )
  inspect(
    @percent.decode_to_bytes(String::from_array([low])),
    content="b\"\\xef\\xbf\\xbd\"",
  )
  inspect(
    @percent.decode_to_bytes(String::from_array([low, high])),
    content="b\"\\xef\\xbf\\xbd\\xef\\xbf\\xbd\"",
  )
  inspect(
    @percent.decode_to_bytes(String::from_array([high, high, low])),
    content="b\"\\xef\\xbf\\xbd\\xf0\\x90\\x80\\x80\"",
  )
  inspect(
    @percent.decode_to_bytes(String::from_array([high, '%', '2', '0', low])),
    content="b\"\\xef\\xbf\\xbd \\xef\\xbf\\xbd\"",
  )
  // A leading surrogate at the end of a view must not pair past the view end.
  let pair = String::from_array([high, low])
  inspect(
    @percent.decode_to_bytes(pair.unsafe_view(start=0, end=1)),
    content="b\"\\xef\\xbf\\xbd\"",
  )
  inspect(@percent.decode_to_bytes(pair), content="b\"\\xf0\\x90\\x80\\x80\"")
}
