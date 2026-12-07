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
// 0x21..0x3F (bits 33..63) minus TSPECIAL_LO.
const TOKEN_LO : UInt64 = 0xFFFF_FFFE_0000_0000UL &
  (TSPECIAL_LO ^ 0xFFFF_FFFF_FFFF_FFFFUL)

///|
// 0x40..0x7E (bits 0..62 of upper half) minus TSPECIAL_HI.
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
/// Reports whether `cu` is an RFC 2045 tspecial character.
fn is_tspecial(cu : UInt16) -> Bool {
  if cu < 64 {
    ((TSPECIAL_LO >> cu.to_int()) & 1UL) != 0UL
  } else if cu < 128 {
    ((TSPECIAL_HI >> (cu.to_int() - 64)) & 1UL) != 0UL
  } else {
    false
  }
}

///|
/// Reports whether `cu` is an RFC 2045 token character.
fn is_token_char(cu : UInt16) -> Bool {
  if cu < 64 {
    ((TOKEN_LO >> cu.to_int()) & 1UL) != 0UL
  } else if cu < 128 {
    ((TOKEN_HI >> (cu.to_int() - 64)) & 1UL) != 0UL
  } else {
    false
  }
}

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
  let len = s.length()
  if len == 0 {
    return false
  }
  for i in 0..<len {
    if !is_token_char(s.unsafe_get(i)) {
      return false
    }
  }
  true
}

///|
/// Reports whether `s` needs RFC 2231 extended parameter encoding.
/// Matches Go's `mime` rule: any character outside `0x20..0x7E` except `'\t'`.
fn needs_encoding(s : StringView) -> Bool {
  let len = s.length()
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if (cu < 0x20 || cu > 0x7E) && cu != 0x09 {
      return true
    }
  }
  false
}

///|
/// Reports whether a UTF-16 code unit represents a Unicode whitespace character
/// (identical to Go's `unicode.IsSpace`, since every White_Space code point
/// lies in the BMP).
fn is_space_cu(cu : UInt16) -> Bool {
  if cu <= 0x0020 {
    cu == 0x0020 || (cu >= 0x0009 && cu <= 0x000D)
  } else if cu > 0x3000 {
    false
  } else {
    cu == 0x0085 ||
    cu == 0x00A0 ||
    cu == 0x1680 ||
    (cu >= 0x2000 && cu <= 0x200A) ||
    cu == 0x2028 ||
    cu == 0x2029 ||
    cu == 0x202F ||
    cu == 0x205F ||
    cu == 0x3000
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
/// Returns the uppercase ASCII hex digit for a nibble in `0..15`.
fn upper_hex_char(nibble : Int32) -> Char {
  // Safety: callers mask `nibble` to 0..=15, yielding ASCII '0'..'9' or 'A'..'F'.
  #trust_unsafe
  if nibble < 10 {
    (nibble + '0').unsafe_to_char()
  } else {
    (nibble - 10 + 'A').unsafe_to_char()
  }
}

///|
/// Writes `s` to `buf` with ASCII uppercase letters converted to lowercase.
fn write_ascii_lower(buf : StringBuilder, s : StringView) -> Unit {
  let len = s.length()
  let mut start = 0
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu >= 'A' && cu <= 'Z' {
      if i > start {
        buf.write_view(s.unsafe_view(start~, end=i))
      }
      // Safety: `cu` is in 'A'..='Z', so `cu.to_int() + 32` is in 'a'..='z'.
      #trust_unsafe
      buf.write_char((cu.to_int() + 32).unsafe_to_char())
      start = i + 1
    }
  }
  if start < len {
    buf.write_view(s.unsafe_view(start~, end=len))
  }
}

///|
/// Returns `s` with ASCII uppercase letters converted to lowercase, avoiding
/// a `StringBuilder` allocation when `s` is already lowercase.
fn ascii_lower_view(s : StringView) -> String {
  let len = s.length()
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu >= 'A' && cu <= 'Z' {
      let buf = StringBuilder(capacity=len)
      if i > 0 {
        buf.write_view(s.unsafe_view(start=0, end=i))
      }
      // Safety: `cu` is in 'A'..='Z', so `cu.to_int() + 32` is in 'a'..='z'.
      #trust_unsafe
      buf.write_char((cu.to_int() + 32).unsafe_to_char())
      let mut start = i + 1
      for j in (i + 1)..<len {
        let cu2 = s.unsafe_get(j)
        if cu2 >= 'A' && cu2 <= 'Z' {
          if j > start {
            buf.write_view(s.unsafe_view(start~, end=j))
          }
          // Safety: `cu2` is in 'A'..='Z', so `cu2.to_int() + 32` is in 'a'..='z'.
          #trust_unsafe
          buf.write_char((cu2.to_int() + 32).unsafe_to_char())
          start = j + 1
        }
      }
      if start < len {
        buf.write_view(s.unsafe_view(start~, end=len))
      }
      return buf.to_string()
    }
  }
  s.to_owned()
}

