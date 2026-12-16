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
test "execute/non_capture_group" {
  let regex = re"(?:ab)(c)(?:d)"
  guard regex.execute("abcd") is Some(m) else { fail("Expected match") }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "abcd">,
      #|  group_names: <ReadOnlyArray: [None, None]>,
      #|  result: MatchResult(<FixedArray: [0, 4, 2, 3]>),
      #|}
    ),
  )
}

///|
test "execute/non_capture_with_named_group" {
  let regex = re"(?:a)(b)(?:c)(?<d>d)"
  guard regex.execute("abcd") is Some(m) else { fail("Expected match") }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "abcd">,
      #|  group_names: <ReadOnlyArray: [None, None, Some("d")]>,
      #|  result: MatchResult(<FixedArray: [0, 4, 1, 2, 3, 4]>),
      #|}
    ),
  )
}

///|
test "execute/any_char_on_supplementary_plane" {
  let regex = re"."
  guard regex.execute("😀") is Some(m) else {
    fail("Expected match for supplementary-plane Unicode escape")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "😀">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 2]>),
      #|}
    ),
  )
}

///|
test "execute/range_crossing_surrogate_gap_has_no_half_match" {
  let regex = re"[\uD7FF-\uE000]"
  guard regex.execute("😀") is None else {
    fail("Expected no surrogate-half match")
  }
}

///|
test "execute/colon_range" {
  let regex = @string.Regex("^[:-@]$")
  for ch in [":", ";", "<", "=", ">", "?", "@"] {
    guard regex.execute(ch) is Some(_) else {
      fail("Expected colon range endpoint to match")
    }
  }
  for ch in ["!", "A", "["] {
    guard regex.execute(ch) is None else {
      fail("Expected character outside colon range not to match")
    }
  }
  let inverse = @string.Regex("^[^:-@]$")
  guard inverse.execute("A") is Some(_) else {
    fail("Expected inverse colon range to match")
  }
  guard inverse.execute(":") is None else {
    fail("Expected inverse colon range to exclude colon")
  }
  for pattern in ["^[:]$", "^[::]$", "^[:-:]$"] {
    let regex = @string.Regex(pattern)
    guard regex.execute(":") is Some(_) else {
      fail("Expected literal colon to match")
    }
    guard regex.execute("-") is None else {
      fail("Expected range syntax to exclude literal hyphen")
    }
  }
  let literals = @string.Regex("^[:\\-@]$")
  for ch in [":", "-", "@"] {
    guard literals.execute(ch) is Some(_) else {
      fail("Expected escaped hyphen class to match its literal atoms")
    }
  }
  guard literals.execute(";") is None else {
    fail("Expected escaped hyphen not to introduce a range")
  }
}

///|
test "compile/error_unclosed_group" {
  try @string.Regex("(") catch {
    _ => ()
  } noraise {
    _ => fail("Expected compile failure for unclosed group")
  }
}

///|
test "compile/error_unclosed_char_class" {
  try @string.Regex("[abc") catch {
    _ => ()
  } noraise {
    _ => fail("Expected compile failure for unclosed char class")
  }
}

///|
test "compile/unicode_escape_supplementary_plane" {
  let regex = re"\u{1F600}"
  guard regex.execute("a😀b") is Some(m) else {
    fail("Expected match for supplementary-plane Unicode escape")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "a😀b">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [1, 3]>),
      #|}
    ),
  )
}

///|
test "string/literal_metacharacters" {
  let regex = @string.Regex::string("a+b(c)")
  guard regex.execute("xa+b(c)y") is Some(m) else {
    fail("Expected literal match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "xa+b(c)y">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [1, 7]>),
      #|}
    ),
  )
  debug_inspect(
    regex.execute("xabccy"),
    content=(
      #|None
    ),
  )
}

///|
test "repeat/greedy_and_nongreedy" {
  let base = re"[[:digit:]]"
  let greedy = base.repeat(min=2, max=4)
  let nongreedy = base.repeat(min=2, max=4, greedy=false)
  guard greedy.execute("a12345") is Some(m1) else {
    fail("Expected greedy match")
  }
  guard nongreedy.execute("a12345") is Some(m2) else {
    fail("Expected non-greedy match")
  }
  debug_inspect(
    m1,
    content=(
      #|{
      #|  input: <StringView: "a12345">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [1, 5]>),
      #|}
    ),
  )
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "a12345">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [1, 3]>),
      #|}
    ),
  )
}

