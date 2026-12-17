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
test "decode basic block with preamble and trailing comments" {
  let input = b"Some preamble text\nMore preamble\n-----BEGIN CERTIFICATE-----\nSGVsbG8sIFdvcmxkIQ==\n-----END CERTIFICATE-----\nTrailing data\n"
  guard! @pem.decode(input) is [block]
  inspect(block.label, content="CERTIFICATE")
  inspect(block.bytes, content="b\"Hello, World!\"")
}

///|
test "decode strips leading UTF-8 BOM" {
  let input = b"\xef\xbb\xbf-----BEGIN CERTIFICATE-----\naGVsbG8=\n-----END CERTIFICATE-----\n"
  guard! @pem.decode(input) is [block]
  inspect(block.label, content="CERTIFICATE")
  inspect(block.bytes, content="b\"hello\"")

  // Leading BOM on a non-zero-offset BytesView slice
  let padded = b"XXXX\xef\xbb\xbf-----BEGIN T-----\naGVsbG8=\n-----END T-----\nYYYY"
  guard! @pem.decode(padded[4:padded.length() - 4]) is [sliced]
  inspect(sliced.label, content="T")
  inspect(sliced.bytes, content="b\"hello\"")

  // Only one leading BOM is stripped; a second BOM leaves BEGIN not line-aligned
  let double_bom = b"\xef\xbb\xbf\xef\xbb\xbf-----BEGIN T-----\naGVsbG8=\n-----END T-----\n"
  @test.assert_eq(@pem.decode(double_bom).length(), 0)
}

///|
test "decode ignores stray END lines outside blocks (RFC 7468 §2)" {
  let input = b"note\n-----END COMMENT-----\n-----BEGIN CERTIFICATE-----\naGVsbG8=\n-----END CERTIFICATE-----\n-----END EXTRA-----\n"
  guard! @pem.decode(input) is [block]
  inspect(block.label, content="CERTIFICATE")
  inspect(block.bytes, content="b\"hello\"")
}

///|
test "decode multi-block chain" {
  let bundle = b"preamble\n-----BEGIN CERTIFICATE-----\nY2VydDE=\n-----END CERTIFICATE-----\ncomment between\n-----BEGIN CERTIFICATE-----\nY2VydDI=\n-----END CERTIFICATE-----\n-----BEGIN PRIVATE KEY-----\na2V5\n-----END PRIVATE KEY-----\ntrailer"
  let blocks = @pem.decode(bundle)
  inspect(blocks.length(), content="3")
  inspect(blocks[0].label, content="CERTIFICATE")
  inspect(blocks[0].bytes, content="b\"cert1\"")
  inspect(blocks[1].label, content="CERTIFICATE")
  inspect(blocks[1].bytes, content="b\"cert2\"")
  inspect(blocks[2].label, content="PRIVATE KEY")
  inspect(blocks[2].bytes, content="b\"key\"")
}

///|
test "decode CRLF line endings and trailing whitespace on markers" {
  let input = b"preamble\r\n-----BEGIN TEST-----  \t \r\naGVs\r\nbG8=\r\n-----END TEST----- \t \r\ntrail"
  guard! @pem.decode(input) is [block]
  inspect(block.label, content="TEST")
  inspect(block.bytes, content="b\"hello\"")
}

///|
test "decode end line without trailing newline" {
  let input = b"-----BEGIN T-----\naGVsbG8=\n-----END T-----"
  guard! @pem.decode(input) is [block]
  inspect(block.label, content="T")
  inspect(block.bytes, content="b\"hello\"")

  let input_ws = b"-----BEGIN T-----\naGVsbG8=\n-----END T-----  \t"
  guard! @pem.decode(input_ws) is [block_ws]
  inspect(block_ws.label, content="T")
  inspect(block_ws.bytes, content="b\"hello\"")
}

///|
test "decode empty inputs and non-PEM text return empty array" {
  for
    input in [
      b"", b"\xef\xbb\xbf", b"just plain text\n# comment\n", b"\n-----END PUBLIC KEY-----\n",
      b"foo-----BEGIN FOO-----\nbar\n", b"foo\r-----BEGIN FOO-----\naGVsbG8=\n-----END FOO-----\n",
    ] {
    @test.assert_eq(@pem.decode(input).length(), 0)
  }
}

