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
/// The general form represented is:
///
/// ```text
/// [scheme:][//[userinfo@]host]path[?query][#fragment]
/// ```
///
/// `path`, `username`, `password`, `host`, and `fragment` are stored in
/// decoded form, while `raw_query` keeps the encoded query string so parameter
/// delimiters (`&`, `=`) are preserved. Non-canonical percent-encodings in the
/// path or fragment (such as `%2F` vs `/`) and component presence (`?`, `#`,
/// empty authority `//`) are preserved so `Url::to_string` recomposes the URL
/// faithfully per RFC 3986 §5.3.
///
/// Equality (`Eq`) is structural and spelling-sensitive: it compares all URL
/// components, component presence, host case, and preserved non-canonical
/// percent-encodings (so `/a%2Fb` and `/a/b`, `/%2f` and `/%2F`, and
/// `al%3Bice` and `al;ice` are distinct).
/// `Debug` formats the URL with any password redacted as `"xxxxx"`.
#derive(Eq)
struct Url {
  scheme : String
  has_authority : Bool
  has_userinfo : Bool
  username : String
  raw_username : String
  password : String?
  raw_password : String
  host : String
  path : String
  raw_path : String
  raw_query : String
  force_query : Bool
  has_fragment : Bool
  fragment : String
  raw_fragment : String
}

///|
fn is_scheme_alpha(c : Int32) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
fn is_scheme_rest(c : Int32) -> Bool {
  is_scheme_alpha(c) ||
  (c >= '0' && c <= '9') ||
  c == '+' ||
  c == '-' ||
  c == '.'
}

///|
fn ascii_lower(s : StringView) -> String {
  let len = s.length()
  let mut has_upper = false
  for i in 0..<len {
    let c = s.unsafe_get(i)
    if c >= 'A' && c <= 'Z' {
      has_upper = true
      break
    }
  }
  if !has_upper {
    return s.to_owned()
  }
  let builder = StringBuilder(capacity=len)
  for i in 0..<len {
    let c = s.unsafe_get(i).to_int()
    if c >= 'A' && c <= 'Z' {
      builder.write_char((c + 32).unsafe_to_char())
    } else {
      builder.write_char(c.unsafe_to_char())
    }
  }
  builder.to_string()
}

///|
/// Validates a non-empty scheme string (`[A-Za-z][A-Za-z0-9+.-]*`) and
/// normalizes it to ASCII lowercase.
fn normalize_scheme(scheme : StringView) -> String raise UrlError {
  let len = scheme.length()
  if len == 0 || !is_scheme_alpha(scheme.unsafe_get(0).to_int()) {
    raise UrlError("invalid scheme")
  }
  for i in 1..<len {
    if !is_scheme_rest(scheme.unsafe_get(i).to_int()) {
      raise UrlError("invalid scheme")
    }
  }
  ascii_lower(scheme)
}

///|
/// Extracts a leading `scheme:` from `raw` per RFC 3986 §3.1.
/// Returns `(normalized_scheme, rest)`.
fn split_scheme(raw : StringView) -> (String, StringView) raise UrlError {
  let len = raw.length()
  for i in 0..<len {
    let c = raw.unsafe_get(i).to_int()
    if c == ':' {
      if i == 0 {
        raise UrlError("missing protocol scheme")
      }
      return (
        ascii_lower(raw.unsafe_view(start=0, end=i)),
        raw.unsafe_view(start=i + 1, end=len),
      )
    }
    if i == 0 {
      if !is_scheme_alpha(c) {
        return ("", raw)
      }
    } else if !is_scheme_rest(c) {
      return ("", raw)
    }
  }
  ("", raw)
}

///|
fn first_segment_has_colon(path : StringView) -> Bool {
  for i in 0..<path.length() {
    let c = path.unsafe_get(i)
    if c == '/' {
      return false
    }
    if c == ':' {
      return true
    }
  }
  false
}

