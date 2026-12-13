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
test "string slicing needs no #trust_unsafe, manual unsafe offset helpers do" {
  let s = "hello"
  let sv = s[:]
  // Standard slicing must not emit unsafe_operation warnings.
  inspect(s[1:4], content="ell")
  inspect(s.exact_view(start=1, end=4), content="ell")
  inspect(sv[1:4], content="ell")
  inspect(sv.exact_view(start=1, end=4), content="ell")
  // Safety: 0 <= base <= end_bound <= s.length() and on UTF-16 char boundaries.
  #trust_unsafe
  {
    let lo = s.unsafe_clamp_start_offset(0, 5, 1)
    let hi = s.unsafe_clamp_end_offset(0, lo, 5, 4)
    debug_inspect((lo, hi), content="(1, 4)")
    let elo = s.unsafe_exact_start_offset(0, 5, 1)
    let ehi = s.unsafe_exact_end_offset(0, elo, 5, 4)
    debug_inspect((elo, ehi), content="(1, 4)")
  }
}
