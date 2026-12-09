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
/// Parses a JSON value into a `List`.
#as_free_fn(deprecated="Use `@json.from_json` instead")
#deprecated("Use `@json.from_json` instead")
pub fn[A : @json.FromJson] List::from_json(
  json : @json.Json,
) -> List[A] raise @json.JsonDecodeError {
  @json.from_json(json)
}

///|
/// Creates an empty list.
#alias(empty, deprecated="Use `List([])` instead")
#as_free_fn(deprecated="Use `List([])` instead")
#as_free_fn(empty, deprecated="Use `List([])` instead")
#deprecated("Use `List([])` instead")
#inline
pub fn[A] List::new() -> List[A] {
  Empty
}

///|
/// Calls `f` with the element first and its zero-based index second.
#deprecated("Use `find_with_index` and swap the callback parameters to (index, element)")
#locals(f)
pub fn[A] List::findi(
  self : List[A],
  f : (A, Int32) -> Bool raise?,
) -> A? raise? {
  for list = self, index = 0 {
    match list {
      Empty => break None
      More(element, tail=list) =>
        if f(element, index) {
          break Some(element)
        } else {
          continue list, index + 1
        }
    }
  }
}
