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
fn repair_utf16(text : String) -> String {
  let units = text.code_unit_iter().collect()
  let out = StringBuilder(capacity=2 * units.length())
  let mut i = 0
  while i < units.length() {
    let unit = units[i]
    if unit.is_leading_surrogate() &&
      i + 1 < units.length() &&
      units[i + 1].is_trailing_surrogate() {
      let cp = 0x10000 +
        ((unit.to_int() - 0xD800) << 10) +
        (units[i + 1].to_int() - 0xDC00)
      out.write_char(cp.unsafe_to_char())
      i += 2
    } else if unit.is_leading_surrogate() || unit.is_trailing_surrogate() {
      out.write_char('\u{FFFD}')
      i += 1
    } else {
      out.write_char(unit.to_int().unsafe_to_char())
      i += 1
    }
  }
  out.to_string()
}

///|
fn is_valid_encoded_query(s : String) -> Bool {
  let len = s.length()
  let mut i = 0
  while i < len {
    let c = s.unsafe_get(i).to_int()
    if (c >= 'A' && c <= 'Z') ||
      (c >= 'a' && c <= 'z') ||
      (c >= '0' && c <= '9') ||
      c == '-' ||
      c == '.' ||
      c == '_' ||
      c == '~' ||
      c == '+' ||
      c == '&' ||
      c == '=' {
      i += 1
    } else if c == '%' && i + 2 < len {
      let h1 = s.unsafe_get(i + 1).to_int()
      let h2 = s.unsafe_get(i + 2).to_int()
      let ok1 = (h1 >= '0' && h1 <= '9') || (h1 >= 'A' && h1 <= 'F')
      let ok2 = (h2 >= '0' && h2 <= '9') || (h2 >= 'A' && h2 <= 'F')
      if !ok1 || !ok2 {
        return false
      }
      i += 3
    } else {
      return false
    }
  }
  true
}

///|
fn has_dot_segment(path : String) -> Bool {
  let len = path.length()
  let mut start = 0
  while start <= len {
    let mut end = start
    while end < len && path.unsafe_get(end) != '/' {
      end += 1
    }
    let seg_len = end - start
    if (seg_len == 1 && path.unsafe_get(start) == '.') ||
      (
        seg_len == 2 &&
        path.unsafe_get(start) == '.' &&
        path.unsafe_get(start + 1) == '.'
      ) {
      return true
    }
    if end == len {
      break
    }
    start = end + 1
  }
  false
}

///|
#derive(@debug.Debug)
priv struct SpikyQueryText(String)

///|
let query_alphabet : ReadOnlyArray[Int32] = [
  'a', 'Z', '0', '-', '.', '_', '~', ' ', '+', '%', '&', '=', ';', '/', '?', '#',
  'é', '中', 0xD800, 0xDC00, 0x1F319,
]

///|
impl @quickcheck.Arbitrary for SpikyQueryText with fn arbitrary(size, state) {
  let len = if size <= 0 { 0 } else { state.next_positive_int() % (size + 1) }
  let out = StringBuilder()
  for _ in 0..<len {
    let cu = query_alphabet[state.next_positive_int() % query_alphabet.length()]
    out.write_char(cu.unsafe_to_char())
  }
  SpikyQueryText(out.to_string())
}

///|
impl @shrink.Shrink for SpikyQueryText with fn shrink(self) {
  let units = self.0.code_unit_iter().collect()
  let candidates : Array[SpikyQueryText] = []
  for i in 0..<units.length() {
    let out = StringBuilder()
    for j in 0..<units.length() {
      if j != i {
        out.write_char(units[j].to_int().unsafe_to_char())
      }
    }
    candidates.push(SpikyQueryText(out.to_string()))
  }
  candidates.iter()
}

///|
let unreserved_chars : ReadOnlyArray[Char] = [
  'a', 'b', 'Z', '0', '9', '-', '.', '_', '~',
]

///|
let pchar_tokens : ReadOnlyArray[String] = [
  "a", "b", "0", "-", ".", "..", "_", "~", ":", "@", "!", "$", "&", "'", "=", "+",
  "%20", "%2F", "%E4%B8%AD",
]

