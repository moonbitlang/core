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
#warnings("+unsafe_operation")
test "unsafe_blit and unsafe_range_equal with #trust_unsafe" {
  // Safety: all blit and range_equal offsets and lengths stay within container bounds.
  let fsrc : FixedArray[Int32] = [1, 2, 3, 4]
  let fdst : FixedArray[Int32] = [0, 0, 0, 0]
  #trust_unsafe
  FixedArray::unsafe_blit(fdst, 1, fsrc, 2, 2)
  debug_inspect(fdst, content="<FixedArray: [0, 3, 4, 0]>")
  let asrc = [10, 20, 30, 40]
  let adst = [0, 0, 0, 0]
  #trust_unsafe
  {
    Array::unsafe_blit(adst, 1, asrc, 1, 2)
    debug_inspect(adst, content="[0, 20, 30, 0]")
    Array::unsafe_blit_fixed(adst, 0, fsrc, 0, 2)
    debug_inspect(adst, content="[1, 2, 30, 0]")
  }
  let usrc : UninitializedArray[Int32] = UninitializedArray::make(3)
  let udst : UninitializedArray[Int32] = UninitializedArray::make(3)
  for i in 0..<3 {
    usrc[i] = i + 1
    udst[i] = 0
  }
  // Safety: all 3 slots of `udst` were initialized above.
  #trust_unsafe
  {
    UninitializedArray::unsafe_blit(udst, 1, usrc, 0, 2)
    inspect(udst[0], content="0")
    inspect(udst[1], content="1")
    inspect(udst[2], content="2")
  }
  let b1 = b"abcdef"
  let b2 = b"xxcdyy"
  #trust_unsafe
  inspect(
    b1.unsafe_range_equal(start=2, b2, other_start=2, len=2),
    content="true",
  )
  let s1 = "abcdef"
  let s2 = "xxcdyy"
  #trust_unsafe
  inspect(
    s1.unsafe_range_equal(start=2, s2, other_start=2, len=2),
    content="true",
  )
  let sv1 = s1[:]
  let sv2 = s2[:]
  #trust_unsafe
  inspect(
    sv1.unsafe_range_equal(start=2, sv2, other_start=2, len=2),
    content="true",
  )
}
