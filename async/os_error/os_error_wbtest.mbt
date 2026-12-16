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
test "errno_table Linux mappings" {
  let table = errno_table_for_platform(Linux)
  @debug.debug_inspect(
    (
      kind_from_table(table, @errno.linux_ENOENT),
      kind_from_table(table, @errno.linux_EEXIST),
      kind_from_table(table, @errno.linux_EACCES),
      kind_from_table(table, @errno.linux_ENOTDIR),
      kind_from_table(table, @errno.linux_ECONNREFUSED),
      kind_from_table(table, @errno.linux_ENOTSUP),
      kind_from_table(table, @errno.linux_ENOTEMPTY),
      kind_from_table(table, 1),
      kind_from_table(table, @errno.linux_EBADF),
      kind_from_table(table, 102),
      kind_from_table(table, 0),
    ),
    content=(
      #|(
      #|  NotFound,
      #|  AlreadyExists,
      #|  AccessDenied,
      #|  NotDirectory,
      #|  ConnectionRefused,
      #|  OperationNotSupported,
      #|  NotEmpty,
      #|  Unknown,
      #|  Unknown,
      #|  Unknown,
      #|  Unknown,
      #|)
    ),
  )
}

///|
test "errno_table MacOS mappings" {
  @debug.debug_inspect(
    (@errno.macos_ENOTSUP, @errno.macos_EOPNOTSUPP),
    content="(45, 102)",
  )
  let table = errno_table_for_platform(MacOS)
  @debug.debug_inspect(
    (
      kind_from_table(table, @errno.macos_ENOENT),
      kind_from_table(table, @errno.macos_EEXIST),
      kind_from_table(table, @errno.macos_EACCES),
      kind_from_table(table, @errno.macos_ENOTDIR),
      kind_from_table(table, @errno.macos_ECONNREFUSED),
      kind_from_table(table, @errno.macos_ENOTSUP),
      kind_from_table(table, @errno.macos_EOPNOTSUPP),
      kind_from_table(table, @errno.macos_ENOTEMPTY),
      kind_from_table(table, 1),
      kind_from_table(table, @errno.macos_EBADF),
      kind_from_table(table, 0),
    ),
    content=(
      #|(
      #|  NotFound,
      #|  AlreadyExists,
      #|  AccessDenied,
      #|  NotDirectory,
      #|  ConnectionRefused,
      #|  OperationNotSupported,
      #|  OperationNotSupported,
      #|  NotEmpty,
      #|  Unknown,
      #|  Unknown,
      #|  Unknown,
      #|)
    ),
  )
}

///|
test "errno_table Windows mappings" {
  @debug.debug_inspect(
    (
      @errno.windows_WSAEACCES, @errno.windows_WSAEOPNOTSUPP, @errno.windows_WSAECONNREFUSED,
    ),
    content="(10013, 10045, 10061)",
  )
  let table = errno_table_for_platform(Windows)
  @debug.debug_inspect(
    (
      kind_from_table(table, @errno.windows_ERROR_FILE_NOT_FOUND),
      kind_from_table(table, @errno.windows_ERROR_PATH_NOT_FOUND),
      kind_from_table(table, @errno.windows_ERROR_FILE_EXISTS),
      kind_from_table(table, @errno.windows_ERROR_ALREADY_EXISTS),
      kind_from_table(table, @errno.windows_ERROR_ACCESS_DENIED),
      kind_from_table(table, @errno.windows_WSAEACCES),
      kind_from_table(table, @errno.windows_ERROR_DIRECTORY),
      kind_from_table(table, @errno.windows_ERROR_CONNECTION_REFUSED),
      kind_from_table(table, @errno.windows_WSAECONNREFUSED),
      kind_from_table(table, @errno.windows_ERROR_NOT_SUPPORTED),
      kind_from_table(table, @errno.windows_WSAEOPNOTSUPP),
      kind_from_table(table, @errno.windows_ERROR_DIR_NOT_EMPTY),
      kind_from_table(table, @errno.windows_ERROR_NOT_EMPTY),
      kind_from_table(table, @errno.windows_ERROR_INVALID_PARAMETER),
      kind_from_table(table, @errno.windows_ERROR_INVALID_HANDLE),
      kind_from_table(table, 10020),
      kind_from_table(table, 0),
    ),
    content=(
      #|(
      #|  NotFound,
      #|  NotFound,
      #|  AlreadyExists,
      #|  AlreadyExists,
      #|  AccessDenied,
      #|  AccessDenied,
      #|  NotDirectory,
      #|  ConnectionRefused,
      #|  ConnectionRefused,
      #|  OperationNotSupported,
      #|  OperationNotSupported,
      #|  NotEmpty,
      #|  NotEmpty,
      #|  Unknown,
      #|  Unknown,
      #|  Unknown,
      #|  Unknown,
      #|)
    ),
  )
}

///|
test "Kind::Kind and from_errno on active platform" {
  let cases : Array[(Int32, Kind)] = match @env_util.platform {
    Linux =>
      [
        (@errno.linux_ENOENT, NotFound),
        (@errno.linux_EEXIST, AlreadyExists),
        (@errno.linux_EACCES, AccessDenied),
        (@errno.linux_ENOTDIR, NotDirectory),
        (@errno.linux_ECONNREFUSED, ConnectionRefused),
        (@errno.linux_ENOTSUP, OperationNotSupported),
        (@errno.linux_ENOTEMPTY, NotEmpty),
        (1, Unknown),
      ]
    MacOS =>
      [
        (@errno.macos_ENOENT, NotFound),
        (@errno.macos_EEXIST, AlreadyExists),
        (@errno.macos_EACCES, AccessDenied),
        (@errno.macos_ENOTDIR, NotDirectory),
        (@errno.macos_ECONNREFUSED, ConnectionRefused),
        (@errno.macos_ENOTSUP, OperationNotSupported),
        (@errno.macos_EOPNOTSUPP, OperationNotSupported),
        (@errno.macos_ENOTEMPTY, NotEmpty),
        (1, Unknown),
      ]
    Windows =>
      [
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
        (@errno.windows_ERROR_INVALID_PARAMETER, Unknown),
      ]
    @env_util.Platform::.. => panic()
  }
  for pair in cases {
    let (code, expected) = pair
    assert_true(Kind(code) == expected)
    let err = OsError::from_errno(code, context="check")
    let OsError(kind, raw_code~, context~) = err
    assert_true(kind == expected)
    assert_true(raw_code == code)
    assert_true(context == "check")
  }
}
