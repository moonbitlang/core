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
test "encode RFC 4648 section 10 standard vectors" {
  inspect(@base32.encode(b""), content="")
  inspect(@base32.encode(b"f"), content="MY======")
  inspect(@base32.encode(b"fo"), content="MZXQ====")
  inspect(@base32.encode(b"foo"), content="MZXW6===")
  inspect(@base32.encode(b"foob"), content="MZXW6YQ=")
  inspect(@base32.encode(b"fooba"), content="MZXW6YTB")
  inspect(@base32.encode(b"foobar"), content="MZXW6YTBOI======")
}

///|
test "encode RFC 4648 section 10 standard unpadded" {
  inspect(@base32.encode(b"", padding=false), content="")
  inspect(@base32.encode(b"f", padding=false), content="MY")
  inspect(@base32.encode(b"fo", padding=false), content="MZXQ")
  inspect(@base32.encode(b"foo", padding=false), content="MZXW6")
  inspect(@base32.encode(b"foob", padding=false), content="MZXW6YQ")
  inspect(@base32.encode(b"fooba", padding=false), content="MZXW6YTB")
  inspect(@base32.encode(b"foobar", padding=false), content="MZXW6YTBOI")
}

///|
test "encode RFC 4648 section 10 extended hex vectors" {
  inspect(@base32.encode(b"", hex=true), content="")
  inspect(@base32.encode(b"f", hex=true), content="CO======")
  inspect(@base32.encode(b"fo", hex=true), content="CPNG====")
  inspect(@base32.encode(b"foo", hex=true), content="CPNMU===")
  inspect(@base32.encode(b"foob", hex=true), content="CPNMUOG=")
  inspect(@base32.encode(b"fooba", hex=true), content="CPNMUOJ1")
  inspect(@base32.encode(b"foobar", hex=true), content="CPNMUOJ1E8======")
  inspect(@base32.encode(b"f", padding=false, hex=true), content="CO")
  inspect(@base32.encode(b"fo", padding=false, hex=true), content="CPNG")
  inspect(@base32.encode(b"foo", padding=false, hex=true), content="CPNMU")
  inspect(@base32.encode(b"foob", padding=false, hex=true), content="CPNMUOG")
  inspect(@base32.encode(b"fooba", padding=false, hex=true), content="CPNMUOJ1")
  inspect(
    @base32.encode(b"foobar", padding=false, hex=true),
    content="CPNMUOJ1E8",
  )
}

///|
test "encode exercises all 32 quintet symbols" {
  // 20 bytes whose 32 5-bit quintets are 0, 1, 2, ..., 31 in order.
  let all_quintets : Bytes = b"\x00\x44\x32\x14\xc7\x42\x54\xb6\x35\xcf\x84\x65\x3a\x56\xd7\xc6\x75\xbe\x77\xdf"
  inspect(
    @base32.encode(all_quintets),
    content="ABCDEFGHIJKLMNOPQRSTUVWXYZ234567",
  )
  inspect(
    @base32.encode(all_quintets, hex=true),
    content="0123456789ABCDEFGHIJKLMNOPQRSTUV",
  )
}

///|
test "encode non-zero BytesView offsets" {
  let backing : Bytes = b"XXX0123456789abcdefghijklmnopqrstuvwxyzYYY"
  for offset in 1..<=7 {
    let slice = backing[offset:backing.length() - 3]
    let owned = slice.to_owned()
    assert_eq(@base32.encode(slice), @base32.encode(owned))
    assert_eq(
      @base32.encode(slice, padding=false),
      @base32.encode(owned, padding=false),
    )
    assert_eq(@base32.encode(slice, hex=true), @base32.encode(owned, hex=true))
  }
}
