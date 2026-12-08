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
/// Concatenate owned byte strings for malformed-container fixtures.
fn cov_join(parts : Array[Bytes]) -> Bytes {
  let out = @buffer.Buffer()
  for part in parts {
    out.write_bytesview(part)
  }
  out.to_bytes()
}

///|
fn cov_prefix(input : Bytes, length : Int32) -> Bytes {
  input[:length].to_owned()
}

///|
fn cov_suffix(input : Bytes, start : Int32) -> Bytes {
  input[start:].to_owned()
}

///|
/// Build a fixed gzip header followed by arbitrary bytes.
fn cov_header(compression_method : Int32, flags : Int32, rest : Bytes) -> Bytes {
  let out = @buffer.Buffer()
  for
    value in [
      0x1F, 0x8B, compression_method, flags, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFF,
    ] {
    out.write_byte(value.to_byte())
  }
  out.write_bytesview(rest)
  out.to_bytes()
}

///|
/// Replace the canonical ten-byte header while retaining a valid body/trailer.
fn cov_reheader(base : Bytes, flags : Int32, fields : Bytes) -> Bytes {
  cov_header(8, flags, cov_join([fields, cov_suffix(base, 10)]))
}

///|
fn cov_xor_at(input : Bytes, index : Int32) -> Bytes {
  let bytes = input.to_array()
  bytes[index] = (bytes[index].to_int() ^ 1).to_byte()
  Bytes::from_array(bytes)
}

///|
fn cov_expect_gunzip_error(
  input : Bytes,
  expected_kind : @gzip.GzipErrorKind,
) -> Unit raise {
  let GzipError(kind, _) = @test.expect_error(() => {
    @gzip.decompress(input, cancelled=() => false)
  })
  @test.assert_eq(kind, expected_kind)
}

///|
fn cov_expect_decoder_error(
  input : Bytes,
  expected_kind : @gzip.GzipErrorKind,
) -> Unit raise {
  let decoder = @gzip.Decoder()
  let output = FixedArray::make(65536, b'\x00')
  let GzipError(kind, _) = @test.expect_error(() => {
    let decoded = @buffer.Buffer()
    let mut position = 0
    let mut ending = false
    for _ in 0..<100000 {
      let result = decoder.step(input[position:], output.mut_view())
      position += result.consumed
      decoded.write_bytesview(Bytes::from_array(output[:result.produced]))
      let status = if position == input.length() && !ending {
        ending = true
        decoder.check_end()
      } else {
        result.status
      }
      if status is Done {
        break
      }
    }
  })
  @test.assert_eq(kind, expected_kind)
}

///|
test "gzip coverage: one-shot fixed header failures" {
  cov_expect_gunzip_error(b"", Truncated)
  cov_expect_gunzip_error(Bytes::make(18, b'\x00'), InvalidHeader)
  cov_expect_gunzip_error(
    cov_join([b"\x1F", Bytes::make(17, b'\x00')]),
    InvalidHeader,
  )
  cov_expect_gunzip_error(
    cov_header(0, 0, Bytes::make(8, b'\x00')),
    InvalidHeader,
  )
}

///|
test "gzip coverage: streaming fixed header failures" {
  cov_expect_decoder_error(b"\x1F", Truncated)
  cov_expect_decoder_error(Bytes::make(10, b'\x00'), InvalidHeader)
  cov_expect_decoder_error(
    cov_join([b"\x1F", Bytes::make(9, b'\x00')]),
    InvalidHeader,
  )
  cov_expect_decoder_error(cov_header(0, 0, b""), InvalidHeader)
}

///|
test "gzip coverage: one-shot optional fields truncate" {
  cov_expect_gunzip_error(
    cov_header(8, 4, b"\xFF\xFF\x01\x02\x03\x04\x05\x06"),
    Truncated,
  )
  cov_expect_gunzip_error(cov_header(8, 8, b"NONUL123"), Truncated)
  cov_expect_gunzip_error(cov_header(8, 8, b"a\x00123456"), Truncated)
  cov_expect_gunzip_error(cov_header(8, 16, b"COMMENT!"), Truncated)
  cov_expect_gunzip_error(cov_header(8, 10, b"abcdef\x00\xAA"), Truncated)
  cov_expect_gunzip_error(
    cov_header(8, 2, Bytes::make(8, b'\xAA')),
    ChecksumMismatch,
  )
}

