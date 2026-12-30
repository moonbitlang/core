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
/// A cross-platform enum describing common error kinds.
/// Useful for matching specific special error codes.
#derive(@debug.Debug, @json.ToJson, Eq)
#non_exhaustive
pub(all) enum Kind {
  NotFound
  AlreadyExists
  AccessDenied
  NotDirectory
  ConnectionRefused
  OperationNotSupported
  NotEmpty
  // TODO: add private constructor support & make `Unknown` private
  Unknown
}

///|
#cfg(any(target="native", target="wasm"))
fn errno_table_for_platform(platform : @env_util.Platform) -> Map[Int32, Kind] {
  match platform {
    Linux =>
      Map([
        (@errno.linux_ENOENT, NotFound),
        (@errno.linux_EEXIST, AlreadyExists),
        (@errno.linux_EACCES, AccessDenied),
        (@errno.linux_ENOTDIR, NotDirectory),
        (@errno.linux_ECONNREFUSED, ConnectionRefused),
        (@errno.linux_ENOTSUP, OperationNotSupported),
        (@errno.linux_ENOTEMPTY, NotEmpty),
      ])
    MacOS =>
      Map([
        (@errno.macos_ENOENT, NotFound),
        (@errno.macos_EEXIST, AlreadyExists),
        (@errno.macos_EACCES, AccessDenied),
        (@errno.macos_ENOTDIR, NotDirectory),
        (@errno.macos_ECONNREFUSED, ConnectionRefused),
        (@errno.macos_ENOTSUP, OperationNotSupported),
        (@errno.macos_EOPNOTSUPP, OperationNotSupported),
        (@errno.macos_ENOTEMPTY, NotEmpty),
      ])
    Windows =>
      Map([
        (@errno.windows_ERROR_FILE_NOT_FOUND, NotFound),
        (@errno.windows_ERROR_PATH_NOT_FOUND, NotFound),
        (@errno.windows_ERROR_FILE_EXISTS, AlreadyExists),
        (@errno.windows_ERROR_ALREADY_EXISTS, AlreadyExists),
        (@errno.windows_ERROR_ACCESS_DENIED, AccessDenied),
        (@errno.windows_WSAEACCES, AccessDenied),
        (@errno.windows_ERROR_DIRECTORY, NotDirectory),
        (@errno.windows_ERROR_CONNECTION_REFUSED, ConnectionRefused),
        (@errno.windows_WSAECONNREFUSED, ConnectionRefused),
        (@errno.windows_ERROR_NOT_SUPPORTED, OperationNotSupported),
        (@errno.windows_WSAEOPNOTSUPP, OperationNotSupported),
        (@errno.windows_ERROR_DIR_NOT_EMPTY, NotEmpty),
        (@errno.windows_ERROR_NOT_EMPTY, NotEmpty),
      ])
    @env_util.Platform::.. => panic()
  }
}

///|
#cfg(any(target="native", target="wasm"))
let errno_table : Map[Int32, Kind] = errno_table_for_platform(
  @env_util.platform,
)

///|
#cfg(any(target="native", target="wasm"))
fn kind_from_table(table : Map[Int32, Kind], code : Int32) -> Kind {
  match table.get(code) {
    None => Unknown
    Some(kind) => kind
  }
}

///|
#cfg(any(target="native", target="wasm"))
fn Kind::Kind(code : Int32) -> Kind {
  kind_from_table(errno_table, code)
}

///|
#cfg(target="js")
fn Kind::Kind(code : Int32) -> Kind {
  kind_from_node_name(@errno.errno_to_name(code))
}

///|
#cfg(target="js")
fn kind_from_node_name(name : String) -> Kind {
  match name {
    "ENOENT" => NotFound
    "EEXIST" => AlreadyExists
    "EACCES" => AccessDenied
    "ENOTDIR" => NotDirectory
    "ECONNREFUSED" => ConnectionRefused
    "ENOTSUP" | "EOPNOTSUPP" => OperationNotSupported
    "ENOTEMPTY" => NotEmpty
    _ => Unknown
  }
}
