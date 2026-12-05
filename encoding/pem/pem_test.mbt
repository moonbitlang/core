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
test "decode basic block with preamble and trailing bytes" {
  let input = b"Some preamble text\nMore preamble\n-----BEGIN CERTIFICATE-----\nSGVsbG8sIFdvcmxkIQ==\n-----END CERTIFICATE-----\nTrailing data\n"
  guard! @pem.decode(input) is Some((block, rest))
  inspect(block.block_type, content="CERTIFICATE")
  inspect(block.headers.is_empty(), content="true")
  inspect(block.bytes, content="b\"Hello, World!\"")
  inspect(rest, content="b\"Trailing data\\x0a\"")
}

///|
test "decode multi-block chain" {
  let bundle = b"preamble\n-----BEGIN CERTIFICATE-----\nY2VydDE=\n-----END CERTIFICATE-----\ncomment between\n-----BEGIN CERTIFICATE-----\nY2VydDI=\n-----END CERTIFICATE-----\n-----BEGIN PRIVATE KEY-----\nProc-Type: 4,ENCRYPTED\nDEK-Info: AES-128-CBC,0123456789ABCDEF\n\na2V5\n-----END PRIVATE KEY-----\ntrailer"
  let blocks : Array[@pem.Block] = []
  let mut rest = bundle[:]
  for ;; {
    match @pem.decode(rest) {
      Some((block, next)) => {
        blocks.push(block)
        rest = next
      }
      None => break
    }
  }
  inspect(blocks.length(), content="3")
  inspect(blocks[0].block_type, content="CERTIFICATE")
  inspect(blocks[0].bytes, content="b\"cert1\"")
  inspect(blocks[1].block_type, content="CERTIFICATE")
  inspect(blocks[1].bytes, content="b\"cert2\"")
  inspect(blocks[2].block_type, content="PRIVATE KEY")
  inspect(blocks[2].bytes, content="b\"key\"")
  inspect(blocks[2].headers["Proc-Type"], content="4,ENCRYPTED")
  inspect(blocks[2].headers["DEK-Info"], content="AES-128-CBC,0123456789ABCDEF")
  inspect(rest, content="b\"trailer\"")
}

///|
test "decode CRLF line endings and trailing whitespace on markers" {
  let input = b"preamble\r\n-----BEGIN TEST-----  \t \r\nKey: Val\r\n\r\naGVs\r\nbG8=\r\n-----END TEST----- \t \r\ntrail"
  guard! @pem.decode(input) is Some((block, rest))
  inspect(block.block_type, content="TEST")
  inspect(block.headers["Key"], content="Val")
  inspect(block.bytes, content="b\"hello\"")
  inspect(rest, content="b\"trail\"")
}

///|
test "decode end line without trailing newline" {
  let input = b"-----BEGIN T-----\naGVsbG8=\n-----END T-----"
  guard! @pem.decode(input) is Some((block, rest))
  inspect(block.block_type, content="T")
  inspect(block.bytes, content="b\"hello\"")
  inspect(rest, content="b\"\"")
}

///|
test "decode empty bodies and empty type" {
  let cases : Array[(Bytes, String)] = [
    (b"-----BEGIN EMPTY-----\n-----END EMPTY-----", "EMPTY"),
    (b"-----BEGIN EMPTY-----\r\n-----END EMPTY-----\r\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\n\n-----END EMPTY-----\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\r\n\r\n-----END EMPTY-----\r\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\n   \t \n-----END EMPTY-----\n", "EMPTY"),
    (b"-----BEGIN -----\n-----END -----\n", ""),
    (b"-----BEGIN A:B-----\n-----END A:B-----\n", "A:B"),
  ]
  for pair in cases {
    let (input, expected_type) = pair
    guard! @pem.decode(input) is Some((block, rest))
    @test.assert_eq(block.block_type, expected_type)
    @test.assert_eq(block.headers.length(), 0)
    @test.assert_eq(block.bytes, b"")
    @test.assert_eq(rest, b"")
  }
}

