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
#cfg(all(target="native", not(platform="windows")))
#borrow(path)
extern "C" fn watch_test_mkfifo(
  path : @os_string.OsString,
  mode : Int32,
) -> Int32 = "mkfifo"

///|
#cfg(all(target="native", not(platform="windows")))
async test "watch directory containing FIFO does not hang" {
  let path = "_build/watch_fifo_test"
  @fs.remove(path, recursive=true, allow_missing=true)
  @fs.mkdir(path, recursive=true)
  defer @fs.remove(path, recursive=true, allow_missing=true)

  let fifo = "\{path}/pipe.fifo"
  if watch_test_mkfifo(@os_string.from_string(fifo), 0o644) < 0 {
    @os_error.check_errno("mkfifo")
  }

  let watcher = @async.with_timeout(1000, () => @fs.Watcher(path))
  defer watcher.close()

  @fs.write_text("\{path}/note.txt", "hello")
  debug_inspect(
    @async.with_timeout(1000, () => watcher.wait()),
    content="[Create(\"note.txt\")]",
  )

  @fs.remove(fifo)
  debug_inspect(
    @async.with_timeout(1000, () => watcher.wait()),
    content="[Remove(\"pipe.fifo\")]",
  )
}