///|
fn gen_from_tokens(
  tokens : ReadOnlyArray[String],
  max_len : Int32,
  state : @splitmix.RandomState,
) -> String {
  let n = if max_len <= 0 {
    0
  } else {
    state.next_positive_int() % (max_len + 1)
  }
  let buf = StringBuilder()
  for _ in 0..<n {
    buf.write_string(tokens[state.next_positive_int() % tokens.length()])
  }
  buf.to_string()
}

///|
fn gen_scheme(state : @splitmix.RandomState) -> String {
  let first_chars : ReadOnlyArray[Char] = ['a', 'h', 'H', 's', 'f', 'M']
  let rest_chars : ReadOnlyArray[Char] = [
    'a', 't', 'p', 'S', '0', '+', '-', '.',
  ]
  let len = 1 + state.next_positive_int() % 6
  let buf = StringBuilder()
  buf.write_char(first_chars[state.next_positive_int() % first_chars.length()])
  for _ in 1..<len {
    buf.write_char(rest_chars[state.next_positive_int() % rest_chars.length()])
  }
  buf.to_string()
}

///|
fn gen_host(state : @splitmix.RandomState) -> String {
  match state.next_positive_int() % 6 {
    0 => ""
    1 => "[::1]"
    2 => "[fe80::1%25en0]"
    3 => "[::ffff:192.0.2.1]"
    4 => {
      let buf = StringBuilder()
      let n = 1 + state.next_positive_int() % 6
      for _ in 0..<n {
        buf.write_char(
          unreserved_chars[state.next_positive_int() % unreserved_chars.length()],
        )
      }
      buf.to_string()
    }
    _ => "hello.%E4%B8%96%E7%95%8C.com"
  }
}

///|
fn gen_port(state : @splitmix.RandomState) -> UInt16? {
  match state.next_positive_int() % 4 {
    0 => None
    1 => Some(0)
    2 => Some(65535)
    _ => Some((state.next_positive_int() % 65536).to_uint16())
  }
}

///|
fn gen_path(
  has_scheme : Bool,
  has_host : Bool,
  size : Int32,
  state : @splitmix.RandomState,
) -> String {
  let segs = if size <= 0 { 0 } else { state.next_positive_int() % 5 }
  if segs == 0 {
    return if state.next_positive_int() % 2 == 0 { "" } else { "/" }
  }
  let buf = StringBuilder()
  if has_host || state.next_positive_int() % 2 == 0 {
    buf.write_char('/')
  }
  for i in 0..<segs {
    if i > 0 {
      buf.write_char('/')
    }
    let seg = gen_from_tokens(pchar_tokens, 3, state)
    // Avoid ':' in first segment of a schemeless relative-path reference.
    if i == 0 && !has_scheme && !has_host && buf.to_string().length() == 0 {
      if seg.contains(":") {
        buf.write_string("seg")
      } else {
        buf.write_string(seg)
      }
    } else {
      buf.write_string(seg)
    }
  }
  let p = buf.to_string()
  if !has_host && p.has_prefix("//") {
    "/." + p
  } else {
    p
  }
}

///|
#derive(@debug.Debug)
priv struct GenUrl(@url.Url)

///|
impl @quickcheck.Arbitrary for GenUrl with fn arbitrary(size, state) {
  let scheme : String? = if state.next_positive_int() % 3 == 0 {
    None
  } else {
    Some(gen_scheme(state))
  }
  let host : String? = if state.next_positive_int() % 3 == 0 {
    None
  } else {
    Some(gen_host(state))
  }
  let port : UInt16? = match host {
    None => None
    Some(_) => gen_port(state)
  }
  let user_tokens : ReadOnlyArray[String] = ["a", "0", "-", "%20", "%40", "!"]
  let userinfo : (String, String?)? = match host {
    None => None
    Some(_) =>
      match state.next_positive_int() % 4 {
        0 => None
        1 => Some((gen_from_tokens(user_tokens, 3, state), None))
        2 => Some((gen_from_tokens(user_tokens, 3, state), Some("")))
        _ =>
          Some(
            (
              gen_from_tokens(user_tokens, 3, state),
              Some(gen_from_tokens(user_tokens, 3, state) + ":x"),
            ),
          )
      }
  }
  let path = gen_path(scheme is Some(_), host is Some(_), size, state)
  let qf_tokens : ReadOnlyArray[String] = [
    "a", "=", "1", "&", "/", "?", "%20", "+",
  ]
  let query : String? = match state.next_positive_int() % 3 {
    0 => None
    1 => Some("")
    _ => Some(gen_from_tokens(qf_tokens, 4, state))
  }
  let fragment : String? = match state.next_positive_int() % 3 {
    0 => None
    1 => Some("")
    _ => Some(gen_from_tokens(qf_tokens, 4, state))
  }
  GenUrl(try! Url(scheme?, userinfo?, host?, port?, path~, query?, fragment?))
}