///|
test "decode headers edge cases" {
  // Spaces/tabs/vtab/ff around colon, multiple colons, duplicate keys, empty key/val
  let input = b"-----BEGIN T-----\n  Key  :   Val  \nMulti: a:b:c\nDup: 1\nDup: 2\n: emptykey\nEmptyVal:\n\x0bVT\x0c: \x0bV\x0c\n\naGVsbG8=\n-----END T-----\n"
  guard! @pem.decode(input) is Some((block, rest))
  inspect(block.block_type, content="T")
  inspect(block.headers["Key"], content="Val")
  inspect(block.headers["Multi"], content="a:b:c")
  inspect(block.headers["Dup"], content="2")
  inspect(block.headers[""], content="emptykey")
  inspect(block.headers["EmptyVal"], content="")
  inspect(block.headers["VT"], content="V")
  inspect(block.bytes, content="b\"hello\"")
  inspect(rest, content="b\"\"")

  // Header with blank line and empty body (LF and CRLF)
  for
    input in [
      b"-----BEGIN T-----\nK: V\n\n-----END T-----\n", b"-----BEGIN T-----\r\nK: V\r\n\r\n-----END T-----\r\n",
    ] {
    guard! @pem.decode(input) is Some((blk, rem))
    @test.assert_eq(blk.block_type, "T")
    @test.assert_eq(blk.headers.get("K"), Some("V"))
    @test.assert_eq(blk.bytes, b"")
    @test.assert_eq(rem, b"")
  }

  // Header without blank line followed directly by base64 body (matches Go)
  let no_blank_with_body = b"-----BEGIN T-----\nK: V\naGVsbG8=\n-----END T-----\n"
  guard! @pem.decode(no_blank_with_body) is Some((blk2, _))
  inspect(blk2.headers["K"], content="V")
  inspect(blk2.bytes, content="b\"hello\"")

  // Header without blank line and empty body -> rejected (matches Go)
  let no_blank_empty = b"-----BEGIN T-----\nK: V\n-----END T-----\n"
  inspect(@pem.decode(no_blank_empty) is None, content="true")
}

///|
test "header value containing mid-line BEGIN or END round-trips cleanly" {
  let block : @pem.Block = {
    block_type: "MESSAGE",
    headers: { "Comment": "see -----BEGIN example and -----END example-----" },
    bytes: b"hello",
  }
  let encoded = @pem.encode(block)
  guard! @pem.decode(encoded) is Some((decoded, rest))
  inspect(decoded == block, content="true")
  inspect(rest, content="b\"\"")
}

///|
test "large multi-chunk payload (> 48 KiB) round-trips cleanly" {
  let payload = Bytes::makei(65537, i => (i * 131 + 7).to_byte())
  let block : @pem.Block = {
    block_type: "LARGE DATA",
    headers: Map([]),
    bytes: payload,
  }
  let encoded = @pem.encode(block)
  guard! @pem.decode(encoded) is Some((decoded, rest))
  inspect(decoded == block, content="true")
  inspect(rest, content="b\"\"")
}

///|
test "decode rejects ill-formed UTF-8 in label or headers and skips to next block" {
  let bad_label = b"-----BEGIN \xff-----\naGVsbG8=\n-----END \xff-----\n-----BEGIN OK-----\naGVsbG8=\n-----END OK-----\n"
  guard! @pem.decode(bad_label) is Some((blk1, _))
  inspect(blk1.block_type, content="OK")
  inspect(blk1.bytes, content="b\"hello\"")

  // Distinct invalid UTF-8 keys (0xFE and 0xFF) must not silently collide
  let bad_header_key = b"-----BEGIN BAD-----\n\xfe: 1\n\xff: 2\n\naGVsbG8=\n-----END BAD-----\n-----BEGIN OK-----\naGVsbG8=\n-----END OK-----\n"
  guard! @pem.decode(bad_header_key) is Some((blk2, _))
  inspect(blk2.block_type, content="OK")

  let bad_header_val = b"-----BEGIN BAD-----\nKey: \xed\xa0\x80\n\naGVsbG8=\n-----END BAD-----\n-----BEGIN OK-----\naGVsbG8=\n-----END OK-----\n"
  guard! @pem.decode(bad_header_val) is Some((blk3, _))
  inspect(blk3.block_type, content="OK")
}

