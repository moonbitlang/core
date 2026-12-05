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
fn make_xorshift32(len : Int32, mask : Int32) -> Bytes {
  let buf = FixedArray::make(len, b'\x00')
  let mut state : UInt32 = 0x12345678U
  for i in 0..<len {
    state = state ^ (state << 13)
    state = state ^ (state >> 17)
    state = state ^ (state << 5)
    buf[i] = (state.reinterpret_as_int() & mask).to_byte()
  }
  Bytes::from_array(buf)
}

///|
fn make_pattern(len : Int32, mask : Int32) -> Bytes {
  let buf = FixedArray::make(len, b'\x00')
  for i in 0..<len {
    buf[i] = ((i * 7 + (i >> 4)) & mask).to_byte()
  }
  Bytes::from_array(buf)
}

///|
test "Go stdlib compress/lzw reader golden vectors" {
  // Vectors from Go 1.26.5 src/compress/lzw/reader_test.go
  // (including streams without a leading clear code, GIF, and PDF streams).
  let cases : Array[(String, Bytes, Bytes, @lzw.Order, Int32)] = [
    ("empty;LSB;8", b"", b"\x01\x01", Lsb, 8),
    ("empty;MSB;8", b"", b"\x80\x80", Msb, 8),
    (
      "tobe;LSB;7",
      b"TOBEORNOTTOBEORTOBEORNOT",
      b"\x54\x4f\x42\x45\x4f\x52\x4e\x4f\x54\x82\x84\x86\x8b\x85\x87\x89\x81",
      Lsb,
      7,
    ),
    (
      "tobe;LSB;8",
      b"TOBEORNOTTOBEORTOBEORNOT",
      b"\x54\x9e\x08\x29\xf2\x44\x8a\x93\x27\x54\x04\x12\x34\xb8\xb0\xe0\xc1\x84\x01\x01",
      Lsb,
      8,
    ),
    (
      "tobe;MSB;7",
      b"TOBEORNOTTOBEORTOBEORNOT",
      b"\x54\x4f\x42\x45\x4f\x52\x4e\x4f\x54\x82\x84\x86\x8b\x85\x87\x89\x81",
      Msb,
      7,
    ),
    (
      "tobe;MSB;8",
      b"TOBEORNOTTOBEORTOBEORNOT",
      b"\x2a\x13\xc8\x44\x52\x79\x48\x9c\x4f\x2a\x40\xa0\x90\x68\x5c\x16\x0f\x09\x80\x80",
      Msb,
      8,
    ),
    (
      "gif;LSB;8",
      b"\x28\xff\xff\xff\x28\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff",
      b"\x00\x51\xfc\x1b\x28\x70\xa0\xc1\x83\x01\x01",
      Lsb,
      8,
    ),
    (
      "pdf;MSB;8",
      b"-----A---B",
      b"\x80\x0b\x60\x50\x22\x0c\x0c\x85\x01",
      Msb,
      8,
    ),
  ]
  for tc in cases {
    let (_, raw, compressed, order, lit_width) = tc
    let decoded = @lzw.decompress(compressed, order~, lit_width~)
    @test.assert_eq(decoded, raw)
  }
}

