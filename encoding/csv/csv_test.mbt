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
fn parse_err_msg(
  input : StringView,
  comma? : Char,
  comment? : Char,
  fields_per_record? : Int32,
  lazy_quotes? : Bool,
  trim_leading_space? : Bool,
) -> String raise {
  ignore(
    @csv.parse(
      input,
      comma?,
      comment?,
      fields_per_record?,
      lazy_quotes?,
      trim_leading_space?,
    ),
  ) catch {
    err => return err.to_string()
  }
  fail("expected CsvError")
}

///|
fn encode_err_msg(
  records : ArrayView[Array[String]],
  comma? : Char,
  use_crlf? : Bool,
) -> String raise {
  ignore(@csv.encode(records, comma?, use_crlf?)) catch {
    err => return err.to_string()
  }
  fail("expected CsvError")
}

///|
test "parse basic and empty inputs" {
  debug_inspect(@csv.parse(""), content="[]")
  debug_inspect(@csv.parse("\n"), content="[]")
  debug_inspect(@csv.parse("\r\n\r\n\r\n\r\n"), content="[]")
  debug_inspect(@csv.parse("\r"), content="[]")
  debug_inspect(@csv.parse("a,b,c\n"), content="[[\"a\", \"b\", \"c\"]]")
  debug_inspect(@csv.parse("a,b,c"), content="[[\"a\", \"b\", \"c\"]]")
  debug_inspect(
    @csv.parse("a,b\r\nc,d\r\n"),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  debug_inspect(
    @csv.parse("a,b\rc,d\r\n"),
    content="[[\"a\", \"b\\rc\", \"d\"]]",
  )
  debug_inspect(
    @csv.parse("a,b,c\n\nd,e,f\n\n"),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\", \"f\"]]",
  )
  debug_inspect(@csv.parse("   \n"), content="[[\"   \"]]")
  debug_inspect(
    @csv.parse("   \n", trim_leading_space=true),
    content="[[\"\"]]",
  )
}

///|
test "parse RFC 4180 quoted fields and multiline" {
  let rfc =
    #|#field1,field2,field3
    #|"aaa","bb
    #|b","ccc"
    #|"a,a","b""bb","ccc"
    #|zzz,yyy,xxx
    #|
  debug_inspect(
    @csv.parse(rfc),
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
    @csv.parse("\"two\nline\",\"one line\",\"three\nline\nfield\""),
    content="[[\"two\\nline\", \"one line\", \"three\\nline\\nfield\"]]",
  )
  debug_inspect(
    @csv.parse("A,\"Hello\r\nHi\",B\r\n"),
    content="[[\"A\", \"Hello\\nHi\", \"B\"]]",
  )
  debug_inspect(@csv.parse("\"\n\n\n\n\""), content="[[\"\\n\\n\\n\\n\"]]")
  debug_inspect(@csv.parse("\"\"\"\"\"\"\"\""), content="[[\"\\\"\\\"\\\"\"]]")
  debug_inspect(@csv.parse("\"foo\"\"bar\"\r\n"), content="[[\"foo\\\"bar\"]]")
}

///|
test "parse trailing commas and empty fields" {
  debug_inspect(@csv.parse("a,b,c,"), content="[[\"a\", \"b\", \"c\", \"\"]]")
  debug_inspect(@csv.parse("a,b,c,\n"), content="[[\"a\", \"b\", \"c\", \"\"]]")
  debug_inspect(
    @csv.parse("a,b,c, ", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\", \"\"]]",
  )
  debug_inspect(
    @csv.parse("a,b,c, \n", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\", \"\"]]",
  )
  debug_inspect(
    @csv.parse("a,b,c, \n"),
    content="[[\"a\", \"b\", \"c\", \" \"]]",
  )
  debug_inspect(
    @csv.parse("a,b,c\nd,e,f\ng,hi,", trim_leading_space=true),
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
    @csv.parse(comma_fields),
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
test "parse carriage return edge cases matching Go 1.26.5" {
  debug_inspect(
    @csv.parse("field1,field2\r"),
    content="[[\"field1\", \"field2\"]]",
  )
  debug_inspect(@csv.parse("\"field\"\r"), content="[[\"field\"]]")
  debug_inspect(@csv.parse("field\rfield\r"), content="[[\"field\\rfield\"]]")
  debug_inspect(
    @csv.parse("field\r\rfield\r\r"),
    content="[[\"field\\r\\rfield\\r\"]]",
  )
  debug_inspect(
    @csv.parse("field\r\r\nfield\r\r\n"),
    content="[[\"field\\r\"], [\"field\\r\"]]",
  )
  debug_inspect(
    @csv.parse("field\r\r\n\rfield\r\r\n\r"),
    content="[[\"field\\r\"], [\"\\rfield\\r\"]]",
  )
  debug_inspect(
    @csv.parse("field\r\r\n\r\rfield\r\r\n\r\r"),
    content="[[\"field\\r\"], [\"\\r\\rfield\\r\"], [\"\\r\"]]",
  )
  debug_inspect(
    @csv.parse("field1,field2\r\r\n\r\rfield1,field2\r\r\n\r\r,"),
    content="[[\"field1\", \"field2\\r\"], [\"\\r\\rfield1\", \"field2\\r\"], [\"\\r\\r\", \"\"]]",
  )
  debug_inspect(@csv.parse("\r\r\n"), content="[[\"\\r\"]]")
  debug_inspect(
    @csv.parse("\r\r\n", trim_leading_space=true),
    content="[[\"\"]]",
  )
}

///|
test "parse trim_leading_space, comment, and lazy_quotes" {
  debug_inspect(
    @csv.parse(" a,  b,   c\n", trim_leading_space=true),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse(" a,  b,   c\n"),
    content="[[\" a\", \"  b\", \"   c\"]]",
  )
  debug_inspect(
    @csv.parse(" \"a\",\" b\",c", trim_leading_space=true),
    content="[[\"a\", \" b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse("  a  b  \n", comma=' ', trim_leading_space=true),
    content="[[\"a\", \"b\", \"\"]]",
  )
  debug_inspect(
    @csv.parse("\t\n", comma='\t', trim_leading_space=true),
    content="[[\"\"]]",
  )
  debug_inspect(
    @csv.parse("#1,2,3\na,b,c\n#comment", comment='#'),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse("#1,2,3\na,b,c"),
    content="[[\"#1\", \"2\", \"3\"], [\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse(
      " #not a comment\n#comment\na\n",
      comment='#',
      trim_leading_space=true,
    ),
    content="[[\"#not a comment\"], [\"a\"]]",
  )
  // Comment character inside a multiline quoted field is preserved.
  debug_inspect(
    @csv.parse("\"line1\n#notcomment\",b\n", comment='#'),
    content="[[\"line1\\n#notcomment\", \"b\"]]",
  )
  debug_inspect(
    @csv.parse("a \"word\",\"1\"2\",a\",\"b", lazy_quotes=true),
    content="[[\"a \\\"word\\\"\", \"1\\\"2\", \"a\\\"\", \"b\"]]",
  )
  debug_inspect(
    @csv.parse("a\"\"b,c", lazy_quotes=true),
    content="[[\"a\\\"\\\"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse("\"foo\"bar\"\r\n", lazy_quotes=true),
    content="[[\"foo\\\"bar\"]]",
  )
  debug_inspect(
    @csv.parse("\"\"\"\"\"\"\"", lazy_quotes=true),
    content="[[\"\\\"\\\"\\\"\"]]",
  )
  debug_inspect(
    @csv.parse("\"hello\n", lazy_quotes=true),
    content="[[\"hello\\n\"]]",
  )
  debug_inspect(@csv.parse("\"a\n\r", lazy_quotes=true), content="[[\"a\\n\"]]")
}

///|
test "parse custom ASCII, BMP, and non-BMP delimiters and comments" {
  debug_inspect(
    @csv.parse("a;b;c\n", comma=';'),
    content="[[\"a\", \"b\", \"c\"]]",
  )
  debug_inspect(
    @csv.parse(
      "a£b,c£ \td,e\n€ comment\n",
      comma='£',
      comment='€',
      trim_leading_space=true,
    ),
    content="[[\"a\", \"b,c\", \"d,e\"]]",
  )
  debug_inspect(
    @csv.parse("a€\"  b,\"€ c\nλ comment\n", comma='€', comment='λ'),
    content="[[\"a\", \"  b,\", \" c\"]]",
  )
  debug_inspect(
    @csv.parse("\"abθcd\"λefθgh", comma='λ', comment='€'),
    content="[[\"abθcd\", \"efθgh\"]]",
  )
  debug_inspect(
    @csv.parse("λ\nλ\nθ\nλ\n", comment='θ'),
    content="[[\"λ\"], [\"λ\"], [\"λ\"]]",
  )
  // Non-BMP (surrogate pair) delimiters, comments, and fields.
  debug_inspect(
    @csv.parse(
      "💬comment\n😀😀hello😀\"world😀!\"😀🎉\n",
      comma='😀',
      comment='💬',
    ),
    content="[[\"\", \"\", \"hello\", \"world😀!\", \"🎉\"]]",
  )
  // Non-BMP delimiter sharing high surrogate with another emoji must not match.
  debug_inspect(
    @csv.parse("a😁b😀\"c😁d\"😀e", comma='😀'),
    content="[[\"a😁b\", \"c😁d\", \"e\"]]",
  )
}

///|
test "parse fields_per_record modes" {
  // Default (0): infer from first record.
  debug_inspect(
    @csv.parse("a,b\nc,d\n"),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  inspect(
    parse_err_msg("a,b,c\nd,e"),
    content="record on line 2: wrong number of fields",
  )
  // Negative: variable widths allowed.
  debug_inspect(
    @csv.parse("a,b,c\nd,e\nf", fields_per_record=-1),
    content="[[\"a\", \"b\", \"c\"], [\"d\", \"e\"], [\"f\"]]",
  )
  // Positive: exact width required from record 1.
  debug_inspect(
    @csv.parse("a,b\nc,d\n", fields_per_record=2),
    content="[[\"a\", \"b\"], [\"c\", \"d\"]]",
  )
  inspect(
    parse_err_msg("a,b,c", fields_per_record=2),
    content="record on line 1: wrong number of fields",
  )
}

///|
test "parse error diagnostics and positions" {
  inspect(
    parse_err_msg("a\"\"b,c"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
  inspect(
    parse_err_msg("a \"word\",\"b\""),
    content="parse error on line 1, column 3: bare \" in non-quoted-field",
  )
  inspect(
    parse_err_msg("\"a word\",b\""),
    content="parse error on line 1, column 11: bare \" in non-quoted-field",
  )
  inspect(
    parse_err_msg("\"a \"word\",\"b\""),
    content="parse error on line 1, column 4: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("a,\"b\nc\"d,e"),
    content="record on line 1; parse error on line 2, column 2: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("a,b\n\"d\n\n,e"),
    content="record on line 2; parse error on line 4, column 3: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("\"field\"\r\r"),
    content="parse error on line 1, column 7: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("\"foo\"bar\"\r\n"),
    content="parse error on line 1, column 5: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("\"\"\"\"\"\"\""),
    content="parse error on line 1, column 8: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("\"abc\n"),
    content="parse error on line 1, column 6: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("\"a\n\r"),
    content="parse error on line 1, column 4: extraneous or missing \" in quoted-field",
  )
  inspect(
    parse_err_msg("😀\"x"),
    content="parse error on line 1, column 2: bare \" in non-quoted-field",
  )
}