///|
test "gzip coverage: streaming optional fields truncate" {
  cov_expect_decoder_error(cov_header(8, 4, b""), Truncated)
  cov_expect_decoder_error(cov_header(8, 4, b"\x04\x00\xAA"), Truncated)
  cov_expect_decoder_error(cov_header(8, 8, b"name-without-nul"), Truncated)
  cov_expect_decoder_error(cov_header(8, 16, b"comment-without-nul"), Truncated)
  cov_expect_decoder_error(cov_header(8, 2, b"\xAA"), Truncated)
  cov_expect_decoder_error(
    cov_header(8, 2, Bytes::make(8, b'\xAA')),
    ChecksumMismatch,
  )
}

///|
test "gzip coverage: multi-member FHCRC with empty FEXTRA" {
  let first = @gzip.compress(b"first ")
  let second_base = @gzip.compress(b"second")
  let header = cov_header(8, 6, b"\x00\x00") // FEXTRA (xlen=0) | FHCRC
  let hcrc = @crc32.checksum(header)
  let hcrc_bytes : Bytes = [
    (hcrc & 0xff).to_byte(),
    ((hcrc >> 8) & 0xff).to_byte(),
  ]
  let second = cov_join([header, hcrc_bytes, cov_suffix(second_base, 10)])
  @test.assert_eq(@gzip.decompress(cov_join([first, second])), b"first second")
}

///|
test "gzip coverage: streaming FEXTRA has buffered remainder" {
  let payload = b"extra field branch"
  let base = @gzip.compress(payload)
  let framed = cov_reheader(base, 4, b"\x01\x00\xAA")
  let decoder = @gzip.Decoder()
  let output = FixedArray::make(256, b'\x00')
  let status_result = decoder.step(framed, output.mut_view())
  let consumed = status_result.consumed
  let produced = status_result.produced
  @test.assert_eq(consumed, framed.length())
  assert_true(decoder.check_end() is Done)
  @test.assert_eq(Bytes::from_array(output[0:produced].to_owned()), payload)
}

///|
test "gzip coverage: truncated raw body and trailer" {
  let empty_member = @gzip.compress(b"")
  // The empty raw stream completes, but only six trailer bytes remain.
  cov_expect_gunzip_error(
    cov_prefix(empty_member, empty_member.length() - 2),
    Truncated,
  )
  // A level-zero stored body needs far more than the eight visible bytes.
  let stored = @gzip.compress(
    Bytes::make(100, b'A'),
    strategy=Standard(level=0),
  )
  cov_expect_gunzip_error(cov_prefix(stored, 18), Truncated)
}

///|
test "gzip coverage: checksum failures" {
  let valid = @gzip.compress(b"checksum coverage")
  let bad_crc = cov_xor_at(valid, valid.length() - 8)
  let bad_size = cov_xor_at(valid, valid.length() - 4)
  cov_expect_gunzip_error(bad_crc, ChecksumMismatch)
  cov_expect_gunzip_error(bad_size, LengthMismatch)
  cov_expect_decoder_error(bad_crc, ChecksumMismatch)
  cov_expect_decoder_error(bad_size, LengthMismatch)
}