///|
test "panic repeat/invalid_min_negative" {
  let base = re"[[:digit:]]"
  ignore(base.repeat(min=-1))
}

///|
test "panic repeat/invalid_max_less_than_min" {
  let base = re"[[:digit:]]"
  ignore(base.repeat(min=3, max=2))
}

///|
test "panic repeat/invalid_min_too_large" {
  let base = re"[[:digit:]]"
  ignore(base.repeat(min=257))
}

///|
test "panic repeat/invalid_max_too_large" {
  let base = re"[[:digit:]]"
  ignore(base.repeat(min=0, max=257))
}

///|
test "add/sequence" {
  let regex = @string.Regex::string("ab") + @string.Regex::string("cd")
  guard regex.execute("xxabcdyy") is Some(m) else {
    fail("Expected concatenated match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "xxabcdyy">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [2, 6]>),
      #|}
    ),
  )
}

///|
test "bitor/alternation" {
  let regex = @string.Regex::string("cat") | @string.Regex::string("dog")
  debug_inspect(
    regex.execute("dog"),
    content=(
      #|Some(
      #|  {
      #|    input: <StringView: "dog">,
      #|    group_names: <ReadOnlyArray: [None]>,
      #|    result: MatchResult(<FixedArray: [0, 3]>),
      #|  },
      #|)
    ),
  )
  debug_inspect(
    regex.execute("cow"),
    content=(
      #|None
    ),
  )
}

///|
test "complex/email_pattern" {
  // Build readable email pattern using + and |
  // Use simpler character class - avoid complex mixing with POSIX classes
  // Put - at end to avoid it being interpreted as a range operator
  let username = re"[a-zA-Z0-9_.+\-]+"
  let domain_part = re"[a-zA-Z0-9\-]+"
  let tld = re"com" | re"org" | re"net"
  let email = username +
    @string.Regex::string("@") +
    domain_part +
    @string.Regex::string(".") +
    tld
  guard email.execute("user@example.com") is Some(m) else {
    fail("Expected email match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "user@example.com">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 16]>),
      #|}
    ),
  )
  guard email.execute("test.user+tag@my-domain.org") is Some(x) else {
    fail("Expected complex email match")
  }
  debug_inspect(
    x,
    content=(
      #|{
      #|  input: <StringView: "test.user+tag@my-domain.org">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 27]>),
      #|}
    ),
  )
}

///|
test "complex/url_protocol" {
  // Build URL pattern with multiple protocol support
  let http = @string.Regex::string("http")
  let https = @string.Regex::string("https")
  let ftp = @string.Regex::string("ftp")
  let protocol = http | https | ftp
  let url = protocol + @string.Regex::string("://") + re"[^/]+"
  guard url.execute("https://example.com") is Some(m) else {
    fail("Expected URL match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "https://example.com">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 19]>),
      #|}
    ),
  )
  guard url.execute("ftp://files.server.org") is Some(m2) else {
    fail("Expected FTP URL match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "ftp://files.server.org">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 22]>),
      #|}
    ),
  )
  debug_inspect(
    url.execute("gopher://old.site"),
    content=(
      #|None
    ),
  )
}

///|
test "complex/date_formats" {
  // Support multiple date formats using | for readability
  let year = re"[[:digit:]]{4}"
  let month = re"[[:digit:]]{2}"
  let day = re"[[:digit:]]{2}"
  let dash_sep = @string.Regex::string("-")
  let slash_sep = @string.Regex::string("/")
  let dot_sep = @string.Regex::string(".")
  let sep = dash_sep | slash_sep | dot_sep
  let date = year + sep + month + sep + day
  guard date.execute("2026-02-26") is Some(m1) else {
    fail("Expected dash date match")
  }
  debug_inspect(
    m1,
    content=(
      #|{
      #|  input: <StringView: "2026-02-26">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 10]>),
      #|}
    ),
  )
  guard date.execute("2026/02/26") is Some(m2) else {
    fail("Expected slash date match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "2026/02/26">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 10]>),
      #|}
    ),
  )
  guard date.execute("2026.02.26") is Some(m3) else {
    fail("Expected dot date match")
  }
  debug_inspect(
    m3,
    content=(
      #|{
      #|  input: <StringView: "2026.02.26">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 10]>),
      #|}
    ),
  )
}