///|
test "invalid delimiter errors for parse and encode" {
  let bad_chars : ReadOnlyArray[Char] = [
    '\u{0000}', '"', '\r', '\n', '\u{FFFD}',
  ]
  for ch in bad_chars {
    @test.assert_eq(
      parse_err_msg("a,b", comma=ch),
      "csv: invalid field or comment delimiter",
    )
    @test.assert_eq(
      parse_err_msg("", comma=ch),
      "csv: invalid field or comment delimiter",
    )
    @test.assert_eq(
      parse_err_msg("a,b", comment=ch),
      "csv: invalid field or comment delimiter",
    )
    @test.assert_eq(
      encode_err_msg([["a"]], comma=ch),
      "csv: invalid field or comment delimiter",
    )
    @test.assert_eq(
      encode_err_msg([], comma=ch),
      "csv: invalid field or comment delimiter",
    )
  }
  inspect(
    parse_err_msg("a,b", comma='X', comment='X'),
    content="csv: invalid field or comment delimiter",
  )
}

///|
test "parse non-zero StringView slices" {
  let wrapped = "<<<PREFIX>>>a,\"b,c\"\nd,\"e\"\"f\"\n<<<SUFFIX>>>"
  let slice = wrapped[12:wrapped.length() - 12]
  debug_inspect(
    @csv.parse(slice),
    content="[[\"a\", \"b,c\"], [\"d\", \"e\\\"f\"]]",
  )
  let err_wrapped = "PREFIX_a \"bad\"_SUFFIX"
  let err_slice = err_wrapped[7:err_wrapped.length() - 7]
  inspect(
    parse_err_msg(err_slice),
    content="parse error on line 1, column 3: bare \" in non-quoted-field",
  )
}