///|
fn parse_authority(
  authority : StringView,
) -> (Bool, String, String, String?, String, String) raise UrlError {
  let at = last_index_char(authority, '@')
  let host_raw = if at < 0 {
    authority
  } else {
    authority.unsafe_view(start=at + 1, end=authority.length())
  }
  let host = parse_host(host_raw)
  if at < 0 {
    return (false, "", "", None, "", host)
  }
  let userinfo = authority.unsafe_view(start=0, end=at)
  if !is_valid_userinfo(userinfo) {
    raise UrlError("invalid userinfo")
  }
  let colon = index_char(userinfo, ':')
  if colon < 0 {
    let username = unescape_component(userinfo)
    let raw_username = compute_raw_hint(userinfo, MODE_USERINFO)
    (true, username, raw_username, None, "", host)
  } else {
    let u_raw = userinfo.unsafe_view(start=0, end=colon)
    let p_raw = userinfo.unsafe_view(start=colon + 1, end=userinfo.length())
    let username = unescape_component(u_raw)
    let raw_username = compute_raw_hint(u_raw, MODE_USERINFO)
    let password = unescape_component(p_raw)
    let raw_password = compute_raw_hint(
      p_raw,
      MODE_USERINFO,
      preserve_colon=true,
    )
    (true, username, raw_username, Some(password), raw_password, host)
  }
}

///|
fn decode_path_and_raw(raw : StringView) -> (String, String) raise UrlError {
  let decoded = unescape_component(raw)
  let raw_path = compute_raw_hint(raw, MODE_PATH)
  (decoded, raw_path)
}

///|
fn decode_fragment_and_raw(raw : StringView) -> (String, String) raise UrlError {
  let decoded = unescape_component(raw)
  let raw_fragment = compute_raw_hint(raw, MODE_FRAGMENT)
  (decoded, raw_fragment)
}

///|
/// Constructs a `Url` from its components, validating scheme, host, path, and
/// raw query.
///
/// All arguments are optional and preserve component presence:
/// - `scheme` (when provided) must match `[A-Za-z][A-Za-z0-9+.-]*` and is
///   normalized to ASCII lowercase.
/// - `host` (even `host=""`), `username` (even `username=""`), or `password`
///   marks the authority component as present (so `Url(scheme="file", host="",
///   path="/etc/hosts")` produces `"file:///etc/hosts"`, and
///   `Url(host="h", username="")` produces `"//@h"`).
/// - `raw_query` is stored verbatim (rejecting control characters and `#`);
///   passing `raw_query=""` produces a trailing `'?'`.
/// - `fragment` is stored decoded; passing `fragment=""` produces a trailing
///   `'#'`.
/// - When an authority is present and `path` is non-empty without a leading
///   `'/'`, a leading `'/'` is added per RFC 3986 §3.3. When neither scheme
///   nor authority is present and the first segment of `path` contains `':'`,
///   `"./"` is prepended per RFC 3986 §4.2.
pub fn Url::Url(
  scheme? : String,
  username? : String,
  password? : String,
  host? : String,
  path? : String,
  raw_query? : String,
  fragment? : String,
) -> Url raise UrlError {
  let norm_scheme = match scheme {
    Some(s) => normalize_scheme(s)
    None => ""
  }
  let valid_host = match host {
    Some(h) => validate_decoded_host(h)
    None => ""
  }
  let (norm_raw_query, force_query) = match raw_query {
    Some(q) => {
      if contains_ctl(q) || index_char(q, '#') >= 0 {
        raise UrlError("invalid character in raw query")
      }
      (q, q.length() == 0)
    }
    None => ("", false)
  }
  let (has_fragment, norm_fragment) = match fragment {
    Some(f) => (true, f)
    None => (false, "")
  }
  let has_userinfo = username is Some(_) || password is Some(_)
  let has_authority = host is Some(_) || has_userinfo
  let raw_p = path.unwrap_or("")
  if !has_authority &&
    raw_p.length() >= 2 &&
    raw_p.unsafe_get(0) == '/' &&
    raw_p.unsafe_get(1) == '/' {
    raise UrlError("path cannot start with '//' without authority")
  }
  let norm_path = if has_authority &&
    raw_p.length() > 0 &&
    raw_p.unsafe_get(0) != '/' {
    "/" + raw_p
  } else if norm_scheme.length() == 0 &&
    !has_authority &&
    first_segment_has_colon(raw_p) {
    "./" + raw_p
  } else {
    raw_p
  }
  {
    scheme: norm_scheme,
    has_authority,
    has_userinfo,
    username: username.unwrap_or(""),
    raw_username: "",
    password,
    raw_password: "",
    host: valid_host,
    path: norm_path,
    raw_path: "",
    raw_query: norm_raw_query,
    force_query,
    has_fragment,
    fragment: norm_fragment,
    raw_fragment: "",
  }
}

