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
/// Returns the slice left, the accumulated value, and the number of digits consumed.
/// It ignores underscore and stops when a non-digit character is found.
#hint_return_multi_value
fn[T] StringView::fold_digits(
  self : Self,
  init : T,
  f : (Int32, T) -> T,
) -> (Self, T, Int32) {
  let mut str = self
  let mut ret = init
  let mut len = 0
  while true {
    match str {
      ['0'..<='9' as ch, .. rest] => {
        str = rest
        ret = f(ch.to_int() - '0', ret)
        len += 1
      }
      ['_', .. rest] => str = rest
      _ => break
    }
  }
  (str, ret, len)
}