///|
test "Go 1.26.5 exact byte-for-byte writer parity across all lit_width 2..=8 and both orders" {
  // Golden compressed outputs captured directly from Go 1.26.5 compress/lzw.NewWriter.
  let kw = b"\x00\x01\x00\x01\x00\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00"
  let vectors : Array[(Int32, @lzw.Order, Bytes, Bytes, Bytes)] = [
    (2, Lsb, b"\x2c", b"\x5c\x01", b"\x44\x8c\xa0\xab\x05"),
    (2, Msb, b"\x94", b"\x8e\x80", b"\x80\xe8\x0a\xba\x50"),
    (3, Lsb, b"\x98", b"\x78\x09", b"\x08\xa1\x0c\xfe\x2e\x01"),
    (3, Msb, b"\x89", b"\x87\x90", b"\x80\x1a\xc0\xef\x72\x40"),
    (4, Lsb, b"\x30\x02", b"\xf0\x45", b"\x10\x04\x49\x81\xbd\x36\x02"),
    (4, Msb, b"\x84\x40", b"\x83\xe2", b"\x80\x03\x2a\x02\xd7\xb4\x40"),
    (5, Lsb, b"\x60\x08", b"\xe0\x17\x02", b"\x20\x10\x88\x24\x60\x9e\x66\x08"),
    (5, Msb, b"\x82\x10", b"\x81\xf8\x40", b"\x80\x00\x62\x90\x09\xa7\x9a\x10"),
    (
      6,
      Lsb,
      b"\xc0\x20",
      b"\xc0\x5f\x10",
      b"\x40\x40\x40\x48\x04\x18\x8f\xc6\x20",
    ),
    (
      6,
      Msb,
      b"\x81\x04",
      b"\x80\xfe\x08",
      b"\x80\x00\x0c\x28\x80\x23\x47\x8d\x04",
    ),
    (
      7,
      Lsb,
      b"\x80\x81",
      b"\x80\x7f\x81",
      b"\x80\x00\x01\x82\x84\x00\x86\x87\x86\x81",
    ),
    (
      7,
      Msb,
      b"\x80\x81",
      b"\x80\x7f\x81",
      b"\x80\x00\x01\x82\x84\x00\x86\x87\x86\x81",
    ),
    (
      8,
      Lsb,
      b"\x00\x03\x02",
      b"\x00\xff\x05\x04",
      b"\x00\x01\x04\x10\x48\x10\x80\xc1\x83\x06\x03\x02",
    ),
    (
      8,
      Msb,
      b"\x80\x40\x40",
      b"\x80\x3f\xe0\x20",
      b"\x80\x00\x00\x30\x28\x20\x02\x0d\x07\x83\x40\x40",
    ),
  ]
  for v in vectors {
    let (lw, order, exp_empty, exp_one, exp_kw) = v
    let one = Bytes::make(1, ((1 << lw) - 1).to_byte())
    @test.assert_eq(@lzw.compress(b"", order~, lit_width=lw), exp_empty)
    @test.assert_eq(@lzw.decompress(exp_empty, order~, lit_width=lw), b"")
    @test.assert_eq(@lzw.compress(one, order~, lit_width=lw), exp_one)
    @test.assert_eq(@lzw.decompress(exp_one, order~, lit_width=lw), one)
    @test.assert_eq(@lzw.compress(kw, order~, lit_width=lw), exp_kw)
    @test.assert_eq(@lzw.decompress(exp_kw, order~, lit_width=lw), kw)
  }
}

///|
test "starts with clear code (lit_width 7)" {
  inspect(
    @lzw.compress(b"", order=Lsb, lit_width=7) == b"\x80\x81",
    content="true",
  )
  inspect(
    @lzw.compress(b"Hi", order=Lsb, lit_width=7) == b"\x80Hi\x81",
    content="true",
  )
  inspect(
    @lzw.compress(b"", order=Msb, lit_width=7) == b"\x80\x81",
    content="true",
  )
  inspect(
    @lzw.compress(b"Hi", order=Msb, lit_width=7) == b"\x80Hi\x81",
    content="true",
  )
}

///|
test "KwKwK edge cases across both orders and lit_width 2..=8" {
  let samples : Array[Bytes] = [
    b"abababa",
    b"abababababababababa",
    Bytes::make(100, b'a'),
    Bytes::make(1000, b'\x01'),
  ]
  let orders : FixedArray[@lzw.Order] = [Lsb, Msb]
  for order in orders {
    for lw in 2..<=8 {
      let max_byte = (1 << lw) - 1
      for sample in samples {
        let mut ok = true
        for b in sample {
          if b.to_int() > max_byte {
            ok = false
            break
          }
        }
        if !ok {
          continue
        }
        let compressed = @lzw.compress(sample, order~, lit_width=lw)
        let decoded = @lzw.decompress(compressed, order~, lit_width=lw)
        @test.assert_eq(decoded, sample)
      }
    }
  }
}