///|
test "complex/programming_identifier" {
  // Match valid programming identifiers with optional namespace
  let start_char = re"[[:alpha:]_]"
  let id_char = re"[[:alnum:]_]"
  let identifier = start_char + id_char.repeat(min=0)
  let namespace_sep = @string.Regex::string("::")
  let namespaced_id = (identifier + namespace_sep).repeat(min=0) + identifier
  guard namespaced_id.execute("std::string::length") is Some(m) else {
    fail("Expected namespaced identifier match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "std::string::length">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 19]>),
      #|}
    ),
  )
  guard namespaced_id.execute("_internal_var") is Some(m2) else {
    fail("Expected simple identifier match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "_internal_var">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 13]>),
      #|}
    ),
  )
  // Test should fail to match if starting with digit - the match skips leading digits
  guard namespaced_id.execute("123invalid") is Some(m3) else {
    fail("Expected match somewhere in string")
  }
  debug_inspect(
    m3,
    content=(
      #|{
      #|  input: <StringView: "123invalid">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [3, 10]>),
      #|}
    ),
  )
}

///|
test "complex/log_level" {
  // Match log levels with readable alternatives
  let debug = @string.Regex::string("DEBUG")
  let info = @string.Regex::string("INFO")
  // Fixed: Put WARNING before WARN since WARN is a prefix of WARNING
  let warn = @string.Regex::string("WARNING") | @string.Regex::string("WARN")
  let error = @string.Regex::string("ERROR")
  let fatal = @string.Regex::string("FATAL")
  let level = debug | info | warn | error | fatal
  // Fixed: Use [^\\]] to match anything except closing bracket
  // Otherwise .+ is greedy and matches past the ]
  let timestamp = @string.Regex::string("[") +
    re"[^\]]+" +
    @string.Regex::string("]")
  let log_line = timestamp + @string.Regex::string(" ") + level
  guard log_line.execute("[2026-02-26 10:30:45] ERROR") is Some(m) else {
    fail("Expected log line match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "[2026-02-26 10:30:45] ERROR">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 27]>),
      #|}
    ),
  )
  guard log_line.execute("[10:30] WARNING") is Some(m2) else {
    fail("Expected warning match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "[10:30] WARNING">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 15]>),
      #|}
    ),
  )
}

///|
test "complex/phone_number" {
  // Match phone with optional country code and various formats
  let plus = @string.Regex::string("+")
  let country = plus + re"[[:digit:]]{1,3}"
  let space = @string.Regex::string(" ")
  let dash = @string.Regex::string("-")
  let lparen = @string.Regex::string("(")
  let rparen = @string.Regex::string(")")
  let area = re"[[:digit:]]{3}"
  let prefix = re"[[:digit:]]{3}"
  let line = re"[[:digit:]]{4}"
  let phone = country.repeat(min=0, max=1) +
    space.repeat(min=0, max=1) +
    ((lparen + area + rparen) | area) +
    (space | dash).repeat(min=0, max=1) +
    prefix +
    (space | dash).repeat(min=0, max=1) +
    line
  guard phone.execute("+1 (555)123-4567") is Some(m) else {
    fail("Expected phone match")
  }
  debug_inspect(
    m,
    content=(
      #|{
      #|  input: <StringView: "+1 (555)123-4567">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 16]>),
      #|}
    ),
  )
}

///|
test "complex/semantic_version" {
  // Match semantic versioning with optional pre-release and build metadata
  let digits = re"[[:digit:]]+"
  let dot = @string.Regex::string(".")
  let major_minor_patch = digits + dot + digits + dot + digits
  let dash = @string.Regex::string("-")
  // Fixed: pre-release and build can contain dots (e.g., "beta.1", "build.123")
  // Put - at the very end to avoid range interpretation
  let alphanum = re"[a-zA-Z0-9.\-]+"
  let pre_release = dash + alphanum
  let plus = @string.Regex::string("+")
  let build_meta = plus + alphanum
  let semver = major_minor_patch +
    pre_release.repeat(min=0, max=1) +
    build_meta.repeat(min=0, max=1)
  guard semver.execute("1.2.3") is Some(m1) else {
    fail("Expected simple version match")
  }
  debug_inspect(
    m1,
    content=(
      #|{
      #|  input: <StringView: "1.2.3">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 5]>),
      #|}
    ),
  )
  guard semver.execute("2.0.0-beta.1+20260226") is Some(m2) else {
    fail("Expected full version match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "2.0.0-beta.1+20260226">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 21]>),
      #|}
    ),
  )
}

