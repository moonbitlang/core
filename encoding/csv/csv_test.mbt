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
fn decode_err_msg(
  input : StringView,
  delimiter? : Char,
  comment? : Char,
  fields_per_record? : @csv.FieldsPerRecord,
  lazy_quotes? : Bool,
  trim_leading_space? : Bool,
) -> String raise {
  ignore(
    @csv.decode(
      input,
      delimiter?,
      comment?,
      fields_per_record?,
      lazy_quotes?,
      trim_leading_space?,
    ),
  ) catch {
    err => return err.to_string()
  }
  fail("expected Malformed")
}

///|
test "decode basic and empty inputs" {
  debug_inspect(@csv.decode(""), content="[]")
  debug_inspect(@csv.decode("\n"), content="[]")
  debug_inspect(@csv.decode("\r\n\r\n\r\n\r\n"), content="[]")
  debug_inspect(@csv.decode("\r"), content="[[\"\\r\"]]")
  debug_inspect(@csv.decode("a,b,c\n"), content="[[\"a\", \"b\", \"c\"]]")
  debug_inspect(@csv.decode("a,b,c"), content="[[\"a\", \"b\", \"c\"]]")
  debug_inspect(
    @csv.decode("a,b\r\nc,d\r\n"),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  debug_inspect(
    @csv.decode("a,b\rc,d\r\n"),
    content="[[\"a\", \"b\\rc\", \"d\"]]",
  )
  debug_inspect(
    @csv.decode("a,b,c\n\nd,e,f\n\n"),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\", \"f\"]]",
  )
  debug_inspect(@csv.decode("   \n"), content="[[\"   \"]]")
  debug_inspect(
    @csv.decode("   \n", trim_leading_space=true),
    content="[[\"\"]]",
  )
}

///|
test "decode RFC 4180 quoted fields and multiline" {
  let rfc =
    #|#field1,field2,field3
    #|"aaa","bb
    #|b","ccc"
    #|"a,a","b""bb","ccc"
    #|zzz,yyy,xxx
    #|
  debug_inspect(
    @csv.decode(rfc),
    content=(
      #|[
      #|  ["#field1", "field2", "field3"],
      #|  ["aaa", "bb\nb", "ccc"],
      #|  ["a,a", "b\"bb", "ccc"],
      #|  ["zzz", "yyy", "xxx"],
      #|]
    ),
  )
  debug_inspect(
    @csv.decode("\"two\nline\",\"one line\",\"three\nline\nfield\""),
    content="[[\"two\\nline\", \"one line\", \"three\\nline\\nfield\"]]",
  )
  // CRLF and bare CR inside quoted fields are preserved verbatim.
  debug_inspect(
    @csv.decode("A,\"Hello\r\nHi\",B\r\n"),
    content="[[\"A\", \"Hello\\r\\nHi\", \"B\"]]",
  )
  debug_inspect(
    @csv.decode("A,\"Hello\rHi\",B\r\n"),
    content="[[\"A\", \"Hello\\rHi\", \"B\"]]",
  )
  debug_inspect(
    @csv.decode("A,\"Hello\"\"\r\nHi\",B\r\n"),
    content="[[\"A\", \"Hello\\\"\\r\\nHi\", \"B\"]]",
  )
  debug_inspect(@csv.decode("\"\n\n\n\n\""), content="[[\"\\n\\n\\n\\n\"]]")
  debug_inspect(@csv.decode("\"\"\"\"\"\"\"\""), content="[[\"\\\"\\\"\\\"\"]]")
  debug_inspect(@csv.decode("\"foo\"\"bar\"\r\n"), content="[[\"foo\\\"bar\"]]")
  debug_inspect(@csv.decode("\"\"\n"), content="[[\"\"]]")
  debug_inspect(@csv.decode("\"\"\r\n"), content="[[\"\"]]")
}

///|
test "decode trailing commas and empty fields" {
  debug_inspect(@csv.decode("a,b,c,"), content="[[\"a\", \"b\", \"c\", \"\"]]")
  debug_inspect(
    @csv.decode("a,b,c,\n"),
    content="[[\"a\", \"b\", \"c\", \"\"]]",
  )
  debug_inspect(
    @csv.decode("a,b,c, ", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\", \"\"]]",
  )
  debug_inspect(
    @csv.decode("a,b,c, \n", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\", \"\"]]",
  )
  debug_inspect(
    @csv.decode("a,b,c, \n"),
    content="[[\"a\", \"b\", \"c\", \" \"]]",
  )
  debug_inspect(
    @csv.decode("a,b,c\nd,e,f\ng,hi,", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\", \"f\"], [\"g\", \"hi\", \"\"]]",
  )
  let comma_fields =
    #|x,y,z,w
    #|x,y,z,
    #|x,y,,
    #|x,,,
    #|,,,
    #|"x","y","z","w"
    #|"x","y","z",""
    #|"x","y","",""
    #|"x","","",""
    #|"","","",""
    #|
  debug_inspect(
    @csv.decode(comma_fields),
    content=(
      #|[
      #|  ["x", "y", "z", "w"],
      #|  ["x", "y", "z", ""],
      #|  ["x", "y", "", ""],
      #|  ["x", "", "", ""],
      #|  ["", "", "", ""],
      #|  ["x", "y", "z", "w"],
      #|  ["x", "y", "z", ""],
      #|  ["x", "y", "", ""],
      #|  ["x", "", "", ""],
      #|  ["", "", "", ""],
      #|]
    ),
  )
}

///|
test "decode carriage return edge cases" {
  debug_inspect(
    @csv.decode("field1,field2\r"),
    content="[[\"field1\", \"field2\\r\"]]",
  )
  debug_inspect(
    @csv.decode("field\rfield\r"),
    content="[[\"field\\rfield\\r\"]]",
  )
  debug_inspect(
    @csv.decode("field\r\r\nfield\r\r\n"),
    content="[[\"field\\r\"], [\"field\\r\"]]",
  )
  debug_inspect(
    @csv.decode("field\r\r\n\rfield\r\r\n\r"),
    content="[[\"field\\r\"], [\"\\rfield\\r\"], [\"\\r\"]]",
  )
  debug_inspect(
    @csv.decode("field1,field2\r\r\n\r\rfield1,field2\r\r\n\r\r,"),
    content="[[\"field1\", \"field2\\r\"], [\"\\r\\rfield1\", \"field2\\r\"], [\"\\r\\r\", \"\"]]",
  )
  debug_inspect(@csv.decode("\r\r\n"), content="[[\"\\r\"]]")
  debug_inspect(
    @csv.decode("\r\r\n", trim_leading_space=true),
    content="[[\"\"]]",
  )
}

///|
test "decode trim_leading_space, comment, and lazy_quotes" {
  debug_inspect(
    @csv.decode(" a,  b,   c\n", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode(" a,  b,   c\n"),
    content="[[\" a\", \"  b\", \"   c\"]]",
  )
  debug_inspect(
    @csv.decode(" \"a\",\" b\",c", trim_leading_space=true),
    content="[[\"a\", \" b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode("  a  b  \n", delimiter=' ', trim_leading_space=true),
    content="[[\"a\", \"b\", \"\"]]",
  )
  debug_inspect(
    @csv.decode("\t\n", delimiter='\t', trim_leading_space=true),
    content="[[\"\"]]",
  )
  debug_inspect(
    @csv.decode("#1,2,3\na,b,c\n#comment", comment='#'),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode("#1,2,3\na,b,c"),
    content="[[\"#1\", \"2\", \"3\"], [\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode(
      " #not a comment\n#comment\na\n",
      comment='#',
      trim_leading_space=true,
    ),
    content="[[\"#not a comment\"], [\"a\"]]",
  )
  // Comment character inside a multiline quoted field is preserved.
  debug_inspect(
    @csv.decode("\"line1\n#notcomment\",b\n", comment='#'),
    content="[[\"line1\\n#notcomment\", \"b\"]]",
  )
  debug_inspect(
    @csv.decode("a \"word\",\"1\"2\",a\",\"b", lazy_quotes=true),
    content="[[\"a \\\"word\\\"\", \"1\\\"2\", \"a\\\"\", \"b\"]]",
  )
  debug_inspect(
    @csv.decode("a\"\"b,c", lazy_quotes=true),
    content="[[\"a\\\"\\\"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode("\"foo\"bar\"\r\n", lazy_quotes=true),
    content="[[\"foo\\\"bar\"]]",
  )
  debug_inspect(
    @csv.decode("\"\"\"\"\"\"\"", lazy_quotes=true),
    content="[[\"\\\"\\\"\\\"\"]]",
  )
  debug_inspect(
    @csv.decode("\"hello\n", lazy_quotes=true),
    content="[[\"hello\\n\"]]",
  )
  debug_inspect(
    @csv.decode("a\"b,c\nd,e\"f\r\n", lazy_quotes=true),
    content="[[\"a\\\"b\", \"c\"], [\"d\", \"e\\\"f\"]]",
  )
  debug_inspect(
    @csv.decode("\u{3000}a, \r\n", trim_leading_space=true),
    content="[[\"a\", \"\"]]",
  )
  debug_inspect(
    @csv.decode("\"a\"\r", lazy_quotes=true),
    content="[[\"a\\\"\\r\"]]",
  )
  debug_inspect(
    @csv.decode("\"a\n\r", lazy_quotes=true),
    content="[[\"a\\n\\r\"]]",
  )
}

///|
test "decode custom ASCII, BMP, and non-BMP delimiters and comments" {
  debug_inspect(
    @csv.decode("a;b;c\n", delimiter=';'),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.decode(
      "a£b,c£ \td,e\n€ comment\n",
      delimiter='£',
      comment='€',
      trim_leading_space=true,
    ),
    content="[[\"a\", \"b,c\", \"d,e\"]]",
  )
  debug_inspect(
    @csv.decode(
      "a€\"  b,\"€ c\nλ comment\n",
      delimiter='€',
      comment='λ',
    ),
    content="[[\"a\", \"  b,\", \" c\"]]",
  )
  debug_inspect(
    @csv.decode("\"abθcd\"λefθgh", delimiter='λ', comment='€'),
    content="[[\"abθcd\", \"efθgh\"]]",
  )
  debug_inspect(
    @csv.decode("λ\nλ\nθ\nλ\n", comment='θ'),
    content="[[\"λ\"], [\"λ\"], [\"λ\"]]",
  )
  // Non-BMP (surrogate pair) delimiters, comments, and fields.
  debug_inspect(
    @csv.decode(
      "💬comment\n😀😀hello😀\"world😀!\"😀🎉\n",
      delimiter='😀',
      comment='💬',
    ),
    content="[[\"\", \"\", \"hello\", \"world😀!\", \"🎉\"]]",
  )
  debug_inspect(
    @csv.decode("a;b;c\r\nd;e;f\r\n", delimiter=';'),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\", \"f\"]]",
  )
  inspect(
    decode_err_msg("a😀b\"c", delimiter='😀'),
    content="parse error on line 1, column 4: bare \" in non-quoted-field",
  )
  // Non-BMP delimiter sharing high surrogate with another emoji must not match.
  debug_inspect(
    @csv.decode("a😁b😀\"c😁d\"😀e", delimiter='😀'),
    content="[[\"a😁b\", \"c😁d\", \"e\"]]",
  )
}

///|
test "decode fields_per_record modes" {
  // Default (Consistent): infer from first record.
  debug_inspect(
    @csv.decode("a,b\nc,d\n"),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  inspect(
    decode_err_msg("a,b,c\nd,e"),
    content="record on line 2: wrong number of fields",
  )
  // Variable: variable widths allowed.
  debug_inspect(
    @csv.decode("a,b,c\nd,e\nf", fields_per_record=Variable),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\"], [\"f\"]]",
  )
  // Exact(n): exact width required from record 1.
  debug_inspect(
    @csv.decode("a,b\nc,d\n", fields_per_record=Exact(2)),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  inspect(
    decode_err_msg("a,b,c", fields_per_record=Exact(2)),
    content="record on line 1: wrong number of fields",
  )
  // Non-positive Exact(n) rejects any record without panicking.
  inspect(
    decode_err_msg("a", fields_per_record=Exact(0)),
    content="record on line 1: wrong number of fields",
  )
  inspect(
    decode_err_msg("a", fields_per_record=Exact(-1)),
    content="record on line 1: wrong number of fields",
  )
  debug_inspect(@csv.decode("", fields_per_record=Exact(0)), content="[]")
}

///|
test "decode error diagnostics and positions" {
  inspect(
    decode_err_msg("a\"\"b,c"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("a \"word\",\"b\""),
    content="parse error on line 1, column 3: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("\"a word\",b\""),
    content="parse error on line 1, column 11: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("\"a \"word\",\"b\""),
    content="parse error on line 1, column 4: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("a,\"b\nc\"d,e"),
    content="record on line 1; parse error on line 2, column 2: extraneous or missing \" in quoted-field",
  )

  inspect(
    decode_err_msg("a,b\n\"d\n\n,e"),
    content="record on line 2; parse error on line 4, column 3: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"field\"\r"),
    content="parse error on line 1, column 7: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"field\"\r\r"),
    content="parse error on line 1, column 7: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"foo\"bar\"\r\n"),
    content="parse error on line 1, column 5: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"\"\"\"\"\"\""),
    content="parse error on line 1, column 8: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"abc\n"),
    content="record on line 1; parse error on line 2, column 1: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"a\n\r"),
    content="record on line 1; parse error on line 2, column 2: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"a\nb\",c\"d"),
    content="record on line 1; parse error on line 2, column 5: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("\"a\nb\";c\"d", delimiter=';'),
    content="record on line 1; parse error on line 2, column 5: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("😀\"x"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
}