///|
/// Maps ASCII uppercase letters and the two non-ASCII Unicode code points whose
/// simple lowercase mapping is ASCII (`U+0130` -> `'i'`, `U+212A` -> `'k'`),
/// matching Go's `strings.ToLower` for ASCII comparisons and token checks.
fn lower_to_ascii_cu(cu : UInt16) -> UInt16 {
  if cu >= 'A' && cu <= 'Z' {
    (cu.to_int() + 32).to_uint16()
  } else if cu == 0x0130 {
    'i'
  } else if cu == 0x212A {
    'k'
  } else {
    cu
  }
}

///|
/// Reports whether `cu` is an RFC 2045 token character after Go's
/// `strings.ToLower` mapping.
fn is_lowered_token_char(cu : UInt16) -> Bool {
  if cu < 128 {
    is_token_char(cu)
  } else {
    cu == 0x0130 || cu == 0x212A
  }
}

///|
/// Returns `s` with Go's simple-lowercase ASCII mapping applied (`A..Z`,
/// `U+0130` -> `i`, `U+212A` -> `k`), avoiding a `StringBuilder` allocation
/// when `s` is already lowercase ASCII.
fn lower_media_type_view(s : StringView) -> String {
  let len = s.length()
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    let lo = lower_to_ascii_cu(cu)
    if lo != cu {
      let buf = StringBuilder(capacity=len)
      if i > 0 {
        buf.write_view(s.unsafe_view(start=0, end=i))
      }
      // Safety: `lower_to_ascii_cu` only returns `lo != cu` for 'A'..='Z' -> 'a'..='z',
      // U+0130 -> 'i', and U+212A -> 'k', so `lo` is always ASCII.
      #trust_unsafe
      buf.write_char(lo.to_int().unsafe_to_char())
      let mut start = i + 1
      for j in (i + 1)..<len {
        let cu2 = s.unsafe_get(j)
        let lo2 = lower_to_ascii_cu(cu2)
        if lo2 != cu2 {
          if j > start {
            buf.write_view(s.unsafe_view(start~, end=j))
          }
          // Safety: `lo2 != cu2` implies `lo2` is an ASCII lowercase letter (see above).
          #trust_unsafe
          buf.write_char(lo2.to_int().unsafe_to_char())
          start = j + 1
        }
      }
      if start < len {
        buf.write_view(s.unsafe_view(start~, end=len))
      }
      return buf.to_string()
    }
  }
  s.to_owned()
}

///|
/// Appends the UTF-8 encoding of `s` to `out`.
fn append_utf8(out : Array[Byte], s : StringView) -> Unit {
  let len = s.length()
  for i in 0..<len {
    let cu = s.unsafe_get(i)
    if cu >= 0x80 {
      let encoded = @utf8.encode(s.unsafe_view(start=i, end=len))
      for j in 0..<encoded.length() {
        out.push(encoded.unsafe_get(j))
      }
      return
    }
    out.push(cu.to_byte())
  }
}