///|
test "large inputs triggering multiple clear resets match Go 1.26.5 sizes and endpoints" {
  let zeros64k = Bytes::make(65536, b'\x00')
  let pattern64k = make_pattern(65536, 0xFF)
  let prng16k = make_xorshift32(16384, 0xFF)
  let prng16k_lw4 = make_xorshift32(16384, 0x0F)
  let cases : Array[(Bytes, @lzw.Order, Int32, Int32, Bytes, Bytes)] = [
    (
      zeros64k,
      Lsb,
      2,
      350,
      b"\x84\x8f\xa9\xcb\xed\x0f\xa3\x9c",
      b"\xad\xda\xb5\x6c\xdb\x1e\x2b\x00",
    ),
    (
      zeros64k,
      Msb,
      2,
      350,
      b"\x83\x78\x9a\xbc\xde\xf8\x46\x53",
      b"\xa6\xd5\x6b\xb6\x5b\x58\xe0\x50",
    ),
    (
      zeros64k,
      Lsb,
      8,
      423,
      b"\x00\x01\x08\x1c\x48\xb0\xa0\xc1",
      b"\x69\xe6\x99\x68\xa6\x39\x5c\x40",
    ),
    (
      zeros64k,
      Msb,
      8,
      423,
      b"\x80\x00\x20\x50\x38\x24\x16\x0d",
      b"\x59\x9a\x67\x9a\x26\x97\x0d\x01",
    ),
    (
      pattern64k,
      Lsb,
      8,
      18096,
      b"\x00\x01\x1c\x70\x50\x81\xc3\x08",
      b"\x21\x26\x27\xe0\xef\xe2\x23\x20",
    ),
    (
      pattern64k,
      Msb,
      8,
      18096,
      b"\x80\x00\x00\xe0\xe0\xa8\x70\x46",
      b"\x43\xb9\x3c\x05\x77\xc7\xc1\x01",
    ),
    (
      prng16k,
      Lsb,
      8,
      22311,
      b"\x00\x4b\x8d\x22\x86\x09\x51\x93",
      b"\xc6\x74\xd0\xcc\x2c\x0f\x04\x04",
    ),
    (
      prng16k,
      Msb,
      8,
      22311,
      b"\x80\x29\x54\x6c\x44\xc2\x20\x9a",
      b"\x31\x81\xd3\x34\xb3\x03\xd0\x10",
    ),
    (
      prng16k_lw4,
      Lsb,
      4,
      10040,
      b"\xb0\x0c\x82\x50\x6b\xe9\x84\x0a",
      b"\x36\x30\x06\x1c\x7c\x80\x08\x00",
    ),
    (
      prng16k_lw4,
      Msb,
      4,
      10040,
      b"\x81\x46\x44\x21\xad\x49\xc3\x50",
      b"\x0d\x81\x8d\x07\x00\x1e\x02\x20",
    ),
  ]
  for tc in cases {
    let (raw, order, lw, exp_len, exp_first8, exp_last8) = tc
    let compressed = @lzw.compress(raw, order~, lit_width=lw)
    @test.assert_eq(compressed.length(), exp_len)
    @test.assert_eq(compressed[:8].to_owned(), exp_first8)
    @test.assert_eq(compressed[exp_len - 8:].to_owned(), exp_last8)
    let restored = @lzw.decompress(compressed, order~, lit_width=lw)
    @test.assert_eq(restored, raw)
  }
}

