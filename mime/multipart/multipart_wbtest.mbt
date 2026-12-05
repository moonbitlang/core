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
test "canonical_header_key_string" {
  inspect(canonical_header_key_string("content-type"), content="Content-Type")
  inspect(
    canonical_header_key_string("CONTENT-DISPOSITION"),
    content="Content-Disposition",
  )
  inspect(canonical_header_key_string("Content-Type"), content="Content-Type")
  inspect(canonical_header_key_string("x-a-b-c"), content="X-A-B-C")
  inspect(canonical_header_key_string("bad key"), content="bad key")
  inspect(canonical_header_key_string(""), content="")
}

///|
test "posix_base edge cases" {
  inspect(posix_base(""), content="")
  inspect(posix_base("a.txt"), content="a.txt")
  inspect(posix_base("/a/b/c.txt"), content="c.txt")
  inspect(posix_base("a/b/c.txt/"), content="c.txt")
  inspect(posix_base("/"), content="/")
  inspect(posix_base("///"), content="/")
}

///|
test "header count limit enforced" {
  let sb = StringBuilder(capacity=200000)
  sb.write_string("--lim\r\n")
  for i in 0..<=MAX_MIME_HEADERS {
    sb.write_string("X-H-\{i}: v\r\n")
  }
  sb.write_string("\r\nbody\r\n--lim--\r\n")
  let raw = @utf8.encode(sb.to_string())
  let res = Some(parse(raw, boundary="lim")) catch { _ => None }
  assert_true(res is None)
}

///|
test "10 MiB header size limit enforced" {
  // Build a part with 11 headers of 1 MiB each (> 10 MiB MAX_MIME_HEADER_SIZE).
  let one_mb_val = "a".repeat(1 << 20)
  let sb = StringBuilder(capacity=(11 << 20) + 256)
  sb.write_string("--big\r\n")
  for i in 0..<11 {
    sb.write_string("X-Big-\{i}: ")
    sb.write_string(one_mb_val)
    sb.write_string("\r\n")
  }
  sb.write_string("\r\nbody\r\n--big--\r\n")
  let raw = @utf8.encode(sb.to_string())
  let res = Some(parse(raw, boundary="big")) catch { _ => None }
  assert_true(res is None)
}

///|
test "checked header and output budget helpers" {
  // Header budget exact boundary succeeds, +1 fails
  let at_limit = charge_header_budget(
    MAX_MIME_HEADER_SIZE.to_int64() - 10L,
    10L,
  )
  inspect(at_limit, content="10485760")
  let over_header = Some(
    charge_header_budget(MAX_MIME_HEADER_SIZE.to_int64() - 9L, 10L),
  ) catch {
    _ => None
  }
  assert_true(over_header is None)

  // Output budget exact boundary succeeds, +1 fails, and UTF-8 check fails before alloc
  inspect(consume_output_budget(10L, 10L), content="0")
  assert_true(
    (Some(consume_output_budget(9L, 10L)) catch { _ => None }) is None,
  )
  // "😀" is 4 UTF-8 bytes (2 UTF-16 code units); budget of 3 must reject before @utf8.encode
  let emoji_ok = validate_header_value_bytes("😀", 4L)
  inspect(emoji_ok.0.length(), content="4")
  inspect(emoji_ok.1, content="0")
  assert_true(
    (Some(validate_header_value_bytes("😀", 3L)) catch { _ => None }) is None,
  )
}

///|
test "find_bmh edge cases and non-zero view offsets" {
  let pat = b"\r\n--abc"
  let shift = build_bmh_table(pat)
  let buf = b"XXXXhello\r\n--abcYYYY"
  let view = buf[4:16] // "hello\r\n--abc"
  inspect(find_bmh(view, 0, pat, 0, pat.length(), shift), content="5")
  inspect(find_bmh(view, 5, pat, 0, pat.length(), shift), content="5")
  inspect(find_bmh(view, 6, pat, 0, pat.length(), shift), content="-1")
  inspect(find_bmh(view, 12, pat, 0, pat.length(), shift), content="-1")
  // Pattern matching right at offset 0 of a view with non-zero start_offset
  let view2 = buf[9:16] // "\r\n--abc"
  inspect(find_bmh(view2, 0, pat, 0, pat.length(), shift), content="0")
  // Non-matching buffer ending in partial pattern
  let view3 = b"0000\r\n--ab"[4:]
  inspect(find_bmh(view3, 0, pat, 0, pat.length(), shift), content="-1")
}
