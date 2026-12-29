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
test "mkdir_parent posix and windows edge cases" {
  fn p(path : String, windows : Bool) -> String {
    match mkdir_parent(path, windows~) {
      Some(parent) => "Some(\{parent})"
      None => "None"
    }
  }

  inspect(p("a/b/", false), content="Some(a)")
  inspect(p("a//b///", false), content="Some(a)")
  inspect(p("/a/b/", false), content="Some(/a)")
  inspect(p("///a/b/", false), content="Some(///a)")
  inspect(p("/a/", false), content="None")
  inspect(p("/", false), content="None")
  inspect(p("///", false), content="None")
  inspect(p("", false), content="None")
  inspect(p("a\\", false), content="None")
  inspect(p("a/b\\c", false), content="Some(a)")

  inspect(p("a/b\\c", true), content="Some(a/b)")
  inspect(p("a\\b/c/", true), content="Some(a\\b)")
  inspect(p("a/b\\/", true), content="Some(a)")
  inspect(p("a//b\\\\c\\/", true), content="Some(a//b)")
  inspect(p("C:\\a\\b\\", true), content="Some(C:\\a)")
  inspect(p("C:a\\b\\", true), content="Some(C:a)")
  inspect(p("C:\\a", true), content="None")
  inspect(p("C:\\", true), content="None")
  inspect(p("C:/", true), content="None")
  inspect(p("C:", true), content="None")
  inspect(p("\\\\?\\C:\\a\\b\\", true), content="Some(\\\\?\\C:\\a)")
  inspect(p("\\\\?\\C:\\a", true), content="None")
  inspect(p("\\\\?\\C:\\", true), content="None")
  inspect(p("\\\\?\\", true), content="None")
  inspect(
    p("\\\\?\\UNC\\server\\share\\a\\b\\", true),
    content="Some(\\\\?\\UNC\\server\\share\\a)",
  )
  inspect(p("\\\\?\\UNC\\server\\share\\a", true), content="None")
  inspect(p("\\\\?\\UNC\\server\\share\\", true), content="None")
  inspect(
    p("\\\\server\\share\\a\\b\\", true),
    content="Some(\\\\server\\share\\a)",
  )
  inspect(p("\\\\server\\share\\a", true), content="None")
  inspect(p("\\\\server\\share\\", true), content="None")
}
