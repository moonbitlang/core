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
// Bitmask over code units 34..=62 (`"` through `>`):
// bit 0 = `"` (34), bit 4 = `&` (38), bit 5 = `'` (39),
// bit 26 = `<` (60), bit 28 = `>` (62).
const ESCAPE_MASK : Int32 = 0x14000031

///|
#inline
fn needs_escape(c : UInt16) -> Bool {
  let d = (c - 34).to_int()
  d <= 28 && ((ESCAPE_MASK >> d) & 1) != 0
}

///|
#inline
fn write_escaped_char(buf : StringBuilder, c : UInt16) -> Unit {
  match c {
    0x26 => buf <+ "&amp;"
    0x27 => buf <+ "&#39;"
    0x3C => buf <+ "&lt;"
    0x3E => buf <+ "&gt;"
    _ => buf <+ "&#34;"
  }
}

///|
/// Encodes (escapes) special HTML characters like `<` to become `&lt;`.
///
/// It escapes only five characters: `&`, `'`, `<`, `>`, and `"`, replacing them
/// with `&amp;`, `&#39;`, `&lt;`, `&gt;`, and `&#34;` respectively.
/// `decode(encode(s)) == s` always holds, but the converse is not always true.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     @html.encode("<a href=\"a&b\">'hi'</a>"),
///     content="&lt;a href=&#34;a&amp;b&#34;&gt;&#39;hi&#39;&lt;/a&gt;",
///   )
/// }
/// ```
pub fn encode(s : StringView) -> String {
  let data = s.data()
  let base = s.start_offset()
  let len = s.length()
  let end = base + len
  let mut first = base
  while end - first >= 4 {
    if needs_escape(data.unsafe_get(first)) ||
      needs_escape(data.unsafe_get(first + 1)) ||
      needs_escape(data.unsafe_get(first + 2)) ||
      needs_escape(data.unsafe_get(first + 3)) {
      break
    }
    first += 4
  }
  while first < end {
    if needs_escape(data.unsafe_get(first)) {
      break
    }
    first += 1
  }
  if first == end {
    return s.to_owned()
  }
  let extra = (len >> 3) + 16
  let capacity = if extra <= 0x7FFFFFFF - len { len + extra } else { len }
  let buf = StringBuilder(capacity~)
  if first > base {
    buf.write_view(data.unsafe_view(start=base, end=first))
  }
  write_escaped_char(buf, data.unsafe_get(first))
  let mut last = first + 1
  let mut i = first + 1
  while i < end {
    let c = data.unsafe_get(i)
    if needs_escape(c) {
      if i > last {
        buf.write_view(data.unsafe_view(start=last, end=i))
      }
      write_escaped_char(buf, c)
      last = i + 1
    }
    i += 1
  }
  if end > last {
    buf.write_view(data.unsafe_view(start=last, end~))
  }
  buf.to_string()
}

///|
// Maps an ASCII letter ('A'..'Z' -> 0..25, 'a'..'z' -> 26..51) to its entity bucket.
#inline
fn letter_bucket(c : UInt16) -> Int32 {
  if c >= 0x61 {
    c.to_int() - 0x61 + 26
  } else {
    c.to_int() - 0x41
  }
}

///|
#inline
fn compare_entity_suffix(
  data : String,
  suffix_start : Int32,
  suffix_len : Int32,
  bucket : Bytes,
  off_start : Int32,
  off_end : Int32,
) -> Int32 {
  let entry_len = off_end - off_start
  let min_len = if suffix_len < entry_len { suffix_len } else { entry_len }
  for i in 0..<min_len {
    let a = data.unsafe_get(suffix_start + i).to_int()
    let b = bucket.unsafe_get(off_start + i).to_int()
    if a != b {
      return a - b
    }
  }
  suffix_len - entry_len
}

///|
// Looks up an ASCII entity name (without leading '&' or trailing ';') in the
// 52-bucket sorted table. Returns the packed value from `entity_values`, or 0
// if not found. Caller must guarantee `name.length() >= 2` and `0 <= bucket < 52`.
fn lookup_named_entity(name : StringView, bucket : Int32) -> Int32 {
  let val_start = entity_bucket_starts[bucket].to_int()
  let val_end = entity_bucket_starts[bucket + 1].to_int()
  let count = val_end - val_start
  let off_base = val_start + bucket
  let bucket_bytes = entity_bucket_names[bucket]
  let data = name.data()
  let suffix_start = name.start_offset() + 1
  let suffix_len = name.length() - 1
  let mut lo = 0
  let mut hi = count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let off_start = entity_offsets[off_base + mid].to_int()
    let off_end = entity_offsets[off_base + mid + 1].to_int()
    let cmp = compare_entity_suffix(
      data, suffix_start, suffix_len, bucket_bytes, off_start, off_end,
    )
    if cmp == 0 {
      return entity_values[val_start + mid]
    } else if cmp < 0 {
      hi = mid - 1
    } else {
      lo = mid + 1
    }
  }
  0
}

///|
// Fast path for the most frequent semicolon-terminated HTML entities.
// Returns the decoded code point, or 0 if not one of the fast-path names.
#inline
fn lookup_common_entity(name : StringView) -> Int32 {
  match name {
    "lt" => 0x3C
    "gt" => 0x3E
    "amp" => 0x26
    "quot" => 0x22
    "apos" => 0x27
    "nbsp" => 0xA0
    _ => 0
  }
}

