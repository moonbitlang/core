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
fn get_env_var_internal(key : String) -> String? {
  let windows = moonrun_platform() == 2
  let name = if windows { @utf16.encode(key) } else { @utf8.encode(key) }
  let snapshot = moonrun_get_env_var(name, name.length())
  if snapshot.is_null() {
    let error = moonrun_errno()
    // ERROR_ENVVAR_NOT_FOUND on Windows, ENOENT on Unix.
    let missing_variable = if windows { 203 } else { 2 }
    if error == missing_variable {
      return None
    }
    abort("env: Moonrun get_env_var failed (OS error \{error})")
  }
  defer snapshot.free()
  let size = snapshot.length()
  guard size >= 0 else { abort("env: environment value too large") }
  let bytes = Bytes::make(size, 0)
  snapshot.copy(0, bytes, 0, size)
  Some(
    if windows {
      @utf16.decode_lossy(bytes)
    } else {
      @utf8.decode_lossy(bytes)
    },
  )
}

///|
priv struct EnvSnapshot(UInt64)

///|
fn moonrun_platform() -> Int32 = "moonbitlang/async" "runtime/get_platform"

///|
fn moonrun_errno() -> Int32 = "moonbitlang/async" "os_error/get_errno"

///|
#unsafe_skip_stub_check
#borrow(name)
fn moonrun_get_env_var(name : Bytes, byte_length : Int32) -> EnvSnapshot = "moonbitlang/core" "env/get_env_var"

///|
#unsafe_skip_stub_check
fn EnvSnapshot::is_null(self : EnvSnapshot) -> Bool = "moonbitlang/async" "c_buffer/is_null"

///|
#unsafe_skip_stub_check
fn EnvSnapshot::length(self : EnvSnapshot) -> Int32 = "moonbitlang/async" "c_buffer/length"

///|
#unsafe_skip_stub_check
#borrow(dst)
fn EnvSnapshot::copy(
  self : EnvSnapshot,
  src_offset : Int32,
  dst : Bytes,
  dst_offset : Int32,
  length : Int32,
) -> Unit = "moonbitlang/async" "c_buffer/blit_from_c"

///|
#unsafe_skip_stub_check
fn EnvSnapshot::free(self : EnvSnapshot) -> Unit = "moonbitlang/async" "c_buffer/free"
