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
test "Node unsupported-operation aliases" {
  @debug.debug_inspect(
    (kind_from_node_name("ENOTSUP"), kind_from_node_name("EOPNOTSUPP")),
    content=(
      #|(OperationNotSupported, OperationNotSupported)
    ),
  )
}

///|
test "Node error name classification" {
  @debug.debug_inspect(
    (
      kind_from_node_name("ENOENT"),
      kind_from_node_name("EEXIST"),
      kind_from_node_name("EACCES"),
      kind_from_node_name("ENOTDIR"),
      kind_from_node_name("ECONNREFUSED"),
      kind_from_node_name("ENOTSUP"),
      kind_from_node_name("EOPNOTSUPP"),
      kind_from_node_name("ENOTEMPTY"),
      kind_from_node_name("EPERM"),
      kind_from_node_name("EBADF"),
      kind_from_node_name(""),
      kind_from_node_name("UNKNOWN"),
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
      #|  Unknown,
      #|)
    ),
  )
}
