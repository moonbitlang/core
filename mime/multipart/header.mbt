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
/// Immutable, case-insensitive, multi-value MIME headers for a multipart part.
///
/// Header names are normalized to canonical MIME casing (for example,
/// `"Content-Disposition"` and `"Content-Type"`), matching Go's
/// `net/textproto.CanonicalMIMEHeaderKey`. Lookups (`get`, `get_all`,
/// `contains`) are ASCII case-insensitive, and repeated headers with the same
/// name are preserved in wire/insertion order without lossy joining.
///
/// Equality compares header names and their ordered value lists, independent
/// of the relative order of distinct header names.
struct Header {
  entries : Array[(String, String)]
  index : Map[String, Array[String]]
}

///|
pub impl Eq for Header with fn equal(self, other) {
  self.index == other.index
}

///|
pub impl @debug.Debug for Header with fn to_repr(self) {
  Repr(self.entries)
}

///|
/// Creates an empty `Header`.
fn Header::empty() -> Header {
  { entries: [], index: Map([]), }
}

///|
/// Creates an immutable `Header` from `(name, value)` pairs.
///
/// Valid header names are normalized to canonical MIME casing; repeated header
/// names are preserved in order. Invalid header names or values are preserved
/// on the `Header` and rejected when passed to `encode`.
pub fn Header::Header(entries : ArrayView[(String, String)]) -> Header {
  if entries.is_empty() {
    return Header::empty()
  }
  let n = entries.length()
  let out_entries : Array[(String, String)] = Array(capacity=n)
  let index : Map[String, Array[String]] = Map([], capacity=n)
  for entry in entries {
    let (raw_key, val) = entry
    let key = canonical_header_key_view(raw_key)
    out_entries.push((key, val))
    match index.get(key) {
      Some(values) => values.push(val)
      None => index[key] = [val]
    }
  }
  { entries: out_entries, index, }
}

///|
/// Returns the first header value associated with `name` (ASCII
/// case-insensitive), or `None` if no such header is present.
///
/// Matches Go's `textproto.MIMEHeader.Get`. Use `get_all` to inspect all
/// values when a header name appears multiple times.
pub fn Header::get(self : Header, name : StringView) -> String? {
  let key = canonical_header_key_view(name)
  match self.index.get(key) {
    Some(values) if !values.is_empty() => Some(values[0])
    _ => None
  }
}

///|
/// Returns all header values associated with `name` (ASCII case-insensitive)
/// in wire/insertion order, or an empty view if `name` is absent.
pub fn Header::get_all(self : Header, name : StringView) -> ArrayView[String] {
  let key = canonical_header_key_view(name)
  match self.index.get(key) {
    Some(values) => values
    None => []
  }
}

///|
/// Reports whether this header contains at least one entry for `name` (ASCII
/// case-insensitive).
pub fn Header::contains(self : Header, name : StringView) -> Bool {
  self.get(name) is Some(_)
}

///|
/// Reports whether this header contains no entries.
pub fn Header::is_empty(self : Header) -> Bool {
  self.entries.is_empty()
}

///|
/// Returns the total number of header entries (counting repeated header lines).
pub fn Header::length(self : Header) -> Int32 {
  self.entries.length()
}

///|
/// Iterates over all `(canonical_name, value)` header entries in wire or
/// insertion order.
pub fn Header::iter(self : Header) -> Iter[(String, String)] {
  self.entries.iter()
}

///|
/// Parses the first `Content-Disposition` header value via `@mime.parse_media_type`.
fn Header::parse_content_disposition(
  self : Header,
) -> (String, Map[String, String])? {
  guard self.get("Content-Disposition") is Some(v) else { return None }
  if has_unpaired_surrogate(v) {
    return None
  }
  Some(@mime.parse_media_type(v)) catch {
    _ => None
  }
}

///|
/// Returns the `name` parameter if this header's first `Content-Disposition`
/// has type `"form-data"`, or `None` if absent or malformed.
///
/// Use `get_all("Content-Disposition")` if you need to detect or reject
/// duplicate `Content-Disposition` headers.
pub fn Header::form_name(self : Header) -> String? {
  match self.parse_content_disposition() {
    Some((disp, params)) if disp == "form-data" => params.get("name")
    _ => None
  }
}

