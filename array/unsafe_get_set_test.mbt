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
test "unsafe_get and unsafe_set with #trust_unsafe" {
  let arr = [1, 2, 3]
  // Safety: indices 0..=2 are within length 3.
  #trust_unsafe
  {
    inspect(arr.unsafe_get(1), content="2")
    arr.unsafe_set(1, 20)
    inspect(arr.unsafe_get(1), content="20")
  }

  let av = arr[:]
  #trust_unsafe
  inspect(av.unsafe_get(1), content="20")

  let mv = arr.mut_view()
  #trust_unsafe
  {
    inspect(mv.unsafe_get(2), content="3")
    mv.unsafe_set(2, 30)
    inspect(mv.unsafe_get(2), content="30")
  }

  let fixed : FixedArray[Int32] = [4, 5, 6]
  #trust_unsafe
  {
    inspect(fixed.unsafe_get(0), content="4")
    fixed.unsafe_set(0, 40)
    inspect(fixed.unsafe_get(0), content="40")
  }

  let ro : ReadOnlyArray[Int32] = [7, 8, 9]
  #trust_unsafe
  inspect(ro.unsafe_get(2), content="9")

  let bs = b"abc"
  let bv = bs[:]
  #trust_unsafe
  {
    inspect(bs.unsafe_get(1), content="98")
    inspect(bv.unsafe_get(2), content="99")
  }

  let s = "xyz"
  let sv = s[:]
  #trust_unsafe
  {
    inspect(s.unsafe_get(0), content="120")
    inspect(sv.unsafe_get(1), content="121")
  }
}
