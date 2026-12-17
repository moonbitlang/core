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
async test "wait_pid raises OsError on non-positive pid" {
  for bad_pid in [0, -1, -42] {
    try wait_pid(bad_pid) catch {
      @os_error.OsError(_, raw_code~, context~) => {
        inspect(context, content="@process.wait_pid()")
        let expected_code = match @event_loop.platform {
          Linux | MacOS => 22
          Windows => 87
          @event_loop.Platform::.. => panic()
        }
        assert_true(raw_code == expected_code)
      }
      err => fail("expected @os_error.OsError, got \{err}")
    } noraise {
      code => fail("expected error for pid=\{bad_pid}, got \{code}")
    }
  }
}