///|
impl @shrink.Shrink for GenUrl with fn shrink(self) {
  let u = self.0
  let out : Array[GenUrl] = []
  if u.fragment is Some(_) {
    out.push(
      GenUrl(
        Url(
          scheme?=u.scheme,
          userinfo?=u.userinfo,
          host?=u.host,
          port?=u.port,
          path=u.path,
          query?=u.query,
        ),
      ),
    ) catch {
      _ => ()
    }
  }
  if u.query is Some(_) {
    out.push(
      GenUrl(
        Url(
          scheme?=u.scheme,
          userinfo?=u.userinfo,
          host?=u.host,
          port?=u.port,
          path=u.path,
          fragment?=u.fragment,
        ),
      ),
    ) catch {
      _ => ()
    }
  }
  if u.userinfo is Some(_) {
    out.push(
      GenUrl(
        Url(
          scheme?=u.scheme,
          host?=u.host,
          port?=u.port,
          path=u.path,
          query?=u.query,
          fragment?=u.fragment,
        ),
      ),
    ) catch {
      _ => ()
    }
  }
  if u.port is Some(_) {
    out.push(
      GenUrl(
        Url(
          scheme?=u.scheme,
          userinfo?=u.userinfo,
          host?=u.host,
          path=u.path,
          query?=u.query,
          fragment?=u.fragment,
        ),
      ),
    ) catch {
      _ => ()
    }
  }
  out.iter()
}

///|
#derive(@debug.Debug)
priv struct GenAbsUrl(@url.Url)

///|
impl @quickcheck.Arbitrary for GenAbsUrl with fn arbitrary(size, state) {
  let g : GenUrl = @quickcheck.Arbitrary::arbitrary(size, state)
  let u = match g.0.scheme {
    Some(_) => g.0
    None =>
      try! Url(
        scheme="http",
        userinfo?=g.0.userinfo,
        host?=g.0.host,
        port?=g.0.port,
        path=g.0.path,
        query?=g.0.query,
        fragment?=g.0.fragment,
      )
  }
  GenAbsUrl(u)
}

///|
impl @shrink.Shrink for GenAbsUrl

///|
#derive(@debug.Debug)
priv struct FuzzUrlCandidate(String)

///|
impl @quickcheck.Arbitrary for FuzzUrlCandidate with fn arbitrary(size, state) {
  let buf = StringBuilder()
  if state.next_positive_int() % 2 == 0 {
    buf.write_string(gen_scheme(state))
    buf.write_char(':')
  }
  if state.next_positive_int() % 2 == 0 {
    buf.write_string("//")
    if state.next_positive_int() % 3 == 0 {
      buf.write_string(gen_from_tokens(pchar_tokens, 2, state))
      buf.write_char('@')
    }
    buf.write_string(gen_host(state))
  }
  // Occasionally inject invalid chars so both valid and invalid branches are hit.
  let fuzz_tokens : ReadOnlyArray[String] = [
    "/", "a", ".", "..", ":", "%20", "%zz", " ", "?", "#", "[", "]",
  ]
  buf.write_string(gen_from_tokens(fuzz_tokens, size % 6 + 1, state))
  FuzzUrlCandidate(buf.to_string())
}

///|
impl @shrink.Shrink for FuzzUrlCandidate