///|
test "decode base64 whitespace and strictness" {
  // Spaces, tabs, bare CR in base64 are ignored (matches Go)
  let with_ws = b"-----BEGIN T-----\n aGVs \tbG8=\r \n-----END T-----\n"
  guard! @pem.decode(with_ws) is Some((block, _))
  inspect(block.bytes, content="b\"hello\"")

  // Unpadded base64 -> rejected (matches Go StdEncoding)
  inspect(
    @pem.decode(b"-----BEGIN T-----\naGVsbG8\n-----END T-----\n") is None,
    content="true",
  )

  // Formfeed / vertical tab in base64 -> rejected (matches Go)
  inspect(
    @pem.decode(b"-----BEGIN T-----\naGVs\x0cbG8=\n-----END T-----\n") is None,
    content="true",
  )
  inspect(
    @pem.decode(b"-----BEGIN T-----\naGVs\x0bbG8=\n-----END T-----\n") is None,
    content="true",
  )

  // Non-ASCII byte in base64 -> rejected
  inspect(
    @pem.decode(b"-----BEGIN T-----\naGVs\x80bG8=\n-----END T-----\n") is None,
    content="true",
  )

  // Non-zero canonical pad bits -> rejected (strict RFC 4648 §3.5)
  inspect(
    @pem.decode(b"-----BEGIN T-----\nAB==\n-----END T-----\n") is None,
    content="true",
  )
}

///|
test "decode malformed inputs return None" {
  let bad_inputs : Array[Bytes] = [
    b"", b"just plain text",
    // CR-only line endings are not supported (matches Go encoding/pem)
     b"-----BEGIN T-----\raGVsbG8=\r-----END T-----\r", b"\n-----END PUBLIC KEY-----",
    b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO----", b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO------",
    b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO----- .", b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END BAR-----",
    b"\n-----BEGIN FOO-----\ndGVzdA==\n-----ENDBAR-----", b"\n-----BEGIN FOO-----\nHeader: 1",
    b"foo\r-----BEGIN FOO-----\naGVsbG8=\n-----END FOO-----\n", b"-----BEGIN A-----\naGVsbG8=\n-----END A----------BEGIN B-----\naGVsbG8=\n-----END B-----\n",
    b"-----BEGIN A-----\n-----END -----BEGIN B-----\naGVsbG8=\n-----END B-----\n",
    b"-----BEGIN T-----\naGVsbG8=\n-----END T-----\r",
    // Go TestMissingEndTrailer regression
     b"-----BEGIN                                                                                     \n-----END ",
  ]
  for input in bad_inputs {
    @test.assert_eq(@pem.decode(input), None)
  }
}

///|
test "decode skips malformed blocks and finds subsequent valid block" {
  let cases : Array[Bytes] = [
    // Invalid base64 section followed by valid block
    b"-----BEGIN COMMENT-----\nfoo foo foo\n-----END COMMENT-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Leading garbage on BEGIN line followed by valid block
     b"foo foo foo-----BEGIN CERTIFICATE-----\naGVsbG8=\n-----END PUBLIC KEY-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Leading garbage before BEGIN
     b"foo foo foo\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Leading orphan END before valid block
     b"foo foo foo\n-----END COMMENT-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Multiple BEGIN lines before matching END
     b"-----BEGIN TEST BLOCK-----\n-----BEGIN TEST BLOCK-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Multiple END lines
     b"-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----\n-----END TEST BLOCK-----\n-----END TEST BLOCK-----",
    // Leading malformed BEGIN (missing trailing dashes)
     b"-----BEGIN PUBLIC KEY\naGVsbG8=\n-----END PUBLIC KEY-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Mismatched END type before valid block
     b"-----BEGIN FOO-----\naGVsbG8=\n-----END BAR-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
    // Header without blank line before valid block
     b"-----BEGIN FOO-----\nK: V\n-----END FOO-----\n-----BEGIN TEST BLOCK-----\naGVsbG8=\n-----END TEST BLOCK-----",
  ]
  for input in cases {
    guard! @pem.decode(input) is Some((block, _))
    @test.assert_eq(block.block_type, "TEST BLOCK")
    @test.assert_eq(block.bytes, b"hello")
  }
}

