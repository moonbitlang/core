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
#cfg(not(target="wasm"))
extern "C" fn terminate_process(pid : Int32, signal : Int32) = "moonbit_rt_terminate_process"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
fn terminate_process(pid : Int32, signal : Int32) = "moonbitlang/async" "process/terminate"

///|
#cfg(not(target="wasm"))
extern "C" fn kill_process(pid : Int32) = "moonbit_rt_kill_process"

///|
#cfg(target="wasm")
#unsafe_skip_stub_check
fn kill_process(pid : Int32) = "moonbitlang/async" "process/kill"

///|
/// A handler function used to stop spawned process on cancellation.
/// The function receive the PID of the process as input.
struct CancellationHandler(async (@event_loop.Process) -> Unit)

///|
let default_signal : @signal.Signal = if @event_loop.platform is Windows {
  SIGBREAK
} else {
  SIGTERM
}

///|
/// A process cancellation handler that first tries to gracefully stop the process,
/// and if the process is still running after `timeout` milliseconds,
/// forcefully stops the process.
///
/// Graceful process termination is implemented by sending `signal` to the process.
/// When `signal` is omitted, on POSIX-like systems this forwards the global
/// cancellation signal that cancelled the current program if one was received,
/// and falls back to `SIGTERM` otherwise.
/// On Windows, the default is always `SIGBREAK` (aka `CTRL_BREAK_EVENT`),
/// as it is the only signal allowed to be sent to a child process.
pub fn graceful_cancel(
  timeout~ : Int32,
  signal? : @signal.Signal,
) -> CancellationHandler {
  proc => {
    let code = match signal {
      Some(signal) => signal.to_int()
      None =>
        if @event_loop.platform is Windows {
          default_signal.to_int()
        } else if @event_loop.killed_by_signal() is Some(sig) {
          sig
        } else {
          default_signal.to_int()
        }
    }
    guard !proc.reaped else { return }
    if code >= 0 {
      terminate_process(proc.pid, code)
    }
    @async.sleep(timeout)
    if !proc.reaped {
      kill_process(proc.pid)
    }
  }
}

///|
/// A process cancellation handler that forcefully stop the process.
/// Implemented via `SIGKILL` on POSIX-like systems and `TerminateProcess` on Windows.
pub fn hard_cancel() -> CancellationHandler {
  proc => if !proc.reaped { kill_process(proc.pid) }
}