///|
test "decoder handles table full at 4095 without clear code (Go TestNoLongerSavingPriorExpansions)" {
  // 43255 zero bits (3839 literal 0x00 codes advancing hi to 4095, width to 12),
  // followed by 0xfff (4095) and 0x101 (EOF) in LSB order.
  let buf = FixedArray::make(5410, b'\x00')
  buf[5406] = b'\x80'
  buf[5407] = b'\xff'
  buf[5408] = b'\x0f'
  buf[5409] = b'\x08'
  let decoded = @lzw.decompress(Bytes::from_array(buf), order=Lsb, lit_width=8)
  inspect(decoded.length(), content="3841")
  for b in decoded {
    @test.assert_eq(b, b'\x00')
  }
  // Also test seeing 4095 TWICE in a row after table is full (second time uses
  // saved entry 4095 while last == INVALID).
  // 43255 zero bits + 0xfff (12b) + 0xfff (12b) + 0x101 (12b)
  // Bit positions starting at byte 5406 bit 7:
  //   bit 0..6 of byte 5406: 0 (last 7 bits of 3839th code)
  //   bit 7 of byte 5406 + bits 0..7 of byte 5407 + bits 0..2 of byte 5408 = 0xfff
  //   bits 3..7 of byte 5408 + bits 0..6 of byte 5409 = 0xfff
  //   bit 7 of byte 5409 + bits 0..7 of byte 5410 + bits 0..2 of byte 5411 = 0x101
  let buf2 = FixedArray::make(5412, b'\x00')
  buf2[5406] = b'\x80'
  buf2[5407] = b'\xff'
  buf2[5408] = b'\xff'
  buf2[5409] = b'\xff'
  buf2[5410] = b'\x80'
  buf2[5411] = b'\x00'
  let decoded2 = @lzw.decompress(
    Bytes::from_array(buf2),
    order=Lsb,
    lit_width=8,
  )
  inspect(decoded2.length(), content="3843")
  for b in decoded2 {
    @test.assert_eq(b, b'\x00')
  }
}

