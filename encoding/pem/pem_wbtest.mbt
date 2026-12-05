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
test "get_line matches Go encoding/pem TestGetLine" {
  let cases : Array[(Bytes, Bytes, Bytes)] = [
    (b"abc", b"abc", b""),
    (b"abc\r", b"abc\r", b""),
    (b"abc\n", b"abc", b""),
    (b"abc\r\n", b"abc", b""),
    (b"abc\nd", b"abc", b"d"),
    (b"abc\r\nd", b"abc", b"d"),
    (b"\nabc", b"", b"abc"),
    (b"\r\nabc", b"", b"abc"),
    (b"abc\t \nd", b"abc", b"d"),
    (b"\t abc\nd", b"\t abc", b"d"),
    (b"abc\n\t d", b"abc", b"\t d"),
    (b"abc\nd\t ", b"abc", b"d\t "),
  ]
  for tc in cases {
    let (input, want_line, want_rest) = tc
    let (line, rest, consumed) = get_line(input)
    @test.assert_eq(line, want_line)
    @test.assert_eq(rest, want_rest)
    @test.assert_eq(consumed, input.length() - rest.length())
  }
}

///|
test "bytes_to_string_utf8_strict accepts valid UTF-8 and rejects invalid sequences" {
  inspect(bytes_to_string_utf8_strict(b"") == Some(""), content="true")
  inspect(
    bytes_to_string_utf8_strict(b"CERTIFICATE") == Some("CERTIFICATE"),
    content="true",
  )
  // 2-byte, 3-byte, 4-byte UTF-8: "é日本語🔐"
  let utf8_valid = b"\xc3\xa9\xe6\x97\xa5\xe6\x9c\xac\xe8\xaa\x9e\xf0\x9f\x94\x90"
  inspect(
    bytes_to_string_utf8_strict(utf8_valid) == Some("é日本語🔐"),
    content="true",
  )
  let invalid_cases : Array[Bytes] = [
    b"\xc0\xaf", // overlong 2-byte
     b"\xe0\x80\xaf", // overlong 3-byte
     b"\xf0\x80\x80\xaf", // overlong 4-byte
     b"\xed\xa0\x80", // UTF-16 surrogate
     b"\xe6\x97", // truncated 3-byte
     b"\xf0\x9f\x94", // truncated 4-byte
     b"\xf4\x90\x80\x80", // > U+10FFFF
     b"\x80", // lone continuation
     b"\xffA", // invalid lead byte
  ]
  for bad in invalid_cases {
    @test.assert_eq(bytes_to_string_utf8_strict(bad), None)
  }
}

///|
test "checked_encoded_length rejects Int32 overflow and accepts valid large sizes" {
  let empty_headers : Map[String, String] = Map([])
  // 768 MiB payload with 4-byte label fits in Int32 (1,090,519,080 bytes)
  let large_ok = checked_encoded_length(4L, empty_headers, 0x3000_0000L)
  inspect(large_ok, content="1090519080")
  // 1.6 GiB payload overflows Int32 once Base64-encoded and wrapped
  let msg1 = try {
    ignore(checked_encoded_length(4L, empty_headers, 0x6000_0000L))
    "ok"
  } catch {
    err => err.to_string()
  }
  inspect(
    msg1,
    content="encoding/pem: encoded block exceeds maximum byte length",
  )
  // Label alone exceeding Int32::max_value when doubled for BEGIN + END
  let msg2 = try {
    ignore(checked_encoded_length(0x4000_0000L, empty_headers, 0L))
    "ok"
  } catch {
    err => err.to_string()
  }
  inspect(
    msg2,
    content="encoding/pem: encoded block exceeds maximum byte length",
  )
  // Valid small length
  let ok_len = checked_encoded_length(4L, empty_headers, 48L)
  inspect(ok_len, content="105")
}

///|
test "decode_base64_body rejects malformed padding and invalid alphabet" {
  let bad_bodies : Array[Bytes] = [
    b"!!!!", b"====", b"A===", b"AB==", b"AAB=", b"AA=", b"AA====", b"AA=A", b"AAA==",
    b"aGVsbG8", b"aGVs=aGVs",
  ]
  for body in bad_bodies {
    @test.assert_eq(decode_base64_body(body), None)
  }
  inspect(decode_base64_body(b"   \t\r\n  ") == Some(b""), content="true")
  inspect(decode_base64_body(b"AA==") == Some(b"\x00"), content="true")
  inspect(decode_base64_body(b"AAA=") == Some(b"\x00\x00"), content="true")
}

///|
test "has_unpaired_surrogate detects lone high, lone low, and valid pairs" {
  inspect(has_unpaired_surrogate("ASCII and 🔐"), content="false")
  inspect(
    has_unpaired_surrogate(String::from_array([Int32::unsafe_to_char(0xD800)])),
    content="true",
  )
  inspect(
    has_unpaired_surrogate(String::from_array([Int32::unsafe_to_char(0xDC00)])),
    content="true",
  )
  inspect(
    has_unpaired_surrogate(
      String::from_array([Int32::unsafe_to_char(0xD800), 'a']),
    ),
    content="true",
  )
}
