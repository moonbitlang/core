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
#cfg(not(platform="windows"))
let _unused_import : @os_string.OsString = @os_string.empty

///|
#cfg(platform="windows")
let native_probe : @async.Lazy[String] = Lazy(() => {
  @test_util.build_test_program("no_stdio")
})

///|
#cfg(platform="windows")
let wasm_probe : @async.Lazy[String] = Lazy(() => {
  @test_util.build_wasm_test_program("no_stdio")
})

///|
/// Start with missing handles before the child initializes its stdio channels.
#cfg(platform="windows")
async fn run_without_stdio(command : String) -> Int32 {
  let absent = @test_util.null_handle()
  let proc = @event_loop.spawn_windows(
    @os_string.from_string(command),
    env=@test_util.null_env(),
    stdin=absent,
    stdout=absent,
    stderr=absent,
    cwd=None,
    no_console_window=false,
    is_orphan=false,
    context=command,
  )
  defer proc.close()
  proc.wait_pid(context=command)
}

///|
#cfg(platform="windows")
async fn check_no_stdio(command : String) -> Unit {
  inspect(run_without_stdio(command), content="0")
  inspect(run_without_stdio("\{command} -stdin"), content="1")
  inspect(run_without_stdio("\{command} -stdout"), content="1")
  inspect(run_without_stdio("\{command} -stderr"), content="1")
}

///|
#cfg(platform="windows")
async test "no standard handles: native direct" {
  check_no_stdio("\"\{native_probe.wait()}\"")
}

///|
#cfg(platform="windows")
async test "no standard handles: native via spawn" {
  let spawn = @test_util.build_test_program("spawn")
  check_no_stdio("\"\{spawn}\" -propagate-exit-code \"\{native_probe.wait()}\"")
}

///|
#cfg(platform="windows")
async test "no standard handles: wasm direct" {
  check_no_stdio("moonrun.exe \"\{wasm_probe.wait()}\"")
}

///|
#cfg(platform="windows")
async test "no standard handles: wasm via spawn" {
  let spawn = @test_util.build_wasm_test_program("spawn")
  check_no_stdio(
    "moonrun.exe \"\{spawn}\" -propagate-exit-code moonrun.exe \"\{wasm_probe.wait()}\"",
  )
}