///|
test "decode empty bodies and RFC 7468 labels" {
  let cases : Array[(Bytes, String)] = [
    (b"-----BEGIN EMPTY-----\n-----END EMPTY-----", "EMPTY"),
    (b"-----BEGIN EMPTY-----\r\n-----END EMPTY-----\r\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\n\n-----END EMPTY-----\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\r\n\r\n-----END EMPTY-----\r\n", "EMPTY"),
    (b"-----BEGIN EMPTY-----\n   \t \n-----END EMPTY-----\n", "EMPTY"),
    (b"-----BEGIN -----\n-----END -----\n", ""),
    (
      b"-----BEGIN X.509 CERTIFICATE-----\n-----END X.509 CERTIFICATE-----\n", "X.509 CERTIFICATE",
    ),
    (b"-----BEGIN PKIX-1 KEY-----\n-----END PKIX-1 KEY-----\n", "PKIX-1 KEY"),
  ]
  for pair in cases {
    let (input, expected_label) = pair
    guard! @pem.decode(input) is [block]
    @test.assert_eq(block.label, expected_label)
    @test.assert_eq(block.bytes, b"")
  }
}

///|
test "large multi-chunk payload (> 48 KiB) round-trips cleanly" {
  let payload = Bytes::makei(65537, i => (i * 131 + 7).to_byte())
  let encoded = @pem.encode("LARGE DATA", payload)
  guard! @pem.decode(encoded) is [decoded]
  inspect(decoded.label, content="LARGE DATA")
  inspect(decoded.bytes == payload, content="true")
}

///|
test "decode rejects invalid RFC 7468 labels with Malformed" {
  let bad_labels : Array[Bytes] = [
    b"-----BEGIN \x1b[31mEVIL\x00-----\naGVsbG8=\n-----END \x1b[31mEVIL\x00-----\n",
    b"-----BEGIN \xff-----\naGVsbG8=\n-----END \xff-----\n", b"-----BEGIN caf\xc3\xa9-----\naGVsbG8=\n-----END caf\xc3\xa9-----\n",
    b"-----BEGIN A-----B-----\naGVsbG8=\n-----END A-----B-----\n", b"-----BEGIN A\rB-----\naGVsbG8=\n-----END A\rB-----\n",
    b"-----BEGIN FOO -----\naGVsbG8=\n-----END FOO -----\n", b"-----BEGIN  FOO-----\naGVsbG8=\n-----END  FOO-----\n",
    b"-----BEGIN -FOO-----\naGVsbG8=\n-----END -FOO-----\n", b"-----BEGIN FOO------\naGVsbG8=\n-----END FOO------\n",
    b"-----BEGIN A--B-----\naGVsbG8=\n-----END A--B-----\n", b"-----BEGIN A  B-----\naGVsbG8=\n-----END A  B-----\n",
    b"-----BEGIN A -B-----\naGVsbG8=\n-----END A -B-----\n",
  ]
  for input in bad_labels {
    let msg = try {
      ignore(@pem.decode(input))
      "no error"
    } catch {
      e => e.to_string()
    }
    @test.assert_eq(msg, "encoding/pem: invalid PEM label")
  }
}

///|
test "decode base64 whitespace, RFC 1421 headers, and strictness" {
  // RFC 7468 §3 lax whitespace (SP, HTAB, CR, LF, VT, FF) is ignored
  let with_ws = b"-----BEGIN T-----\n aGVs \tbG\x0b8=\x0c\r \n-----END T-----\n"
  guard! @pem.decode(with_ws) is [block]
  inspect(block.bytes, content="b\"hello\"")

  // Legacy RFC 1421 headers and PGP armor report a clear unsupported-header error
  for
    input in [
      b"-----BEGIN ENCRYPTED BLOCK-----\nProc-Type: 4,ENCRYPTED\nDEK-Info: AES-128-CBC,00\n\naGVsbG8=\n-----END ENCRYPTED BLOCK-----\n",
      b"-----BEGIN PGP MESSAGE-----\nVersion: GnuPG v1\n\naGVsbG8=\n-----END PGP MESSAGE-----\n",
    ] {
    let msg = try {
      ignore(@pem.decode(input))
      "no error"
    } catch {
      e => e.to_string()
    }
    @test.assert_eq(
      msg, "encoding/pem: PEM headers (RFC 1421) are not supported",
    )
  }

  let bad_b64 : Array[Bytes] = [
    // Unpadded base64
    b"-----BEGIN T-----\naGVsbG8\n-----END T-----\n",
    // Non-ASCII byte in base64
     b"-----BEGIN T-----\naGVs\x80bG8=\n-----END T-----\n",
    // Non-zero canonical pad bits (strict RFC 4648 §3.5)
     b"-----BEGIN T-----\nAB==\n-----END T-----\n",
    // Blank line before header or colon on line 2 is not a line-1 RFC 1421 header
     b"-----BEGIN T-----\n\nKey: Val\n-----END T-----\n", b"-----BEGIN T-----\naGVsbG8\nKey: Val\n-----END T-----\n",
  ]
  for input in bad_b64 {
    let msg = try {
      ignore(@pem.decode(input))
      "no error"
    } catch {
      e => e.to_string()
    }
    @test.assert_eq(msg, "encoding/pem: invalid base64 data")
  }
}

