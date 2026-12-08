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
/// A parsed RFC 3986 URL (technically, a URI reference).
///
/// Every component is stored in its wire (percent-encoded) form, with `scheme`
/// normalized to ASCII lowercase and `port` parsed as a `UInt16` (empty ports
/// such as `http://x:/` normalize to `None` per RFC 3986 §6.2.3). Consequently:
///
/// - `parse(u.to_string())` always produces an equal `Url`.
/// - Presence of empty components is preserved faithfully (`http://x?` vs
///   `http://x`, `http://x#` vs `http://x`, `file:///p` vs `file:/p`).
/// - Equality (`Eq`) and hashing (`Hash`) compare the wire-form components
///   directly (after scheme lowercasing and port parsing); they do not perform
///   RFC 3986 §6 normalization such as host case folding, default-port removal,
///   or percent-encoding normalization.
///
/// Security note: `Show::to_string` (and string interpolation `\{u}`) emits
/// the full wire URL including any password in `userinfo`. Use `Url::redacted`
/// or `@debug.Debug` when logging URLs. Note that `redacted` only masks the
/// password portion of `userinfo`, not tokens placed in the username or query
/// string.
///
/// To percent-decode individual path segments or userinfo values, use
/// `@encoding/percent.decode`. To parse or format `application/x-www-form-urlencoded`
/// query strings, use `decode_query` and `encode_query`.
#derive(Eq, Hash)
pub struct Url {
  /// Lowercased scheme (for example `Some("https")`), or `None` for a relative reference.
  scheme : String?
  /// Wire-form `(username, password)` pair if userinfo is present.
  userinfo : (String, String?)?
  /// Wire-form RFC 3986 host without port (for example `Some("example.com")`
  /// or `Some("[::1]")`), `Some("")` for an empty authority (as in
  /// `file:///path`), or `None` when no authority is present.
  host : String?
  /// Optional TCP/UDP port (`0..=65535`), or `None` when absent or empty.
  port : UInt16?
  /// Wire-form path (always present; may be `""`).
  path : String
  /// Wire-form query without the leading `'?'`, or `None` when absent.
  query : String?
  /// Wire-form fragment without the leading `'#'`, or `None` when absent.
  fragment : String?
}

///|
#derive(@debug.Debug)
priv enum UrlDebug {
  Url(String)
}

///|
/// Renders the URL for debugging with any password redacted as `"xxxxx"`.
pub impl @debug.Debug for Url with fn to_repr(self) {
  Repr(UrlDebug::Url(self.redacted()))
}

///|
fn first_segment_has_colon(path : StringView) -> Bool {
  let end = match path.find_code_unit('/') {
    Some(idx) => idx
    None => path.length()
  }
  path.unsafe_view(start=0, end~).contains_code_unit(':')
}

///|
/// Constructs a validated RFC 3986 `Url` from wire-form components.
///
/// Raises `Malformed` if any component contains disallowed characters, invalid
/// percent-escapes, or violates RFC 3986 structural invariants (such as
/// `userinfo` or `port` without `host`, a non-empty relative path with a
/// `host`, a `//` path without a `host`, or a `:` in the first path segment
/// without a scheme). `scheme` is normalized to ASCII lowercase.
pub fn Url::Url(
  scheme? : String,
  userinfo? : (String, String?),
  host? : String,
  port? : UInt16,
  path~ : String = "",
  query? : String,
  fragment? : String,
) -> Url raise Malformed {
  let normalized_scheme = match scheme {
    None => None
    Some(s) => Some(validate_and_lower_scheme(s))
  }
  match userinfo {
    None => ()
    Some((user, pass)) => {
      if host is None {
        raise UserinfoWithoutHost
      }
      validate_userinfo_part(user, allow_colon=false)
      match pass {
        None => ()
        Some(p) => validate_userinfo_part(p, allow_colon=true)
      }
    }
  }
  if port is Some(_) && host is None {
    raise PortWithoutHost
  }
  match host {
    None => ()
    Some(h) => validate_host(h)
  }
  validate_path_chars(path)
  // Enforce RFC 3986 §3.3 & §4.2 structural path invariants so `to_string`
  // always round-trips through `parse` without authority or scheme confusion.
  match host {
    Some(_) =>
      if !path.is_empty() && !path.has_prefix("/") {
        raise InvalidPath
      }
    None => {
      if path.has_prefix("//") {
        raise InvalidPath
      }
      if normalized_scheme is None && first_segment_has_colon(path) {
        raise InvalidPath
      }
    }
  }
  match query {
    None => ()
    Some(q) => validate_query_or_fragment(q, is_query=true)
  }
  match fragment {
    None => ()
    Some(f) => validate_query_or_fragment(f, is_query=false)
  }
  { scheme: normalized_scheme, userinfo, host, port, path, query, fragment, }
}

