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
/// An error raised when a glob pattern is syntactically malformed.
#derive(@debug.Debug)
suberror BadPatternError {
  BadPatternError(String)
}

///|
pub impl Show for BadPatternError with fn output(self, logger) {
  let BadPatternError(msg) = self
  logger.write_string("path: syntax error in pattern: \{msg}")
}

///|
/// Reports whether `name` matches the shell-style glob `pattern`.
///
/// The pattern syntax follows Go `path.Match` / `filepath.Match`:
///
/// - `*` matches any sequence of zero or more non-separator characters.
/// - `?` matches any single non-separator Unicode character.
/// - `[abc]`, `[a-z]`, `[^a-z]` match a single Unicode character in (or, with
///   leading `^`, outside) the non-empty character class. Inside `[...]`,
///   ranges require `lo <= hi`.
/// - `\c` escapes the following character `c` (both outside and inside `[...]`)
///   on POSIX platforms. On Windows, `\` is the path separator (`sep`) and
///   escaping is disabled.
/// - Any other character matches itself literally.
///
/// `match_glob` requires `pattern` to match the entire `name`, not a substring.
/// Like Go `path.Match`, character classes (`[...]`) may match separators, and
/// each nonfinal `*`-prefixed chunk commits to its first matching position (for
/// example, on POSIX, `*[a/]*` returns `false` for `"a/"` because `[a/]`
/// commits to `'a'` and the trailing `*` cannot cross `'/'`; a final chunk
/// continues searching until it exhausts `name`). If a `name` `StringView`
/// contains an unpaired UTF-16 surrogate, character classes match it as
/// `U+FFFD`.
///
/// Intentional differences from Go's `path.Match` / `filepath.Match`:
///
/// - Reversed character ranges (`lo > hi`, such as `[z-a]`) raise
///   `BadPatternError` rather than matching nothing.
/// - Full remainder-of-pattern syntax validation always runs even after an
///   earlier mismatch in both POSIX and Windows modes (matching Go `path.Match`;
///   Go `filepath.Match` omits remainder validation after an earlier mismatch).
/// - Wildcards (`*` and `?`) advance strictly on Unicode scalar boundaries and
///   never split multi-unit characters (unlike Go's byte-stepping `*` retry,
///   where `"*??"` matches `"😀"`).
///
/// Raises `BadPatternError` for malformed patterns (unterminated `[`, empty
/// class `[]` or `[^]`, unescaped `-` or `]` in a class, reversed range
/// `[z-a]`, invalid UTF-16 surrogate in a class, or trailing `\` on POSIX).
///
/// ```mbt check
/// test {
///   inspect(@path.match_glob(pattern="*.mbt", "main.mbt"), content="true")
///   inspect(@path.match_glob(pattern="a?c", "abc"), content="true")
///   inspect(@path.match_glob(pattern="a[b-d]e", "ace"), content="true")
///   inspect(@path.match_glob(pattern="a[^b-d]e", "ace"), content="false")
/// }
/// ```
pub fn match_glob(
  pattern~ : StringView,
  name : StringView,
) -> Bool raise BadPatternError {
  match_glob_with(pattern, name, sep~, allow_escape=!is_windows)
}

///|
/// Reports whether `s` at `idx` (`idx < end`) begins a valid UTF-16 surrogate
/// pair within `[0, end)`.
#inline
fn is_surrogate_pair_at(s : StringView, idx : Int32, end : Int32) -> Bool {
  let u = s.unsafe_get(idx)
  u >= 0xD800 &&
  u <= 0xDBFF &&
  idx + 1 < end &&
  s.unsafe_get(idx + 1) >= 0xDC00 &&
  s.unsafe_get(idx + 1) <= 0xDFFF
}

///|
/// Decodes one Unicode scalar value from `s` starting at `idx` (`idx < end`).
/// Returns `-1` if the code unit at `idx` is an unpaired UTF-16 surrogate.
/// A returned value `cp >= 0x10000` occupies 2 UTF-16 code units; all other
/// return values occupy 1 code unit.
#inline
fn decode_scalar_at(s : StringView, idx : Int32, end : Int32) -> Int32 {
  let u = s.unsafe_get(idx)
  if u < 0xD800 || u > 0xDFFF {
    u.to_int()
  } else if is_surrogate_pair_at(s, idx, end) {
    let lo = s.unsafe_get(idx + 1)
    0x10000 + ((u.to_int() - 0xD800) << 10) + (lo.to_int() - 0xDC00)
  } else {
    -1
  }
}

