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
priv trait OpaqueValue {}

///|
impl[X] OpaqueValue for @ref.Ref[X]

///|
#alias(T, pending_deprecated)
struct Bench {
  buffer : StringBuilder
  summaries : Array[Summary]
  mut _storage : &OpaqueValue
}

///|
/// Create an empty benchmark collector.
///
/// The returned `Bench` value can run benchmarks via `bench` and export
/// collected summaries with `dump_summaries`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let b = @bench.Bench()
///   let json = b.dump_summaries()
///   inspect(json, content="[]")
/// }
/// ```
#alias(new, deprecated="Use `Bench()` instead")
#as_free_fn(new, deprecated="Use `Bench()` instead")
pub fn Bench::Bench() -> Bench {
  let buffer = StringBuilder()
  let summaries = []
  { buffer, summaries, _storage: @ref.Ref(()), }
}
