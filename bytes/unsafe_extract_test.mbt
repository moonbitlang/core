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
test "bitstring pattern match needs no #trust_unsafe, manual unsafe_extract does" {
  let bs : Bytes = b"\x01\x02\x03\x04"
  // Bitstring pattern matching must not emit unsafe_operation warnings.
  match bs {
    [u32be(x), ..] => inspect(x, content="16909060")
    _ => panic()
  }
  // Safety: offsets and bit lengths stay within the 4-byte containers.
  let bv = bs[:]
  let arr : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let av = arr[:]
  let fixed : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let ro : ReadOnlyArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  #trust_unsafe
  {
    inspect(bs.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(bs.unsafe_extract_uint_be_aligned(0), content="16909060")
    inspect(bv.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(bv.unsafe_extract_uint_be_aligned(0), content="16909060")
    inspect(arr.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(arr.unsafe_extract_uint_be_aligned(0), content="16909060")
    inspect(av.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(av.unsafe_extract_uint_be_aligned(0), content="16909060")
    inspect(fixed.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(fixed.unsafe_extract_uint_be_aligned(0), content="16909060")
    inspect(ro.unsafe_extract_uint_be(0, 32), content="16909060")
    inspect(ro.unsafe_extract_uint_be_aligned(0), content="16909060")
  }
}