///|
fn Url::estimate_length(self : Url, redact_password~ : Bool) -> Int32 {
  let mut cap = self.path.length()
  match self.scheme {
    Some(s) => cap += s.length() + 1
    None => ()
  }
  match self.host {
    Some(h) => {
      cap += 2 + h.length()
      match self.userinfo {
        Some((user, pass)) => {
          cap += user.length() + 1
          match pass {
            Some(p) => cap += 1 + (if redact_password { 5 } else { p.length() })
            None => ()
          }
        }
        None => ()
      }
      if self.port is Some(_) {
        cap += 6
      }
    }
    None => ()
  }
  match self.query {
    Some(q) => cap += q.length() + 1
    None => ()
  }
  match self.fragment {
    Some(f) => cap += f.length() + 1
    None => ()
  }
  cap
}

///|
fn write_uint16(buf : StringBuilder, n : UInt16) -> Unit {
  let mut v = n.to_int()
  if v == 0 {
    buf.write_char('0')
    return
  }
  let mut div = 10000
  while div > v {
    div = div / 10
  }
  while div > 0 {
    buf.write_char((v / div + '0').unsafe_to_char())
    v = v % div
    div = div / 10
  }
}

///|
fn Url::format_into(
  self : Url,
  buf : StringBuilder,
  redact_password~ : Bool,
) -> Unit {
  match self.scheme {
    None => ()
    Some(s) => {
      buf.write_string(s)
      buf.write_char(':')
    }
  }
  match self.host {
    None => ()
    Some(h) => {
      buf.write_string("//")
      match self.userinfo {
        None => ()
        Some((user, pass)) => {
          buf.write_string(user)
          match pass {
            None => ()
            Some(p) => {
              buf.write_char(':')
              if redact_password {
                buf.write_string("xxxxx")
              } else {
                buf.write_string(p)
              }
            }
          }
          buf.write_char('@')
        }
      }
      buf.write_string(h)
      match self.port {
        None => ()
        Some(p) => {
          buf.write_char(':')
          write_uint16(buf, p)
        }
      }
    }
  }
  buf.write_string(self.path)
  match self.query {
    None => ()
    Some(q) => {
      buf.write_char('?')
      buf.write_string(q)
    }
  }
  match self.fragment {
    None => ()
    Some(f) => {
      buf.write_char('#')
      buf.write_string(f)
    }
  }
}

///|
pub impl Show for Url with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Show for Url with fn to_string(self) {
  let buf = StringBuilder(capacity=self.estimate_length(redact_password=false))
  self.format_into(buf, redact_password=false)
  buf.to_string()
}

///|
/// Formats the URL as a string, replacing any password in `userinfo` with
/// `"xxxxx"` so credentials are not leaked into logs.
///
/// Only the password part of `userinfo` is redacted; tokens in the username or
/// query string are left unchanged.
pub fn Url::redacted(self : Url) -> String {
  let buf = StringBuilder(capacity=self.estimate_length(redact_password=true))
  self.format_into(buf, redact_password=true)
  buf.to_string()
}

///|
priv struct UrlScanner {
  input : StringView
  mut offset : Int32
  end : Int32
}

///|
impl @lexbuf.Scannable for UrlScanner with fn scan_input(self) {
  self.input
}

///|
impl @lexbuf.Scannable for UrlScanner with fn scan_cursor(self) {
  self.offset
}

///|
impl @lexbuf.Scannable for UrlScanner with fn set_scan_cursor(self, cursor) {
  self.offset = cursor
}

///|
fn UrlScanner::fail_remaining(
  self : UrlScanner,
  default_err : Malformed,
) -> Malformed {
  let rem = self.input.unsafe_view(start=self.offset, end=self.end)
  if contains_ctl(rem) {
    return InvalidControlChar
  }
  if self.offset < self.end && self.input.unsafe_get(self.offset) == '%' {
    return InvalidEscape
  }
  default_err
}

