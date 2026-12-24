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
test "uninit, reinterpret, and to_unchecked_string with #trust_unsafe" {
  // Safety: every slot is initialized before reading.
  let arr : Array[Int32] = {
    #trust_unsafe
    Array::unsafe_make_uninit(3)
  }
  for i in 0..<3 {
    arr[i] = i + 1
  }
  debug_inspect(arr, content="[1, 2, 3]")
  // Safety: `buf` is never mutated after reinterpreting as `Bytes`,
  // and its bytes encode valid UTF-16LE ("AB").
  let buf : FixedArray[Byte] = [b'A', b'\x00', b'B', b'\x00']
  let bs = {
    #trust_unsafe
    buf.unsafe_reinterpret_as_bytes()
  }
  #trust_unsafe
  inspect(bs.to_unchecked_string(), content="AB")
  // Safety: all 3 slots of `uninit` are initialized before reading/viewing.
  let uninit : UninitializedArray[Int32] = UninitializedArray::make(3)
  for i in 0..<3 {
    uninit[i] = (i + 1) * 10
  }
  #trust_unsafe
  {
    inspect(uninit.at(0), content="10")
    inspect(uninit[1], content="20")
    inspect(uninit.exact_view(start=0, end=2).length(), content="2")
    inspect(uninit.clamped_view(start=1, end=10).length(), content="2")
    inspect(uninit[:].length(), content="3")
  }
}

///|
#warnings("+unsafe_operation")
test "FixedArray::unsafe_make_uninit_bytes" {
  for len in [0, 1, 7, 8, 1000] {
    // Safety: every byte is written before the array is read.
    let buf = {
      #trust_unsafe
      FixedArray::unsafe_make_uninit_bytes(len)
    }
    assert_eq(buf.length(), len)
    for i in 0..<len {
      buf[i] = (i * 7 + 200).to_byte()
    }
    assert_eq(buf, FixedArray::makei(len, i => (i * 7 + 200).to_byte()))
    // The storage must be a real byte buffer, usable as `Bytes`.
    // Safety: `buf` is not mutated after being reinterpreted.
    let bytes = {
      #trust_unsafe
      buf.unsafe_reinterpret_as_bytes()
    }
    assert_eq(bytes, Bytes::makei(len, i => (i * 7 + 200).to_byte()))
  }
}
