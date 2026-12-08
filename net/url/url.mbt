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
/// normalized to ASCII lowercase. Consequently:
///
/// - `parse(u.to_string())` always produces an equal `Url`.
/// - Presence of empty components is preserved faithfully (`http://x?` vs
///   `http://x`, `http://x#` vs `http://x`, `file:///p` vs `file:/p`).
/// - Equality (`Eq`) and hashing (`Hash`) compare the wire-form components
///   directly (after scheme lowercasing); they do not perform RFC 3986 §6
///   normalization such as host case folding, default-port removal, or
///   percent-encoding normalization.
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
struct Url {
  scheme : String?
  userinfo : (String, String?)?
  host : String?
  path : String
  query : String?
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
/// Validates all components and structural RFC 3986 invariants, normalizing
/// `scheme` to lowercase.
fn build_url(
  scheme : String?,
  userinfo : (String, String?)?,
  host : String?,
  path : String,
  query : String?,
  fragment : String?,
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
  match host {
    None => ()
    Some(h) => validate_host_port(h)
  }
  validate_path_chars(path)
  // Enforce RFC 3986 §3.3 & §4.2 structural path invariants so `to_string`
  // always round-trips through `parse` without authority or scheme confusion.
  match host {
    Some(_) =>
      if path.length() > 0 && path.unsafe_get(0) != '/' {
        raise InvalidPath
      }
    None => {
      if path.length() >= 2 &&
        path.unsafe_get(0) == '/' &&
        path.unsafe_get(1) == '/' {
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
  { scheme: normalized_scheme, userinfo, host, path, query, fragment, }
}

///|
fn first_segment_has_colon(path : StringView) -> Bool {
  let len = path.length()
  let mut i = 0
  while i < len {
    let cu = path.unsafe_get(i)
    if cu == '/' {
      return false
    }
    if cu == ':' {
      return true
    }
    i += 1
  }
  false
}

///|
/// Constructs a validated RFC 3986 `Url` from wire-form components.
///
/// Raises `Malformed` if any component contains disallowed characters, invalid
/// percent-escapes, or violates RFC 3986 structural invariants (such as
/// `userinfo` without `host`, a non-empty relative path with a `host`, a `//`
/// path without a `host`, or a `:` in the first path segment without a scheme).
/// `scheme` is normalized to ASCII lowercase.
pub fn Url::Url(
  scheme? : String,
  userinfo? : (String, String?),
  host? : String,
  path~ : String = "",
  query? : String,
  fragment? : String,
) -> Url raise Malformed {
  build_url(scheme, userinfo, host, path, query, fragment)
}

///|
/// Returns a new `Url` with the specified components replaced and re-validated.
///
/// Omitted arguments keep their existing values. For optional components
/// (`scheme`, `userinfo`, `host`, `query`, `fragment`), pass `Some(value)` to
/// set or `None` to clear.
pub fn Url::update(
  self : Url,
  scheme? : String?,
  userinfo? : (String, String?)?,
  host? : String?,
  path? : String,
  query? : String?,
  fragment? : String?,
) -> Url raise Malformed {
  let next_scheme = match scheme {
    None => self.scheme
    Some(v) => v
  }
  let next_userinfo = match userinfo {
    None => self.userinfo
    Some(v) => v
  }
  let next_host = match host {
    None => self.host
    Some(v) => v
  }
  let next_path = match path {
    None => self.path
    Some(v) => v
  }
  let next_query = match query {
    None => self.query
    Some(v) => v
  }
  let next_fragment = match fragment {
    None => self.fragment
    Some(v) => v
  }
  build_url(
    next_scheme, next_userinfo, next_host, next_path, next_query, next_fragment,
  )
}

///|
/// Returns the lowercased scheme (for example `Some("https")`), or `None` for
/// a relative reference.
pub fn Url::scheme(self : Url) -> String? {
  self.scheme
}

///|
/// Returns the wire-form `(username, password)` pair if userinfo is present,
/// or `None` otherwise.
pub fn Url::userinfo(self : Url) -> (String, String?)? {
  self.userinfo
}

///|
/// Returns the wire-form host and optional port (for example
/// `Some("example.com:8080")` or `Some("[::1]:80")`), `Some("")` for an empty
/// authority (as in `file:///path`), or `None` if no authority is present.
pub fn Url::host(self : Url) -> String? {
  self.host
}

///|
/// Returns the wire-form host without any port suffix and with IPv6 square
/// brackets removed, or `None` if no authority is present.
///
/// Any percent-encoding (including an RFC 6874 `%25` zone delimiter) is kept
/// in wire form; callers passing the hostname to a resolver or dialer should
/// decode percent-escapes as needed. Numeric-looking reg-names such as `127.1`
/// are returned verbatim without canonicalization.
pub fn Url::hostname(self : Url) -> String? {
  match self.host {
    None => None
    Some(h) => {
      let (hostname, _) = split_host_port(h)
      Some(hostname)
    }
  }
}

///|
/// Returns the raw numeric port digits without the leading `':'`, or `None` if
/// no non-empty port is present.
///
/// Per RFC 3986 §3.2.3 (`port = *DIGIT`), leading zeros and values above 65535
/// are preserved verbatim; callers that need a TCP/UDP port number should parse
/// and range-check the returned string.
pub fn Url::port(self : Url) -> String? {
  match self.host {
    None => None
    Some(h) => {
      let (_, port) = split_host_port(h)
      port
    }
  }
}

///|
/// Returns the wire-form path (which may be `""`).
pub fn Url::path(self : Url) -> String {
  self.path
}

///|
/// Returns the wire-form query string without the leading `'?'`, or `None` if
/// no `'?'` is present.
pub fn Url::query(self : Url) -> String? {
  self.query
}

///|
/// Returns the wire-form fragment without the leading `'#'`, or `None` if no
/// `'#'` is present.
pub fn Url::fragment(self : Url) -> String? {
  self.fragment
}

///|
fn Url::write_url(
  self : Url,
  logger : &Logger,
  redact_password~ : Bool,
) -> Unit {
  match self.scheme {
    None => ()
    Some(s) => {
      logger.write_string(s)
      logger.write_char(':')
    }
  }
  match self.host {
    None => ()
    Some(h) => {
      logger.write_string("//")
      match self.userinfo {
        None => ()
        Some((user, pass)) => {
          logger.write_string(user)
          match pass {
            None => ()
            Some(p) => {
              logger.write_char(':')
              if redact_password {
                logger.write_string("xxxxx")
              } else {
                logger.write_string(p)
              }
            }
          }
          logger.write_char('@')
        }
      }
      logger.write_string(h)
    }
  }
  logger.write_string(self.path)
  match self.query {
    None => ()
    Some(q) => {
      logger.write_char('?')
      logger.write_string(q)
    }
  }
  match self.fragment {
    None => ()
    Some(f) => {
      logger.write_char('#')
      logger.write_string(f)
    }
  }
}

///|
pub impl Show for Url with fn output(self, logger) {
  self.write_url(logger, redact_password=false)
}

///|
/// Formats the URL as a string, replacing any password in `userinfo` with
/// `"xxxxx"` so credentials are not leaked into logs.
///
/// Only the password part of `userinfo` is redacted; tokens in the username or
/// query string are left unchanged.
pub fn Url::redacted(self : Url) -> String {
  let buf = StringBuilder()
  self.write_url(buf, redact_password=true)
  buf.to_string()
}

///|
/// Finds the first index of `target` in `s`, or `-1` if absent.
fn index_of_char(s : StringView, target : Char) -> Int32 {
  let len = s.length()
  let t = target.to_int()
  let mut i = 0
  while i < len {
    if s.unsafe_get(i).to_int() == t {
      return i
    }
    i += 1
  }
  -1
}

///|
/// Splits a leading `scheme:` if present per RFC 3986 §3.1.
/// Returns `(Some(lowercased_scheme), rest)` or `(None, s)`.
/// Raises `MissingScheme` if `s` begins with `':'`.
fn split_scheme(s : StringView) -> (String?, StringView) raise Malformed {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.unsafe_get(i).to_int()
    if cu == ':' {
      if i == 0 {
        raise MissingScheme
      }
      let scheme = validate_and_lower_scheme(s.unsafe_view(start=0, end=i))
      return (Some(scheme), s.unsafe_view(start=i + 1, end=len))
    }
    if i == 0 {
      if !is_alpha(cu) {
        return (None, s)
      }
    } else if !is_scheme_char(cu) {
      return (None, s)
    }
    i += 1
  }
  (None, s)
}

///|
/// Parses an RFC 3986 URI reference (absolute URL or relative reference).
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
  if contains_ctl(raw) {
    raise InvalidControlChar
  }
  // 1. Split off optional `#fragment`.
  let (before_frag, fragment) = match index_of_char(raw, '#') {
    -1 => (raw, None)
    idx => {
      let frag = raw.unsafe_view(start=idx + 1, end=raw.length())
      validate_query_or_fragment(frag, is_query=false)
      (raw.unsafe_view(start=0, end=idx), Some(frag.to_owned()))
    }
  }
  // 2. Split off optional leading `scheme:`.
  let (scheme, after_scheme) = split_scheme(before_frag)
  // 3. Split off optional `?query`.
  let (hier, query) = match index_of_char(after_scheme, '?') {
    -1 => (after_scheme, None)
    idx => {
      let q = after_scheme.unsafe_view(start=idx + 1, end=after_scheme.length())
      validate_query_or_fragment(q, is_query=true)
      (after_scheme.unsafe_view(start=0, end=idx), Some(q.to_owned()))
    }
  }
  // 4. Parse optional `//authority` and `path`.
  let hier_len = hier.length()
  let (userinfo, host, path) = if hier_len >= 2 &&
    hier.unsafe_get(0) == '/' &&
    hier.unsafe_get(1) == '/' {
    let after_slashes = hier.unsafe_view(start=2, end=hier_len)
    let (authority, path_view) = match index_of_char(after_slashes, '/') {
      -1 => (after_slashes, ("" : StringView))
      idx =>
        (
          after_slashes.unsafe_view(start=0, end=idx),
          after_slashes.unsafe_view(start=idx, end=after_slashes.length()),
        )
    }
    let (ui, host_view) = match index_of_char(authority, '@') {
      -1 => (None, authority)
      at_idx => {
        let ui_view = authority.unsafe_view(start=0, end=at_idx)
        let host_part = authority.unsafe_view(
          start=at_idx + 1,
          end=authority.length(),
        )
        let parsed_ui = match index_of_char(ui_view, ':') {
          -1 => {
            validate_userinfo_part(ui_view, allow_colon=false)
            (ui_view.to_owned(), None)
          }
          colon_idx => {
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
        (Some(parsed_ui), host_part)
      }
    }
    validate_host_port(host_view)
    validate_path_chars(path_view)
    (ui, Some(host_view.to_owned()), path_view.to_owned())
  } else {
    if scheme is None && first_segment_has_colon(hier) {
      raise InvalidPath
    }
    validate_path_chars(hier)
    (None, None, hier.to_owned())
  }
  { scheme, userinfo, host, path, query, fragment, }
}

///|
/// RFC 3986 §5.2.4 `remove_dot_segments`.
fn remove_dot_segments(path : StringView) -> String {
  if index_of_char(path, '.') < 0 {
    return path.to_owned()
  }
  let out : Array[StringView] = []
  let mut inp = path
  while inp.length() > 0 {
    let len = inp.length()
    if len >= 3 &&
      inp.unsafe_get(0) == '.' &&
      inp.unsafe_get(1) == '.' &&
      inp.unsafe_get(2) == '/' {
      // Step 2A: remove leading "../"
      inp = inp.unsafe_view(start=3, end=len)
    } else if len >= 2 && inp.unsafe_get(0) == '.' && inp.unsafe_get(1) == '/' {
      // Step 2A: remove leading "./"
      inp = inp.unsafe_view(start=2, end=len)
    } else if len >= 3 &&
      inp.unsafe_get(0) == '/' &&
      inp.unsafe_get(1) == '.' &&
      inp.unsafe_get(2) == '/' {
      // Step 2B: replace leading "/./" with "/"
      inp = inp.unsafe_view(start=2, end=len)
    } else if len == 2 && inp.unsafe_get(0) == '/' && inp.unsafe_get(1) == '.' {
      // Step 2B: replace "/." with "/"
      inp = inp.unsafe_view(start=0, end=1)
    } else if len >= 4 &&
      inp.unsafe_get(0) == '/' &&
      inp.unsafe_get(1) == '.' &&
      inp.unsafe_get(2) == '.' &&
      inp.unsafe_get(3) == '/' {
      // Step 2C: replace leading "/../" with "/" and pop last output segment
      inp = inp.unsafe_view(start=3, end=len)
      ignore(out.pop())
    } else if len == 3 &&
      inp.unsafe_get(0) == '/' &&
      inp.unsafe_get(1) == '.' &&
      inp.unsafe_get(2) == '.' {
      // Step 2C: replace "/.." with "/" and pop last output segment
      inp = inp.unsafe_view(start=0, end=1)
      ignore(out.pop())
    } else if (len == 1 && inp.unsafe_get(0) == '.') ||
      (len == 2 && inp.unsafe_get(0) == '.' && inp.unsafe_get(1) == '.') {
      // Step 2D: remove "." or ".."
      inp = ""
    } else {
      // Step 2E: move first path segment (including initial '/' if any) to output
      let mut i = if inp.unsafe_get(0) == '/' { 1 } else { 0 }
      while i < len && inp.unsafe_get(i) != '/' {
        i += 1
      }
      out.push(inp.unsafe_view(start=0, end=i))
      inp = inp.unsafe_view(start=i, end=len)
    }
  }
  let mut total = 0
  for seg in out {
    total += seg.length()
  }
  let buf = StringBuilder(capacity=total)
  for seg in out {
    buf.write_view(seg)
  }
  buf.to_string()
}

///|
/// RFC 3986 §5.2.3 `merge`.
fn merge_paths(base : Url, ref_path : String) -> String {
  if base.host is Some(_) && base.path.length() == 0 {
    return "/" + ref_path
  }
  let len = base.path.length()
  let mut last_slash = -1
  let mut i = len - 1
  while i >= 0 {
    if base.path.unsafe_get(i) == '/' {
      last_slash = i
      break
    }
    i -= 1
  }
  if last_slash < 0 {
    ref_path
  } else {
    let prefix = base.path.unsafe_view(start=0, end=last_slash + 1)
    let buf = StringBuilder(capacity=prefix.length() + ref_path.length())
    buf.write_view(prefix)
    buf.write_string(ref_path)
    buf.to_string()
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
/// - Same-authority relative references inherit `self.userinfo()` per §5.2.2.
pub fn Url::resolve_reference(self : Url, reference : Url) -> Url {
  let (t_scheme, t_userinfo, t_host, raw_path, t_query) = match
    reference.scheme {
    Some(s) =>
      (
        Some(s),
        reference.userinfo,
        reference.host,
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
            remove_dot_segments(reference.path),
            reference.query,
          )
        None => {
          let (p, q) = if reference.path.length() == 0 {
            let next_q = match reference.query {
              Some(rq) => Some(rq)
              None => self.query
            }
            (self.path, next_q)
          } else if reference.path.unsafe_get(0) == '/' {
            (remove_dot_segments(reference.path), reference.query)
          } else {
            (
              remove_dot_segments(merge_paths(self, reference.path)),
              reference.query,
            )
          }
          (self.scheme, self.userinfo, self.host, p, q)
        }
      }
  }
  // Preserve structural round-trip invariants when there is no authority.
  let t_path = match t_host {
    Some(_) => raw_path
    None =>
      if raw_path.length() >= 2 &&
        raw_path.unsafe_get(0) == '/' &&
        raw_path.unsafe_get(1) == '/' {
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
    path: t_path,
    query: t_query,
    fragment: reference.fragment,
  }
}
