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
/// Reports whether `cu` is an RFC 2231 section 7 attr-char.
fn is_attr_char(cu : UInt16) -> Bool {
  match cu {
    '!'
    | '#'
    | '$'
    | '&'
    | '+'
    | '-'
    | '.'
    | '0'..<='9'
    | 'A'..<='Z'
    | '^'..<='~' => true
    _ => false
  }
}

///|
/// Reports whether `s` is a non-empty RFC 2045 token.
fn is_token(s : StringView) -> Bool {
  lexmatch s {
    re"^[!#-'*+\-.0-9A-Z^-~]+$" => true
    _ => false
  }
}

///|
/// Reports whether `s` needs RFC 2231 extended parameter encoding.
/// Matches Go's `mime` rule: any character outside `0x20..0x7E` except `'\t'`.
fn needs_encoding(s : StringView) -> Bool {
  lexmatch s {
    re"^[\t\u{20}-\u{7E}]*$" => false
    _ => true
  }
}

///|
/// Returns the numeric value of an ASCII hex digit, or `-1` if not hex.
fn hex_value(cu : UInt16) -> Int32 {
  match cu {
    '0'..<='9' => cu.to_int() - '0'
    'a'..<='f' => cu.to_int() - 'a' + 10
    'A'..<='F' => cu.to_int() - 'A' + 10
    _ => -1
  }
}

///|
const HEX_UPPER : Bytes = b"0123456789ABCDEF"

///|
/// Returns the uppercase ASCII hex digit for a nibble in `0..15`.
fn upper_hex_char(nibble : Int32) -> Char {
  HEX_UPPER[nibble].to_char()
}

///|
/// Writes a run of ASCII uppercase letters (`A-Z`) in lowercase.
fn write_ascii_lower_run(buf : StringBuilder, run : StringView) -> Unit {
  for c in run {
    buf.write_char(c.to_ascii_lowercase())
  }
}

///|
/// Writes `s` to `buf` with ASCII uppercase letters converted to lowercase.
fn write_ascii_lower(buf : StringBuilder, s : StringView) -> Unit {
  let mut cur = s
  for ;; {
    lexmatch cur {
      (re"[A-Z]+" as upper, before=lit, after=next) => {
        buf.write_view(lit)
        write_ascii_lower_run(buf, upper)
        cur = next
      }
      _ => {
        buf.write_view(cur)
        return
      }
    }
  }
}

///|
/// Returns `s` with ASCII uppercase letters converted to lowercase, avoiding
/// a `StringBuilder` allocation when `s` is already lowercase.
fn ascii_lower_view(s : StringView) -> String {
  lexmatch s {
    (re"[A-Z]+" as upper, before=lit, after=next) => {
      let buf = StringBuilder(capacity=s.length())
      buf.write_view(lit)
      write_ascii_lower_run(buf, upper)
      write_ascii_lower(buf, next)
      buf.to_string()
    }
    _ => s.to_owned()
  }
}

///|
/// Writes a run of uppercase media-type characters (`A-Z`, `U+0130`, `U+212A`)
/// in Go's `strings.ToLower` ASCII form.
fn write_lowered_media_run(buf : StringBuilder, run : StringView) -> Unit {
  for c in run {
    buf.write_char(
      match c {
        '\u{0130}' => 'i'
        '\u{212A}' => 'k'
        _ => c.to_ascii_lowercase()
      },
    )
  }
}

///|
/// Returns `s` with Go's simple-lowercase ASCII mapping applied (`A..Z`,
/// `U+0130` -> `i`, `U+212A` -> `k`), avoiding a `StringBuilder` allocation
/// when `s` is already lowercase ASCII.
fn lower_media_type_view(s : StringView) -> String {
  lexmatch s {
    (re"[A-Z\u{0130}\u{212A}]+" as upper, before=lit, after=next) => {
      let buf = StringBuilder(capacity=s.length())
      buf.write_view(lit)
      write_lowered_media_run(buf, upper)
      let mut cur = next
      for ;; {
        lexmatch cur {
          (re"[A-Z\u{0130}\u{212A}]+" as upper, before=lit, after=next) => {
            buf.write_view(lit)
            write_lowered_media_run(buf, upper)
            cur = next
          }
          _ => {
            buf.write_view(cur)
            break
          }
        }
      }
      buf.to_string()
    }
    _ => s.to_owned()
  }
}

///|
/// Appends the UTF-8 encoding of `s` to `out`.
fn append_utf8(out : Array[Byte], s : StringView) -> Unit {
  for i in 0..<s.length() {
    let cu = s[i]
    if cu >= 0x80 {
      for b in @utf8.encode(s[i:]) {
        out.push(b)
      }
      return
    }
    out.push(cu.to_byte())
  }
}