///|
test "complex/hex_color" {
  // Match hex colors in different formats
  let hash = @string.Regex::string("#")
  let hex = re"[0-9a-fA-F]"
  // Match longest first to avoid short match on long colors
  let alpha_color = hash + hex + hex + hex + hex + hex + hex + hex + hex
  let long_color = hash + hex + hex + hex + hex + hex + hex
  let short_color = hash + hex + hex + hex
  let color = alpha_color | long_color | short_color
  guard color.execute("#FFF") is Some(m1) else {
    fail("Expected short hex match")
  }
  debug_inspect(
    m1,
    content=(
      #|{
      #|  input: <StringView: "#FFF">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 4]>),
      #|}
    ),
  )
  guard color.execute("#FF5733") is Some(m2) else {
    fail("Expected long hex match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "#FF5733">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 7]>),
      #|}
    ),
  )
  guard color.execute("#FF5733AA") is Some(m3) else {
    fail("Expected alpha hex match")
  }
  debug_inspect(
    m3,
    content=(
      #|{
      #|  input: <StringView: "#FF5733AA">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 9]>),
      #|}
    ),
  )
}

///|
test "complex/json_number" {
  // Match JSON number format
  let minus = @string.Regex::string("-")
  let plus_sign = @string.Regex::string("+")
  let zero = @string.Regex::string("0")
  let digit19 = re"[1-9]"
  let digit = re"[[:digit:]]"
  let int = zero | (digit19 + digit.repeat(min=0))
  let dot = @string.Regex::string(".")
  let frac = dot + digit.repeat(min=1)
  let e = @string.Regex::string("e") | @string.Regex::string("E")
  let exp = e + (plus_sign | minus).repeat(min=0, max=1) + digit.repeat(min=1)
  let number = minus.repeat(min=0, max=1) +
    int +
    frac.repeat(min=0, max=1) +
    exp.repeat(min=0, max=1)
  guard number.execute("-42") is Some(m1) else {
    fail("Expected integer match")
  }
  debug_inspect(
    m1,
    content=(
      #|{
      #|  input: <StringView: "-42">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 3]>),
      #|}
    ),
  )
  guard number.execute("3.14159") is Some(m2) else {
    fail("Expected float match")
  }
  debug_inspect(
    m2,
    content=(
      #|{
      #|  input: <StringView: "3.14159">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 7]>),
      #|}
    ),
  )
  guard number.execute("6.022e23") is Some(m3) else {
    fail("Expected scientific match")
  }
  debug_inspect(
    m3,
    content=(
      #|{
      #|  input: <StringView: "6.022e23">,
      #|  group_names: <ReadOnlyArray: [None]>,
      #|  result: MatchResult(<FixedArray: [0, 8]>),
      #|}
    ),
  )
}

///|
test "add/with_any_quantifier" {
  let re1 = re".*?\."
  let re2 = re1 + @string.Regex::string(" ")
  guard re1.execute("abc.") is Some(_) else { fail("Expected match") }
  guard re2.execute("abc. ") is Some(_) else { fail("Expected match") }
}

///|
test "add/with_any_quantifier_and_empty_wrappers" {
  let empty = @string.Regex::string("")
  let re = empty + re".*?\." + empty + @string.Regex::string(" ")
  guard re.execute("abc. ") is Some(m) else { fail("Expected match") }
  inspect(m.content(), content="abc. ")
}

///|
test "should_raise" {
  for pattern in ["[-a]", "[^-a]", "[a-]"] {
    try @string.Regex(pattern) catch {
      _ => ()
    } noraise {
      _ => fail("expected error for pattern \{pattern}")
    }
  }
}

