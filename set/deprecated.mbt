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
/// Creates an empty insertion-ordered hash set with an optional initial capacity.
///
/// Deprecated: use `Set(items=[], capacity=...)` instead.
#deprecated("Use `Set(items=[], capacity=...)` instead")
#as_free_fn(deprecated="Use `Set(items=[], capacity=...)` instead")
pub fn[K] Set::new(capacity~ : Int32 = default_init_capacity) -> Set[K] {
  new_set(capacity)
}

///|
/// Returns the number of buckets in the internal table.
///
/// Deprecated: the bucket count is an implementation detail. Size the table
/// with the constructor's `capacity` hint instead.
#deprecated("The bucket count is an implementation detail; the constructor's `capacity` hint is the only sizing control")
pub fn[K] Set::capacity(self : Set[K]) -> Int32 {
  self.capacity
}
