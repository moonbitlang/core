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
fn make_countdown_with_bad_hint(count : Int32, hint : Int32) -> Iter[Int32] {
  let mut remaining = count
  {
    f: fn() {
      if remaining > 0 {
        remaining -= 1
        Some(remaining)
      } else {
        None
      }
    },
    size_hint: Some(hint),
  }
}

///|
test "negative size_hint is ignored by adapters and collectors" {
  let it1 = make_countdown_with_bad_hint(4, -5).take(3)
  assert_true(it1.size_hint() is None)
  assert_true(it1.to_array() == [3, 2, 1])

  let it2 = make_countdown_with_bad_hint(4, -5)
  assert_true(it2.take(0).size_hint() == Some(0))

  let it3 = make_countdown_with_bad_hint(4, -5).drop(1)
  assert_true(it3.size_hint() is None)
  assert_true(it3.to_array() == [2, 1, 0])

  let it4 = make_countdown_with_bad_hint(4, -5).zip([|10, 20|])
  assert_true(it4.size_hint() is None)

  let it5 = make_countdown_with_bad_hint(4, -5).clamped_view(start=1, end=3)
  assert_true(it5.size_hint() is None)
  assert_true(it5.to_array() == [2, 1])

  let it6 = make_countdown_with_bad_hint(2, -10)
  assert_true(it6.to_array() == [1, 0])

  let arr = [99]
  arr.push_iter(make_countdown_with_bad_hint(2, -10))
  assert_true(arr == [99, 1, 0])

  let it7 = make_countdown_with_bad_hint(2, -5).intersperse(0)
  assert_true(it7.size_hint() is None)
  assert_true(it7.to_array() == [1, 0, 0])

  let it8 = make_countdown_with_bad_hint(2, -5).concat([|7|])
  assert_true(it8.size_hint() is None)
  assert_true(it8.to_array() == [1, 0, 7])
}