///|
#inline
fn decode_numeric_char(cp : Int32) -> Char {
  if cp >= 0x80 && cp <= 0x9F {
    replacement_table[cp - 0x80]
  } else if cp == 0 {
    '\u{FFFD}'
  } else {
    cp.to_char().unwrap_or('\u{FFFD}')
  }
}

///|
#inline
fn parse_dec_entity(digits : StringView) -> Char {
  let mut x = 0
  for i in 0..<digits.length() {
    x = x * 10 + (digits.at(i).to_int() - 0x30)
    if x > 0x10FFFF {
      return '\u{FFFD}'
    }
  }
  decode_numeric_char(x)
}

///|
#inline
fn parse_hex_entity(digits : StringView) -> Char {
  let mut x = 0
  for i in 0..<digits.length() {
    let c = digits.at(i).to_int()
    let d = if c <= 0x39 {
      c - 0x30
    } else if c <= 0x46 {
      c - 0x37
    } else {
      c - 0x57
    }
    x = (x << 4) + d
    if x > 0x10FFFF {
      return '\u{FFFD}'
    }
  }
  decode_numeric_char(x)
}

///|
/// Decodes (unescapes) HTML5 character references like `&lt;` to `<`, `&aacute;`
/// to `á`, `&#225;` to `á`, and `&#xE1;` to `á`.
///
/// Supports all WHATWG HTML5 named character references (including two-codepoint
/// references such as `&NotEqualTilde;` and legacy references without a trailing
/// semicolon such as `&copy`), decimal and hexadecimal numeric references, and
/// HTML5 numeric replacement rules (`0x80..0x9F` Windows-1252 mappings, `0`,
/// surrogates, and out-of-range values replaced by `U+FFFD`).
/// `decode(encode(s)) == s` always holds, but the converse is not always true.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(
///     @html.decode("&lt;a&gt; &amp; &#x1F600; &copy"),
///     content="<a> & 😀 ©",
///   )
/// }
/// ```
pub fn decode(s : StringView) -> String {
  guard s.find_code_unit(0x26) is Some(first_amp) else { return s.to_owned() }
  let len = s.length()
  let mut buf : StringBuilder? = None
  let mut uncopied = s
  let mut after_amp = s[first_amp + 1:]
  while true {
    let mut matched = 0
    let next = lexmatch after_amp with longest {
      (re"^#[xX]" + (re"[0-9A-Fa-f]+" as digits) + re";?", after=next) => {
        matched = parse_hex_entity(digits).to_int()
        next
      }
      (re"^#" + (re"[0-9]+" as digits) + re";?", after=next) => {
        matched = parse_dec_entity(digits).to_int()
        next
      }
      (re"^[A-Za-z][A-Za-z0-9]*" as name, after=after_name) => {
        let mut has_semi = false
        let after_semi = match after_name {
          [';', .. tail] => {
            has_semi = true
            tail
          }
          _ => after_name
        }
        let name_len = name.length()
        let mut consumed = after_semi
        if name_len >= 2 {
          if has_semi && name_len <= 4 {
            matched = lookup_common_entity(name)
          }
          if matched == 0 {
            let bucket = letter_bucket(name.at(0))
            if name_len <= LONGEST_ENTITY_NAME {
              let val = lookup_named_entity(name, bucket)
              if has_semi || (val & ENTITY_LEGACY_BIT) != 0 {
                matched = val
              }
            }
            if matched == 0 && name_len >= 3 {
              let max_j = if name_len - 1 < LONGEST_LEGACY_ENTITY_NAME {
                name_len - 1
              } else {
                LONGEST_LEGACY_ENTITY_NAME
              }
              for j = max_j; j >= 2; j = j - 1 {
                let val = lookup_named_entity(name[:j], bucket)
                if (val & ENTITY_LEGACY_BIT) != 0 {
                  matched = val
                  consumed = after_amp[j:]
                  break
                }
              }
            }
          }
        }
        consumed
      }
      _ => after_amp
    }
    if matched != 0 {
      let b = match buf {
        Some(existing) => existing
        None => {
          let created = StringBuilder(capacity=len)
          buf = Some(created)
          created
        }
      }
      let prefix_len = uncopied.length() - after_amp.length() - 1
      if prefix_len > 0 {
        b.write_view(uncopied[:prefix_len])
      }
      b.write_char((matched & ENTITY_CP1_MASK).unsafe_to_char())
      let cp2_idx = (matched >> ENTITY_CP2_SHIFT) & ENTITY_CP2_MASK
      if cp2_idx != 0 {
        b.write_char(second_codepoints[cp2_idx])
      }
      uncopied = next
    }
    match next {
      [] => break
      ['&', .. tail] => after_amp = tail
      _ =>
        match next.find_code_unit(0x26) {
          Some(rel) => after_amp = next[rel + 1:]
          None => break
        }
    }
  }
  match buf {
    None => s.to_owned()
    Some(b) => {
      if !uncopied.is_empty() {
        b.write_view(uncopied)
      }
      b.to_string()
    }
  }
}