///|
fn lower_if_needed(s : StringView) -> String {
  let len = s.length()
  for i in 0..<len {
    let cu = s.unsafe_get(i).to_int()
    if cu >= 'A' && cu <= 'Z' {
      return s.to_lower().to_owned()
    }
  }
  s.to_owned()
}

///|
fn scan_authority_end(raw : StringView, start : Int32, end : Int32) -> Int32 {
  let mut i = start
  while i < end {
    if raw.unsafe_get(i) is ('/' | '?' | '#') {
      break
    }
    i += 1
  }
  i
}

///|
fn parse_authority_slow(
  raw : StringView,
  auth_start : Int32,
  auth_end : Int32,
  full_end : Int32,
) -> ((String, String?)?, String, UInt16?) raise Malformed {
  try {
    let authority = raw.unsafe_view(start=auth_start, end=auth_end)
    let (ui, host_part) = match authority.find_code_unit('@') {
      None => (None, authority)
      Some(at_idx) => {
        let ui_view = authority.unsafe_view(start=0, end=at_idx)
        let hp = authority.unsafe_view(start=at_idx + 1, end=authority.length())
        let parsed_ui = match ui_view.find_code_unit(':') {
          None => {
            validate_userinfo_part(ui_view, allow_colon=false)
            (ui_view.to_owned(), None)
          }
          Some(colon_idx) => {
            let u = ui_view.unsafe_view(start=0, end=colon_idx)
            let p = ui_view.unsafe_view(
              start=colon_idx + 1,
              end=ui_view.length(),
            )
            validate_userinfo_part(u, allow_colon=false)
            validate_userinfo_part(p, allow_colon=true)
            (u.to_owned(), Some(p.to_owned()))
          }
        }
        (Some(parsed_ui), hp)
      }
    }
    let (parsed_host, parsed_port) = parse_host_port(host_part)
    (ui, parsed_host, parsed_port)
  } catch {
    err =>
      if contains_ctl(raw.unsafe_view(start=auth_start, end=full_end)) {
        raise InvalidControlChar
      } else {
        raise err
      }
  }
}