///|
#inline
fn scalar_utf16_len(cp : Int32) -> Int32 {
  if cp >= 0x10000 {
    2
  } else {
    1
  }
}

///|
/// Advances `idx` (`idx < end`) by one Unicode character in `s`, never
/// splitting a valid UTF-16 surrogate pair.
#inline
fn next_char_idx(s : StringView, idx : Int32, end : Int32) -> Int32 {
  if is_surrogate_pair_at(s, idx, end) {
    idx + 2
  } else {
    idx + 1
  }
}

///|
/// Matches a single literal character at `pattern[lit_p:chunk_end]` where
/// `pattern.unsafe_get(lit_p)` is a high surrogate (`0xD800..=0xDBFF`) against
/// `name[s:n_len]` (`lit_p < chunk_end` and `s < n_len`). Returns the new
/// `name` index (`s + 1` or `s + 2`) on match, or `-1` on mismatch.
#inline
fn match_high_surrogate_literal_at(
  pattern : StringView,
  lit_p : Int32,
  chunk_end : Int32,
  name : StringView,
  s : Int32,
  n_len : Int32,
) -> Int32 {
  let lit_u = pattern.unsafe_get(lit_p)
  if name.unsafe_get(s) != lit_u {
    return -1
  }
  if is_surrogate_pair_at(pattern, lit_p, chunk_end) {
    if s + 1 >= n_len || name.unsafe_get(s + 1) != pattern.unsafe_get(lit_p + 1) {
      return -1
    }
    return s + 2
  }
  // Unpaired high surrogate in pattern must never split a valid pair in `name`.
  if is_surrogate_pair_at(name, s, n_len) {
    return -1
  }
  s + 1
}

///|
/// Finds the end index of the non-star chunk starting at `chunk_start`
/// (after any leading `*`s have been skipped).
#inline
fn find_chunk_end(
  pattern : StringView,
  chunk_start : Int32,
  p_len : Int32,
  allow_escape : Bool,
) -> Int32 {
  let mut i = chunk_start
  let mut in_range = false
  while i < p_len {
    let c = pattern.unsafe_get(i)
    if c == '\\' {
      if allow_escape && i + 1 < p_len {
        i += 2
        continue
      }
    } else if c == '[' {
      in_range = true
    } else if c == ']' {
      in_range = false
    } else if c == '*' && !in_range {
      return i
    }
    i += 1
  }
  p_len
}

///|
/// Reads a single possibly-escaped character inside a `[...]` character class
/// from `pattern[p:chunk_end]` and returns its Unicode scalar value.
/// Guarantees that advancing `p` past this item remains `< chunk_end`.
fn get_esc(
  pattern : StringView,
  p : Int32,
  chunk_end : Int32,
  allow_escape : Bool,
) -> Int32 raise BadPatternError {
  if p >= chunk_end {
    raise BadPatternError("unterminated character class")
  }
  let mut idx = p
  let u = pattern.unsafe_get(idx)
  if u == '-' || u == ']' {
    raise BadPatternError("invalid character class syntax")
  }
  if u == '\\' && allow_escape {
    idx += 1
    if idx >= chunk_end {
      raise BadPatternError("trailing escape in character class")
    }
  }
  let cp = decode_scalar_at(pattern, idx, chunk_end)
  if cp < 0 {
    raise BadPatternError("invalid UTF-16 surrogate in character class")
  }
  let next_idx = idx + scalar_utf16_len(cp)
  if next_idx >= chunk_end {
    raise BadPatternError("unterminated character class")
  }
  cp
}

///|
#inline
fn esc_advance(
  pattern : StringView,
  p : Int32,
  cp : Int32,
  allow_escape : Bool,
) -> Int32 {
  let esc_len = if allow_escape && pattern.unsafe_get(p) == '\\' {
    1
  } else {
    0
  }
  p + esc_len + scalar_utf16_len(cp)
}