///|
/// Parses an RFC 3986 URL or relative URI reference into a `Url`.
///
/// The scheme is normalized to ASCII lowercase. Control characters (`< 0x20`
/// or `0x7F`) are rejected anywhere in the input (including fragments).
/// Malformed percent-escapes and invalid UTF-8 escape sequences in userinfo,
/// host, path, and fragment are rejected, as are malformed IPv6 literals
/// (RFC 6874 zone identifiers are supported; IPvFuture literals are not),
/// non-numeric ports, multiple colons in non-bracketed hosts, and colons in
/// the first segment of a relative path. The query component is stored
/// verbatim in `raw_query()` and validated on demand by `Url::query()` or
/// `parse_query()`.
pub fn Url::parse(raw : StringView) -> Url raise UrlError {
  if contains_ctl(raw) {
    raise UrlError("invalid control character in URL")
  }
  let len = raw.length()
  let hash = index_char(raw, '#')
  let (before_frag, has_fragment, frag_raw) = if hash >= 0 {
    (
      raw.unsafe_view(start=0, end=hash),
      true,
      raw.unsafe_view(start=hash + 1, end=len),
    )
  } else {
    (raw, false, raw.unsafe_view(start=len, end=len))
  }
  let (fragment, raw_fragment) = if frag_raw.length() > 0 {
    decode_fragment_and_raw(frag_raw)
  } else {
    ("", "")
  }
  let (scheme, after_scheme) = split_scheme(before_frag)
  let q_idx = index_char(after_scheme, '?')
  let (rest, raw_query, force_query) = if q_idx >= 0 {
    let q = after_scheme.unsafe_view(start=q_idx + 1, end=after_scheme.length())
    (
      after_scheme.unsafe_view(start=0, end=q_idx),
      q.to_owned(),
      q.length() == 0,
    )
  } else {
    (after_scheme, "", false)
  }
  let mut has_authority = false
  let mut has_userinfo = false
  let mut username = ""
  let mut raw_username = ""
  let mut password : String? = None
  let mut raw_password = ""
  let mut host = ""
  let path_raw = if rest.length() >= 2 &&
    rest.unsafe_get(0) == '/' &&
    rest.unsafe_get(1) == '/' {
    has_authority = true
    let after_slashes = rest.unsafe_view(start=2, end=rest.length())
    let slash = index_char(after_slashes, '/')
    let (auth_raw, p_raw) = if slash >= 0 {
      (
        after_slashes.unsafe_view(start=0, end=slash),
        after_slashes.unsafe_view(start=slash, end=after_slashes.length()),
      )
    } else {
      (
        after_slashes,
        after_slashes.unsafe_view(
          start=after_slashes.length(),
          end=after_slashes.length(),
        ),
      )
    }
    let (has_u, u, raw_u, p, raw_p, h) = parse_authority(auth_raw)
    has_userinfo = has_u
    username = u
    raw_username = raw_u
    password = p
    raw_password = raw_p
    host = h
    p_raw
  } else {
    if scheme.length() == 0 &&
      (rest.length() == 0 || rest.unsafe_get(0) != '/') &&
      first_segment_has_colon(rest) {
      raise UrlError("first path segment in URL cannot contain colon")
    }
    rest
  }
  let (path, raw_path) = if path_raw.length() > 0 {
    decode_path_and_raw(path_raw)
  } else {
    ("", "")
  }
  {
    scheme,
    has_authority,
    has_userinfo,
    username,
    raw_username,
    password,
    raw_password,
    host,
    path,
    raw_path,
    raw_query,
    force_query,
    has_fragment,
    fragment,
    raw_fragment,
  }
}

///|
/// Returns the lowercase URL scheme (e.g. `"https"`), or `""` if absent.
pub fn Url::scheme(self : Url) -> String {
  self.scheme
}

///|
/// Returns the decoded username from the URL authority, or `""` if absent.
pub fn Url::username(self : Url) -> String {
  self.username
}

///|
/// Returns the decoded password from the URL authority, or `None` if no
/// password was specified.
pub fn Url::password(self : Url) -> String? {
  self.password
}

///|
/// Returns the authority host and optional port (e.g. `"example.com:8080"` or
/// `"[::1]:8080"`), or `""` if absent.
pub fn Url::host(self : Url) -> String {
  self.host
}

///|
/// Returns the host without any trailing port, stripping square brackets from
/// IPv6 literals (e.g. `"::1"` or `"fe80::1%en0"`).
pub fn Url::hostname(self : Url) -> String {
  let (h, _) = split_host_port(self.host)
  h
}