///|
test "gzip coverage: subsequent member boundaries" {
  let payload = b"first member"
  let first_member = @gzip.compress(payload)
  cov_expect_gunzip_error(cov_join([first_member, b"\x1F"]), Truncated)
  // The incremental decoder finishes exactly at the first member, independent
  // of the following transport prefix.
  let split_magic = cov_join([first_member, b"\x1F"])
  let split_decoder = @gzip.Decoder()
  let split_output = FixedArray::make(256, b'\x00')
  let split_result = split_decoder.step(split_magic, split_output.mut_view())
  assert_true(split_result.status is Done)
  @test.assert_eq(split_result.consumed, first_member.length())

  let plain_tail = b"NEXT"
  @test.assert_eq(
    @gzip.decompress(cov_join([first_member, plain_tail])),
    payload,
  )
  let partial_magic = b"\x1F\x00NEXT"
  @test.assert_eq(
    @gzip.decompress(cov_join([first_member, partial_magic])),
    payload,
  )

  let decoder = @gzip.Decoder()
  let output = FixedArray::make(256, b'\x00')
  let combined = cov_join([first_member, partial_magic])
  let status_result = decoder.step(combined, output.mut_view())
  let status = status_result.status
  let consumed = status_result.consumed
  let produced = status_result.produced
  assert_true(status is Done)
  @test.assert_eq(consumed, first_member.length())
  assert_true(decoder.check_end() is Done)
  @test.assert_eq(Bytes::from_array(output[0:produced].to_owned()), payload)
  @test.assert_eq(combined[consumed:].to_owned(), partial_magic)
}

///|
test "gzip coverage: end after a clean member boundary" {
  let payload = b"clean member boundary"
  let first_member = @gzip.compress(payload)
  let decoder = @gzip.Decoder()
  let output = FixedArray::make(256, b'\x00')
  let first_status_result = decoder.step(first_member, output.mut_view())
  let first_status = first_status_result.status
  let first_consumed = first_status_result.consumed
  let first_produced = first_status_result.produced
  assert_true(first_status is Done)
  @test.assert_eq(first_consumed, first_member.length())
  @test.assert_eq(
    Bytes::from_array(output[0:first_produced].to_owned()),
    payload,
  )
  assert_true(decoder.check_end() is Done)
  assert_true(decoder.check_end() is Done)
  @test.assert_eq(
    Bytes::from_array(output[0:first_produced].to_owned()),
    payload,
  )
}

///|
test "gzip output limit counts all members" {
  let encoded = @gzip.compress(b"hello", strategy=Standard(level=0))
  let input = encoded + encoded + b"TRAILING"
  @test.assert_eq(
    @gzip.decompress(input, max_output_bytes=10, cancelled=() => false),
    b"hellohello",
  )
  let GzipError(kind, _) = @test.expect_error(() => {
    @gzip.decompress(input, max_output_bytes=6)
  })
  @test.assert_eq(kind, OutputLimitExceeded(limit=6UL, observed=10UL))
  let empty = @gzip.compress(b"")
  @test.assert_eq(@gzip.decompress(empty + empty, max_output_bytes=0), b"")
  let GzipError(kind, _) = @test.expect_error(() => {
    @gzip.decompress(input, max_output_bytes=-1)
  })
  @test.assert_eq(kind, InvalidArgument)
}

///|
test "gzip cancels at entry during decoding and during checksum" {
  let input = @gzip.compress(Bytes::make(20000, b'x'))
  for cancel_at in [1, 4, 10] {
    let mut polls = 0
    let GzipError(kind, _) = @test.expect_error(() => {
      @gzip.decompress(input, max_output_bytes=20000, cancelled=() => {
        polls += 1
        polls == cancel_at
      })
    })
    @test.assert_eq(kind, Cancelled)
    @test.assert_eq(polls, cancel_at)
  }
}

///|
test "gzip cancels in long headers and between empty members" {
  let empty = @gzip.compress(b"")
  let named = cov_reheader(empty, 8, Bytes::make(20000, b'n') + b"\x00")
  @test.assert_eq(@gzip.decompress(named, max_output_bytes=0), b"")
  for (input, cancel_at) in [(named, 3), (empty + empty, 5)] {
    let mut polls = 0
    let GzipError(kind, _) = @test.expect_error(() => {
      @gzip.decompress(input, max_output_bytes=0, cancelled=() => {
        polls += 1
        polls == cancel_at
      })
    })
    @test.assert_eq(kind, Cancelled)
    @test.assert_eq(polls, cancel_at)
  }
}
