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
/// Returns the view without the leading characters that satisfy `pred`.
///
/// `pred` is called on the characters from the start, once each, until one
/// fails it or the view runs out.
///
/// Example:
///
/// ```mbt check
/// test {
///   let s = "123abc456"
///   inspect(s[:].trim_start_by(Char::is_ascii_digit), content="abc456")
///   inspect(s[3:].trim_start_by(c => c == 'z'), content="abc456")
/// }
/// ```
#locals(pred)
pub fn StringView::trim_start_by(
  self : StringView,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  for view = self {
    match view {
      [c, .. rest] if pred(c) => continue rest
      _ => break view
    }
  }
}

///|
/// Returns a view of the string without the leading characters that satisfy
/// `pred`.
///
/// `pred` is called on the characters from the start, once each, until one
/// fails it or the string runs out.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     "\u{3000} hello ".trim_start_by(Char::is_whitespace),
///     content="hello ",
///   )
/// }
/// ```
pub fn String::trim_start_by(
  self : String,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  self[:].trim_start_by(pred)
}

///|
/// Returns the view without the trailing characters that satisfy `pred`.
///
/// `pred` is called on the characters from the end, once each, until one
/// fails it or the view runs out.
///
/// Example:
///
/// ```mbt check
/// test {
///   let s = "123abc456"
///   inspect(s[:].trim_end_by(Char::is_ascii_digit), content="123abc")
///   inspect(s[:6].trim_end_by(Char::is_ascii_digit), content="123abc")
/// }
/// ```
#locals(pred)
pub fn StringView::trim_end_by(
  self : StringView,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  for view = self {
    match view {
      [.. rest, c] if pred(c) => continue rest
      _ => break view
    }
  }
}

///|
/// Returns a view of the string without the trailing characters that satisfy
/// `pred`.
///
/// `pred` is called on the characters from the end, once each, until one
/// fails it or the string runs out.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(" hello\u{2028}\t".trim_end_by(Char::is_whitespace), content=" hello")
/// }
/// ```
pub fn String::trim_end_by(
  self : String,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  self[:].trim_end_by(pred)
}

///|
/// Returns the view without the leading and trailing characters that satisfy
/// `pred`.
///
/// `trim()` removes the characters of a fixed set; `trim_by` takes any
/// predicate, such as `Char::is_whitespace` (the Unicode White_Space
/// property, the set Rust's `str::trim` removes).
///
/// `pred` is called at most once per character: first from the start until
/// a character fails it, then from the end back towards that character.
///
/// Example:
///
/// ```mbt check
/// test {
///   let s = "<\u{A0}hello world\u{3000}>"
///   inspect(
///     s[1:s.length() - 1].trim_by(Char::is_whitespace),
///     content="hello world",
///   )
///   inspect(
///     s[:].trim_by(c => c is ('<' | '>')),
///     content="\u{A0}hello world\u{3000}",
///   )
/// }
/// ```
#locals(pred)
pub fn StringView::trim_by(
  self : StringView,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  for view = self {
    match view {
      [c, .. rest] => {
        if pred(c) {
          continue rest
        }
        // `c` stays, so trim only what follows it and never test it again.
        let tail = for tail = rest {
          match tail {
            [.. init, c] if pred(c) => continue init
            _ => break tail
          }
        }
        break view.str().unsafe_view(start=view.start(), end=tail.end())
      }
      [] => break view
    }
  }
}

///|
/// Returns a view of the string without the leading and trailing characters
/// that satisfy `pred`.
///
/// `trim()` removes the characters of a fixed set; `trim_by` takes any
/// predicate. `pred` is called at most once per character: first from the
/// start until a character fails it, then from the end back towards that
/// character.
///
/// For instance, JavaScript's `String.prototype.trim` removes the Unicode
/// White_Space characters except U+0085 NEXT LINE, plus U+FEFF (the byte
/// order mark).
///
/// Example:
///
/// ```mbt check
/// test {
///   let js_space = (c : Char) => {
///     (c.is_whitespace() && c != '\u{85}') || c == '\u{FEFF}'
///   }
///   inspect("\u{FEFF} text\u{2029}".trim_by(js_space), content="text")
///   inspect("\u{85}text".trim_by(js_space), content="\u{85}text")
///   inspect("\u{85}text".trim_by(Char::is_whitespace), content="text")
/// }
/// ```
pub fn String::trim_by(
  self : String,
  pred : (Char) -> Bool raise?,
) -> StringView raise? {
  self[:].trim_by(pred)
}