///|
/// Matches `pattern[chunk_start:chunk_end]` against the prefix of
/// `name[s_start:n_len]`, always validating the full chunk syntax even after
/// a mismatch. Returns the ending index in `name` on match, or `-1` on
/// mismatch.
fn match_chunk_validate(
  pattern : StringView,
  chunk_start : Int32,
  chunk_end : Int32,
  name : StringView,
  s_start : Int32,
  n_len : Int32,
  sep_unit : UInt16,
  allow_escape : Bool,
) -> Int32 raise BadPatternError {
  let mut p = chunk_start
  let mut s = s_start
  let mut failed = false
  while p < chunk_end {
    failed = failed || s >= n_len
    let pc = pattern.unsafe_get(p)
    if pc == '[' {
      let mut r = 0
      if !failed {
        let cp = decode_scalar_at(name, s, n_len)
        r = if cp < 0 { 0xFFFD } else { cp }
        s += scalar_utf16_len(cp)
      }
      p += 1
      let mut negated = false
      if p < chunk_end && pattern.unsafe_get(p) == '^' {
        negated = true
        p += 1
      }
      let mut matched = false
      let mut nrange = 0
      while true {
        if p < chunk_end && pattern.unsafe_get(p) == ']' && nrange > 0 {
          p += 1
          break
        }
        let lo = get_esc(pattern, p, chunk_end, allow_escape)
        p = esc_advance(pattern, p, lo, allow_escape)
        let mut hi = lo
        if pattern.unsafe_get(p) == '-' {
          let hi_start = p + 1
          let hi_val = get_esc(pattern, hi_start, chunk_end, allow_escape)
          if hi_val < lo {
            raise BadPatternError("invalid character range")
          }
          hi = hi_val
          p = esc_advance(pattern, hi_start, hi_val, allow_escape)
        }
        matched = matched || (lo <= r && r <= hi)
        nrange += 1
      }
      failed = failed || matched == negated
    } else if pc == '?' {
      if !failed {
        failed = name.unsafe_get(s) == sep_unit
        s = next_char_idx(name, s, n_len)
      }
      p += 1
    } else {
      let lit_p = if allow_escape && pc == '\\' {
        if p + 1 >= chunk_end {
          raise BadPatternError("trailing escape in pattern")
        }
        p + 1
      } else {
        p
      }
      let lit_u = pattern.unsafe_get(lit_p)
      if lit_u < 0xD800 || lit_u > 0xDBFF {
        if !failed {
          failed = name.unsafe_get(s) != lit_u
          s += 1
        }
        p = lit_p + 1
      } else {
        if !failed {
          let next_s = match_high_surrogate_literal_at(
            pattern, lit_p, chunk_end, name, s, n_len,
          )
          if next_s < 0 {
            failed = true
          } else {
            s = next_s
          }
        }
        p = next_char_idx(pattern, lit_p, chunk_end)
      }
    }
  }
  if failed {
    -1
  } else {
    s
  }
}

///|
/// Matches a chunk that has already been syntax-validated by
/// `match_chunk_validate`, returning `-1` immediately on the first mismatch.
fn match_chunk_valid(
  pattern : StringView,
  chunk_start : Int32,
  chunk_end : Int32,
  name : StringView,
  s_start : Int32,
  n_len : Int32,
  sep_unit : UInt16,
  allow_escape : Bool,
) -> Int32 {
  let mut p = chunk_start
  let mut s = s_start
  while p < chunk_end {
    if s >= n_len {
      return -1
    }
    let pc = pattern.unsafe_get(p)
    if pc == '[' {
      let cp = decode_scalar_at(name, s, n_len)
      let r = if cp < 0 { 0xFFFD } else { cp }
      s += scalar_utf16_len(cp)
      p += 1
      let mut negated = false
      if pattern.unsafe_get(p) == '^' {
        negated = true
        p += 1
      }
      let mut matched = false
      let mut nrange = 0
      while true {
        if pattern.unsafe_get(p) == ']' && nrange > 0 {
          p += 1
          break
        }
        let mut idx = p
        if allow_escape && pattern.unsafe_get(idx) == '\\' {
          idx += 1
        }
        let lo = decode_scalar_at(pattern, idx, chunk_end)
        p = idx + scalar_utf16_len(lo)
        let mut hi = lo
        if pattern.unsafe_get(p) == '-' {
          let mut hi_idx = p + 1
          if allow_escape && pattern.unsafe_get(hi_idx) == '\\' {
            hi_idx += 1
          }
          let hi_val = decode_scalar_at(pattern, hi_idx, chunk_end)
          hi = hi_val
          p = hi_idx + scalar_utf16_len(hi_val)
        }
        if lo <= r && r <= hi {
          matched = true
        }
        nrange += 1
      }
      if matched == negated {
        return -1
      }
    } else if pc == '?' {
      if name.unsafe_get(s) == sep_unit {
        return -1
      }
      s = next_char_idx(name, s, n_len)
      p += 1
    } else {
      let lit_p = if allow_escape && pc == '\\' { p + 1 } else { p }
      let lit_u = pattern.unsafe_get(lit_p)
      if lit_u < 0xD800 || lit_u > 0xDBFF {
        if name.unsafe_get(s) != lit_u {
          return -1
        }
        s += 1
        p = lit_p + 1
      } else {
        let next_s = match_high_surrogate_literal_at(
          pattern, lit_p, chunk_end, name, s, n_len,
        )
        if next_s < 0 {
          return -1
        }
        s = next_s
        p = next_char_idx(pattern, lit_p, chunk_end)
      }
    }
  }
  s
}