///|
test "panic decode rejects invalid delimiter" {
  ignore(@csv.decode("a,b", delimiter='\u{0000}'))
}

///|
test "panic decode rejects invalid delimiter on empty input" {
  ignore(@csv.decode("", delimiter='"'))
}

///|
test "panic decode rejects newline delimiter" {
  ignore(@csv.decode("a,b", delimiter='\n'))
}

///|
test "panic decode rejects carriage return delimiter" {
  ignore(@csv.decode("a,b", delimiter='\r'))
}

///|
test "panic decode rejects replacement char delimiter" {
  ignore(@csv.decode("a,b", delimiter='\u{FFFD}'))
}

///|
test "panic decode rejects invalid comment delimiter" {
  ignore(@csv.decode("a,b", comment='\u{0000}'))
}

///|
test "panic decode rejects comment equal to delimiter" {
  ignore(@csv.decode("a,b", delimiter='X', comment='X'))
}

///|
test "panic encode rejects invalid delimiter" {
  ignore(@csv.encode([["a"]], delimiter='"'))
}

///|
test "panic encode rejects invalid delimiter on empty input" {
  ignore(@csv.encode([], delimiter='\n'))
}

///|
test "panic encode rejects NUL delimiter" {
  ignore(@csv.encode([["a"]], delimiter='\u{0000}'))
}

