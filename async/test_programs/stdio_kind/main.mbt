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
async fn main {
  let stdin_kind = @stdio.stdin.kind()
  let stdout_kind = @stdio.stdout.kind()
  let stderr_kind = @stdio.stderr.kind()
  match @env.args()[1:] {
    ["file-to-pipe"] => {
      assert_true(stdin_kind is Regular)
      assert_true(stdout_kind is Pipe)
      assert_true(stderr_kind is CharDevice)
    }
    ["duplicate-stdout"] => {
      assert_true(stdin_kind is CharDevice)
      assert_true(stdout_kind is Regular)
      assert_true(stderr_kind is Regular)
    }
    [] => {
      assert_true(stdin_kind is Console)
      assert_true(stdout_kind is Console)
      assert_true(stderr_kind is Console)
      @stdio.stdout.text.write("ok\n")
      // Keep ConPTY alive until the parent has observed the output.
      ignore(@stdio.stdin.text.read_line())
    }
    _ => fail("invalid arguments")
  }
}
