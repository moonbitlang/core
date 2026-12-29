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
#cfg(any(target="native", target="wasm"))
async test "mkdir recursive with trailing separators" {
  let base_path = "_build/mkdir_trailing_sep_test"
  @fs.remove(base_path, recursive=true, allow_missing=true)
  defer @fs.remove(base_path, recursive=true, allow_missing=true)

  @fs.mkdir("\{base_path}/a/b/", recursive=true)
  @fs.mkdir("\{base_path}/c///d///", recursive=true)
  assert_true(@fs.kind("\{base_path}/a/b") is Directory)
  assert_true(@fs.kind("\{base_path}/c/d") is Directory)

  // Preserve allow_existing=false semantics on existing directory
  assert_true(
    @test.expect_error_async(() => {
      @fs.mkdir("\{base_path}/a/b/", recursive=true)
    })
    is @os_error.OsError(AlreadyExists, ..),
  )
  @fs.mkdir("\{base_path}/a/b/", recursive=true, allow_existing=true)
}

///|
#cfg(any(target="native", target="wasm"))
async test "mkdir recursive with mixed separators on windows" {
  guard @event_loop.platform is Windows else { return }
  let base_path = "_build\\mkdir_mixed_sep_win_test"
  @fs.remove(base_path, recursive=true, allow_missing=true)
  defer @fs.remove(base_path, recursive=true, allow_missing=true)

  @fs.mkdir("\{base_path}/a/b\\c/", recursive=true)
  @fs.mkdir("\{base_path}\\x\\y/z\\", recursive=true)
  assert_true(@fs.kind("\{base_path}/a/b/c") is Directory)
  assert_true(@fs.kind("\{base_path}/x/y/z") is Directory)
}
