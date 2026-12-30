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
/// Create a pair of pipes and register them with the event loop.
/// Whether the read end or the write end uses asynchronous IO can be configured separately.
pub fn pipe(
  read_end_is_async~ : Bool,
  write_end_is_async~ : Bool,
  context~ : String,
) -> (IoHandle, IoHandle) raise {
  let (r, w) = @fd_util.pipe(read_end_is_async~, write_end_is_async~, context~)
  let r = {
    errdefer @fd_util.close(w, kind=Pipe, context~)
    IoHandle::from_fd(r, kind=Pipe, is_async=read_end_is_async)
  }
  errdefer r.close()
  let w = IoHandle::from_fd(w, kind=Pipe, is_async=write_end_is_async)
  (r, w)
}