///|
test "decode malformed boundaries raise Malformed" {
  let cases : Array[(Bytes, String)] = [
    // CR-only line endings and lone CR before trailing spaces
    (
      b"-----BEGIN T-----\raGVsbG8=\r-----END T-----\r", "encoding/pem: invalid BEGIN boundary",
    ),
    (
      b"-----BEGIN T-----\r \naGVsbG8=\n-----END T-----\n", "encoding/pem: invalid BEGIN boundary",
    ),
    // Invalid END boundaries
    (
      b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO----", "encoding/pem: invalid END boundary",
    ),
    (
      b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO------", "encoding/pem: mismatched END boundary",
    ),
    (
      b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END FOO----- .", "encoding/pem: invalid END boundary",
    ),
    (
      b"\n-----BEGIN FOO-----\ndGVzdA==\n-----END BAR-----", "encoding/pem: mismatched END boundary",
    ),
    (
      b"\n-----BEGIN FOO-----\ndGVzdA==\n-----ENDBAR-----", "encoding/pem: missing END boundary",
    ),
    (b"\n-----BEGIN FOO-----\naGVsbG8=", "encoding/pem: missing END boundary"),
    (
      b"-----BEGIN A-----\naGVsbG8=\n-----END A----------BEGIN B-----\naGVsbG8=\n-----END B-----\n",
      "encoding/pem: mismatched END boundary",
    ),
    (
      b"-----BEGIN A-----\n-----END -----BEGIN B-----\naGVsbG8=\n-----END B-----\n",
      "encoding/pem: mismatched END boundary",
    ),
    (
      b"-----BEGIN T-----\naGVsbG8=\n-----END T-----\r", "encoding/pem: invalid END boundary",
    ),
    // Nested BEGIN before END
    (
      b"-----BEGIN T-----\n-----BEGIN T-----\naGVsbG8=\n-----END T-----\n", "encoding/pem: unexpected BEGIN boundary before END",
    ),
    // Nested BEGIN after some base64 before END
    (
      b"-----BEGIN T-----\naGVs\n-----BEGIN T-----\nbG8=\n-----END T-----\n", "encoding/pem: unexpected BEGIN boundary before END",
    ),
    // Nested BEGIN with mismatched or invalid END still reports unexpected BEGIN
    (
      b"-----BEGIN A-----\n-----BEGIN B-----\naGVsbG8=\n-----END B-----\n", "encoding/pem: unexpected BEGIN boundary before END",
    ),
    (
      b"-----BEGIN A-----\n-----BEGIN A-----\naGVsbG8=\n-----END A----\n", "encoding/pem: unexpected BEGIN boundary before END",
    ),
    // Nested BEGIN takes precedence over RFC 1421 header on line 1
    (
      b"-----BEGIN T-----\nKey: Val\n-----BEGIN T-----\naGVsbG8=\n-----END T-----\n",
      "encoding/pem: unexpected BEGIN boundary before END",
    ),
    // Missing closing dashes on BEGIN (Go TestMissingEndTrailer regression)
    (
      b"-----BEGIN                                                                                     \n-----END ",
      "encoding/pem: invalid BEGIN boundary",
    ),
  ]
  for pair in cases {
    let (input, expected) = pair
    let msg = try {
      ignore(@pem.decode(input))
      "no error"
    } catch {
      e => e.to_string()
    }
    @test.assert_eq(msg, expected)
  }
}

///|
test "decode CVE-2022-24675 repeated BEGIN lines fail fast in O(1) stack" {
  let repeated = b"-----BEGIN \n".repeat(50000)
  let msg = try {
    ignore(@pem.decode(repeated))
    "no error"
  } catch {
    e => e.to_string()
  }
  inspect(msg, content="encoding/pem: invalid BEGIN boundary")
}

///|
test "decode and encode work with non-zero StringView and BytesView slices" {
  let full = b"XXXXX-----BEGIN VIEW-----\naGVsbG8=\n-----END VIEW-----\nTAILYYYYY"
  let slice = full[5:full.length() - 5]
  guard! @pem.decode(slice) is [block]
  inspect(block.label, content="VIEW")
  inspect(block.bytes, content="b\"hello\"")

  let label_src = "xxCERTIFICATEyy"
  let payload_src = b"zzzhellowww"
  let encoded = @pem.encode(label_src[2:13], payload_src[3:8])
  inspect(
    encoded,
    content="b\"-----BEGIN CERTIFICATE-----\\x0aaGVsbG8=\\x0a-----END CERTIFICATE-----\\x0a\"",
  )
}