///|
test "property: encode_query produces valid form chars and round-trips" {
  @quickcheck.check(
    (pairs : Array[(SpikyQueryText, SpikyQueryText)]) => {
      let clean : Array[(String, String)] = []
      for p in pairs {
        clean.push((repair_utf16(p.0.0), repair_utf16(p.1.0)))
      }
      let encoded = @url.encode_query(clean)
      if !is_valid_encoded_query(encoded) {
        return false
      }
      let decoded = @url.decode_query(encoded) catch { _ => return false }
      decoded == clean
    },
    count=300,
  )
}

///|
test "property: every Url round-trips through parse, to_string, and redacted" {
  @quickcheck.check(
    (g : GenUrl) => {
      let u = g.0
      let reparsed = @url.parse(u.to_string()) catch { _ => return false }
      let redacted = @url.parse(u.redacted()) catch { _ => return false }
      reparsed == u &&
      reparsed.hash() == u.hash() &&
      redacted.to_string() == u.redacted()
    },
    count=400,
  )
}

///|
test "property: resolve_reference algebraic and RFC 3986 invariants" {
  @quickcheck.check(
    (pair : (GenAbsUrl, GenUrl)) => {
      let (base_wrap, ref_wrap) = pair
      let base = base_wrap.0
      let reference = ref_wrap.0
      let resolved = base.resolve_reference(reference)
      // 1. Always round-trips through parse.
      let reparsed = @url.parse(resolved.to_string()) catch {
        _ => return false
      }
      if reparsed != resolved {
        return false
      }
      // 2. Fragment always equals reference's fragment (RFC 3986 §5.2.2).
      if resolved.fragment != reference.fragment {
        return false
      }
      // 3. Resolving empty reference gives base without its fragment.
      let empty = try! @url.Url()
      let base_no_frag = try! @url.Url(
        scheme?=base.scheme,
        userinfo?=base.userinfo,
        host?=base.host,
        port?=base.port,
        path=base.path,
        query?=base.query,
      )
      if base.resolve_reference(empty) != base_no_frag {
        return false
      }
      // 4. Absolute reference ignores base completely.
      if reference.scheme is Some(_) {
        let other_base = try! @url.parse("https://other.invalid/x/y")
        if resolved != other_base.resolve_reference(reference) {
          return false
        }
      }
      // 5. Idempotence: once dot-segments have been normalized (any reference
      //    with scheme, host, or non-empty path), resolving again is unchanged;
      //    and for any reference (even "" on a non-normalized base), applying
      //    resolve_reference twice reaches a fixed point.
      let again = base.resolve_reference(resolved)
      if reference.scheme is Some(_) ||
        reference.host is Some(_) ||
        reference.path.length() > 0 {
        if again != resolved {
          return false
        }
      } else if base.resolve_reference(again) != again {
        return false
      }
      // 6. When target has authority and reference was non-empty, dot segments
      //    were removed.
      if resolved.host is Some(_) && reference.path.length() > 0 {
        if has_dot_segment(resolved.path) {
          return false
        }
      }
      true
    },
    count=400,
  )
}

///|
test "property: structural parse fuzzing hits valid URLs and round-trips" {
  let mut valid_count = 0
  @quickcheck.check(
    (input : FuzzUrlCandidate) => {
      try @url.parse(input.0) catch {
        _ => true
      } noraise {
        u => {
          valid_count += 1
          let reparsed = @url.parse(u.to_string()) catch { _ => return false }
          reparsed == u && reparsed.hash() == u.hash()
        }
      }
    },
    count=500,
  )
  assert_true(valid_count > 50)
}

///|
test "property: decode_query fuzzing never panics and re-encodes cleanly" {
  @quickcheck.check(
    (input : SpikyQueryText) => {
      try @url.decode_query(input.0) catch {
        _ => true
      } noraise {
        pairs => {
          let reencoded = @url.encode_query(pairs)
          let redecoded = @url.decode_query(reencoded) catch {
            _ => return false
          }
          let repaired : Array[(String, String)] = []
          for p in pairs {
            repaired.push((repair_utf16(p.0), repair_utf16(p.1)))
          }
          redecoded == repaired
        }
      }
    },
    count=400,
  )
}