///|
/// Parses an RFC 3986 URI reference (absolute URL or relative reference) in a
/// single forward `lexscan` pass.
///
/// The scheme, if present, is normalized to ASCII lowercase. All other
/// components are validated against RFC 3986 Appendix A and kept in their wire
/// (percent-encoded) form, with the following intentional rules:
///
/// - IPv6 literals with RFC 6874 `%25` zone identifiers are supported;
///   `IPvFuture` literals (`[v1.x]`) are rejected.
/// - In `reg-name` hosts, percent-encoding is permitted only for valid UTF-8
///   non-ASCII byte sequences (ASCII `%XX` and invalid UTF-8 are rejected).
/// - Strict RFC 3986 query and fragment character sets are enforced (unescaped
///   `[`, `]`, `{`, `}`, `|`, spaces, and `#` inside fragments are rejected).
pub fn parse(raw : StringView) -> Url raise Malformed {
  let ctx : UrlScanner = { input: raw, offset: 0, end: raw.length(), }
  // Every valid RFC 3986 token begins with an ASCII code unit (< 128).
  // Checking `< 128` before `lexscan` also ensures an unpaired UTF-16 trailing
  // surrogate at `ctx.offset` never enters `lexscan` (which aborts on cursors
  // pointing at a trailing surrogate).
  // 1. Optional leading `scheme:` (RFC 3986 §3.1).
  let scheme : String? = if ctx.offset < ctx.end &&
    raw.unsafe_get(ctx.offset) < 128 {
    lexscan ctx {
      re"^[A-Za-z][A-Za-z0-9+\-.]*:" as s =>
        Some(lower_if_needed(s.unsafe_view(start=0, end=s.length() - 1)))
      re"^:" =>
        if contains_ctl(raw) {
          raise InvalidControlChar
        } else {
          raise MissingScheme
        }
      _ => None
    }
  } else {
    None
  }
  // 2. Optional `//authority` + `path`.
  let (userinfo, host, port, path) : (
    (String, String?)?,
    String?,
    UInt16?,
    String,
  ) = if ctx.offset + 1 < ctx.end &&
    raw.unsafe_get(ctx.offset) == '/' &&
    raw.unsafe_get(ctx.offset + 1) == '/' {
    ctx.offset += 2
    let auth_start = ctx.offset
    // Fast path: plain ASCII reg-name[:port] without userinfo, IPv6, or %.
    let host_cand : StringView = if ctx.offset < ctx.end &&
      raw.unsafe_get(ctx.offset) < 128 {
      lexscan ctx {
        re"^[A-Za-z0-9\-._~!$&'()*+,;=]*" as h => h
      }
    } else {
      ""
    }
    let (ui, parsed_host, parsed_port) = if ctx.offset == ctx.end ||
      raw.unsafe_get(ctx.offset) is ('/' | '?' | '#') {
      (None, host_cand.to_owned(), None)
    } else {
      let mut fast_port_ok = false
      let mut fast_port : UInt16? = None
      if raw.unsafe_get(ctx.offset) == ':' {
        ctx.offset += 1
        let port_cand : StringView = if ctx.offset < ctx.end &&
          raw.unsafe_get(ctx.offset) < 128 {
          lexscan ctx {
            re"^[0-9]*" as p => p
          }
        } else {
          ""
        }
        if ctx.offset == ctx.end ||
          raw.unsafe_get(ctx.offset) is ('/' | '?' | '#') {
          fast_port = parse_port_opt(port_cand) catch {
            err =>
              if contains_ctl(raw.unsafe_view(start=ctx.offset, end=ctx.end)) {
                raise InvalidControlChar
              } else {
                raise err
              }
          }
          fast_port_ok = true
        }
      }
      if fast_port_ok {
        (None, host_cand.to_owned(), fast_port)
      } else {
        // Userinfo, IPv6 literal, percent-encoded reg-name, or malformed authority.
        let auth_end = scan_authority_end(raw, ctx.offset, ctx.end)
        ctx.offset = auth_end
        parse_authority_slow(raw, auth_start, auth_end, ctx.end)
      }
    }
    // Path after authority (empty or starts with '/'): scan & validate in one DFA.
    let path_str = if ctx.offset < ctx.end && raw.unsafe_get(ctx.offset) == '/' {
      lexscan ctx {
        re"^([A-Za-z0-9\-._~!$&'()*+,;=:@/]|%[0-9A-Fa-f]{2})*" as p =>
          p.to_owned()
      }
    } else {
      ""
    }
    (ui, Some(parsed_host), parsed_port, path_str)
  } else {
    let path_start = ctx.offset
    let path_str = if ctx.offset < ctx.end && raw.unsafe_get(ctx.offset) < 128 {
      lexscan ctx {
        re"^([A-Za-z0-9\-._~!$&'()*+,;=:@/]|%[0-9A-Fa-f]{2})*" as p =>
          p.to_owned()
      }
    } else {
      ""
    }
    if scheme is None &&
      first_segment_has_colon(raw.unsafe_view(start=path_start, end=ctx.offset)) {
      if contains_ctl(raw.unsafe_view(start=path_start, end=ctx.end)) {
        raise InvalidControlChar
      }
      raise InvalidPath
    }
    (None, None, None, path_str)
  }
  // If anything remains before '?' or '#', path scanning stopped on an invalid char.
  if ctx.offset < ctx.end {
    let next = raw.unsafe_get(ctx.offset)
    if next != '?' && next != '#' {
      raise ctx.fail_remaining(InvalidPath)
    }
  }
  // 3. Optional `?query`.
  let query : String? = if ctx.offset < ctx.end &&
    raw.unsafe_get(ctx.offset) == '?' {
    ctx.offset += 1
    let q = if ctx.offset < ctx.end && raw.unsafe_get(ctx.offset) < 128 {
      lexscan ctx {
        re"^([A-Za-z0-9\-._~!$&'()*+,;=:@/?]|%[0-9A-Fa-f]{2})*" as q =>
          q.to_owned()
      }
    } else {
      ""
    }
    if ctx.offset < ctx.end && raw.unsafe_get(ctx.offset) != '#' {
      raise ctx.fail_remaining(InvalidQuery)
    }
    Some(q)
  } else {
    None
  }
  // 4. Optional `#fragment`.
  let fragment : String? = if ctx.offset < ctx.end &&
    raw.unsafe_get(ctx.offset) == '#' {
    ctx.offset += 1
    let f = if ctx.offset < ctx.end && raw.unsafe_get(ctx.offset) < 128 {
      lexscan ctx {
        re"^([A-Za-z0-9\-._~!$&'()*+,;=:@/?]|%[0-9A-Fa-f]{2})*" as f =>
          f.to_owned()
      }
    } else {
      ""
    }
    if ctx.offset < ctx.end {
      raise ctx.fail_remaining(InvalidFragment)
    }
    Some(f)
  } else {
    None
  }
  { scheme, userinfo, host, port, path, query, fragment, }
}