///|
/// Returns the numeric port portion of `host()` without the leading colon, or
/// `""` if no port is present.
pub fn Url::port(self : Url) -> String {
  let (_, p) = split_host_port(self.host)
  p
}

///|
/// Returns the decoded path component of the URL.
pub fn Url::path(self : Url) -> String {
  self.path
}

///|
/// Returns the encoded query string without the leading `'?'`.
pub fn Url::raw_query(self : Url) -> String {
  self.raw_query
}

///|
/// Returns the decoded fragment without the leading `'#'`.
pub fn Url::fragment(self : Url) -> String {
  self.fragment
}

///|
/// Parses `self.raw_query()` as `application/x-www-form-urlencoded` key-value
/// pairs.
pub fn Url::query(self : Url) -> Values raise UrlError {
  parse_query(self.raw_query)
}

///|
fn Url::effective_escaped_path(self : Url) -> String {
  if self.raw_path.length() > 0 {
    self.raw_path
  } else {
    escape_string(self.path, MODE_PATH)
  }
}

///|
fn Url::effective_escaped_fragment(self : Url) -> String {
  if self.raw_fragment.length() > 0 {
    self.raw_fragment
  } else {
    escape_string(self.fragment, MODE_FRAGMENT)
  }
}

///|
/// Removes `.` and `..` dot-segments from an encoded path according to
/// RFC 3986 §5.2.4.
fn remove_dot_segments(path : String) -> String {
  let len = path.length()
  if len == 0 {
    return ""
  }
  // Fast path: if there is no '.' anywhere, dot-segment removal is a no-op.
  if index_char(path, '.') < 0 {
    return path
  }
  let view : StringView = path
  let out : Array[StringView] = []
  let mut i = 0
  let mut synthetic_slash = false
  while synthetic_slash || i < len {
    if synthetic_slash {
      // Virtual leading '/' created by rules B or C followed by `view[i..]`.
      synthetic_slash = false
      let rem = len - i
      if rem == 1 && view.unsafe_get(i) == '.' {
        // Rule B: "/." -> "/"
        i += 1
        synthetic_slash = true
        continue
      }
      if rem >= 2 && view.unsafe_get(i) == '.' && view.unsafe_get(i + 1) == '/' {
        // Rule B: "/./" -> "/"
        i += 2
        synthetic_slash = true
        continue
      }
      if rem == 2 && view.unsafe_get(i) == '.' && view.unsafe_get(i + 1) == '.' {
        // Rule C: "/.." -> "/", pop last segment
        ignore(out.pop())
        i += 2
        synthetic_slash = true
        continue
      }
      if rem >= 3 &&
        view.unsafe_get(i) == '.' &&
        view.unsafe_get(i + 1) == '.' &&
        view.unsafe_get(i + 2) == '/' {
        // Rule C: "/../" -> "/", pop last segment
        ignore(out.pop())
        i += 3
        synthetic_slash = true
        continue
      }
      // Rule E: move "/" + segment up to next '/' as a single stack entry so a
      // later Rule C pop removes the whole segment including its leading '/'.
      if i == len {
        out.push("/")
      } else {
        let mut seg_end = i
        while seg_end < len && view.unsafe_get(seg_end) != '/' {
          seg_end += 1
        }
        // Invariant: whenever `synthetic_slash` is true and `i < len`, the
        // preceding rule consumed a trailing '/', so `view[i - 1] == '/'`.
        out.push(view.unsafe_view(start=i - 1, end=seg_end))
        i = seg_end
      }
      continue
    }
    let rem = len - i
    let c0 = view.unsafe_get(i)
    // Rule A: "../" or "./"
    if c0 == '.' {
      if rem >= 2 && view.unsafe_get(i + 1) == '/' {
        i += 2
        continue
      }
      if rem >= 3 &&
        view.unsafe_get(i + 1) == '.' &&
        view.unsafe_get(i + 2) == '/' {
        i += 3
        continue
      }
      // Rule D: "." or ".."
      if rem == 1 {
        i += 1
        continue
      }
      if rem == 2 && view.unsafe_get(i + 1) == '.' {
        i += 2
        continue
      }
    } else if c0 == '/' {
      // Rule B: "/./" or "/."
      if rem == 2 && view.unsafe_get(i + 1) == '.' {
        i += 2
        synthetic_slash = true
        continue
      }
      if rem >= 3 &&
        view.unsafe_get(i + 1) == '.' &&
        view.unsafe_get(i + 2) == '/' {
        i += 3
        synthetic_slash = true
        continue
      }
      // Rule C: "/../" or "/.."
      if rem == 3 &&
        view.unsafe_get(i + 1) == '.' &&
        view.unsafe_get(i + 2) == '.' {
        ignore(out.pop())
        i += 3
        synthetic_slash = true
        continue
      }
      if rem >= 4 &&
        view.unsafe_get(i + 1) == '.' &&
        view.unsafe_get(i + 2) == '.' &&
        view.unsafe_get(i + 3) == '/' {
        ignore(out.pop())
        i += 4
        synthetic_slash = true
        continue
      }
    }
    // Rule E: move first segment (including initial '/' if any) up to next '/'.
    let mut seg_end = i + 1
    while seg_end < len && view.unsafe_get(seg_end) != '/' {
      seg_end += 1
    }
    out.push(view.unsafe_view(start=i, end=seg_end))
    i = seg_end
  }
  let builder = StringBuilder(capacity=len)
  for seg in out {
    builder.write_view(seg)
  }
  builder.to_string()
}

