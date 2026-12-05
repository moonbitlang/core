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
/// A single part in a MIME multipart message.
///
/// Holds an immutable `Header` and a `BytesView` body slice. For parts
/// returned by `parse`, `body` borrows directly from the input buffer without
/// copying; copy the bytes if you need to retain a part's body after releasing
/// the larger message buffer.
pub struct Part {
  headers : Header
  body : BytesView
}

///|
/// Creates a `Part` from optional immutable `Header` and a raw body view.
pub fn Part::Part(headers? : Header, body~ : BytesView) -> Part {
  { headers: headers.unwrap_or_else(Header::empty), body, }
}

///|
/// Escapes special characters in `Content-Disposition` quoted parameter values,
/// matching Go's `mime/multipart` (`\` -> `\\`, `"` -> `\"`, `\r` -> `%0D`,
/// `\n` -> `%0A`).
fn escape_quotes(s : StringView) -> String {
  let len = s.length()
  let mut needs_escape = false
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu == '\\' || cu == '"' || cu == '\r' || cu == '\n' {
      needs_escape = true
      break
    }
  }
  if !needs_escape {
    return s.to_owned()
  }
  let buf = StringBuilder(capacity=len + 8)
  let mut seg_start = 0
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    let repl = match cu {
      '\\' => "\\\\"
      '"' => "\\\""
      '\r' => "%0D"
      '\n' => "%0A"
      _ => continue
    }
    if i > seg_start {
      buf.write_substring(s.data(), s.start_offset() + seg_start, i - seg_start)
    }
    buf.write_string(repl)
    seg_start = i + 1
  }
  if seg_start < len {
    buf.write_substring(s.data(), s.start_offset() + seg_start, len - seg_start)
  }
  buf.to_string()
}

///|
/// Creates a `multipart/form-data` text field part with
/// `Content-Disposition: form-data; name="<name>"` and a UTF-8 encoded body.
pub fn Part::form_field(name~ : StringView, value~ : StringView) -> Part {
  let escaped_name = escape_quotes(name)
  let disp = "form-data; name=\"\{escaped_name}\""
  let index : Map[String, Array[String]] = Map([], capacity=1)
  index["Content-Disposition"] = [disp]
  {
    headers: { entries: [("Content-Disposition", disp)], index, },
    body: @utf8.encode(value),
  }
}

///|
/// Creates a `multipart/form-data` file upload part with
/// `Content-Disposition: form-data; name="<name>"; filename="<filename>"` and
/// `Content-Type` (defaulting to `"application/octet-stream"`).
///
/// Follows RFC 7578 section 4.2 and Go's `Writer.CreateFormFile` by emitting
/// quoted `filename="..."` (escaping `\`, `"`, `\r`, `\n`) rather than
/// RFC 2231 `filename*`.
pub fn Part::form_file(
  name~ : StringView,
  filename~ : StringView,
  content_type? : StringView,
  body~ : BytesView,
) -> Part {
  let escaped_name = escape_quotes(name)
  let escaped_filename = escape_quotes(filename)
  let disp = "form-data; name=\"\{escaped_name}\"; filename=\"\{escaped_filename}\""
  let ct = match content_type {
    None => "application/octet-stream"
    Some(ct) => ct.to_owned()
  }
  let index : Map[String, Array[String]] = Map([], capacity=2)
  index["Content-Disposition"] = [disp]
  index["Content-Type"] = [ct]
  {
    headers: {
      entries: [("Content-Disposition", disp), ("Content-Type", ct)],
      index,
    },
    body,
  }
}

///|
/// Returns the `name` parameter if this part's first `Content-Disposition`
/// header has type `"form-data"`, or `None` if absent or malformed.
pub fn Part::form_name(self : Part) -> String? {
  self.headers.form_name()
}

///|
/// Returns the sanitized `filename` parameter of this part's first
/// `Content-Disposition` header (stripping POSIX `/` directory prefixes per
/// RFC 7578 section 4.2), or `None` if absent or malformed.
///
/// An explicit empty `filename=""` returns `Some("")`. Use
/// `part.headers.raw_filename()` if you need the unstripped value.
pub fn Part::filename(self : Part) -> String? {
  self.headers.filename()
}