///|
test "panic encode rejects carriage return delimiter" {
  ignore(@csv.encode([["a"]], delimiter='\r'))
}

///|
test "panic encode rejects replacement char delimiter" {
  ignore(@csv.encode([["a"]], delimiter='\u{FFFD}'))
}

///|
test "decode non-zero StringView slices" {
  let wrapped = "<<<PREFIX>>>a,\"b,c\"\nd,\"e\"\"f\"\n<<<SUFFIX>>>"
  let slice = wrapped[12:wrapped.length() - 12]
  debug_inspect(
    @csv.decode(slice),
    content="[[\"a\", \"b,c\"], [\"d\", \"e\\\"f\"]]",
  )
  let err_wrapped = "PREFIX_a \"bad\"_SUFFIX"
  let err_slice = err_wrapped[7:err_wrapped.length() - 7]
  inspect(
    decode_err_msg(err_slice),
    content="parse error on line 1, column 3: bare \" in non-quoted-field",
  )
  let multiline_wrapped = "PREFIX_\"a\nb\"x_SUFFIX"
  let multiline_slice = multiline_wrapped[7:multiline_wrapped.length() - 7]
  inspect(
    decode_err_msg(multiline_slice),
    content="record on line 1; parse error on line 2, column 2: extraneous or missing \" in quoted-field",
  )
  let unclosed_wrapped = "PREFIX_\"a\nbc_SUFFIX"
  let unclosed_slice = unclosed_wrapped[7:unclosed_wrapped.length() - 7]
  inspect(
    decode_err_msg(unclosed_slice),
    content="record on line 1; parse error on line 2, column 3: extraneous or missing \" in quoted-field",
  )
}