///|
/// Returns the raw (unstripped) `filename` parameter of this header's first
/// `Content-Disposition` (including RFC 2231 `filename*` and continuation
/// decoding via `@mime.parse_media_type`), or `None` if absent or malformed.
///
/// Warning: the returned value may contain directory path components (such as
/// `"../secret"` or `"/etc/passwd"`). Prefer `filename()` unless you
/// specifically need the unmodified client-supplied path.
pub fn Header::raw_filename(self : Header) -> String? {
  match self.parse_content_disposition() {
    Some((_, params)) => params.get("filename")
    None => None
  }
}

///|
/// Returns the sanitized `filename` parameter of this header's first
/// `Content-Disposition` (including RFC 2231 `filename*` and continuation
/// decoding via `@mime.parse_media_type`), or `None` if absent or malformed.
///
/// Unlike `None` (no `filename` parameter), an explicit empty `filename=""`
/// returns `Some("")`. When non-empty, any POSIX `/` directory prefix is
/// stripped (matching RFC 7578 section 4.2 and Go's Unix `filepath.Base`
/// behavior). Use `raw_filename()` if you need the unstripped value.
pub fn Header::filename(self : Header) -> String? {
  match self.raw_filename() {
    None => None
    Some("") => Some("")
    Some(name) => Some(posix_base(name))
  }
}

///|
/// Strips POSIX `/` directory path prefixes from `path`, matching `path.Base`.
fn posix_base(path : String) -> String {
  if path.is_empty() {
    return ""
  }
  let mut end = path.length()
  while end > 0 && path.unsafe_get(end - 1) == '/' {
    end -= 1
  }
  if end == 0 {
    return "/"
  }
  let mut start = end
  while start > 0 && path.unsafe_get(start - 1) != '/' {
    start -= 1
  }
  if start == 0 && end == path.length() {
    return path
  }
  path.unsafe_substring(start~, end~)
}

///|
/// Extracts and validates the `boundary` parameter from a `multipart/*`
/// `Content-Type` header value using `@mime.parse_media_type`.
///
/// Raises `MultipartError` (`Malformed`) if `content_type` cannot be parsed,
/// is not a `multipart/*` media type, lacks a `boundary` parameter, or has an
/// invalid RFC 2046 boundary value.
pub fn boundary_from_content_type(
  content_type : StringView,
) -> String raise MultipartError {
  if has_unpaired_surrogate(content_type) {
    raise make_error(Malformed, "multipart: malformed Content-Type header")
  }
  let (mt, params) = @mime.parse_media_type(content_type) catch {
    err =>
      raise make_error(Malformed, "multipart: invalid Content-Type: \{err}")
  }
  if !mt.has_prefix("multipart/") {
    raise make_error(
      Malformed,
      "multipart: expected multipart/* Content-Type, got \{mt}",
    )
  }
  guard params.get("boundary") is Some(boundary) else {
    raise make_error(Malformed, "multipart: missing boundary in Content-Type")
  }
  let _ = validate_boundary(boundary, kind=Malformed)
  boundary
}

///|
/// Formats a `multipart/<subtype>; boundary=...` `Content-Type` header value
/// using `@mime.format_media_type` (automatically quoting `boundary` when it
/// contains RFC 2045 special characters such as spaces, `:`, `(`, `=`, or `?`).
///
/// `subtype` defaults to `"form-data"`. Raises `MultipartError` (`InvalidInput`)
/// if `boundary` is not a valid RFC 2046 boundary or `subtype` is not a valid
/// RFC 2045 token.
pub fn content_type(
  boundary~ : StringView,
  subtype~ : StringView = "form-data",
) -> String raise MultipartError {
  let _ = validate_boundary(boundary, kind=InvalidInput)
  if subtype.is_empty() || subtype.contains("/") {
    raise make_error(InvalidInput, "multipart: invalid multipart subtype")
  }
  @mime.format_media_type("multipart/\{subtype}", params={
    "boundary": boundary.to_owned(),
  }) catch {
    err =>
      raise make_error(InvalidInput, "multipart: invalid Content-Type: \{err}")
  }
}
