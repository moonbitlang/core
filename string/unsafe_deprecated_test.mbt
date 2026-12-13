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
#warnings("+unsafe_operation-deprecated")
test "deprecated unsafe string accessors with #trust_unsafe" {
  // Safety: indices are within bounds and point at UTF-16 char boundaries.
  let s = "A😀"
  let sv = s[:]
  #trust_unsafe
  {
    inspect(s.unsafe_charcode_at(0), content="65")
    inspect(sv.unsafe_charcode_at(0), content="65")
    inspect(s.unsafe_char_at(0), content="A")
    inspect(s.unsafe_char_at(1), content="😀")
  }
}
