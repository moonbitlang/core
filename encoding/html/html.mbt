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
#inline
fn is_ascii_alnum(c : UInt16) -> Bool {
  (c >= 0x61 && c <= 0x7A) ||
  (c >= 0x41 && c <= 0x5A) ||
  (c >= 0x30 && c <= 0x39)
}

///|
#inline
fn letter_bucket(c : UInt16) -> Int32 {
  if c >= 0x61 && c <= 0x7A {
    c.to_int() - 0x61 + 26
  } else if c >= 0x41 && c <= 0x5A {
    c.to_int() - 0x41
  } else {
    -1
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
// if not found. Caller must guarantee `len >= 2` and `0 <= bucket < 52`.
fn lookup_named_entity(
  data : String,
  name_start : Int32,
  len : Int32,
  bucket : Int32,
) -> Int32 {
  let val_start = entity_bucket_starts[bucket].to_int()
  let val_end = entity_bucket_starts[bucket + 1].to_int()
  let count = val_end - val_start
  let off_base = val_start + bucket
  let bucket_bytes = entity_bucket_names[bucket]
  let suffix_start = name_start + 1
  let suffix_len = len - 1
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
fn lookup_common_entity(
  data : String,
  name_start : Int32,
  len : Int32,
  c0 : UInt16,
) -> Int32 {
  match len {
    2 =>
      if data.unsafe_get(name_start + 1) == 0x74 { // 't'
        if c0 == 0x6C { // "lt"
          0x3C
        } else if c0 == 0x67 { // "gt"
          0x3E
        } else {
          0
        }
      } else {
        0
      }
    3 =>
      if c0 == 0x61 &&
        data.unsafe_get(name_start + 1) == 0x6D &&
        data.unsafe_get(name_start + 2) == 0x70 { // "amp"
        0x26
      } else {
        0
      }
    4 =>
      if c0 == 0x71 &&
        data.unsafe_get(name_start + 1) == 0x75 &&
        data.unsafe_get(name_start + 2) == 0x6F &&
        data.unsafe_get(name_start + 3) == 0x74 { // "quot"
        0x22
      } else if c0 == 0x61 &&
        data.unsafe_get(name_start + 1) == 0x70 &&
        data.unsafe_get(name_start + 2) == 0x6F &&
        data.unsafe_get(name_start + 3) == 0x73 { // "apos"
        0x27
      } else if c0 == 0x6E &&
        data.unsafe_get(name_start + 1) == 0x62 &&
        data.unsafe_get(name_start + 2) == 0x73 &&
        data.unsafe_get(name_start + 3) == 0x70 { // "nbsp"
        0xA0
      } else {
        0
      }
    _ => 0
  }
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
  let len = s.length()
  guard s.find_code_unit(0x26) is Some(first_rel) else { return s.to_owned() }
  let data = s.data()
  let base = s.start_offset()
  let end = base + len
  let mut buf : StringBuilder? = None
  let mut last_copied = base
  let mut amp = base + first_rel
  while true {
    let mut next_search = amp + 1
    if amp + 1 < end {
      let c1 = data.unsafe_get(amp + 1)
      if c1 == 0x23 { // '#'
        let mut i = amp + 2
        let mut hex = false
        if i < end {
          let c = data.unsafe_get(i)
          if c == 0x78 || c == 0x58 { // 'x' or 'X'
            hex = true
            i += 1
          }
        }
        let digits_start = i
        let mut x = 0
        if hex {
          while i < end {
            let c = data.unsafe_get(i)
            if c >= 0x30 && c <= 0x39 {
              if x <= 0x10FFFF {
                x = (x << 4) + (c.to_int() - 0x30)
              }
              i += 1
            } else if c >= 0x61 && c <= 0x66 {
              if x <= 0x10FFFF {
                x = (x << 4) + (c.to_int() - 0x57)
              }
              i += 1
            } else if c >= 0x41 && c <= 0x46 {
              if x <= 0x10FFFF {
                x = (x << 4) + (c.to_int() - 0x37)
              }
              i += 1
            } else {
              break
            }
          }
        } else {
          while i < end {
            let c = data.unsafe_get(i)
            if c >= 0x30 && c <= 0x39 {
              if x <= 0x10FFFF {
                x = x * 10 + (c.to_int() - 0x30)
              }
              i += 1
            } else {
              break
            }
          }
        }
        if i > digits_start {
          if i < end && data.unsafe_get(i) == 0x3B { // ';'
            i += 1
          }
          let ch : Char = if x >= 0x80 && x <= 0x9F {
            replacement_table[x - 0x80]
          } else if x == 0 || (x >= 0xD800 && x <= 0xDFFF) || x > 0x10FFFF {
            '\u{FFFD}'
          } else {
            // Safety: `x` accumulates non-negative digits capped above 0x10FFFF
            // (no overflow), and 0, surrogates, and > 0x10FFFF are filtered above.
            #trust_unsafe
            x.unsafe_to_char()
          }
          let b = match buf {
            Some(existing) => existing
            None => {
              let created = StringBuilder(capacity=len)
              buf = Some(created)
              created
            }
          }
          if amp > last_copied {
            b.write_view(data.unsafe_view(start=last_copied, end=amp))
          }
          b.write_char(ch)
          last_copied = i
          next_search = i
        } else {
          // `data[amp + 1]` is '#' (not '&'), and optional 'x'/'X' is not '&'.
          next_search = digits_start
        }
      } else {
        let bucket = letter_bucket(c1)
        if bucket >= 0 {
          let name_start = amp + 1
          let max_scan = if end - name_start <= LONGEST_ENTITY_NAME + 1 {
            end
          } else {
            name_start + LONGEST_ENTITY_NAME + 1
          }
          let mut i = name_start + 1
          while i < max_scan && is_ascii_alnum(data.unsafe_get(i)) {
            i += 1
          }
          let alnum_len = i - name_start
          let has_semi = alnum_len <= LONGEST_ENTITY_NAME &&
            i < end &&
            data.unsafe_get(i) == 0x3B
          let mut matched = 0
          let mut consumed_end = 0
          if alnum_len >= 2 && alnum_len <= LONGEST_ENTITY_NAME {
            if has_semi {
              let fast = lookup_common_entity(data, name_start, alnum_len, c1)
              if fast != 0 {
                matched = fast
                consumed_end = i + 1
              } else {
                let val = lookup_named_entity(
                  data, name_start, alnum_len, bucket,
                )
                if val != 0 {
                  matched = val
                  consumed_end = i + 1
                }
              }
            } else {
              let val = lookup_named_entity(data, name_start, alnum_len, bucket)
              if (val & ENTITY_LEGACY_BIT) != 0 {
                matched = val
                consumed_end = i
              }
            }
          }
          if matched == 0 && alnum_len >= 3 {
            let max_j = if alnum_len - 1 < LONGEST_LEGACY_ENTITY_NAME {
              alnum_len - 1
            } else {
              LONGEST_LEGACY_ENTITY_NAME
            }
            for j = max_j; j >= 2; j = j - 1 {
              let val = lookup_named_entity(data, name_start, j, bucket)
              if (val & ENTITY_LEGACY_BIT) != 0 {
                matched = val
                consumed_end = name_start + j
                break
              }
            }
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
            if amp > last_copied {
              b.write_view(data.unsafe_view(start=last_copied, end=amp))
            }
            // Safety: every packed entry in `entity_values` / `lookup_common_entity`
            // stores a valid Unicode scalar value in `ENTITY_CP1_MASK` (tested in html_wbtest.mbt).
            #trust_unsafe
            b.write_char((matched & ENTITY_CP1_MASK).unsafe_to_char())
            let cp2_idx = (matched >> ENTITY_CP2_SHIFT) & ENTITY_CP2_MASK
            if cp2_idx != 0 {
              b.write_char(second_codepoints[cp2_idx])
            }
            last_copied = consumed_end
            next_search = consumed_end
          } else {
            // None of the scanned alphanumeric chars (or trailing ';') is '&'.
            next_search = if has_semi { i + 1 } else { i }
          }
        }
      }
    }
    if next_search >= end {
      break
    }
    if data.unsafe_get(next_search) == 0x26 {
      amp = next_search
    } else {
      match
        s.unsafe_view(start=next_search - base, end=len).find_code_unit(0x26) {
        Some(rel) => amp = next_search + rel
        None => break
      }
    }
  }
  match buf {
    None => s.to_owned()
    Some(b) => {
      if end > last_copied {
        b.write_view(data.unsafe_view(start=last_copied, end~))
      }
      b.to_string()
    }
  }
}
