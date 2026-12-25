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
/// This function increase the scheduler priority of current thread to realtime on MacOS
/// to improve robustness of timing sensitive tests.
#cfg(target="native")
pub extern "C" fn increase_current_thread_priority() -> Unit = "increase_current_thread_priority"

///|
/// This function increase the scheduler priority of current thread to realtime on MacOS
/// to improve robustness of timing sensitive tests.
#cfg(not(target="native"))
pub fn increase_current_thread_priority() -> Unit {

}

///|
/// Build test utility in `async/internal/test_programs`, and return the path of the executable
#cfg(any(target="native", target="wasm"))
pub async fn build_test_program(name : String) -> String {
  guard! @env.current_dir() is Some(cwd)
  let bundle = @process.run("moon", stdout=Collect, stderr=DuplicateStdout, [
    "bundle", "--target", "native",
  ])
  guard bundle.exit_code is 0 else {
    fail("failed to bundle core for test program: \{bundle.stdout_text()}")
  }
  let proc = @process.run(
    "moon",
    [
      "-C", "async/test_programs/", "build", name, "--target", "native", "--debug",
      "--target-dir", "../../_build/test_programs",
    ],
    stdout=Collect,
    stderr=DuplicateStdout,
    extra_env={ "MOON_CORE_OVERRIDE": cwd },
  )
  guard proc.exit_code is 0 else {
    fail("failed to build test program `\{name}`: \{proc.stdout_text()}")
  }
  "\{cwd}/_build/test_programs/native/debug/build/\{name}/\{name}.exe"
}

///|
/// Build test utility in `async/test_programs` for the `wasm` target, and return
/// the path of the `.wasm` module.
#cfg(any(target="native", target="wasm"))
pub async fn build_wasm_test_program(name : String) -> String {
  guard! @env.current_dir() is Some(cwd)
  let bundle = @process.run("moon", stdout=Collect, stderr=DuplicateStdout, [
    "bundle", "--target", "wasm",
  ])
  guard bundle.exit_code is 0 else {
    fail("failed to bundle core for wasm test program: \{bundle.stdout_text()}")
  }
  let proc = @process.run(
    "moon",
    [
      "-C", "async/test_programs/", "build", name, "--target", "wasm", "--debug",
      "--target-dir", "../../_build/test_programs",
    ],
    stdout=Collect,
    stderr=DuplicateStdout,
    extra_env={ "MOON_CORE_OVERRIDE": cwd },
  )
  guard proc.exit_code is 0 else {
    fail("failed to build wasm test program `\{name}`: \{proc.stdout_text()}")
  }
  "\{cwd}/_build/test_programs/wasm/debug/build/\{name}/\{name}.wasm"
}