///|
test "decode CVE-2022-24675 repeated BEGIN lines do not overflow stack" {
  let repeated = b"-----BEGIN \n".repeat(50000)
  inspect(@pem.decode(repeated) is None, content="true")
}

///|
test "decode non-zero BytesView offset" {
  let full = b"XXXXX-----BEGIN VIEW-----\naGVsbG8=\n-----END VIEW-----\nTAILYYYYY"
  let slice = full[5:full.length() - 5]
  guard! @pem.decode(slice) is Some((block, rest))
  inspect(block.block_type, content="VIEW")
  inspect(block.bytes, content="b\"hello\"")
  inspect(rest, content="b\"TAIL\"")
}

///|
test "encode matches Go encoding/pem including Proc-Type ordering and 64-char wrap" {
  // Go pemPrivateKey2 test vector (exact match with Go 1.26.5)
  let raw_key = Bytes::from_array([
    b'\xa8', b'\x35', b'\xcc', b'\x2b', b'\xb9', b'\xcb', b'\x21', b'\xab', b'\xc0',
    b'\x9d', b'\x76', b'\x61', b'\x00', b'\xf4', b'\x81', b'\xad', b'\x69', b'\xd2',
    b'\xc0', b'\x42', b'\x41', b'\x3b', b'\xe4', b'\x3c', b'\xaf', b'\x59', b'\x5e',
    b'\x6d', b'\x2a', b'\x3c', b'\x9c', b'\xa1', b'\xa4', b'\x5e', b'\x68', b'\x37',
    b'\xc4', b'\x8c', b'\x70', b'\x1c', b'\xa9', b'\x18', b'\xe6', b'\xc2', b'\x2b',
    b'\x8a', b'\x91', b'\xdc', b'\x2d', b'\x1f', b'\x08', b'\x23', b'\x39', b'\xf1',
    b'\x4b', b'\x8b', b'\x1b', b'\x2f', b'\x46', b'\x0b', b'\xb2', b'\x26', b'\xba',
    b'\x4f', b'\x40', b'\x80', b'\x39', b'\xc4', b'\xb1', b'\xcb', b'\x3b', b'\xb4',
    b'\x65', b'\x3f', b'\x1b', b'\xb2', b'\xf7', b'\x08', b'\xd2', b'\xc6', b'\xd5',
    b'\xa8', b'\x9f', b'\x23', b'\x69', b'\xb6', b'\x3d', b'\xf9', b'\xac', b'\x1c',
    b'\xb3', b'\x13', b'\x87', b'\x64', b'\x04', b'\x37', b'\xdb', b'\x40', b'\xc8',
    b'\x82', b'\x0c', b'\xd0', b'\xf8', b'\x21', b'\x7c', b'\xdc', b'\xbd', b'\x09',
    b'\x04', b'\x20', b'\x16', b'\xb0', b'\x97', b'\xe2', b'\x6d', b'\x56', b'\x1d',
    b'\xe3', b'\xec', b'\xf0', b'\xfc', b'\xe2', b'\x56', b'\xad', b'\xa4', b'\x03',
    b'\x70', b'\x6d', b'\x63', b'\x3c', b'\x01', b'\xbe', b'\x3e', b'\x28', b'\x38',
    b'\x6f', b'\xc0', b'\xe6', b'\xfd', b'\x85', b'\xd1', b'\x53', b'\xa8', b'\x9b',
    b'\xcb', b'\xd4', b'\x04', b'\xb1', b'\x73', b'\xb9', b'\x73', b'\x32', b'\xd6',
    b'\x7a', b'\xc6', b'\x29', b'\x25', b'\xa5', b'\xda', b'\x17', b'\x93', b'\x7a',
    b'\x10', b'\xe8', b'\x41', b'\xfb', b'\xa5', b'\x17', b'\x20', b'\xf8', b'\x4e',
    b'\xe9', b'\xe3', b'\x8f', b'\x51', b'\x20', b'\x13', b'\xbb', b'\xde', b'\xb7',
    b'\x93', b'\xae', b'\x13', b'\x8a', b'\xf6', b'\x09', b'\xf4', b'\xa6', b'\x41',
    b'\xe0', b'\x2b', b'\x51', b'\x1a', b'\x30', b'\x38', b'\x0d', b'\xb1', b'\x3b',
    b'\x67', b'\x87', b'\x64', b'\xf5', b'\xca', b'\x32', b'\x67', b'\xd1', b'\xc8',
    b'\xa5', b'\x3d', b'\x23', b'\x72', b'\xc4', b'\x06', b'\xaf', b'\x8f', b'\x7b',
    b'\x26', b'\xac', b'\x3c', b'\x75', b'\x91', b'\xa1', b'\x00', b'\x13', b'\xc6',
    b'\x5c', b'\x49', b'\xd5', b'\x3c', b'\xe7', b'\xb2', b'\xb2', b'\x99', b'\xe0',
    b'\xd5', b'\x25', b'\xfa', b'\xe2', b'\x12', b'\x80', b'\x37', b'\x85', b'\xcf',
    b'\x92', b'\xca', b'\x1b', b'\x9f', b'\xf3', b'\x4e', b'\xd8', b'\x80', b'\xef',
    b'\x3c', b'\xce', b'\xcd', b'\xf5', b'\x90', b'\x9e', b'\xf9', b'\xa7', b'\xb2',
    b'\x0c', b'\x49', b'\x04', b'\xf1', b'\x09', b'\x8f', b'\xea', b'\x63', b'\xd2',
    b'\x70', b'\xbb', b'\x86', b'\xbf', b'\x34', b'\xab', b'\xb2', b'\x03', b'\xb1',
    b'\x59', b'\x33', b'\x16', b'\x17', b'\xb0', b'\xdb', b'\x77', b'\x38', b'\xf4',
    b'\xb4', b'\x94', b'\x0b', b'\x25', b'\x16', b'\x7e', b'\x22', b'\xd4', b'\xf9',
    b'\x22', b'\xb9', b'\x78', b'\xa3', b'\x04', b'\x84', b'\x04', b'\xd2', b'\xda',
    b'\x84', b'\x2d', b'\x63', b'\xdd', b'\xf8', b'\x50', b'\x6a', b'\xf6', b'\xe3',
    b'\xf5', b'\x65', b'\x40', b'\x7c', b'\xa9',
  ])
  let block : @pem.Block = {
    block_type: "RSA PRIVATE KEY",
    headers: {
      "DEK-Info": "AES-128-CBC,BFCD243FEDBB40A4AA6DDAA1335473A4",
      "Proc-Type": "4,ENCRYPTED",
      "Content-Domain": "RFC822",
    },
    bytes: raw_key,
  }
  let expected = b"-----BEGIN RSA PRIVATE KEY-----\nProc-Type: 4,ENCRYPTED\nContent-Domain: RFC822\nDEK-Info: AES-128-CBC,BFCD243FEDBB40A4AA6DDAA1335473A4\n\nqDXMK7nLIavAnXZhAPSBrWnSwEJBO+Q8r1lebSo8nKGkXmg3xIxwHKkY5sIripHc\nLR8IIznxS4sbL0YLsia6T0CAOcSxyzu0ZT8bsvcI0sbVqJ8jabY9+awcsxOHZAQ3\n20DIggzQ+CF83L0JBCAWsJfibVYd4+zw/OJWraQDcG1jPAG+Pig4b8Dm/YXRU6ib\ny9QEsXO5czLWesYpJaXaF5N6EOhB+6UXIPhO6eOPUSATu963k64TivYJ9KZB4CtR\nGjA4DbE7Z4dk9coyZ9HIpT0jcsQGr497Jqw8dZGhABPGXEnVPOeyspng1SX64hKA\nN4XPksobn/NO2IDvPM7N9ZCe+aeyDEkE8QmP6mPScLuGvzSrsgOxWTMWF7Dbdzj0\ntJQLJRZ+ItT5Irl4owSEBNLahC1j3fhQavbj9WVAfKk=\n-----END RSA PRIVATE KEY-----\n"
  let encoded = @pem.encode(block)
  inspect(encoded == expected, content="true")
  guard! @pem.decode(encoded) is Some((decoded, rest))
  inspect(decoded == block, content="true")
  inspect(rest, content="b\"\"")
}

