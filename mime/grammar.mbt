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
// 128-bit bitmap for RFC 2045 tspecials:
// "(" / ")" / "<" / ">" / "@" / "," / ";" / ":" / "\" / <"> / "/" / "[" / "]" / "?" / "="
const TSPECIAL_LO : UInt64 = (1UL << 34) | // '"'
  (1UL << 40) | // '('
  (1UL << 41) | // ')'
  (1UL << 44) | // ','
  (1UL << 47) | // '/'
  (1UL << 58) | // ':'
  (1UL << 59) | // ';'
  (1UL << 60) | // '<'
  (1UL << 61) | // '='
  (1UL << 62) | // '>'
  (1UL << 63) // '?'

///|
const TSPECIAL_HI : UInt64 = (1UL << (64 - 64)) | // '@'
  (1UL << (91 - 64)) | // '['
  (1UL << (92 - 64)) | // '\\'
  (1UL << (93 - 64)) // ']'

///|
// 128-bit bitmap for RFC 2045 token chars:
// any US-ASCII char in 0x21..0x7E except tspecials.
const TOKEN_LO : UInt64 = 0xFFFF_FFFE_0000_0000UL &
  (TSPECIAL_LO ^ 0xFFFF_FFFF_FFFF_FFFFUL)

///|
const TOKEN_HI : UInt64 = 0x7FFF_FFFF_FFFF_FFFFUL &
  (TSPECIAL_HI ^ 0xFFFF_FFFF_FFFF_FFFFUL)

///|
// 128-bit bitmap for RFC 2231 section 7 attr-char:
// token char except '*', '\'', '%'.
const ATTR_LO : UInt64 = TOKEN_LO &
  (((1UL << 37) | (1UL << 39) | (1UL << 42)) ^ 0xFFFF_FFFF_FFFF_FFFFUL)

///|
const ATTR_HI : UInt64 = TOKEN_HI

///|
/// Reports whether `cu` is an RFC 2231 section 7 attr-char.
fn is_attr_char(cu : UInt16) -> Bool {
  if cu < 64 {
    ((ATTR_LO >> cu.to_int()) & 1UL) != 0UL
  } else if cu < 128 {
    ((ATTR_HI >> (cu.to_int() - 64)) & 1UL) != 0UL
  } else {
    false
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
  if cu >= '0' && cu <= '9' {
    cu.to_int() - '0'
  } else if cu >= 'a' && cu <= 'f' {
    cu.to_int() - 'a' + 10
  } else if cu >= 'A' && cu <= 'F' {
    cu.to_int() - 'A' + 10
  } else {
    -1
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
/// Appends the UTF-8 encoding of `s` to `out`, replacing unpaired UTF-16
/// surrogates with U+FFFD.
fn append_utf8(out : Array[Byte], s : StringView) -> Unit {
  for c in s {
    let cp = c.to_int()
    if cp < 0x80 {
      out.push(cp.to_byte())
    } else if cp < 0x800 {
      out.push((0xC0 | (cp >> 6)).to_byte())
      out.push((0x80 | (cp & 0x3F)).to_byte())
    } else if cp < 0x10000 {
      let scalar = if cp >= 0xD800 && cp <= 0xDFFF { 0xFFFD } else { cp }
      out.push((0xE0 | (scalar >> 12)).to_byte())
      out.push((0x80 | ((scalar >> 6) & 0x3F)).to_byte())
      out.push((0x80 | (scalar & 0x3F)).to_byte())
    } else {
      out.push((0xF0 | (cp >> 18)).to_byte())
      out.push((0x80 | ((cp >> 12) & 0x3F)).to_byte())
      out.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      out.push((0x80 | (cp & 0x3F)).to_byte())
    }
  }
}