///|
/// Applies RFC 3986 §5.2.4 `remove_dot_segments` steps onto `out` for `path`,
/// optionally treating `path` as if preceded by a virtual `'/'` (`leading_slash`).
/// When `stop_at_trailing_slash` is `true`, a remaining bare `"/"` at the end
/// of `path` is not flushed into `out`; instead `true` is returned so the caller
/// can feed it as `leading_slash=true` into a concatenated suffix without
/// allocating a joined string.
/// Each entry in `out` is `(has_leading_slash, segment_without_leading_slash)`
/// so `out.pop()` always removes one full segment atomically without allocating
/// concatenated strings.
fn remove_dot_segments_into(
  out : Array[(Bool, StringView)],
  path : StringView,
  leading_slash~ : Bool,
  stop_at_trailing_slash~ : Bool = false,
) -> Bool {
  let mut inp = path
  let mut has_slash = leading_slash
  while has_slash || !inp.is_empty() {
    let len = inp.length()
    if !has_slash {
      let c0 = inp.unsafe_get(0)
      if c0 == '/' {
        has_slash = true
        inp = inp.unsafe_view(start=1, end=len)
        continue
      }
      if c0 == '.' {
        if len >= 3 && inp.unsafe_get(1) == '.' && inp.unsafe_get(2) == '/' {
          // Step 2A: remove leading "../"
          inp = inp.unsafe_view(start=3, end=len)
          continue
        }
        if len >= 2 && inp.unsafe_get(1) == '/' {
          // Step 2A: remove leading "./"
          inp = inp.unsafe_view(start=2, end=len)
          continue
        }
        if len == 1 || (len == 2 && inp.unsafe_get(1) == '.') {
          // Step 2D: remove "." or ".."
          inp = ""
          continue
        }
      }
      // Step 2E without leading '/': move first segment up to next '/'
      let seg_end = match inp.find_code_unit('/') {
        Some(rel) => rel
        None => len
      }
      out.push((false, inp.unsafe_view(start=0, end=seg_end)))
      inp = inp.unsafe_view(start=seg_end, end=len)
    } else {
      // Virtual input starts with '/' + inp.
      if len == 0 {
        if stop_at_trailing_slash {
          return true
        }
        out.push((true, ""))
        has_slash = false
        continue
      }
      let c0 = inp.unsafe_get(0)
      if c0 == '.' {
        if len == 1 {
          // Step 2B: "/." -> "/"
          inp = ""
          continue
        }
        let c1 = inp.unsafe_get(1)
        if c1 == '/' {
          // Step 2B: "/./..." -> "/..."
          inp = inp.unsafe_view(start=2, end=len)
          continue
        }
        if c1 == '.' {
          if len == 2 {
            // Step 2C: "/.." -> pop + "/"
            ignore(out.pop())
            inp = ""
            continue
          }
          if inp.unsafe_get(2) == '/' {
            // Step 2C: "/../..." -> pop + "/..."
            ignore(out.pop())
            inp = inp.unsafe_view(start=3, end=len)
            continue
          }
        }
      }
      // Step 2E with leading '/': move '/' + segment up to next '/'
      let seg_end = match inp.find_code_unit('/') {
        Some(rel) => rel
        None => len
      }
      out.push((true, inp.unsafe_view(start=0, end=seg_end)))
      inp = inp.unsafe_view(start=seg_end, end=len)
      has_slash = false
    }
  }
  false
}

///|
fn join_segments(out : Array[(Bool, StringView)]) -> String {
  let mut total = 0
  for item in out {
    if item.0 {
      total += 1
    }
    total += item.1.length()
  }
  let buf = StringBuilder(capacity=total)
  for item in out {
    if item.0 {
      buf.write_char('/')
    }
    buf.write_view(item.1)
  }
  buf.to_string()
}

