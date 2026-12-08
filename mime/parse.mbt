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
/// Advances past any leading Unicode whitespace characters (all 25 Unicode
/// White_Space code points, matching Go's `unicode.IsSpace`).
fn skip_space(v : StringView) -> StringView {
  lexmatch v {
    (
      re"^[\u{09}-\u{0D} \u{0085}\u{00A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}]+",
      after=rest,
    ) => rest
    _ => v
  }
}

///|
/// Consumes an RFC 2045 parameter value (either a token or a quoted-string)
/// from the start of `v`. Returns `Some((value, rest))` on success or `None`
/// on failure.
fn consume_value(v : StringView) -> (String, StringView)? {
  match v {
    ['"', .. rest] => {
      // Parse a quoted-string. Delay StringBuilder allocation until a
      // backslash-escaped tspecial is actually encountered (matching Go's
      // MSIE-compatible unescaping).
      let mut cur = rest
      let mut buf : StringBuilder? = None
      let mut lit_start = 0
      for ;; {
        lexmatch cur {
          (re"[\"\\\r\n]" as ch, before=_, after=next) => {
            let match_pos = rest.length() - next.length() - 1
            match ch {
              '"' => {
                let value = match buf {
                  None => rest[:match_pos].to_owned()
                  Some(b) => {
                    if match_pos > lit_start {
                      b.write_view(rest[lit_start:match_pos])
                    }
                    b.to_string()
                  }
                }
                return Some((value, next))
              }
              '\\' =>
                lexmatch next {
                  (re"^[()<>@,;:\\\"/\[\]?=]" as escaped, after=after_esc) => {
                    let b = match buf {
                      Some(existing) => existing
                      None => {
                        let created = StringBuilder(capacity=match_pos + 16)
                        buf = Some(created)
                        created
                      }
                    }
                    if match_pos > lit_start {
                      b.write_view(rest[lit_start:match_pos])
                    }
                    b.write_char(escaped)
                    cur = after_esc
                    lit_start = rest.length() - after_esc.length()
                  }
                  _ => cur = next
                }
              _ => return None
            }
          }
          _ => return None
        }
      }
    }
    _ =>
      lexmatch v {
        (re"^[!#-'*+\-.0-9A-Z^-~]+" as tok, after=rest) =>
          Some((tok.to_owned(), rest))
        _ => None
      }
  }
}

///|
/// Consumes a `; key=value` media parameter from the start of `v`. Returns
/// `Some((key, value, rest))` or `None` if no valid parameter can be consumed.
fn consume_media_param(v : StringView) -> (String, String, StringView)? {
  guard skip_space(v) is [';', .. rest] else { return None }
  let rest = skip_space(rest)
  let (key, rest) = lexmatch rest {
    (re"^[!#-'*+\-.0-9A-Z^-~]+" as key, after=after) => (key, after)
    _ => return None
  }
  guard skip_space(rest) is ['=', .. rest] else { return None }
  let rest = skip_space(rest)
  match consume_value(rest) {
    None => None
    Some((value, next)) => Some((ascii_lower_view(key), value, next))
  }
}

///|
/// Validates percent-hex escapes in `s` and appends the unescaped UTF-8 bytes
/// to `out`. Returns `false` (leaving `out` unchanged) if any `%` escape is
/// malformed.
fn percent_hex_unescape_into(s : StringView, out : Array[Byte]) -> Bool {
  let saved_len = out.length()
  let len = s.length()
  let mut i = 0
  let mut lit_start = 0
  while i < len {
    if s[i] != '%' {
      i += 1
      continue
    }
    if i > lit_start {
      append_utf8(out, s[lit_start:i])
    }
    if i + 2 >= len {
      out.truncate(saved_len)
      return false
    }
    let hi = hex_value(s[i + 1])
    let lo = hex_value(s[i + 2])
    if hi < 0 || lo < 0 {
      out.truncate(saved_len)
      return false
    }
    out.push(((hi << 4) | lo).to_byte())
    i += 3
    lit_start = i
  }
  if lit_start < len {
    append_utf8(out, s[lit_start:])
  }
  true
}

///|
/// Splits an RFC 2231 `charset'lang'value` string, validates that `charset` is
/// `us-ascii` or `utf-8` (case-insensitive, matching Go's `strings.ToLower`),
/// and returns the `value` slice.
fn split_2231_header(v : StringView) -> StringView? {
  lexmatch v {
    (re"'", before=charset, after=after_first) =>
      lexmatch after_first {
        (re"'", before=_, after=ext_val) =>
          lexmatch charset {
            re"^(?:[Uu][Tt][Ff]-8|[Uu][Ss]-[Aa][Ss][Cc][Ii\u{0130}][Ii\u{0130}])$" =>
              Some(ext_val)
            _ => None
          }
        _ => None
      }
    _ => None
  }
}

///|
/// Decodes a single-part RFC 2231 extended parameter value (`charset'lang'val`).
fn decode_2231_enc(v : StringView) -> String? {
  match split_2231_header(v) {
    None => None
    Some(ext_val) =>
      if !ext_val.contains_code_unit('%') {
        Some(ext_val.to_owned())
      } else {
        let out : Array[Byte] = Array(capacity=ext_val.length())
        if percent_hex_unescape_into(ext_val, out) {
          Some(@utf8.decode_lossy(Bytes::from_array(out)))
        } else {
          None
        }
      }
  }
}