///|
test "encode sorts headers in UTF-8 byte order (U+E000 before U+10000)" {
  let encoded = @pem.encode({
    block_type: "T",
    headers: { "\u{10000}": "high", "\u{E000}": "bmp" },
    bytes: b"",
  })
  // U+E000 -> EE 80 80, U+10000 -> F0 90 80 80 (UTF-8 order matches Go)
  let expected = b"-----BEGIN T-----\n\xee\x80\x80: bmp\n\xf0\x90\x80\x80: high\n\n-----END T-----\n"
  inspect(encoded == expected, content="true")
}

///|
test "encode line wrapping boundaries (0, 48, 49, 96 bytes)" {
  // 0 bytes, no headers
  let empty = @pem.encode({ block_type: "EMPTY", headers: Map([]), bytes: b"", })
  inspect(
    empty,
    content="b\"-----BEGIN EMPTY-----\\x0a-----END EMPTY-----\\x0a\"",
  )

  // 0 bytes, with headers
  let empty_hdr = @pem.encode({
    block_type: "EMPTY",
    headers: { "A": "1" },
    bytes: b"",
  })
  inspect(
    empty_hdr,
    content="b\"-----BEGIN EMPTY-----\\x0aA: 1\\x0a\\x0a-----END EMPTY-----\\x0a\"",
  )

  // Exact 48 bytes -> 64 Base64 chars (1 line, no extra blank line)
  let b48 = @pem.encode({
    block_type: "T",
    headers: Map([]),
    bytes: Bytes::make(48, b'a'),
  })
  inspect(
    b48,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0a-----END T-----\\x0a\"",
  )

  // 49 bytes -> 64 Base64 chars + '\n' + 4 chars + '\n'
  let b49 = @pem.encode({
    block_type: "T",
    headers: Map([]),
    bytes: Bytes::make(49, b'a'),
  })
  inspect(
    b49,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0aYQ==\\x0a-----END T-----\\x0a\"",
  )

  // 96 bytes -> 2 full 64-char lines
  let b96 = @pem.encode({
    block_type: "T",
    headers: Map([]),
    bytes: Bytes::make(96, b'a'),
  })
  inspect(
    b96,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0a-----END T-----\\x0a\"",
  )
}

