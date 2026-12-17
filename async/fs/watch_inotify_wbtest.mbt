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
#cfg(all(any(target="native", target="wasm"), not(platform="windows")))
async test "InotifyWatcher::remove_file handles EINVAL before IN_IGNORED is drained" {
  guard @event_loop.platform is Linux else { return }
  let path = "_build/inotify_einval_wbtest"
  remove(path, recursive=true, allow_missing=true)
  mkdir(path, recursive=true)
  defer remove(path, recursive=true, allow_missing=true)

  let file_path = "\{path}/victim.txt"
  write_text(file_path, "v1")
  let watcher = Watcher(path)
  defer watcher.close()

  let root = watcher.watched[watcher.root_id]
  guard root.children.get("victim.txt") is Some(victim_id) else {
    fail("expected victim.txt in root.children")
  }
  let victim = watcher.watched[victim_id]
  // Unlink the file and immediately invoke `remove_file` synchronously before
  // `InotifyWatcher::process_events` runs to drain `IN_IGNORED`:
  // kernel destroys `wd` on unlink so `inotify_rm_watch` returns EINVAL.
  remove(file_path)
  guard watcher.backend is Some(backend) else { fail("missing backend") }
  backend.remove_file(victim.wd, context="wbtest")
  // Calling mark_as_modified on an already-removed identity must not panic.
  watcher.watched.remove(victim_id)
  watcher.mark_as_modified(victim_id)
}