///|
test "escaped_dash_in_char_class" {
  let regex = re"[a\-z]"
  inspect(regex.execute("a-z") is Some(_), content="true")
  inspect(regex.execute("b") is Some(_), content="false")
  inspect(regex.execute("-") is Some(_), content="true")
  inspect(regex.execute("a") is Some(_), content="true")
  inspect(regex.execute("z") is Some(_), content="true")
}

///|
test "capture/simple_named_group" {
  let digit = re"[[:digit:]]+".capture("number")
  let regex = @string.Regex::string("ID: ") + digit
  guard regex.execute("ID: 12345") is Some(m) else { fail("Expected match") }
  inspect(m.content(), content="ID: 12345")
  debug_inspect(
    m.named_group("number"),
    content=(
      #|Some(<StringView: "12345">)
    ),
  )
}

///|
test "capture/email_with_named_groups" {
  let user = re"[[:alpha:]]+".capture("user")
  let domain = re"[[:alpha:]]+".capture("domain")
  let tld = re"[[:alpha:]]+".capture("tld")
  let email = user +
    @string.Regex::string("@") +
    domain +
    @string.Regex::string(".") +
    tld
  guard email.execute("john@example.com") is Some(m) else {
    fail("Expected match")
  }
  inspect(m.content(), content="john@example.com")
  debug_inspect(m.named_group("user"), content="Some(<StringView: \"john\">)")
  debug_inspect(
    m.named_group("domain"),
    content=(
      #|Some(<StringView: "example">)
    ),
  )
  debug_inspect(
    m.named_group("tld"),
    content=(
      #|Some(<StringView: "com">)
    ),
  )
}

// Alternation branches that accept the same character.
//
// When more than one branch can consume the same character, the alternation
// leaves more than one thread behind — two that have finished it where the
// branches are single characters, one finished and one still going where
// they differ in length. A thread that has finished used to be rewritten to
// carry the continuation, and the sequence it sat in then appended that
// continuation a second time, so the text after the alternation had to
// appear twice for the match to succeed. Every case below turns on that,
// and each character is exercised on both sides of the overlap.

///|
test "execute/alternation with an overlapping branch" {
  // The two branches are the same expression, so both accept 'a'.
  guard @string.Regex("(?:a|a)c").execute("ac") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="ac")
  // The continuation must be consumed once, not twice.
  guard @string.Regex("(?:a|a)c").execute("acc") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="ac")
  // ...however long it is.
  guard @string.Regex("(?:a|a)bc").execute("abcbc") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="abc")
}

///|
test "execute/alternation of overlapping character classes" {
  let regex = @string.Regex("(?:[ab]|[bc])x")
  // 'a' comes only from the left branch, 'c' only from the right, and 'b'
  // from both — it is the shared one that used to fail.
  guard regex.execute("ax") is Some(m) else { fail("expected a match") }
  inspect(m.content(), content="ax")
  guard regex.execute("bx") is Some(m) else { fail("expected a match") }
  inspect(m.content(), content="bx")
  guard regex.execute("cx") is Some(m) else { fail("expected a match") }
  inspect(m.content(), content="cx")
  // The same alternation reached through the combinator API.
  let combined = (re"[ab]" | re"[bc]") + re"x"
  guard combined.execute("bx") is Some(m) else { fail("expected a match") }
  inspect(m.content(), content="bx")
}

///|
test "execute/alternation branches of different lengths" {
  // Both branches start with 'a', and they finish at different points.
  guard @string.Regex("(?:a|ab)c").execute("ac") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="ac")
  guard @string.Regex("(?:ab|a)c").execute("abc") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="abc")
  // A span that is not in the language must not be reported: from 0 only
  // `a` applies, so the match can end at 1 or 2 but never at 3.
  guard @string.Regex("(?:.a|a)(?:b|)").execute("abb") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="ab")
}

///|
test "execute/overlapping alternation under a counted repetition" {
  // Each iteration can only take one character here, so the bounds are what
  // decide the length.
  guard @string.Regex("(?:.|ab){2}").execute("aaaaa") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="aa")
  guard @string.Regex("(?:.|ab){2,4}").execute("aaaaa") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="aaaa")
}

