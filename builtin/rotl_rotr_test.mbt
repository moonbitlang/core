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
test "Int::rotl and Int::rotr" {
  let x : Int32 = 0x1234_5678
  inspect(x.rotl(0), content="305419896")
  inspect(x.rotr(0), content="305419896")
  inspect(x.rotl(4), content="591751041")
  inspect(x.rotr(4), content="-2128394905")
  inspect(x.rotl(32), content="305419896")
  inspect(x.rotr(32), content="305419896")
  inspect((-2147483648).rotl(1), content="1")
  inspect((1).rotr(1), content="-2147483648")
  for n in [0, 1, 7, 16, 31, 32, 33, -1, -7, -32, -2147483648] {
    assert_eq(x.rotl(n).rotr(n), x)
    assert_eq(x.rotr(n).rotl(n), x)
    assert_eq(x.rotl(n), x.rotr(-n))
    let neg : Int32 = -0x1234_5679
    assert_eq(neg.rotl(n).rotr(n), neg)
    assert_eq(neg.rotl(n), neg.rotr(-n))
  }
}

///|
test "UInt::rotl and UInt::rotr" {
  let x : UInt32 = 0x1234_5678U
  inspect(x.rotl(0), content="305419896")
  inspect(x.rotr(0), content="305419896")
  inspect(x.rotl(4), content="591751041")
  inspect(x.rotr(4), content="2166572391")
  inspect(x.rotl(32), content="305419896")
  inspect(x.rotr(32), content="305419896")
  inspect(0x8000_0000U.rotl(1), content="1")
  inspect(1U.rotr(1), content="2147483648")
  for n in [0, 1, 7, 16, 31, 32, 33, -1, -7, -32, -2147483648] {
    assert_eq(x.rotl(n).rotr(n), x)
    assert_eq(x.rotr(n).rotl(n), x)
    assert_eq(x.rotl(n), x.rotr(-n))
  }
}

///|
test "Int64::rotl and Int64::rotr" {
  let x : Int64 = 0x0123_4567_89ab_cdefL
  inspect(x.rotl(0), content="81985529216486895")
  inspect(x.rotr(0), content="81985529216486895")
  inspect(x.rotl(4), content="1311768467463790320")
  inspect(x.rotr(4), content="-1147797409030816546")
  inspect(x.rotl(64), content="81985529216486895")
  inspect(x.rotr(64), content="81985529216486895")
  inspect((-9223372036854775808L).rotl(1), content="1")
  inspect(1L.rotr(1), content="-9223372036854775808")
  for n in [0, 1, 17, 32, 63, 64, 65, -1, -17, -64, -2147483648] {
    assert_eq(x.rotl(n).rotr(n), x)
    assert_eq(x.rotr(n).rotl(n), x)
    assert_eq(x.rotl(n), x.rotr(-n))
    let neg : Int64 = -0x0123_4567_89ab_cdefL
    assert_eq(neg.rotl(n).rotr(n), neg)
    assert_eq(neg.rotl(n), neg.rotr(-n))
  }
}

///|
test "UInt64::rotl and UInt64::rotr" {
  let x : UInt64 = 0x0123_4567_89ab_cdefUL
  inspect(x.rotl(0), content="81985529216486895")
  inspect(x.rotr(0), content="81985529216486895")
  inspect(x.rotl(4), content="1311768467463790320")
  inspect(x.rotr(4), content="17298946664678735070")
  inspect(x.rotl(64), content="81985529216486895")
  inspect(x.rotr(64), content="81985529216486895")
  inspect(0x8000_0000_0000_0000UL.rotl(1), content="1")
  inspect(1UL.rotr(1), content="9223372036854775808")
  for n in [0, 1, 17, 32, 63, 64, 65, -1, -17, -64, -2147483648] {
    assert_eq(x.rotl(n).rotr(n), x)
    assert_eq(x.rotr(n).rotl(n), x)
    assert_eq(x.rotl(n), x.rotr(-n))
  }
}