///|
/// Merges `base_path` and relative `ref_path` per RFC 3986 §5.2.3.
fn merge_paths(
  base_has_authority : Bool,
  base_path : String,
  ref_path : String,
) -> String {
  if base_has_authority && base_path.length() == 0 {
    return "/" + ref_path
  }
  let slash = last_index_char(base_path, '/')
  if slash < 0 {
    return ref_path
  }
  let builder = StringBuilder(capacity=slash + 1 + ref_path.length())
  builder.write_view(base_path.unsafe_view(start=0, end=slash + 1))
  builder.write_string(ref_path)
  builder.to_string()
}

///|
/// Decodes an already-validated escaped path produced during `resolve`,
/// preserving any non-canonical encoding in `raw_path`.
fn resolved_path_parts(escaped : String) -> (String, String) {
  let decoded = unescape_component(escaped) catch { _ => escaped }
  let raw_path = compute_raw_hint(escaped, MODE_PATH)
  (decoded, raw_path)
}

///|
/// Resolves a URI reference `ref_url` against base URI `self` according to
/// RFC 3986 §5.2.
///
/// The reference may be relative or absolute. Dot-segments (`.` and `..`) are
/// normalized per RFC 3986 §5.2.4, and the target fragment always comes from
/// `ref_url` per RFC 3986 §5.2.2 (including an explicitly empty `#`).
pub fn Url::resolve(self : Url, ref_url : Url) -> Url {
  if ref_url.scheme.length() > 0 {
    let cleaned = remove_dot_segments(ref_url.effective_escaped_path())
    let (path, raw_path) = resolved_path_parts(cleaned)
    return {
      scheme: ref_url.scheme,
      has_authority: ref_url.has_authority,
      has_userinfo: ref_url.has_userinfo,
      username: ref_url.username,
      raw_username: ref_url.raw_username,
      password: ref_url.password,
      raw_password: ref_url.raw_password,
      host: ref_url.host,
      path,
      raw_path,
      raw_query: ref_url.raw_query,
      force_query: ref_url.force_query,
      has_fragment: ref_url.has_fragment,
      fragment: ref_url.fragment,
      raw_fragment: ref_url.raw_fragment,
    }
  }
  if ref_url.has_authority {
    let cleaned = remove_dot_segments(ref_url.effective_escaped_path())
    let (path, raw_path) = resolved_path_parts(cleaned)
    return {
      scheme: self.scheme,
      has_authority: true,
      has_userinfo: ref_url.has_userinfo,
      username: ref_url.username,
      raw_username: ref_url.raw_username,
      password: ref_url.password,
      raw_password: ref_url.raw_password,
      host: ref_url.host,
      path,
      raw_path,
      raw_query: ref_url.raw_query,
      force_query: ref_url.force_query,
      has_fragment: ref_url.has_fragment,
      fragment: ref_url.fragment,
      raw_fragment: ref_url.raw_fragment,
    }
  }
  if ref_url.path.length() == 0 && ref_url.raw_path.length() == 0 {
    let (raw_query, force_query) = if ref_url.raw_query.length() > 0 ||
      ref_url.force_query {
      (ref_url.raw_query, ref_url.force_query)
    } else {
      (self.raw_query, self.force_query)
    }
    return {
      scheme: self.scheme,
      has_authority: self.has_authority,
      has_userinfo: self.has_userinfo,
      username: self.username,
      raw_username: self.raw_username,
      password: self.password,
      raw_password: self.raw_password,
      host: self.host,
      path: self.path,
      raw_path: self.raw_path,
      raw_query,
      force_query,
      has_fragment: ref_url.has_fragment,
      fragment: ref_url.fragment,
      raw_fragment: ref_url.raw_fragment,
    }
  }
  let ref_escaped = ref_url.effective_escaped_path()
  let merged = if ref_escaped.length() > 0 && ref_escaped.unsafe_get(0) == '/' {
    ref_escaped
  } else {
    merge_paths(self.has_authority, self.effective_escaped_path(), ref_escaped)
  }
  let cleaned = remove_dot_segments(merged)
  let (path, raw_path) = resolved_path_parts(cleaned)
  {
    scheme: self.scheme,
    has_authority: self.has_authority,
    has_userinfo: self.has_userinfo,
    username: self.username,
    raw_username: self.raw_username,
    password: self.password,
    raw_password: self.raw_password,
    host: self.host,
    path,
    raw_path,
    raw_query: ref_url.raw_query,
    force_query: ref_url.force_query,
    has_fragment: ref_url.has_fragment,
    fragment: ref_url.fragment,
    raw_fragment: ref_url.raw_fragment,
  }
}