///|
test "encode rejects invalid block_type and headers with PemError" {
  let lone_surrogate = String::from_array([Int32::unsafe_to_char(0xD800)])
  let cases : Array[(@pem.Block, String)] = [
    (
      { block_type: "A\nB", headers: Map([]), bytes: b"", },
      "encoding/pem: block type cannot contain newline",
    ),
    (
      { block_type: "A\rB", headers: Map([]), bytes: b"", },
      "encoding/pem: block type cannot contain newline",
    ),
    (
      { block_type: "A-----B", headers: Map([]), bytes: b"", },
      "encoding/pem: block type cannot contain \"-----\"",
    ),
    (
      { block_type: lone_surrogate, headers: Map([]), bytes: b"", },
      "encoding/pem: block type cannot contain unpaired surrogate",
    ),
    (
      { block_type: "T", headers: { "X:Y": "Z" }, bytes: b"", },
      "encoding/pem: header key cannot contain ':'",
    ),
    (
      { block_type: "T", headers: { "X\nY": "Z" }, bytes: b"", },
      "encoding/pem: header key cannot contain newline",
    ),
    (
      { block_type: "T", headers: { "X\rY": "Z" }, bytes: b"", },
      "encoding/pem: header key cannot contain newline",
    ),
    (
      { block_type: "T", headers: { "-----BEGIN note": "Z" }, bytes: b"", },
      "encoding/pem: header key cannot start with PEM boundary marker",
    ),
    (
      { block_type: "T", headers: { "-----END note": "Z" }, bytes: b"", },
      "encoding/pem: header key cannot start with PEM boundary marker",
    ),
    (
      { block_type: "T", headers: { "K": "one", "K ": "two" }, bytes: b"", },
      "encoding/pem: header key cannot have leading or trailing ASCII whitespace",
    ),
    (
      { block_type: "T", headers: { " K": "one" }, bytes: b"", },
      "encoding/pem: header key cannot have leading or trailing ASCII whitespace",
    ),
    (
      { block_type: "T", headers: { "K": " one" }, bytes: b"", },
      "encoding/pem: header value cannot have leading or trailing ASCII whitespace",
    ),
    (
      { block_type: "T", headers: { "K": "one\t" }, bytes: b"", },
      "encoding/pem: header value cannot have leading or trailing ASCII whitespace",
    ),
    (
      { block_type: "T", headers: Map([(lone_surrogate, "Z")]), bytes: b"", },
      "encoding/pem: header key cannot contain unpaired surrogate",
    ),
    (
      { block_type: "T", headers: { "X": "Y\nZ" }, bytes: b"", },
      "encoding/pem: header value cannot contain newline",
    ),
    (
      { block_type: "T", headers: { "X": "Y\rZ" }, bytes: b"", },
      "encoding/pem: header value cannot contain newline",
    ),
    (
      { block_type: "T", headers: { "X": lone_surrogate }, bytes: b"", },
      "encoding/pem: header value cannot contain unpaired surrogate",
    ),
  ]
  for pair in cases {
    let (blk, expected_msg) = pair
    let msg = try {
      ignore(@pem.encode(blk))
      "no error"
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(msg, expected_msg)
  }
}

///|
test "encode and decode round-trip across sizes and UTF-8 metadata" {
  for n in 0..<=200 {
    let payload = Bytes::makei(n, i => (i * 37 + 13).to_byte())
    let block : @pem.Block = {
      block_type: "DATA \{n}",
      headers: if n % 3 == 0 {
        {
          "Z-Key": "val-\{n}",
          "Proc-Type": "4,MIC-CLEAR",
          "A-Key": "café 日本語 🔐",
        }
      } else {
        Map([])
      },
      bytes: payload,
    }
    let encoded = @pem.encode(block)
    guard! @pem.decode(encoded) is Some((decoded, rest))
    @test.assert_eq(decoded, block)
    @test.assert_eq(rest, b"")
  }
}

///|
test "Block equality and Debug" {
  let a : @pem.Block = {
    block_type: "TEST",
    headers: { "K": "V" },
    bytes: b"abc",
  }
  let b : @pem.Block = {
    block_type: "TEST",
    headers: { "K": "V" },
    bytes: b"abc",
  }
  let c : @pem.Block = {
    block_type: "OTHER",
    headers: { "K": "V" },
    bytes: b"abc",
  }
  inspect(a == b, content="true")
  inspect(a.equal(b), content="true")
  inspect(a == c, content="false")
  inspect(@debug.to_string(a).contains("TEST"), content="true")
}
