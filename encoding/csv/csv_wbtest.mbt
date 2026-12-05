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
test "estimate_encode_capacity caps CRLF preallocation" {
  let cr_field = String::make(65536, '\r')
  let rows : Array[Array[String]] = Array(capacity=1024)
  for _ in 0..<1024 {
    rows.push([cr_field])
  }
  inspect(estimate_encode_capacity(rows, 1L, true), content="8192")
  inspect(estimate_encode_capacity([["abc", "de"]], 1L, false), content="7")
  inspect(estimate_encode_capacity([["abc", "de"]], 2L, true), content="9")
}
