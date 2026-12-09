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
test "unsafe_view, unsafe_mut_view, and unsafe_substring with #trust_unsafe" {
  let arr = [1, 2, 3, 4]
  // Safety: all start/end bounds are within container lengths and on UTF-16 char boundaries.
  #trust_unsafe
  {
    let av = arr.unsafe_view(start=1, end=4)
    inspect(av.length(), content="3")
    inspect(av.unsafe_view(start=1, end=3).length(), content="2")
    let mv = arr.unsafe_mut_view(start=1, end=4)
    inspect(mv.unsafe_view(start=0, end=2).length(), content="2")
    inspect(mv.unsafe_mut_view(start=1, end=3).length(), content="2")
  }
  let fixed : FixedArray[Int32] = [10, 20, 30, 40]
  #trust_unsafe
  {
    inspect(fixed.unsafe_view(start=1, end=3).length(), content="2")
    inspect(fixed.unsafe_mut_view(start=0, end=2).length(), content="2")
  }
  let ro : ReadOnlyArray[Int32] = [5, 6, 7]
  #trust_unsafe
  inspect(ro.unsafe_view(start=1, end=3).length(), content="2")
  let uninit : UninitializedArray[Int32] = UninitializedArray::make(3)
  for i in 0..<3 {
    uninit[i] = i + 1
  }
  #trust_unsafe
  inspect(uninit.unsafe_view(start=0, end=2).length(), content="2")
  let bs = b"abcd"
  #trust_unsafe
  {
    let bv = bs.unsafe_view(start=1, end=4)
    inspect(bv.length(), content="3")
    inspect(bv.unsafe_view(start=1, end=2).length(), content="1")
  }
  let s = "hello"
  #trust_unsafe
  {
    let sv = s.unsafe_view(start=1, end=5)
    inspect(sv, content="ello")
    inspect(sv.unsafe_view(start=1, end=3), content="ll")
    inspect(s.unsafe_substring(start=1, end=4), content="ell")
  }
}
