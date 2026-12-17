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
/// Byte sequences that can be read by `constant_time_copy` and `xor_bytes`
/// without copying the input into a temporary array.
pub trait ByteSource {
  fn as_byte_view(Self) -> ArrayView[Byte]
}

///|
pub impl ByteSource for Bytes with fn as_byte_view(self) {
  bytes_as_fixedarray(self)
}

///|
pub impl ByteSource for BytesView with fn as_byte_view(self) {
  let start = self.start_offset()
  bytes_as_fixedarray(self.data())[start:start + self.length()]
}

///|
pub impl ByteSource for ArrayView[Byte] with fn as_byte_view(self) {
  self
}

///|
pub impl ByteSource for FixedArray[Byte] with fn as_byte_view(self) {
  self
}

///|
pub impl ByteSource for Array[Byte] with fn as_byte_view(self) {
  self
}

///|
pub impl ByteSource for ReadOnlyArray[Byte] with fn as_byte_view(self) {
  self
}

///|
pub impl ByteSource for MutArrayView[Byte] with fn as_byte_view(self) {
  self
}