///|
test "execute/overlapping alternation keeps anchors and preference" {
  // Anchored: the whole subject has to be consumed exactly once.
  guard @string.Regex("^(?:a|a)c$").execute("ac") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="ac")
  inspect(@string.Regex("^(?:a|a)c$").execute("acc") is None, content="true")
  // Preference survives the overlap: the greedy branch wins the character
  // and the lazy one yields it, and the capture reports which.
  guard @string.Regex("(?:(a+)|a)(a*)").execute("aaa") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="aaa")
  debug_inspect(
    m.group(1),
    content=(
      #|Some(<StringView: "aaa">)
    ),
  )
  guard @string.Regex("(?:(a+?)|a)(a*)").execute("aaa") is Some(m) else {
    fail("expected a match")
  }
  inspect(m.content(), content="aaa")
  debug_inspect(
    m.group(1),
    content=(
      #|Some(<StringView: "a">)
    ),
  )
  // The left branch is preferred where both accept the character.
  guard @string.Regex("(?:(a)|(a))b").execute("ab") is Some(m) else {
    fail("expected a match")
  }
  debug_inspect(
    m.group(1),
    content=(
      #|Some(<StringView: "a">)
    ),
  )
  debug_inspect(m.group(2), content="None")
}

// Each character can finish the current iteration or leave its optional
// suffix pending. Those paths converge to the same future under differently
// nested `Seq` wrappers; without global deduplication the engine retains one
// thread per partition of the input and grows exponentially.

///|
test "execute/variable-length repetition keeps a bounded thread set" {
  let subject = "a".repeat(1000)
  for
    regex in [
      @string.Regex("^(?:.a?)*$"),
      re"^(?:.a?)*$",
      Regex("^(?:.a?b?)*$"),
      Regex("^(?:.a?)+$"),
      Regex("^(?:.a?){2,}$"),
      Regex("^(?:.a?){2,}?$"),
    ] {
    guard regex.execute(subject) is Some(m) else { fail("expected a match") }
    assert_eq(m.content().length(), subject.length())
  }
}

///|
test "capture/multiple_captures_same_pattern" {
  let word = re"[[:alpha:]]+"
  let first = word.capture("first")
  let second = word.capture("second")
  let regex = first + @string.Regex::string(" ") + second
  guard regex.execute("hello world") is Some(m) else { fail("Expected match") }
  debug_inspect(
    m.named_group("first"),
    content=(
      #|Some(<StringView: "hello">)
    ),
  )
  debug_inspect(
    m.named_group("second"),
    content=(
      #|Some(<StringView: "world">)
    ),
  )
}

///|
test "very long literal patterns compile without deep recursion" {
  // Regression: sequence translation and expression copying used to recurse
  // once per element, overflowing the stack on the JS/wasm backends.
  let sb = StringBuilder()
  let mut seed = 7
  for _ in 0..<100000 {
    seed = seed * 1103515245 + 12345
    sb.write_char(
      ('a'.to_int() + ((seed >> 16) & 0x7FFF) % 26).unsafe_to_char(),
    )
  }
  let literal = sb.to_string()
  let re = @string.Regex::string(literal)
  guard re.execute("x" + literal + "x") is Some(m) else {
    fail("Expected match")
  }
  inspect(m.content().length(), content="100000")
  let twice = re.repeat(min=2, max=2)
  guard twice.execute(literal + literal) is Some(m2) else {
    fail("Expected match")
  }
  inspect(m2.content().length(), content="200000")
}

///|
test "matches that need more than 2047 live capture slots are found" {
  // Regression: the packed state id reserved 11 bits for the capture slot.
  // Every start position of a long literal run needs its own slot for the
  // group-0 start mark, so this pattern needed slot 2048 and the match was
  // silently lost (release) or `debug_assert` fired (debug).
  let re = @string.Regex::unsafe_from_string("(a)(?:a{256}){9}")
  guard re.execute("a".repeat(2400)) is Some(m) else { fail("Expected match") }
  inspect(m.before().length(), content="0")
  inspect(m.content().length(), content="2305")
  debug_inspect(
    m.group(1),
    content=(
      #|Some(<StringView: "a">)
    ),
  )
}