///|
/// RFC 3986 §5.2.4 `remove_dot_segments`.
fn remove_dot_segments(path : StringView) -> String {
  if !path.contains_code_unit('.') {
    return path.to_owned()
  }
  let out : Array[(Bool, StringView)] = Array(capacity=8)
  ignore(remove_dot_segments_into(out, path, leading_slash=false))
  join_segments(out)
}

///|
/// RFC 3986 §5.2.3 `merge` + §5.2.4 `remove_dot_segments` without allocating
/// an intermediate concatenated string.
fn merge_and_remove_dot_segments(base : Url, ref_path : String) -> String {
  if base.host is Some(_) && base.path.is_empty() {
    if !ref_path.contains_code_unit('.') {
      return "/" + ref_path
    }
    let out : Array[(Bool, StringView)] = Array(capacity=8)
    ignore(remove_dot_segments_into(out, ref_path, leading_slash=true))
    return join_segments(out)
  }
  match base.path.rev_find_code_unit('/') {
    None => remove_dot_segments(ref_path)
    Some(last_slash) => {
      let prefix = base.path.unsafe_view(start=0, end=last_slash + 1)
      if !prefix.contains_code_unit('.') && !ref_path.contains_code_unit('.') {
        let buf = StringBuilder(capacity=prefix.length() + ref_path.length())
        buf.write_view(prefix)
        buf.write_string(ref_path)
        return buf.to_string()
      }
      let out : Array[(Bool, StringView)] = Array(capacity=8)
      let trailing_slash = remove_dot_segments_into(
        out,
        prefix,
        leading_slash=false,
        stop_at_trailing_slash=true,
      )
      ignore(
        remove_dot_segments_into(out, ref_path, leading_slash=trailing_slash),
      )
      join_segments(out)
    }
  }
}

///|
/// Resolves a URI reference `reference` against `self` as base URI, following
/// RFC 3986 §5.2.
///
/// Per RFC 3986 §5.2.1, `self` should be an absolute URI (with a scheme); if
/// `self` is relative, best-effort RFC 3986 merging is applied and any resolved
/// path that would otherwise re-parse as an authority (`//...`) or scheme
/// (`seg:rest`) is guarded with `/.` or `./` so the result always round-trips
/// through `parse`.
///
/// Notes:
/// - The fragment is always taken from `reference` (`T.fragment = R.fragment`).
/// - Dot-segment removal operates on literal `.` and `..` segments in wire form
///   and does not fold percent-encoded `%2E`/`%2e` into dots.
/// - Same-authority relative references inherit `self.userinfo` per §5.2.2.
pub fn Url::resolve_reference(self : Url, reference : Url) -> Url {
  let (t_scheme, t_userinfo, t_host, t_port, raw_path, t_query) = match
    reference.scheme {
    Some(s) =>
      (
        Some(s),
        reference.userinfo,
        reference.host,
        reference.port,
        remove_dot_segments(reference.path),
        reference.query,
      )
    None =>
      match reference.host {
        Some(h) =>
          (
            self.scheme,
            reference.userinfo,
            Some(h),
            reference.port,
            remove_dot_segments(reference.path),
            reference.query,
          )
        None => {
          let (p, q) = if reference.path.is_empty() {
            let next_q = match reference.query {
              Some(rq) => Some(rq)
              None => self.query
            }
            (self.path, next_q)
          } else if reference.path.has_prefix("/") {
            (remove_dot_segments(reference.path), reference.query)
          } else {
            (
              merge_and_remove_dot_segments(self, reference.path),
              reference.query,
            )
          }
          (self.scheme, self.userinfo, self.host, self.port, p, q)
        }
      }
  }
  // Preserve structural round-trip invariants when there is no authority.
  let t_path = match t_host {
    Some(_) => raw_path
    None =>
      if raw_path.has_prefix("//") {
        "/." + raw_path
      } else if t_scheme is None && first_segment_has_colon(raw_path) {
        "./" + raw_path
      } else {
        raw_path
      }
  }
  {
    scheme: t_scheme,
    userinfo: t_userinfo,
    host: t_host,
    port: t_port,
    path: t_path,
    query: t_query,
    fragment: reference.fragment,
  }
}