///|
test "encode matches 64-char wrap on multi-line RSA key vector" {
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
  let expected = b"-----BEGIN MULTI LINE DATA-----\nqDXMK7nLIavAnXZhAPSBrWnSwEJBO+Q8r1lebSo8nKGkXmg3xIxwHKkY5sIripHc\nLR8IIznxS4sbL0YLsia6T0CAOcSxyzu0ZT8bsvcI0sbVqJ8jabY9+awcsxOHZAQ3\n20DIggzQ+CF83L0JBCAWsJfibVYd4+zw/OJWraQDcG1jPAG+Pig4b8Dm/YXRU6ib\ny9QEsXO5czLWesYpJaXaF5N6EOhB+6UXIPhO6eOPUSATu963k64TivYJ9KZB4CtR\nGjA4DbE7Z4dk9coyZ9HIpT0jcsQGr497Jqw8dZGhABPGXEnVPOeyspng1SX64hKA\nN4XPksobn/NO2IDvPM7N9ZCe+aeyDEkE8QmP6mPScLuGvzSrsgOxWTMWF7Dbdzj0\ntJQLJRZ+ItT5Irl4owSEBNLahC1j3fhQavbj9WVAfKk=\n-----END MULTI LINE DATA-----\n"
  let encoded = @pem.encode("MULTI LINE DATA", raw_key)
  inspect(encoded == expected, content="true")
  guard! @pem.decode(encoded) is [decoded]
  inspect(decoded.label, content="MULTI LINE DATA")
  inspect(decoded.bytes == raw_key, content="true")
}

///|
test "encode_all preserves block order, empty payloads and wrapping in a slice" {
  let first = @pem.encode("EMPTY", b"")
  let second = @pem.encode("WRAPPED", Bytes::make(49, b'a'))
  let blocks = @pem.decode(second + first + second + first)
  inspect(@pem.encode_all([]), content="b\"\"")
  inspect(blocks[1].encode() == first, content="true")
  inspect(blocks[2].encode() == second, content="true")
  inspect(@pem.encode_all(blocks[1:3]) == first + second, content="true")
  inspect(@pem.decode(@pem.encode_all(blocks)) == blocks, content="true")
}

///|
test "encode line wrapping boundaries (0, 48, 49, 96 bytes)" {
  // 0 bytes
  let empty = @pem.encode("EMPTY", b"")
  inspect(
    empty,
    content="b\"-----BEGIN EMPTY-----\\x0a-----END EMPTY-----\\x0a\"",
  )

  // Exact 48 bytes -> 64 Base64 chars (1 line, no extra blank line)
  let b48 = @pem.encode("T", Bytes::make(48, b'a'))
  inspect(
    b48,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0a-----END T-----\\x0a\"",
  )

  // 49 bytes -> 64 Base64 chars + '\n' + 4 chars + '\n'
  let b49 = @pem.encode("T", Bytes::make(49, b'a'))
  inspect(
    b49,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0aYQ==\\x0a-----END T-----\\x0a\"",
  )

  // 96 bytes -> 2 full 64-char lines
  let b96 = @pem.encode("T", Bytes::make(96, b'a'))
  inspect(
    b96,
    content="b\"-----BEGIN T-----\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0aYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFh\\x0a-----END T-----\\x0a\"",
  )
}

///|
test "panic encode rejects newline in label" {
  ignore(@pem.encode("A\nB", b""))
}

///|
test "panic encode rejects consecutive dashes in label" {
  ignore(@pem.encode("A--B", b""))
}

///|
test "panic encode rejects trailing space in label" {
  ignore(@pem.encode("FOO ", b""))
}

///|
test "panic encode rejects non-ASCII in label" {
  ignore(@pem.encode("café", b""))
}

///|
test "encode and decode round-trip across sizes and RFC 7468 labels" {
  for n in 0..<=200 {
    let payload = Bytes::makei(n, i => (i * 37 + 13).to_byte())
    let label = if n % 3 == 0 { "X.509 DATA-\{n}" } else { "DATA \{n}" }
    let encoded = @pem.encode(label, payload)
    guard! @pem.decode(encoded) is [decoded]
    @test.assert_eq(decoded.label, label)
    @test.assert_eq(decoded.bytes, payload)
  }
}

///|
test "Block equality, Hash, and Debug" {
  guard! @pem.decode(@pem.encode("TEST", b"abc")) is [a]
  guard! @pem.decode(@pem.encode("TEST", b"abc")) is [b]
  guard! @pem.decode(@pem.encode("OTHER", b"abc")) is [c]
  inspect(a == b, content="true")
  inspect(a.equal(b), content="true")
  inspect(a.hash() == b.hash(), content="true")
  inspect(a == c, content="false")
  inspect(@debug.to_string(a).contains("TEST"), content="true")
}
