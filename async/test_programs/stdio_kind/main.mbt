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
  @stdio.stdout.text.write(
    "stdin=\{Repr(stdin_kind)} stdout=\{Repr(stdout_kind)} stderr=\{Repr(stderr_kind)}\n",
  )
  if stdout_kind is Console {
    // Keep the console alive until the test has observed ConPTY's asynchronous
    // rendering of the output above.
    ignore(@stdio.stdin.text.read_line())
  }
}