///|
test "encode RFC 4180 lossless behavior" {
  inspect(@csv.encode([]), content="")
  inspect(@csv.encode([[]]), content="\n")
  inspect(@csv.encode([[]], use_crlf=true), content="\r\n")
  inspect(@csv.encode([["abc"]]), content="abc\n")
  inspect(@csv.encode([["abc"]], use_crlf=true), content="abc\r\n")
  inspect(@csv.encode([["\"abc\""]]), content="\"\"\"abc\"\"\"\n")
  inspect(@csv.encode([["a\"b"]]), content="\"a\"\"b\"\n")
  inspect(@csv.encode([["\"a\"b\""]]), content="\"\"\"a\"\"b\"\"\"\n")
  inspect(@csv.encode([[" abc"]]), content="\" abc\"\n")
  inspect(@csv.encode([["\u{3000}abc"]]), content="\"\u{3000}abc\"\n")
  inspect(@csv.encode([["abc,def"]]), content="\"abc,def\"\n")
  inspect(@csv.encode([["abc", "def"]]), content="abc,def\n")
  inspect(@csv.encode([["abc"], ["def"]]), content="abc\ndef\n")
  inspect(@csv.encode([["abc\ndef"]]), content="\"abc\ndef\"\n")
  // Embedded LF, CR, and CRLF inside quoted fields are preserved verbatim even
  // when `use_crlf=true`.
  inspect(
    @csv.encode([["abc\ndef"]], use_crlf=true),
    content="\"abc\ndef\"\r\n",
  )
  inspect(
    @csv.encode([["abc\rdef"]], use_crlf=true),
    content="\"abc\rdef\"\r\n",
  )
  inspect(
    @csv.encode([["abc\r\ndef"]], use_crlf=true),
    content="\"abc\r\ndef\"\r\n",
  )
  inspect(@csv.encode([["abc\rdef"]], use_crlf=false), content="\"abc\rdef\"\n")
  // Single-empty-field record is quoted so it round-trips through `decode`.
  inspect(@csv.encode([[""]]), content="\"\"\n")
  inspect(@csv.encode([[""]], use_crlf=true), content="\"\"\r\n")
  debug_inspect(@csv.decode(@csv.encode([[""]])), content="[[\"\"]]")
  debug_inspect(
    @csv.decode(@csv.encode([[""]], use_crlf=true)),
    content="[[\"\"]]",
  )
  inspect(@csv.encode([["", ""]]), content=",\n")
  inspect(@csv.encode([["", "", ""]]), content=",,\n")
  inspect(@csv.encode([["", "", "a"]]), content=",,a\n")
  inspect(@csv.encode([["", "a", ""]]), content=",a,\n")
  inspect(@csv.encode([["", "a", "a"]]), content=",a,a\n")
  inspect(@csv.encode([["a", "", ""]]), content="a,,\n")
  inspect(@csv.encode([["a", "", "a"]]), content="a,,a\n")
  inspect(@csv.encode([["a", "a", ""]]), content="a,a,\n")
  inspect(@csv.encode([["a", "a", "a"]]), content="a,a,a\n")
  // No PostgreSQL `\.` special-case quoting.
  inspect(@csv.encode([["\\."]]), content="\\.\n")
  inspect(@csv.encode([["a", "a", ""]], delimiter='|'), content="a|a|\n")
  inspect(@csv.encode([[",", ",", ""]], delimiter='|'), content=",|,|\n")
  inspect(
    @csv.encode([["a😀b", "c😁d"]], delimiter='😀'),
    content="\"a😀b\"😀c😁d\n",
  )
}