///|
pub impl Show for Url with fn output(self, logger) {
  logger.write_string(self.to_string_impl(redact_password=false))
}

///|
pub impl Show for Url with fn to_string(self) {
  self.to_string_impl(redact_password=false)
}

///|
pub impl @debug.Debug for Url with fn to_repr(self) {
  @debug.Repr::opaque_(
    "Url",
    @debug.Repr::string(self.to_string_impl(redact_password=true)),
  )
}

///|
/// Recomposes the URL per RFC 3986 §5.3 with per-component percent-encoding
/// (while emitting `raw_query()` verbatim as stored). Preserves authority
/// boundaries (`/.` guard when a path without authority starts with `//`) and
/// relative-path colon boundaries (`./` guard).
fn Url::to_string_impl(self : Url, redact_password~ : Bool) -> String {
  let est = self.scheme.length() +
    self.username.length() +
    self.host.length() +
    self.path.length() +
    self.raw_query.length() +
    self.fragment.length() +
    16
  let builder = StringBuilder(capacity=est)
  let mut has_prefix = false
  if self.scheme.length() > 0 {
    builder.write_string(self.scheme)
    builder.write_char(':')
    has_prefix = true
  }
  if self.has_authority {
    builder.write_string("//")
    has_prefix = true
    if self.has_userinfo {
      if self.raw_username.length() > 0 {
        builder.write_string(self.raw_username)
      } else {
        write_escaped(builder, self.username, MODE_USERINFO)
      }
      if self.password is Some(pw) {
        builder.write_char(':')
        if redact_password {
          builder.write_string("xxxxx")
        } else if self.raw_password.length() > 0 {
          builder.write_string(self.raw_password)
        } else {
          write_escaped(builder, pw, MODE_USERINFO)
        }
      }
      builder.write_char('@')
    }
    if self.host.length() > 0 {
      write_host_escaped(builder, self.host)
    }
  }
  let escaped_path = self.effective_escaped_path()
  if escaped_path.length() > 0 {
    if self.has_authority && escaped_path.unsafe_get(0) != '/' {
      builder.write_char('/')
    } else if !self.has_authority &&
      escaped_path.length() >= 2 &&
      escaped_path.unsafe_get(0) == '/' &&
      escaped_path.unsafe_get(1) == '/' {
      // RFC 3986 §3.3 / WHATWG §4.5: prevent a path starting with "//" from
      // being reparsed as an authority when no authority is present.
      builder.write_string("/.")
    } else if !has_prefix && first_segment_has_colon(escaped_path) {
      // RFC 3986 §4.2: guard first relative path segment containing ':'.
      builder.write_string("./")
    }
    builder.write_string(escaped_path)
  }
  if self.force_query || self.raw_query.length() > 0 {
    builder.write_char('?')
    builder.write_string(self.raw_query)
  }
  if self.has_fragment ||
    self.fragment.length() > 0 ||
    self.raw_fragment.length() > 0 {
    builder.write_char('#')
    builder.write_string(self.effective_escaped_fragment())
  }
  builder.to_string()
}