///|
test "encode matches Go 1.26.5 Writer tests" {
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
  inspect(
    @csv.encode([["abc\ndef"]], use_crlf=true),
    content="\"abc\r\ndef\"\r\n",
  )
  inspect(@csv.encode([["abc\rdef"]], use_crlf=true), content="\"abcdef\"\r\n")
  inspect(@csv.encode([["abc\rdef"]], use_crlf=false), content="\"abc\rdef\"\n")
  inspect(@csv.encode([[""]]), content="\n")
  inspect(@csv.encode([["", ""]]), content=",\n")
  inspect(@csv.encode([["", "", ""]]), content=",,\n")
  inspect(@csv.encode([["", "", "a"]]), content=",,a\n")
  inspect(@csv.encode([["", "a", ""]]), content=",a,\n")
  inspect(@csv.encode([["", "a", "a"]]), content=",a,a\n")
  inspect(@csv.encode([["a", "", ""]]), content="a,,\n")
  inspect(@csv.encode([["a", "", "a"]]), content="a,,a\n")
  inspect(@csv.encode([["a", "a", ""]]), content="a,a,\n")
  inspect(@csv.encode([["a", "a", "a"]]), content="a,a,a\n")
  inspect(@csv.encode([["\\."]]), content="\"\\.\"\n")
  inspect(@csv.encode([["a", "a", ""]], comma='|'), content="a|a|\n")
  inspect(@csv.encode([[",", ",", ""]], comma='|'), content=",|,|\n")
  inspect(
    @csv.encode([["a😀b", "c😁d"]], comma='😀'),
    content="\"a😀b\"😀c😁d\n",
  )
}