///|
test "character classes are stored with merged intervals" {
  // Regression: union of `a`, `d`, then `b` used to leave `a` and `b` as two
  // touching intervals, `[(97, 97), (98, 98), (100, 100)]`, which the
  // compiler then turned into redundant symbol classes. (Only runtime-parsed
  // patterns reach this path; `re"..."` literals are lowered at compile time.)
  let regex = @string.Regex::unsafe_from_string("[adb]")
  debug_inspect(regex, content="<Regex: Char([(97, 98), (100, 100)])>")
  let ranges = @string.Regex::unsafe_from_string("[x-zu-wa-c]")
  debug_inspect(ranges, content="<Regex: Char([(97, 99), (117, 122)])>")
}

///|
test "a match stays valid after the next search" {
  let regex = re"(a)|(b)"
  guard regex.execute("xa") is Some(first) else { fail("expected a match") }
  guard regex.execute("b") is Some(second) else { fail("expected a match") }
  inspect(first.group(1) is Some(_), content="true")
  inspect(first.group(2) is Some(_), content="false")
  inspect(second.group(1) is Some(_), content="false")
  inspect(second.group(2) is Some(_), content="true")
}

///|
test "internal_search reuses its offsets" {
  let regex = re"(a)|(b)"
  guard regex.internal_search("xa") is Some(offsets) else {
    fail("expected a match")
  }
  debug_inspect(offsets, content="<FixedArray: [1, 2, 1, 2, -1, -1]>")
  guard regex.internal_search("b") is Some(next) else {
    fail("expected a match")
  }
  assert_true(physical_equal(offsets, next))
  debug_inspect(offsets, content="<FixedArray: [0, 1, -1, -1, 0, 1]>")
  assert_true(regex.internal_search("c") is None)
}

///|
test "named_group/reused_across_combinators" {
  // Alternation reusing the same group name across branches.
  let alt_re = @string.Regex("(?<x>a)") | Regex("(?<x>b)")
  guard alt_re.execute("a") is Some(m1) else { fail("expected match") }
  debug_inspect(m1.named_group("x"), content="Some(<StringView: \"a\">)")
  guard alt_re.execute("b") is Some(m2) else { fail("expected match") }
  debug_inspect(m2.named_group("x"), content="Some(<StringView: \"b\">)")
  assert_true(alt_re.execute("c") is None)

  // Capture combinator reusing the same group name across branches.
  let cap_alt = re"a".capture("x") | re"b".capture("x")
  guard cap_alt.execute("b") is Some(m3) else { fail("expected match") }
  debug_inspect(m3.named_group("x"), content="Some(<StringView: \"b\">)")

  // Empty capture in a later branch must return Some("") rather than None.
  let anchored_opt = @string.Regex("^(?<x>a)$") | Regex("^(?<x>b?)$")
  guard anchored_opt.execute("") is Some(m4) else { fail("expected match") }
  debug_inspect(m4.named_group("x"), content="Some(<StringView: \"\">)")
  guard anchored_opt.execute("b") is Some(m5) else { fail("expected match") }
  debug_inspect(m5.named_group("x"), content="Some(<StringView: \"b\">)")
  let unanchored_opt = @string.Regex("(?<x>a)") | Regex("(?<x>b?)")
  guard unanchored_opt.execute("z") is Some(m6) else { fail("expected match") }
  debug_inspect(m6.named_group("x"), content="Some(<StringView: \"\">)")

  // Sequence `+` where the first same-named group did not participate.
  let opt_seq = re"a".capture("x").repeat(min=0, max=1) + re"b".capture("x")
  guard opt_seq.execute("b") is Some(m7) else { fail("expected match") }
  debug_inspect(m7.named_group("x"), content="Some(<StringView: \"b\">)")
  guard opt_seq.execute("ab") is Some(m8) else { fail("expected match") }
  debug_inspect(m8.named_group("x"), content="Some(<StringView: \"a\">)")

  // Sequence `+` where both same-named groups participate keeps the first.
  let both_seq = @string.Regex("(?<x>a)") + Regex("(?<x>b)")
  guard both_seq.execute("ab") is Some(m9) else { fail("expected match") }
  debug_inspect(m9.named_group("x"), content="Some(<StringView: \"a\">)")

  // Nested capture with the same name keeps the outer participating group.
  let nested_cap = (re"a".capture("x") + re"b").capture("x")
  guard nested_cap.execute("ab") is Some(m10) else { fail("expected match") }
  debug_inspect(m10.named_group("x"), content="Some(<StringView: \"ab\">)")

  // Missing group name still returns None.
  assert_true(alt_re.execute("b").unwrap().named_group("missing") is None)

  // `last_index`, `find`, and `replace_by` with reused named groups.
  guard alt_re.execute("ab", last_index=1) is Some(m11) else {
    fail("expected match")
  }
  debug_inspect(m11.named_group("x"), content="Some(<StringView: \"b\">)")
  let found = alt_re.find("ba").map(m => m.named_group("x").unwrap()).collect()
  debug_inspect(found, content="[<StringView: \"b\">, <StringView: \"a\">]")
  let replaced = alt_re.replace_by("ba", m => {
    let g = m.named_group("x").unwrap()
    "[\{g}]"
  })
  inspect(replaced, content="[b][a]")

  // Supplementary Unicode characters in reused named groups.
  let unicode_alt = @string.Regex("(?<x>😀)") | Regex("(?<x>𠮷)")
  guard unicode_alt.execute("𠮷") is Some(m12) else { fail("expected match") }
  debug_inspect(m12.named_group("x"), content="Some(<StringView: \"𠮷\">)")

  // Case-insensitive groups combined with `|` reusing a group name.
  let ci_alt = @string.Regex("(?i:(?<x>abc))") | Regex("(?i:(?<x>def))")
  guard ci_alt.execute("DEF") is Some(m13) else { fail("expected match") }
  debug_inspect(m13.named_group("x"), content="Some(<StringView: \"DEF\">)")
}