///|
/// Textbook RFC 3986 §5.2.4 `remove_dot_segments` operating on Strings, used as
/// an independent reference oracle for `resolve_reference`.
fn oracle_remove_dot_segments(input : String) -> String {
  let mut inp : StringView = input
  let out : Array[String] = []
  while !inp.is_empty() {
    if inp.has_prefix("../") {
      inp = inp.unsafe_view(start=3, end=inp.length())
    } else if inp.has_prefix("./") {
      inp = inp.unsafe_view(start=2, end=inp.length())
    } else if inp.has_prefix("/./") {
      inp = "/" + inp.unsafe_view(start=3, end=inp.length()).to_owned()
    } else if inp == "/." {
      inp = "/"
    } else if inp.has_prefix("/../") {
      ignore(out.pop())
      inp = "/" + inp.unsafe_view(start=4, end=inp.length()).to_owned()
    } else if inp == "/.." {
      ignore(out.pop())
      inp = "/"
    } else if inp == "." || inp == ".." {
      inp = ""
    } else {
      let search_start = if inp.has_prefix("/") { 1 } else { 0 }
      let rest = inp.unsafe_view(start=search_start, end=inp.length())
      let seg_end = match rest.find_code_unit('/') {
        Some(rel) => search_start + rel
        None => inp.length()
      }
      out.push(inp.unsafe_view(start=0, end=seg_end).to_owned())
      inp = inp.unsafe_view(start=seg_end, end=inp.length())
    }
  }
  let buf = StringBuilder()
  for seg in out {
    buf.write_string(seg)
  }
  buf.to_string()
}

///|
#derive(@debug.Debug)
priv struct DotPath(String)

///|
let dot_path_tokens : ReadOnlyArray[String] = [
  "a", "b", "c", ".", "..", ".a", "a.", "..b", "",
]

///|
impl @quickcheck.Arbitrary for DotPath with fn arbitrary(size, state) {
  let n = 1 +
    state.next_positive_int() % (if size < 1 { 1 } else { size.min(6) })
  let buf = StringBuilder()
  for i in 0..<n {
    if i > 0 {
      buf.write_char('/')
    }
    buf.write_string(
      dot_path_tokens[state.next_positive_int() % dot_path_tokens.length()],
    )
  }
  DotPath(buf.to_string())
}

///|
impl @quickcheck.Shrink for DotPath with fn shrink(_) {
  Iter::empty()
}

///|
test "property: resolve_reference matches RFC 3986 merge + remove_dot_segments oracle" {
  @quickcheck.check(
    (pair : (Bool, DotPath, DotPath)) => {
      let (has_host, base_dp, ref_dp) = pair
      let base_path = if has_host {
        if base_dp.0.is_empty() {
          ""
        } else {
          "/" + base_dp.0
        }
      } else if base_dp.0.has_prefix("//") {
        "a/" + base_dp.0
      } else {
        base_dp.0
      }
      let ref_path = if ref_dp.0.has_prefix("//") {
        "x/" + ref_dp.0
      } else {
        ref_dp.0
      }
      let base = try! @url.Url(
        scheme="http",
        host?=if has_host { Some("a") } else { None },
        path=base_path,
      )
      let reference = try! @url.Url(path=ref_path)
      let resolved = base.resolve_reference(reference)
      let raw_expected = if ref_path.is_empty() {
        base_path
      } else if ref_path.has_prefix("/") {
        oracle_remove_dot_segments(ref_path)
      } else {
        let merged = if has_host && base_path.is_empty() {
          "/" + ref_path
        } else {
          match base_path.rev_find_code_unit('/') {
            Some(idx) =>
              base_path.unsafe_view(start=0, end=idx + 1).to_owned() + ref_path
            None => ref_path
          }
        }
        oracle_remove_dot_segments(merged)
      }
      let expected = if !has_host && raw_expected.has_prefix("//") {
        "/." + raw_expected
      } else {
        raw_expected
      }
      resolved.path == expected
    },
    count=500,
  )
}
