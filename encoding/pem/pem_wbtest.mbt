// Copyright 2027 International Digital Economy Academy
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
    (b"", b"", b""),
    (b"\r", b"\r", b""),
    (b"abc\t ", b"abc", b""),
    (b"  \t ", b"", b""),
    (b"abc  \r\nd", b"abc", b"d"),
    (b"abc\r \nd", b"abc\r", b"d"),
    (b"abc \r \nd", b"abc \r", b"d"),
    (b"abc\r  ", b"abc\r", b""),
    (b"abc\r\r\nd", b"abc\r", b"d"),
    (b"abc \r\r\nd", b"abc \r", b"d"),
    (b"abc \r", b"abc \r", b""),
    (b"\x00\xff \r\nd", b"\x00\xff", b"d"),
  ]
  for tc in cases {
    let (input, want_line, want_rest) = tc
    let (line, rest, consumed) = get_line(input)
    @test.assert_eq(line, want_line)
    @test.assert_eq(rest, want_rest)
    @test.assert_eq(consumed, input.length() - rest.length())
  }
  let sliced_eof = b"xxxabc\t yyy"[3:8]
  let (line, rest, consumed) = get_line(sliced_eof)
  @test.assert_eq(line, b"abc")
  @test.assert_eq(rest, b"")
  @test.assert_eq(consumed, 5)
  let sliced_nl = b"xxxabc  \r\ndyyy"[3:11]
  let (line2, rest2, consumed2) = get_line(sliced_nl)
  @test.assert_eq(line2, b"abc")
  @test.assert_eq(rest2, b"d")
  @test.assert_eq(consumed2, 7)
}

///|
test "RFC 7468 §3 label validation matches across bytes and string" {
  let valid : Array[(Bytes, String)] = [
    (b"", ""),
    (b"CERTIFICATE", "CERTIFICATE"),
    (b"RSA PRIVATE KEY", "RSA PRIVATE KEY"),
    (b"X.509 CERTIFICATE", "X.509 CERTIFICATE"),
    (b"A-B", "A-B"),
    (b"A-B C-D", "A-B C-D"),
    (b"!~", "!~"),
  ]
  for tc in valid {
    let (bs, s) = tc
    @test.assert_eq(is_valid_label_bytes(bs), true)
    @test.assert_eq(is_valid_label_str(s), true)
  }
  let invalid : Array[(Bytes, String)] = [
    (b" ", " "),
    (b"-", "-"),
    (b" A", " A"),
    (b"A ", "A "),
    (b"-A", "-A"),
    (b"A-", "A-"),
    (b"A--B", "A--B"),
    (b"A  B", "A  B"),
    (b"A -B", "A -B"),
    (b"A- B", "A- B"),
    (b"A\tB", "A\tB"),
    (b"A\nB", "A\nB"),
    (b"A\rB", "A\rB"),
    (b"\x1bEVIL", "\u{001B}EVIL"),
    (b"\x7f", "\u{007F}"),
  ]
  for tc in invalid {
    let (bs, s) = tc
    @test.assert_eq(is_valid_label_bytes(bs), false)
    @test.assert_eq(is_valid_label_str(s), false)
  }
  // Exhaustive single-byte check across 0x00..=0xFF (and ASCII 0x00..=0x7F for strings)
  for b in 0..<256 {
    let expected = b >= 0x21 && b <= 0x7E && b != 0x2D
    @test.assert_eq(is_valid_label_bytes(Bytes::make(1, b.to_byte())), expected)
    if b < 128 {
      @test.assert_eq(
        is_valid_label_str(b.unsafe_to_char().to_string()),
        expected,
      )
    }
  }
  // Non-ASCII and unpaired UTF-16 surrogates must be rejected
  let lone_high = "😀".unsafe_substring(start=0, end=1)
  let lone_low = "😀".unsafe_substring(start=1, end=2)
  for
    s in [
      "café",
      "😀",
      lone_high,
      lone_low,
      "A" + lone_high + "B",
      "A" + lone_low + "B",
    ] {
    @test.assert_eq(is_valid_label_str(s), false)
  }
}

///|
test "checked_encoded_length accepts valid large sizes" {
  // 768 MiB payload with 4-byte label fits in Int32 (1,090,519,080 bytes)
  inspect(checked_encoded_length(4L, 0x3000_0000L), content="1090519080")
  inspect(checked_encoded_length(4L, 48L), content="105")
}

///|
#panic
test "checked_encoded_length aborts on payload Int32 overflow" {
  ignore(checked_encoded_length(4L, 0x6000_0000L))
}

///|
#panic
test "checked_encoded_length aborts on label Int32 overflow" {
  ignore(checked_encoded_length(0x4000_0000L, 0L))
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
  inspect(
    decode_base64_body(b"   \t\r\n\x0b\x0c  ") == Some(b""),
    content="true",
  )
  inspect(decode_base64_body(b"AA==") == Some(b"\x00"), content="true")
  inspect(decode_base64_body(b"AAA=") == Some(b"\x00\x00"), content="true")
  // Whitespace between '=' padding characters and trailing whitespace after padding
  inspect(
    decode_base64_body(b"A\nA = \r\n = \t ") == Some(b"\x00"),
    content="true",
  )
  inspect(
    decode_base64_body(b"A A A = \n\t") == Some(b"\x00\x00"),
    content="true",
  )
  // Short bodies (< 4 bytes) and exact-fit (no whitespace) bodies
  inspect(decode_base64_body(b"") == Some(b""), content="true")
  inspect(decode_base64_body(b"   ") == Some(b""), content="true")
  inspect(decode_base64_body(b"A") == None, content="true")
  inspect(decode_base64_body(b"AA") == None, content="true")
  inspect(decode_base64_body(b"AAA") == None, content="true")
  inspect(decode_base64_body(b"AAAA") == Some(b"\x00\x00\x00"), content="true")
  // Non-whitespace after valid padding must be rejected
  inspect(decode_base64_body(b"AA==!") == None, content="true")
  inspect(decode_base64_body(b"AA==\nA") == None, content="true")
  inspect(decode_base64_body(b"AAA===") == None, content="true")
  inspect(decode_base64_body(b"AA=A") == None, content="true")
}

///|
test "BASE64_DECODE_LUT matches RFC 4648 alphabet and RFC 7468 lax whitespace" {
  @test.assert_eq(BASE64_DECODE_LUT.length(), 256)
  for b in 0..<256 {
    let expected : Byte = if b >= b'A'.to_int() && b <= b'Z'.to_int() {
      (b - b'A'.to_int()).to_byte()
    } else if b >= b'a'.to_int() && b <= b'z'.to_int() {
      (b - b'a'.to_int() + 26).to_byte()
    } else if b >= b'0'.to_int() && b <= b'9'.to_int() {
      (b - b'0'.to_int() + 52).to_byte()
    } else if b == b'+'.to_int() {
      b'\x3e'
    } else if b == b'/'.to_int() {
      b'\x3f'
    } else if b == b' '.to_int() ||
      b == b'\t'.to_int() ||
      b == b'\r'.to_int() ||
      b == b'\n'.to_int() ||
      b == 0x0B ||
      b == 0x0C {
      b'\x40'
    } else if b == b'='.to_int() {
      b'\x41'
    } else {
      b'\xff'
    }
    @test.assert_eq(BASE64_DECODE_LUT[b], expected)
  }
}