///|
fn has_sep_from(
  name : StringView,
  start : Int32,
  n_len : Int32,
  sep_unit : UInt16,
) -> Bool {
  for i in start..<n_len {
    if name.unsafe_get(i) == sep_unit {
      return true
    }
  }
  false
}

///|
fn validate_remaining_pattern(
  pattern : StringView,
  start_p : Int32,
  p_len : Int32,
  sep_unit : UInt16,
  allow_escape : Bool,
) -> Unit raise BadPatternError {
  let mut p = start_p
  while p < p_len {
    while p < p_len && pattern.unsafe_get(p) == '*' {
      p += 1
    }
    let chunk_start = p
    let chunk_end = find_chunk_end(pattern, chunk_start, p_len, allow_escape)
    p = chunk_end
    if chunk_start < chunk_end {
      ignore(
        match_chunk_validate(
          pattern, chunk_start, chunk_end, "", 0, 0, sep_unit, allow_escape,
        ),
      )
    }
  }
}

///|
fn match_glob_with(
  pattern : StringView,
  name : StringView,
  sep~ : Char,
  allow_escape~ : Bool,
) -> Bool raise BadPatternError {
  let p_len = pattern.length()
  let n_len = name.length()
  let sep_unit = sep.to_int().to_uint16()
  let mut p = 0
  let mut s = 0
  while p < p_len {
    let mut star = false
    while p < p_len && pattern.unsafe_get(p) == '*' {
      p += 1
      star = true
    }
    let chunk_start = p
    let chunk_end = find_chunk_end(pattern, chunk_start, p_len, allow_escape)
    p = chunk_end
    if star && chunk_start == chunk_end {
      // Trailing `*` matches the rest of `name` unless it contains `sep`.
      return !has_sep_from(name, s, n_len, sep_unit)
    }
    // Look for match at current position (also validates chunk syntax).
    let t = match_chunk_validate(
      pattern, chunk_start, chunk_end, name, s, n_len, sep_unit, allow_escape,
    )
    // If this is the last chunk, make sure we've exhausted `name`; otherwise
    // keep searching with the preceding `*`.
    if t >= 0 && (t == n_len || p < p_len) {
      s = t
      continue
    }
    if star {
      // Look for match skipping one Unicode character at a time; cannot skip `sep`.
      let mut i = s
      let mut found = false
      while i < n_len && name.unsafe_get(i) != sep_unit {
        let next_i = next_char_idx(name, i, n_len)
        let t2 = match_chunk_valid(
          pattern, chunk_start, chunk_end, name, next_i, n_len, sep_unit, allow_escape,
        )
        if t2 >= 0 && (t2 == n_len || p < p_len) {
          s = t2
          found = true
          break
        }
        i = next_i
      }
      if found {
        continue
      }
    }
    // Before returning false with no error, validate the remainder of `pattern`.
    validate_remaining_pattern(pattern, p, p_len, sep_unit, allow_escape)
    return false
  }
  s == n_len
}
