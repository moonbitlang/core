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

///|
/// Whether a UTF-16 code unit is one of the characters ECMAScript's
/// `String.prototype.trim` removes: WhiteSpace (TAB, VT, FF, ZWNBSP and the
/// Space_Separator category) and LineTerminator (LF, CR, LS and PS). Every one
/// of them is in the BMP, so a surrogate never matches.
fn is_trim_whitespace(code_unit : UInt16) -> Bool {
  code_unit
  is ('\t'..<='\r'
  | ' '
  | '\u{A0}'
  | '\u{1680}'
  | '\u{2000}'..<='\u{200A}'
  | '\u{2028}'
  | '\u{2029}'
  | '\u{202F}'
  | '\u{205F}'
  | '\u{3000}'
  | '\u{FEFF}')
}

///|
/// Returns the view without leading and trailing Unicode white space.
///
/// The characters removed are those of JavaScript's `String.prototype.trim`
/// (ECMA-262 WhiteSpace and LineTerminator): U+0009..U+000D, U+0020, U+00A0,
/// U+1680, U+2000..U+200A, U+2028, U+2029, U+202F, U+205F, U+3000 and U+FEFF.
///
/// This differs from `trim()` with its default `chars`, which removes only
/// `"\t\n\r "`, and from `Char::is_whitespace` (the Unicode White_Space
/// property) in two characters: U+0085 NEXT LINE is kept and U+FEFF ZERO WIDTH
/// NO-BREAK SPACE (the byte order mark) is removed.
///
/// Example:
///
/// ```mbt check
/// test {
///   let s = "<\u{3000}\u{A0}hello world\u{2028}\t>"
///   let view = s[1:s.length() - 1]
///   inspect(view.trim_whitespace(), content="hello world")
///   inspect("\u{FEFF}text".trim_whitespace(), content="text")
///   inspect("\u{85}text".trim_whitespace(), content="\u{85}text")
/// }
/// ```
pub fn StringView::trim_whitespace(self : StringView) -> StringView {
  let str = self.str()
  let mut start = self.start()
  let mut end = self.end()
  while start < end && is_trim_whitespace(str.unsafe_get(start)) {
    start += 1
  }
  while end > start && is_trim_whitespace(str.unsafe_get(end - 1)) {
    end -= 1
  }
  str.unsafe_view(start~, end~)
}

///|
/// Returns a view of the string without leading and trailing Unicode white
/// space.
///
/// The characters removed are those of JavaScript's `String.prototype.trim`;
/// see `StringView::trim_whitespace` for the list.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     "\u{3000}\u{A0} hello world\u{2028}\t".trim_whitespace(),
///     content="hello world",
///   )
///   inspect("\u{200B}text".trim_whitespace(), content="\u{200B}text")
///   inspect(" \u{2003} ".trim_whitespace(), content="")
/// }
/// ```
pub fn String::trim_whitespace(self : String) -> StringView {
  self[:].trim_whitespace()
}