///|
fn pack_lzw_codes(
  codes : Array[Int32],
  widths : Array[Int32],
  order : @lzw.Order,
) -> Bytes {
  let out : Array[Byte] = []
  let mut bits : UInt32 = 0U
  let mut n_bits : Int32 = 0
  for i in 0..<codes.length() {
    let c = codes[i].reinterpret_as_uint()
    let w = widths[i]
    match order {
      Lsb => {
        bits = bits | (c << n_bits)
        n_bits += w
        while n_bits >= 8 {
          out.push((bits & 0xFFU).to_byte())
          bits = bits >> 8
          n_bits -= 8
        }
      }
      Msb => {
        bits = bits | (c << (32 - w - n_bits))
        n_bits += w
        while n_bits >= 8 {
          out.push((bits >> 24).to_byte())
          bits = bits << 8
          n_bits -= 8
        }
      }
    }
  }
  if n_bits > 0 {
    match order {
      Lsb => out.push((bits & 0xFFU).to_byte())
      Msb => out.push((bits >> 24).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
test "decoder handles frozen dictionary at 4095 with nonzero expansion for both Lsb and Msb" {
  // 3838 literal 'A' (0x41) codes fill hi up to 4095 at width 12.
  // Next code 4095 triggers KwKwK -> "AA", saves entry 4095 = "AA", and freezes table (last = INVALID).
  // Subsequent code 4095 reads saved entry 4095 -> "AA" while frozen.
  // Next literal 'B' (0x42) does not overwrite entry 4095 while frozen.
  // Final code 4095 still reads saved entry 4095 -> "AA", followed by EOF (257).
  let codes : Array[Int32] = []
  let widths : Array[Int32] = []
  let mut hi = 257
  let mut width = 9
  let mut overflow = 1 << width
  for _ in 0..<3838 {
    codes.push(0x41)
    widths.push(width)
    hi += 1
    if hi == overflow && width < 12 {
      width += 1
      overflow = 1 << width
    }
  }
  @test.assert_eq(hi, 4095)
  @test.assert_eq(width, 12)
  codes.push(4095)
  widths.push(12)
  codes.push(4095)
  widths.push(12)
  codes.push(0x42)
  widths.push(12)
  codes.push(4095)
  widths.push(12)
  codes.push(257)
  widths.push(12)
  let expected_buf = FixedArray::make(3845, b'A')
  expected_buf[3842] = b'B'
  let expected = Bytes::from_array(expected_buf)
  let orders : FixedArray[@lzw.Order] = [Lsb, Msb]
  for order in orders {
    let stream = pack_lzw_codes(codes, widths, order)
    @test.assert_eq(stream.length(), 5413)
    let decoded = @lzw.decompress(stream, order~, lit_width=8)
    @test.assert_eq(decoded, expected)
  }
}

///|
test "consecutive clear codes and trailing bytes after EOF" {
  // lit_width = 7: each initial code is 8 bits (0x80 = clear, 0x81 = eof).
  let consecutive_clears = b"\x80\x80\x80AB\x80\x80CD\x81\xff\xfe\xfd"
  inspect(
    @lzw.decompress(consecutive_clears, order=Lsb, lit_width=7),
    content="b\"ABCD\"",
  )
  inspect(
    @lzw.decompress(consecutive_clears, order=Msb, lit_width=7),
    content="b\"ABCD\"",
  )
}

///|
test "non-zero BytesView offsets for both compress and decompress" {
  let payload = b"XXXXXTOBEORNOTTOBEORTOBEORNOTYYYYY"
  let slice = payload[5:29]
  let orders : FixedArray[@lzw.Order] = [Lsb, Msb]
  for order in orders {
    let compressed = @lzw.compress(slice, order~, lit_width=8)
    let padded = b"\xde\xad\xbe\xef" + compressed + b"\xca\xfe"
    let restored = @lzw.decompress(
      padded[4:4 + compressed.length()],
      order~,
      lit_width=8,
    )
    @test.assert_eq(restored, b"TOBEORNOTTOBEORTOBEORNOT")
  }
}

///|
test "max_output_bytes exact boundary, zero limit, and bomb rejection" {
  let zeros = Bytes::make(4096, b'\x00')
  let orders : FixedArray[@lzw.Order] = [Lsb, Msb]
  for order in orders {
    let empty_c = @lzw.compress(b"", order~, lit_width=8)
    @test.assert_eq(
      @lzw.decompress(empty_c, order~, lit_width=8, max_output_bytes=0),
      b"",
    )
    let one_c = @lzw.compress(b"A", order~, lit_width=8)
    let r_zero = try {
      ignore(@lzw.decompress(one_c, order~, lit_width=8, max_output_bytes=0))
      ""
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(r_zero, "lzw: decompressed output exceeds limit of 0 bytes")
    let c = @lzw.compress(zeros, order~, lit_width=8)
    // Exact limit succeeds
    let exact = @lzw.decompress(c, order~, lit_width=8, max_output_bytes=4096)
    @test.assert_eq(exact.length(), 4096)
    // 1 byte below limit fails cleanly
    let over = try {
      ignore(@lzw.decompress(c, order~, lit_width=8, max_output_bytes=4095))
      ""
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(
      over, "lzw: decompressed output exceeds limit of 4095 bytes",
    )
  }
}

///|
test "error cases and Show / Debug / Order::equal" {
  inspect(@lzw.Order::Lsb == Lsb, content="true")
  inspect(@lzw.Order::Lsb == Msb, content="false")
  inspect(@lzw.Order::Lsb.equal(Msb), content="false")
  debug_inspect(@lzw.Order::Lsb, content="Lsb")
  debug_inspect(@lzw.Order::Msb, content="Msb")

  // lit_width out of range for compress and decompress
  for bad_lw in [-1, 0, 1, 9, 12] {
    let rc = try {
      ignore(@lzw.compress(b"", order=Lsb, lit_width=bad_lw))
      ""
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(rc, "lzw: lit_width \{bad_lw} out of range [2, 8]")
    let rd = try {
      ignore(@lzw.decompress(b"\x00\x03\x02", order=Lsb, lit_width=bad_lw))
      ""
    } catch {
      err => err.to_string()
    }
    @test.assert_eq(rd, "lzw: lit_width \{bad_lw} out of range [2, 8]")
  }

  // Input byte >= (1 << lit_width)
  let r_byte = try {
    ignore(@lzw.compress(b"\x00\x03\x04", order=Lsb, lit_width=2))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_byte, content="lzw: input byte 4 out of range for lit_width 2")
  // Valid boundary byte for lit_width=2 is 3
  let ok_lw2 = @lzw.compress(b"\x00\x01\x02\x03", order=Lsb, lit_width=2)
  @test.assert_eq(
    @lzw.decompress(ok_lw2, order=Lsb, lit_width=2),
    b"\x00\x01\x02\x03",
  )

  // Negative max_output_bytes
  let r_neg = try {
    ignore(
      @lzw.decompress(
        b"\x00\x03\x02",
        order=Lsb,
        lit_width=8,
        max_output_bytes=-1,
      ),
    )
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_neg, content="lzw: max_output_bytes -1 must be non-negative")

  // Empty compressed input & truncated streams without EOF
  let r_empty = try {
    ignore(@lzw.decompress(b"", order=Lsb, lit_width=8))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_empty, content="lzw: unexpected EOF")
  let r_trunc_lsb = try {
    ignore(
      @lzw.decompress(
        b"\x54\x9e\x08\x29\xf2\x44\x8a\x93\x27\x54\x04",
        order=Lsb,
        lit_width=8,
      ),
    )
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_trunc_lsb, content="lzw: unexpected EOF")
  let r_trunc_msb = try {
    ignore(@lzw.decompress(b"\x80\x0b\x60\x50", order=Msb, lit_width=8))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_trunc_msb, content="lzw: unexpected EOF")

  // Out-of-bounds code (> hi): with lit_width=7, clear=0x80, eof=0x81, so 0x82
  // immediately after clear is invalid (> hi == 0x81).
  let r_bad_lsb = try {
    ignore(@lzw.decompress(b"\x80\x82\x81", order=Lsb, lit_width=7))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_bad_lsb, content="lzw: invalid code 130")
  let r_bad_msb = try {
    ignore(@lzw.decompress(b"\x80\x85\x81", order=Msb, lit_width=7))
    ""
  } catch {
    err => err.to_string()
  }
  inspect(r_bad_msb, content="lzw: invalid code 133")
}

///|
fn fnv64a(data : Bytes) -> UInt64 {
  let mut h : UInt64 = 0xcbf29ce484222325UL
  for b in data {
    h = h ^ b.to_int().to_uint64()
    h = h * 0x100000001b3UL
  }
  h
}

///|
test "Go 1.26.5 full 14-combo parity matrix (all lit_width 2..=8 x Lsb/Msb, large resets)" {
  // Exact lengths and FNV-1a 64-bit hashes from Go 1.26.5 compress/lzw.NewWriter
  // across 64 KiB zeros, 64 KiB patterned data, and 16 KiB PRNG data.
  let zeros64k = Bytes::make(65536, b'\x00')
  let matrix : Array[
    (Int32, @lzw.Order, Int32, UInt64, Int32, UInt64, Int32, UInt64),
  ] = [
    (
      2,
      Lsb,
      350,
      0x38d8985aed3b09edUL,
      3172,
      0x6fda420cc3e3e588UL,
      4762,
      0xade3d74c90c7d0d0UL,
    ),
    (
      2,
      Msb,
      350,
      0xd9d3155bd5bf28e5UL,
      3172,
      0x35161885a178723bUL,
      4762,
      0xc1cc0d7192699acdUL,
    ),
    (
      3,
      Lsb,
      353,
      0x176fe40968f4031dUL,
      4289,
      0x6ec6563a746baceeUL,
      7254,
      0x4abc21154ccba268UL,
    ),
    (
      3,
      Msb,
      353,
      0x2137597768596a07UL,
      4289,
      0x50a366a9075981daUL,
      7254,
      0x3d66cf7838430dc4UL,
    ),
    (
      4,
      Lsb,
      358,
      0x170dad551507db89UL,
      6108,
      0x09944a0bd3b83af3UL,
      10040,
      0x2cc315625b77753bUL,
    ),
    (
      4,
      Msb,
      358,
      0x67b1664db2280899UL,
      6108,
      0x4371162cab09f206UL,
      10040,
      0xc610899f188c14ceUL,
    ),
    (
      5,
      Lsb,
      366,
      0x6345b496af1d9607UL,
      6757,
      0xc2034ae08f43b884UL,
      12785,
      0x3e3aa3a099f6fa44UL,
    ),
    (
      5,
      Msb,
      366,
      0x0228612782b736baUL,
      6757,
      0x5ac26feceab2835aUL,
      12785,
      0x85565b98458a0ab4UL,
    ),
    (
      6,
      Lsb,
      378,
      0x0d1d5bcf67c24e60UL,
      8118,
      0x91604f2dedb5b02aUL,
      16692,
      0x5dd8c4cb9dca81bcUL,
    ),
    (
      6,
      Msb,
      378,
      0xb4d137c9603d0ebaUL,
      8118,
      0x7d78ed702bb7a098UL,
      16692,
      0x0c248b485e348bf6UL,
    ),
    (
      7,
      Lsb,
      394,
      0xdaf8a78d6121c4a9UL,
      11070,
      0xae83b5860666afd0UL,
      20599,
      0x00965db13bc3bbf1UL,
    ),
    (
      7,
      Msb,
      394,
      0x5393e65174299201UL,
      11070,
      0x5c0cec34693bb03aUL,
      20599,
      0xb749698864fc1517UL,
    ),
    (
      8,
      Lsb,
      423,
      0xad3948500daa6059UL,
      18096,
      0x7537609aaf6696feUL,
      22311,
      0x58bc9e49dc09f248UL,
    ),
    (
      8,
      Msb,
      423,
      0xd7d76e9df1e0ec29UL,
      18096,
      0xc74f9c6085c73f63UL,
      22311,
      0xa2d1d4e51d0e9097UL,
    ),
  ]
  for row in matrix {
    let (lw, order, z_len, z_hash, p_len, p_hash, r_len, r_hash) = row
    let mask = (1 << lw) - 1
    let pat = make_pattern(65536, mask)
    let prng = make_xorshift32(16384, mask)
    let cz = @lzw.compress(zeros64k, order~, lit_width=lw)
    @test.assert_eq(cz.length(), z_len)
    @test.assert_eq(fnv64a(cz), z_hash)
    @test.assert_eq(@lzw.decompress(cz, order~, lit_width=lw), zeros64k)
    let cp = @lzw.compress(pat, order~, lit_width=lw)
    @test.assert_eq(cp.length(), p_len)
    @test.assert_eq(fnv64a(cp), p_hash)
    @test.assert_eq(@lzw.decompress(cp, order~, lit_width=lw), pat)
    let cr = @lzw.compress(prng, order~, lit_width=lw)
    @test.assert_eq(cr.length(), r_len)
    @test.assert_eq(fnv64a(cr), r_hash)
    @test.assert_eq(@lzw.decompress(cr, order~, lit_width=lw), prng)
  }
}

///|
test "width-transition and table-reset final-code boundary lengths match Go 1.26.5" {
  // Exercise lengths that terminate right around code-width transitions and
  // table reset (notably n=3948 hits hi==4095 right on the final emitted code,
  // forcing a clear code right before EOF).
  let prng = make_xorshift32(5500, 0xFF)
  let cases : Array[(Int32, Int32, UInt64, Int32, UInt64)] = [
    (254, 288, 0xba567526aebb3c98UL, 288, 0xdb08afa492fae316UL),
    (255, 290, 0x1399db9ca48b79d5UL, 290, 0x5628e99a265a6691UL),
    (256, 291, 0x5eb2f62d973103ceUL, 291, 0xd9327fed85dad251UL),
    (257, 292, 0x1ceb1b7abe434401UL, 292, 0x4f06579a19ed5a15UL),
    (510, 606, 0x3c6e15c24db5602eUL, 606, 0x28f623c426bf400aUL),
    (511, 607, 0x0476d92af6e92575UL, 607, 0xb84cc54e0c89d75fUL),
    (512, 608, 0x089ca301dbc043c6UL, 608, 0xd621419f6128d207UL),
    (513, 610, 0xb90b74e9e1c1b167UL, 610, 0x736c610b96e9bff3UL),
    (1023, 1269, 0x6de282ca4adff226UL, 1269, 0x146f6815b571f1c5UL),
    (1024, 1271, 0x502ba5d6e8eb50e7UL, 1271, 0x0a700f4d544bb77dUL),
    (2047, 2669, 0xa9a2573a8be3b2b7UL, 2669, 0xf354fbc671090545UL),
    (2048, 2671, 0xfb1ed5d8a1db368eUL, 2671, 0x096fdc1c0ab7d9c5UL),
    (3838, 5248, 0x9d389fca9a9514acUL, 5248, 0x1c5a0f1a0a4631bdUL),
    (3839, 5249, 0x2387244607daf29aUL, 5249, 0x1ef6fd3fd620261dUL),
    (3840, 5251, 0xf0f6c3d8fc4edd4cUL, 5251, 0xcc2fec5f48d3c6c2UL),
    (3947, 5407, 0x89dd6e159948f6cfUL, 5407, 0x6083ea4e3ba002daUL),
    (3948, 5410, 0xee38a5bf3bf866a5UL, 5410, 0x1fb7109f33764c5dUL),
    (3949, 5411, 0x8f95d9f1a8261413UL, 5411, 0x3bab0083cf62b6fcUL),
    (4094, 5574, 0x6d3d76e38e304204UL, 5574, 0xa1997e452d59daecUL),
    (4095, 5575, 0xc213acab253d53fcUL, 5575, 0xd409f08b6df54259UL),
    (4096, 5576, 0x9eb09ad2e25e01f4UL, 5576, 0xc465d2ec219ce780UL),
    (4500, 6067, 0x5664235fc49d0fa1UL, 6067, 0x74910fb5c2aa7ec0UL),
    (5000, 6712, 0xf68f2069d488db4eUL, 6712, 0xe46263907c0a1466UL),
    (5500, 7390, 0x9a0b99761db97e57UL, 7390, 0x15fda6c9bd4a2b5aUL),
  ]
  for tc in cases {
    let (n, lsb_len, lsb_hash, msb_len, msb_hash) = tc
    let view = prng[:n]
    let cl = @lzw.compress(view, order=Lsb, lit_width=8)
    @test.assert_eq(cl.length(), lsb_len)
    @test.assert_eq(fnv64a(cl), lsb_hash)
    @test.assert_eq(
      @lzw.decompress(cl, order=Lsb, lit_width=8),
      view.to_owned(),
    )
    let cm = @lzw.compress(view, order=Msb, lit_width=8)
    @test.assert_eq(cm.length(), msb_len)
    @test.assert_eq(fnv64a(cm), msb_hash)
    @test.assert_eq(
      @lzw.decompress(cm, order=Msb, lit_width=8),
      view.to_owned(),
    )
  }
}