///|
test "deep alternation and sequence chains compile without stack overflow" {
  // Unanchored 6000-way alternation built via `|` (with supplementary char).
  let mut alt = @string.Regex::string("w0😀;")
  for i in 1..<6000 {
    alt = alt | @string.Regex::string("w\{i};")
  }
  guard alt.execute("...w5999;...") is Some(m1) else { fail("expected match") }
  inspect(m1.content(), content="w5999;")
  assert_true(alt.execute("...w6000;...") is None)

  // Wide alternation where branches reuse a named capture group.
  let mut cap_alt = @string.Regex::string("c0;").capture("tag")
  for i in 1..<6000 {
    cap_alt = cap_alt | @string.Regex::string("c\{i};").capture("tag")
  }
  guard cap_alt.execute("...c5999;...") is Some(m_cap) else {
    fail("expected match")
  }
  debug_inspect(
    m_cap.named_group("tag"),
    content="Some(<StringView: \"c5999;\">)",
  )

  // Anchored 6000-way alternation (all branches anchored -> exercises full is_anchored).
  let anchor = re"^"
  let mut anchored = anchor + @string.Regex::string("k0;")
  for i in 1..<6000 {
    anchored = anchored | (anchor + @string.Regex::string("k\{i};"))
  }
  guard anchored.execute("k5999;") is Some(m2) else { fail("expected match") }
  inspect(m2.content(), content="k5999;")
  assert_true(anchored.execute("xk5999;") is None)

  // 5000 chained `+` sequences.
  let mut seq = @string.Regex::string("a")
  for _ in 1..<5000 {
    seq = seq + @string.Regex::string("a")
  }
  guard seq.execute("b" + "a".repeat(5000) + "c") is Some(m3) else {
    fail("expected match")
  }
  inspect(m3.content().length(), content="5000")

  // 5000 alternating `+` and `|` nesting layers.
  let mut mixed = @string.Regex::string("z")
  for _ in 0..<5000 {
    mixed = (mixed + @string.Regex::string("a")) | @string.Regex::string("b")
  }
  guard mixed.execute("b") is Some(m4) else { fail("expected match") }
  inspect(m4.content(), content="b")

  // Large parsed `(?i:...)` alternation exercises `pattern_map_char`.
  let ci_sb = StringBuilder()
  ci_sb.write_string("(?i:i0;")
  for i in 1..<5000 {
    ci_sb.write_string("|i\{i};")
  }
  ci_sb.write_string(")")
  let ci_re = @string.Regex(ci_sb.to_string())
  guard ci_re.execute("I4999;") is Some(m5) else { fail("expected match") }
  inspect(m5.content(), content="I4999;")
}
