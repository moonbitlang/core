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

// Regression test for moonbitlang/core#4052 — the js `to_octets` ran its
// zero shortcut before validating the requested length, silently
// returning b"" for `0N.to_octets(length=0)` while the documented
// contract (and every other target) panics on a non-positive length.

///|
#panic
test "to_octets of zero rejects non-positive length" {
  // documented contract: non-positive length panics on every target
  // (the js implementation used to return b"" here)
  let _ = @bigint.BigInt(0).to_octets(length=0)
}

///|
test "to_octets of zero still pads positive lengths" {
  inspect(@bigint.BigInt(0).to_octets(), content="b\"\\x00\"")
  inspect(@bigint.BigInt(0).to_octets(length=3), content="b\"\\x00\\x00\\x00\"")
}

///|
test "from_octets on unaligned views and slices (#4583)" {
  // Exact reproduction from #4583: 32 bytes starting at offset 1.
  let bytes = Bytes::make(33, b'\x01')
  let n = @bigint.BigInt::from_octets(bytes[1:])
  assert_eq(n.to_octets(length=32), bytes[1:].to_owned())

  // Sweep every offset 0..<8 and slice length covering head + multiple 8-byte limbs.
  let buf = Bytes::makei(48, i => ((i * 37 + 11) & 0xff).to_byte())
  for offset in 0..<8 {
    for sublen in ([0, 1, 7, 8, 9, 15, 16, 17, 24, 25, 32, 33] : Array[_]) {
      let view = buf[offset:offset + sublen]
      let pos = @bigint.BigInt::from_octets(view)
      let expected = if sublen == 0 { b"\x00" } else { view.to_owned() }
      assert_eq(
        pos.to_octets(length=if sublen == 0 { 1 } else { sublen }),
        expected,
      )
      assert_eq(@bigint.BigInt::from_octets(view, signum=-1), -pos)
      assert_eq(@bigint.BigInt::from_octets(view, signum=0), BigInt(0))
    }
  }

  // Static literals sliced at odd/unaligned offsets.
  let lit1 = b"\x01\x02\x03\x04\x05\x06\x07\x08\x09"
  let lit2 = b"\x11\x22\x33\x44\x55\x66\x77\x88\x99\xaa\xbb\xcc\xdd\xee\xff\x00\x12"
  assert_eq(
    @bigint.BigInt::from_octets(lit1[1:]).to_octets(length=8),
    lit1[1:].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[1:9]).to_octets(length=8),
    lit2[1:9].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[3:]).to_octets(length=14),
    lit2[3:].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[7:]).to_octets(length=10),
    lit2[7:].to_owned(),
  )

  // Static literals and slices where (start_offset + byte_len) & 7 == 0:
  // in C, static Bytes literals are only 4-byte aligned, so .data can sit
  // at 4 mod 8 even when (start_offset + byte_len) is a multiple of 8.
  let lit8 = b"\x11\x22\x10\xF4\x7D\xE9\x81\x15"
  let lit16 = b"\x11\x22\x33\x44\x55\x66\x77\x88\x99\xaa\xbb\xcc\xdd\xee\xff\x00"
  assert_eq(@bigint.BigInt::from_octets(lit8), BigInt(1234567890123456789))
  assert_eq(@bigint.BigInt::from_octets(lit8).to_octets(length=8), lit8)
  assert_eq(@bigint.BigInt::from_octets(lit16).to_octets(length=16), lit16)
  assert_eq(
    @bigint.BigInt::from_octets(lit1[:8]).to_octets(length=8),
    lit1[:8].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[:8]).to_octets(length=8),
    lit2[:8].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[:16]).to_octets(length=16),
    lit2[:16].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[3:16]).to_octets(length=13),
    lit2[3:16].to_owned(),
  )
  assert_eq(
    @bigint.BigInt::from_octets(lit2[8:16]).to_octets(length=8),
    lit2[8:16].to_owned(),
  )
}
