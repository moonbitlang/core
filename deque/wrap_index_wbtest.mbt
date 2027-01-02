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
/// A deque this large cannot be allocated on every backend, so these tests
/// call `wrap_index` itself with the sums that such a deque gives it.
test "wrap_index when head + offset overflows" {
  for cap in [1, 2, 8, 1073741823, 1073741824, 1073741825, 2147483647] {
    let near_ends = [0, 1, cap / 2, cap - 2, cap - 1]
    for head in near_ends {
      for offset in near_ends {
        if head >= 0 && offset >= 0 && head < cap && offset < cap {
          let expected = (head.to_int64() + offset.to_int64()) % cap.to_int64()
          @test.assert_eq(
            wrap_index(head + offset, cap).to_int64(),
            expected,
            msg="head=\{head} offset=\{offset} cap=\{cap}",
          )
        }
      }
    }
  }
}
