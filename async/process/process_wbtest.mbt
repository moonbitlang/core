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
async test "init_stderr DuplicateStdout falls back to parent stdout when stdout is Inherit" {
  let context = "@process.wbtest"
  let (stdout_parent, stdout_child) = ProcessOutput::Inherit.init_stdout(
    context~,
  )
  defer ProcessOutput::Inherit.close(stdout_child)
  defer stdout_parent.close()
  assert_true(stdout_child is None)
  let (stderr_parent, stderr_child) = ProcessOutput::DuplicateStdout.init_stderr(
    stdout=stdout_child,
    context~,
  )
  defer ProcessOutput::DuplicateStdout.close(stderr_child)
  defer stderr_parent.close()
  assert_true(stderr_parent.io is None)
  assert_true(
    stderr_child.map(io => io.fd()) ==
    @event_loop.stdout.to_option().map(io => io.fd()),
  )
}

///|
async test "init_stderr DuplicateStdout preserves explicit stdout handle" {
  let context = "@process.wbtest"
  let (r, w) = make_pipe_handles(
    read_end_is_async=true,
    write_end_is_async=false,
    context~,
  )
  defer r.close()
  defer w.close()
  let (stderr_parent, stderr_child) = ProcessOutput::DuplicateStdout.init_stderr(
    stdout=Some(w),
    context~,
  )
  defer ProcessOutput::DuplicateStdout.close(stderr_child)
  defer stderr_parent.close()
  assert_true(stderr_parent.io is None)
  assert_true(stderr_child.map(io => io.fd()) == Some(w.fd()))
}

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
