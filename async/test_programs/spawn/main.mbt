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
async fn main {
  let mut propagate_exit_code = false
  let mut is_orphan = false
  let mut cancel_signal : @signal.Signal? = None
  let mut cancel_timeout : Int32? = None
  let mut stderr = None
  let args = for args = @env.args()[1:] {
    match args {
      ["-propagate-exit-code", .. rest] => {
        propagate_exit_code = true
        continue rest
      }
      ["-orphan", .. rest] => {
        is_orphan = true
        continue rest
      }
      ["-duplicate-stdout", ..rest] => {
        stderr = Some(@process.DuplicateStdout)
        continue rest
      }
      ["-cancel-signal", sig, .. rest] => {
        cancel_signal = Some(
          match sig {
            "SIGINT" => SIGINT
            "SIGTERM" => SIGTERM
            "SIGHUP" => SIGHUP
            _ => fail("unrecognized signal \{sig}")
          },
        )
        continue rest
      }
      ["-cancel-timeout", timeout, .. rest] => {
        cancel_timeout = Some(@string.parse_int(timeout))
        continue rest
      }
      args => break args
    }
  }
  guard args is [cmd, .. args] else { fail("invalid argument") }
  let exit_code = if is_orphan {
    let proc = @process.spawn_orphan(cmd, args, stderr?)
    defer proc.close()
    proc.wait()
  } else if cancel_signal is None && cancel_timeout is None {
    @process.run(cmd, args, stderr?).exit_code
  } else {
    let cancel_handler = @process.graceful_cancel(
      timeout=cancel_timeout.unwrap_or(5000),
      signal?=cancel_signal,
    )
    @process.run(cmd, args, stderr?, cancel_handler~).exit_code
  }
  if propagate_exit_code {
    @env.exit(exit_code)
  }
  println(exit_code)
}