///|
test "parse huge lines and comments" {
  let sb = StringBuilder()
  for _ in 0..<2000 {
    sb.write_string("#ignore\n")
  }
  let f1 = String::make(5000, '@')
  let f2 = String::make(5000, '*')
  sb.write_string(f1)
  sb.write_char(',')
  sb.write_string(f2)
  let parsed = @csv.parse(sb.to_string(), comment='#')
  @test.assert_eq(parsed.length(), 1)
  @test.assert_eq(parsed[0].length(), 2)
  @test.assert_eq(parsed[0][0], f1)
  @test.assert_eq(parsed[0][1], f2)
}

///|
test "bounded allocation on large fields_per_record and CR-heavy CRLF encode" {
  // Huge fields_per_record on a 1-char input must fail quickly without OOM.
  inspect(
    parse_err_msg("x", fields_per_record=1_000_000_000),
    content="record on line 1: wrong number of fields",
  )
  // Reused field of 65,536 bare CRs encoded with use_crlf=true drops all CRs
  // and produces just `""\r\n` (4 code units) per row.
  let cr_field = String::make(65536, '\r')
  let rows : Array[Array[String]] = Array(capacity=1024)
  for _ in 0..<1024 {
    rows.push([cr_field])
  }
  let encoded = @csv.encode(rows, use_crlf=true)
  @test.assert_eq(encoded.length(), 4096)
  @test.assert_eq(encoded.has_prefix("\"\"\r\n"), true)
}

///|
test "raw lone surrogates preserved across parse, encode, and StringView slices" {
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
  let encoded = @csv.encode(rows, comma='😀')
  let decoded = @csv.parse(encoded, comma='😀')
  @test.assert_eq(decoded, rows)
  // Non-zero StringView sliced on lone surrogate boundaries at both ends.
  let padded = emoji + "a," + lone_hi + "\n" + lone_lo + "," + emoji
  let slice = padded.unsafe_view(start=1, end=padded.length() - 1)
  let parsed_slice = @csv.parse(slice)
  @test.assert_eq(parsed_slice, [[lone_lo + "a", lone_hi], [lone_lo, lone_hi]])
}
