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
const UINT64_MAX : UInt64 = 0xFFFF_FFFF_FFFF_FFFFUL

///|
const INT64_MAX : Int64 = 0x7FFF_FFFF_FFFF_FFFFL

///|
const INT64_MIN : Int64 = -9223372036854775808L

///|
test "uvarint known byte encodings at all 7-bit boundaries" {
  debug_inspect(
    @varint.encode_uvarint(0UL),
    content=(
      #|<Bytes: [0x00]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL),
    content=(
      #|<Bytes: [0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(127UL),
    content=(
      #|<Bytes: [0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(128UL),
    content=(
      #|<Bytes: [0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(300UL),
    content=(
      #|<Bytes: [0xac, 0x02]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 14) - 1UL),
    content=(
      #|<Bytes: [0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 14),
    content=(
      #|<Bytes: [0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 21) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 21),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 28) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 28),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 35) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 35),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 42) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 42),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 49) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 49),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 56) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 56),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint((1UL << 63) - 1UL),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(1UL << 63),
    content=(
      #|<Bytes: [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(UINT64_MAX - 40UL),
    content=(
      #|<Bytes: [0xd7, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_uvarint(UINT64_MAX),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]>
    ),
  )
}

///|
test "varint zigzag known encodings and edge cases" {
  debug_inspect(
    @varint.encode_varint(0L),
    content=(
      #|<Bytes: [0x00]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(-1L),
    content=(
      #|<Bytes: [0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(1L),
    content=(
      #|<Bytes: [0x02]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(-2L),
    content=(
      #|<Bytes: [0x03]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(2L),
    content=(
      #|<Bytes: [0x04]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(63L),
    content=(
      #|<Bytes: [0x7e]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(-64L),
    content=(
      #|<Bytes: [0x7f]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(64L),
    content=(
      #|<Bytes: [0x80, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(-65L),
    content=(
      #|<Bytes: [0x81, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(INT64_MAX),
    content=(
      #|<Bytes: [0xfe, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(INT64_MIN + 1L),
    content=(
      #|<Bytes: [0xfd, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]>
    ),
  )
  debug_inspect(
    @varint.encode_varint(INT64_MIN),
    content=(
      #|<Bytes: [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]>
    ),
  )
}

///|
test "roundtrip Go encoding/binary test vectors" {
  let signed_vectors : ReadOnlyArray[Int64] = [
    INT64_MIN,
    INT64_MIN + 1L,
    -257L,
    -256L,
    -255L,
    -129L,
    -128L,
    -127L,
    -65L,
    -64L,
    -63L,
    -20L,
    -10L,
    -2L,
    -1L,
    0L,
    1L,
    2L,
    10L,
    20L,
    63L,
    64L,
    65L,
    127L,
    128L,
    129L,
    255L,
    256L,
    257L,
    INT64_MAX,
  ]
  for x in signed_vectors {
    let enc = @varint.encode_varint(x)
    let (dec, rest) = @varint.decode_varint(enc)
    assert_eq(dec, x)
    assert_eq(rest.length(), 0)

    let ux = x.reinterpret_as_uint64()
    let uenc = @varint.encode_uvarint(ux)
    let (udec, urest) = @varint.decode_uvarint(uenc)
    assert_eq(udec, ux)
    assert_eq(urest.length(), 0)
  }
  // Go's sliding 0x7 << k sweep across all 64 bit positions
  let mut s : Int64 = 0x7L
  while s != 0L {
    for v in [s, -s] {
      let enc = @varint.encode_varint(v)
      let (dec, rest) = @varint.decode_varint(enc)
      assert_eq(dec, v)
      assert_eq(rest.length(), 0)
    }
    s = s << 1
  }
  let mut u : UInt64 = 0x7UL
  while u != 0UL {
    let enc = @varint.encode_uvarint(u)
    let (dec, rest) = @varint.decode_uvarint(enc)
    assert_eq(dec, u)
    assert_eq(rest.length(), 0)
    u = u << 1
  }
}

///|
test "non-canonical overlong encodings match Go" {
  // 2-byte zero
  let (v1, r1) = @varint.decode_uvarint(b"\x80\x00\xaa")
  debug_inspect(
    (v1, r1),
    content=(
      #|(0, <BytesView: [0xaa]>)
    ),
  )
  // 4-byte zero (Go TestNonCanonicalZero)
  let (v2, r2) = @varint.decode_uvarint(b"\x80\x80\x80\x00")
  debug_inspect((v2, r2.length()), content="(0, 0)")
  // 10-byte overlong zero
  let (v3, r3) = @varint.decode_uvarint(
    b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x00tail",
  )
  debug_inspect(
    (v3, r3),
    content=(
      #|(0, <BytesView: [0x74, 0x61, 0x69, 0x6c]>)
    ),
  )
  // 10-byte overlong -1L (unsigned 1UL)
  let (s1, sr1) = @varint.decode_varint(
    b"\x81\x80\x80\x80\x80\x80\x80\x80\x80\x00",
  )
  debug_inspect((s1, sr1.length()), content="(-1, 0)")
  // 10-byte exact 1UL << 63 (smallest valid 10-byte canonical value)
  let (v4, r4) = @varint.decode_uvarint(
    b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x01",
  )
  debug_inspect((v4, r4.length()), content="(9223372036854775808, 0)")
  let (s4, sr4) = @varint.decode_varint(
    b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x01",
  )
  debug_inspect((s4, sr4.length()), content="(4611686018427387904, 0)")
}

///|
test "truncated inputs raise VarintError" {
  // Exhaustively cover every continuation-only length 0..=9 (both 0x80 and 0xFF)
  for n in 0..<=9 {
    for fill in ([b'\x80', b'\xff'] : ReadOnlyArray[Byte]) {
      let input = Bytes::make(n, fill)
      let u_err = try {
        let _ = @varint.decode_uvarint(input)
        "ok"
      } catch {
        e => e.to_string()
      }
      assert_eq(u_err, "varint: input truncated")

      let s_err = try {
        let _ = @varint.decode_varint(input)
        "ok"
      } catch {
        e => e.to_string()
      }
      assert_eq(s_err, "varint: input truncated")
    }
  }
}

///|
test "overflow inputs raise VarintError" {
  // 1000-byte overflow (Go issue #41185)
  let huge_bytes = Bytes::makei(1000, fn(i) {
    if i == 999 {
      b'\x00'
    } else {
      b'\xff'
    }
  })

  let overflow_cases : ReadOnlyArray[Bytes] = [
    // 10th byte == 0x02 (continuation bit clear, still overflows 64 bits)
    b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x02",
    // 10th byte == 0x7F
     b"\xd7\xff\xff\xff\xff\xff\xff\xff\xff\x7f",
    // 10th byte has continuation bit set (length 10 and 11)
     b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80", b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff",
    b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80",
    // 11 bytes with 0x00 or 0x01 terminator
     b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x00", b"\xd7\xff\xff\xff\xff\xff\xff\xff\xff\xff\x01",
    // 11+ bytes from Go TestOverflow
     b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x01\x00\x00", b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff",
    huge_bytes,
  ]
  for input in overflow_cases {
    let u_err = try {
      let _ = @varint.decode_uvarint(input)
      "ok"
    } catch {
      e => e.to_string()
    }
    assert_eq(u_err, "varint: value overflows 64-bit integer")

    let s_err = try {
      let _ = @varint.decode_varint(input)
      "ok"
    } catch {
      e => e.to_string()
    }
    assert_eq(s_err, "varint: value overflows 64-bit integer")
  }
}

///|
test "non-zero BytesView offsets and bounded subviews" {
  let buf = b"\xde\xad" +
    @varint.encode_uvarint(300UL) +
    @varint.encode_varint(-123456789L) +
    b"\xbe\xef"
  // Start after 2-byte prefix and end before 2-byte suffix
  let slice = buf[2:buf.length() - 2]
  let (u, rest) = @varint.decode_uvarint(slice)
  let (s, rest) = @varint.decode_varint(rest)
  debug_inspect((u, s, rest.length()), content="(300, -123456789, 0)")

  // Bounded subview cutting off the last byte of a 2-byte varint must raise Truncated
  // even though the underlying Bytes has a terminating byte right past `end`!
  let truncated_view = buf[2:3]
  let err = try {
    let _ = @varint.decode_uvarint(truncated_view)
    "ok"
  } catch {
    e => e.to_string()
  }
  inspect(err, content="varint: input truncated")

  // Bounded 9-byte subview of a 10-byte max varint must raise Truncated
  let full10 = b"\xaa" + @varint.encode_uvarint(UINT64_MAX) + b"\xbb"
  let (max_val, max_rest) = @varint.decode_uvarint(full10[1:11])
  debug_inspect((max_val == UINT64_MAX, max_rest.length()), content="(true, 0)")
  let cut9 = try {
    let _ = @varint.decode_uvarint(full10[1:10])
    "ok"
  } catch {
    e => e.to_string()
  }
  inspect(cut9, content="varint: input truncated")
}

///|
test "sequential mixed stream decode" {
  let values : ReadOnlyArray[Int64] = [
    0L,
    -1L,
    1L,
    -64L,
    64L,
    -16384L,
    16384L,
    INT64_MIN,
    INT64_MAX,
  ]
  let buf = @buffer.Buffer(capacity=128)
  for v in values {
    buf.write_bytesview(@varint.encode_uvarint(v.reinterpret_as_uint64()))
    buf.write_bytesview(@varint.encode_varint(v))
  }
  let raw = buf.to_bytes()
  let mut view = raw[:]
  for v in values {
    let (u, next) = @varint.decode_uvarint(view)
    assert_eq(u, v.reinterpret_as_uint64())
    let (s, next2) = @varint.decode_varint(next)
    assert_eq(s, v)
    view = next2
  }
  assert_eq(view.length(), 0)
}

///|
test "VarintError Show and Debug formatting" {
  let trunc_err : Result[(UInt64, BytesView), @varint.VarintError] = Ok(
    @varint.decode_uvarint(b""),
  ) catch {
    e => Err(e)
  }
  match trunc_err {
    Err(e) => {
      inspect(e.to_string(), content="varint: input truncated")
      debug_inspect(e, content="Truncated")
    }
    Ok(_) => fail("expected Truncated")
  }
  let over_err : Result[(UInt64, BytesView), @varint.VarintError] = Ok(
    @varint.decode_uvarint(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x02"),
  ) catch {
    e => Err(e)
  }
  match over_err {
    Err(e) => {
      inspect(e.to_string(), content="varint: value overflows 64-bit integer")
      debug_inspect(e, content="Overflow")
    }
    Ok(_) => fail("expected Overflow")
  }
}