///|
test "decode huge lines and comments" {
  let sb = StringBuilder()
  for _ in 0..<2000 {
    sb <+ "#ignore\n"
  }
  let f1 = String::make(5000, '@')
  let f2 = String::make(5000, '*')
  sb <+ "\{f1},\{f2}"
  let decoded = @csv.decode(sb.to_string(), comment='#')
  @test.assert_eq(decoded.length(), 1)
  @test.assert_eq(decoded[0].length(), 2)
  @test.assert_eq(decoded[0][0], f1)
  @test.assert_eq(decoded[0][1], f2)
}

///|
test "bounded allocation on large Exact fields_per_record" {
  // Huge Exact(n) on a 1-char input must fail quickly without OOM.
  inspect(
    decode_err_msg("x", fields_per_record=Exact(1_000_000_000)),
    content="record on line 1: wrong number of fields",
  )
}

///|
test "raw lone surrogates preserved across decode, encode, and StringView slices" {
  // Construct raw lone high (0xD83D) and low (0xDE00) surrogates via StringView
  // splitting of a surrogate-pair emoji '😀' (0xD83D, 0xDE00).
  let emoji = "😀"
  let lone_hi = emoji.unsafe_substring(start=0, end=1)
  let lone_lo = emoji.unsafe_substring(start=1, end=2)
  // Unquoted and quoted lone surrogates round-trip intact, and do not falsely
  // match the non-BMP delimiter '😀'.
  let rows : Array[Array[String]] = [
    [lone_hi, lone_lo, "a" + lone_hi + "b"],
    ["\"q" + lone_lo, lone_hi + "😀" + lone_lo, "ok"],
  ]
  let encoded = @csv.encode(rows, delimiter='😀')
  let decoded = @csv.decode(encoded, delimiter='😀')
  @test.assert_eq(decoded, rows)
  // Non-zero StringView sliced on lone surrogate boundaries at both ends.
  let padded = emoji + "a," + lone_hi + "\n" + lone_lo + "," + emoji
  let slice = padded.unsafe_view(start=1, end=padded.length() - 1)
  let decoded_slice = @csv.decode(slice)
  @test.assert_eq(decoded_slice, [[lone_lo + "a", lone_hi], [lone_lo, lone_hi]])
  // Lone surrogates around commas, CRLF, comments, quotes, escaped quotes,
  // trim_leading_space, lazy_quotes, and error column diagnostics.
  let comma_rows : Array[Array[String]] = [
    [lone_hi, lone_lo, lone_hi + lone_hi],
    [lone_lo + lone_hi, lone_hi + "\"" + lone_lo, lone_hi + "\n" + lone_lo],
    ["\"" + lone_hi, lone_lo + "\"", lone_hi + "\r\n" + lone_lo],
  ]
  @test.assert_eq(
    @csv.decode(@csv.encode(comma_rows, use_crlf=true)),
    comma_rows,
  )
  @test.assert_eq(
    @csv.decode(
      "#" +
      lone_hi +
      "\n#" +
      lone_hi +
      "a\n#" +
      lone_lo +
      "b\n " +
      lone_hi +
      ", " +
      lone_lo,
      comment='#',
      trim_leading_space=true,
    ),
    [[lone_hi, lone_lo]],
  )
  @test.assert_eq(@csv.decode(lone_hi + "\"x," + lone_lo, lazy_quotes=true), [
    [lone_hi + "\"x", lone_lo],
  ])
  @test.assert_eq(
    @csv.decode("\"" + lone_hi + "\"x," + lone_lo, lazy_quotes=true),
    [[lone_hi + "\"x," + lone_lo]],
  )
  // Unpaired surrogates count as 1 column each in error diagnostics without panicking.
  inspect(
    decode_err_msg(lone_hi + "\"x"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg(lone_lo + "\"x"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
  inspect(
    decode_err_msg("\"" + lone_hi + "\"x"),
    content="parse error on line 1, column 3: extraneous or missing \" in quoted-field",
  )
  inspect(
    decode_err_msg("\"" + lone_hi + "a"),
    content="parse error on line 1, column 4: extraneous or missing \" in quoted-field",
  )
}

///|
test "FieldsPerRecord Eq and Hash" {
  let consistent : @csv.FieldsPerRecord = Consistent
  let exact2 : @csv.FieldsPerRecord = Exact(2)
  let variable : @csv.FieldsPerRecord = Variable
  inspect(consistent == Consistent, content="true")
  inspect(exact2 == Exact(2), content="true")
  inspect(exact2 == Exact(3), content="false")
  inspect(
    exact2.hash() == @csv.FieldsPerRecord::Exact(2).hash(),
    content="true",
  )
  let labels : Map[@csv.FieldsPerRecord, String] = Map([
    (consistent, "consistent"),
    (exact2, "exact2"),
    (variable, "variable"),
  ])
  @debug.debug_inspect(
    labels.get(Exact(2)),
    content=(
      #|Some("exact2")
    ),
  )
  @debug.debug_inspect(labels.get(Exact(3)), content="None")
}