///|
/// Decodes an RFC 2231 `charset'lang'val` part directly into `out`.
fn decode_2231_enc_into(v : StringView, out : Array[Byte]) -> Bool {
  match split_2231_header(v) {
    None => false
    Some(ext_val) => percent_hex_unescape_into(ext_val, out)
  }
}

///|
/// Parses a media type value and any optional parameters per RFC 1521,
/// RFC 2045, and RFC 2231, matching Go's `mime.ParseMediaType` semantics.
///
/// Media types are the values found in `Content-Type` and `Content-Disposition`
/// headers (RFC 2183), including both `type/subtype` and single-token
/// dispositions such as `attachment` or `form-data`.
///
/// On success, returns `(mediatype, params)` where `mediatype` is trimmed of
/// whitespace and converted to lowercase, and `params` maps lowercase parameter
/// names to values with their original case preserved. RFC 2231 extended
/// parameters (`key*=utf-8''...` / `us-ascii''...`) and continuations
/// (`key*0`, `key*0*`, `key*1`, ...) are decoded and reassembled into `params`.
///
/// Raises `MimeError` if the media type is missing or malformed, any parameter
/// has invalid syntax, or a parameter name is duplicated with a different value.
/// Unlike Go's `mime.ParseMediaType` (which returns a partial media type on
/// `ErrInvalidMediaParameter`), this function raises `MimeError` directly.
/// Invalid UTF-8 byte sequences in decoded RFC 2231 values are replaced with
/// `U+FFFD`.
pub fn parse_media_type(
  v : StringView,
) -> (String, Map[String, String]) raise MimeError {
  // Split at the first ';' separating the base media type from parameters.
  let (base, rest) = lexmatch v {
    (re";", before=base, after=_) => (base, v[base.length():])
    _ => (v, "")
  }
  let mut rest = rest

  // Trim leading whitespace and validate media type / disposition syntax after
  // Go's lowercase mapping.
  let base = skip_space(base)
  let (typ, after_type) = lexmatch base {
    (re"^[!#-'*+\-.0-9A-Z^-~\u{0130}\u{212A}]+" as typ, after=after) =>
      (typ, after)
    _ => raise NoMediaType
  }
  let mediatype_view = match after_type {
    ['/', .. after_slash] =>
      lexmatch after_slash {
        (re"^[!#-'*+\-.0-9A-Z^-~\u{0130}\u{212A}]+", after=rem) =>
          if skip_space(rem).is_empty() {
            base[:base.length() - rem.length()]
          } else {
            raise UnexpectedContentAfterMediaSubtype
          }
        _ => raise ExpectedTokenAfterSlash
      }
    _ =>
      if skip_space(after_type).is_empty() {
        typ
      } else {
        raise ExpectedSlashAfterFirstToken
      }
  }
  let mediatype = lower_media_type_view(mediatype_view)

  let params : Map[String, String] = Map([])
  let mut continuation : Map[String, Map[String, String]]? = None

  while !rest.is_empty() {
    rest = skip_space(rest)
    if rest.is_empty() {
      break
    }
    match consume_media_param(rest) {
      None =>
        // Ignore a single trailing semicolon (plus surrounding whitespace).
        match rest {
          [';', .. after] if skip_space(after).is_empty() => break
          _ => raise InvalidMediaParameter
        }
      Some((key, value, next)) => {
        // Locate '*' in key to detect RFC 2231 continuations / extended params.
        let pmap = lexmatch key {
          (re"\*", before=base_name, after=_) => {
            let cont = match continuation {
              Some(c) => c
              None => {
                let created : Map[String, Map[String, String]] = Map([])
                continuation = Some(created)
                created
              }
            }
            let base_name = base_name.to_owned()
            match cont.get(base_name) {
              Some(existing) => existing
              None => {
                let created : Map[String, String] = Map([])
                cont[base_name] = created
                created
              }
            }
          }
          _ => params
        }
        match pmap.get(key) {
          Some(existing) => if existing != value { raise DuplicateParamName }
          None => pmap[key] = value
        }
        rest = next
      }
    }
  }

  // Reassemble RFC 2231 extended parameters and continuations.
  match continuation {
    None => ()
    Some(cont) => {
      let bytes : Array[Byte] = []
      for key, piece_map in cont {
        let single_part_key = "\{key}*"
        match piece_map.get(single_part_key) {
          Some(val) => {
            match decode_2231_enc(val) {
              Some(decv) => params[key] = decv
              None => ()
            }
            continue
          }
          None => ()
        }

        bytes.clear()
        let mut valid = false
        for n = 0; ; n = n + 1 {
          let simple_part = "\{key}*\{n}"
          match piece_map.get(simple_part) {
            Some(val) => {
              valid = true
              append_utf8(bytes, val)
              continue
            }
            None => ()
          }
          let encoded_part = "\{simple_part}*"
          match piece_map.get(encoded_part) {
            None => break
            Some(val) => {
              valid = true
              if n == 0 {
                let _ = decode_2231_enc_into(val, bytes)
              } else {
                let _ = percent_hex_unescape_into(val, bytes)
              }
            }
          }
        }
        if valid {
          params[key] = @utf8.decode_lossy(Bytes::from_array(bytes))
        }
      }
    }
  }

  (mediatype, params)
}
