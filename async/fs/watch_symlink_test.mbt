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
#cfg(any(target="native", target="wasm"))
async test "watch symlink to watched file does not corrupt or unwatch target" {
  // Wasm detects the host platform at runtime via `@event_loop.platform`.
  guard !(@event_loop.platform is Windows) else { return }
  let path = "_build/watch_symlink_file_test"
  @fs.remove(path, recursive=true, allow_missing=true)
  @fs.mkdir(path, recursive=true)
  defer @fs.remove(path, recursive=true, allow_missing=true)
  guard! @env.current_dir() is Some(cwd)

  @fs.write_text("\{path}/real.txt", "v1")
  @fs.symlink("\{path}/link.txt", target="\{cwd}/\{path}/real.txt")

  let watcher = @fs.Watcher(path)
  defer watcher.close()

  async fn wait() {
    @async.with_timeout(1000, () => watcher.wait())
  }

  @fs.write_text("\{path}/real.txt", "v2", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"real.txt\")]")

  @fs.remove("\{path}/link.txt")
  debug_inspect(wait(), content="[Remove(\"link.txt\")]")

  // `real.txt` must remain watched after removing the symlink pointing to it
  @fs.write_text("\{path}/real.txt", "v3", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"real.txt\")]")

  // Adding a symlink after watcher start must also leave `real.txt` intact
  @fs.symlink("\{path}/link2.txt", target="\{cwd}/\{path}/real.txt")
  debug_inspect(wait(), content="[Create(\"link2.txt\")]")

  @fs.write_text("\{path}/real.txt", "v4", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"real.txt\")]")

  @fs.remove("\{path}/link2.txt")
  debug_inspect(wait(), content="[Remove(\"link2.txt\")]")

  @fs.write_text("\{path}/real.txt", "v5", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"real.txt\")]")
}

///|
#cfg(any(target="native", target="wasm"))
async test "watch symlink to watched directory does not overwrite directory mask" {
  guard !(@event_loop.platform is Windows) else { return }
  let path = "_build/watch_symlink_dir_test"
  @fs.remove(path, recursive=true, allow_missing=true)
  @fs.mkdir("\{path}/real_dir", recursive=true)
  defer @fs.remove(path, recursive=true, allow_missing=true)
  guard! @env.current_dir() is Some(cwd)
  @fs.write_text("\{path}/real_dir/a.txt", "a")

  let watcher = @fs.Watcher(path)
  defer watcher.close()

  async fn wait() {
    @async.with_timeout(1000, () => watcher.wait())
  }

  @fs.symlink("\{path}/link_dir", target="\{cwd}/\{path}/real_dir")
  debug_inspect(wait(), content="[Create(\"link_dir\")]")

  @fs.write_text("\{path}/real_dir/b.txt", "b")
  debug_inspect(wait(), content="[Create(\"real_dir/b.txt\")]")

  @fs.write_text("\{path}/real_dir/b.txt", "b2", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"real_dir/b.txt\")]")

  @fs.remove("\{path}/link_dir")
  debug_inspect(wait(), content="[Remove(\"link_dir\")]")

  @fs.write_text("\{path}/real_dir/c.txt", "c")
  debug_inspect(wait(), content="[Create(\"real_dir/c.txt\")]")
}

///|
#cfg(any(target="native", target="wasm"))
async test "watch broken symlink and external symlink" {
  guard !(@event_loop.platform is Windows) else { return }
  let base = "_build/watch_symlink_broken_test"
  let watched = "\{base}/watched"
  @fs.remove(base, recursive=true, allow_missing=true)
  @fs.mkdir(watched, recursive=true)
  defer @fs.remove(base, recursive=true, allow_missing=true)
  guard! @env.current_dir() is Some(cwd)
  @fs.write_text("\{base}/outside.txt", "out1")

  let watcher = @fs.Watcher(watched)
  defer watcher.close()

  async fn wait() {
    @async.with_timeout(1000, () => watcher.wait())
  }

  @fs.symlink("\{watched}/broken", target="\{cwd}/\{base}/does_not_exist")
  debug_inspect(wait(), content="[Create(\"broken\")]")

  @fs.remove("\{watched}/broken")
  debug_inspect(wait(), content="[Remove(\"broken\")]")

  @fs.symlink("\{watched}/ext_link", target="\{cwd}/\{base}/outside.txt")
  debug_inspect(wait(), content="[Create(\"ext_link\")]")

  @fs.write_text("\{base}/outside.txt", "out2", create_mode=OpenExisting)
  assert_true(@async.with_timeout_opt(200, () => watcher.wait()) is None)

  @fs.remove("\{watched}/ext_link")
  debug_inspect(wait(), content="[Remove(\"ext_link\")]")
}

///|
#cfg(any(target="native", target="wasm"))
async test "watch symlink root follows directory and rejects file symlink" {
  guard !(@event_loop.platform is Windows) else { return }
  let base = "_build/watch_symlink_root_test"
  let real_dir = "\{base}/real_dir"
  let real_file = "\{base}/real_file.txt"
  let link_dir = "\{base}/link_dir"
  let link_file = "\{base}/link_file.txt"
  @fs.remove(base, recursive=true, allow_missing=true)
  @fs.mkdir(real_dir, recursive=true)
  defer @fs.remove(base, recursive=true, allow_missing=true)
  guard! @env.current_dir() is Some(cwd)
  @fs.write_text(real_file, "hello")
  @fs.symlink(link_dir, target="\{cwd}/\{real_dir}")
  @fs.symlink(link_file, target="\{cwd}/\{real_file}")

  assert_true(
    @test.expect_error_async(() => {
      let w = @fs.Watcher(link_file)
      w.close()
    })
    is @os_error.OsError(NotDirectory, ..),
  )

  let watcher = @fs.Watcher(link_dir)
  defer watcher.close()

  async fn wait() {
    @async.with_timeout(1000, () => watcher.wait())
  }

  @fs.write_text("\{real_dir}/a.txt", "v1")
  debug_inspect(wait(), content="[Create(\"a.txt\")]")

  @fs.write_text("\{link_dir}/a.txt", "v2", create_mode=OpenExisting)
  debug_inspect(wait(), content="[Modify(\"a.txt\")]")

  @fs.remove("\{real_dir}/a.txt")
  debug_inspect(wait(), content="[Remove(\"a.txt\")]")
}

///|
#cfg(any(target="native", target="wasm"))
async test "watch bulk deletion of watched files does not raise EINVAL" {
  let path = "_build/watch_bulk_delete_test"
  @fs.remove(path, recursive=true, allow_missing=true)
  @fs.mkdir(path, recursive=true)
  defer @fs.remove(path, recursive=true, allow_missing=true)

  let n = 64
  for i in 0..<n {
    @fs.write_text("\{path}/f_\{i}.txt", "data")
  }
  let watcher = @fs.Watcher(path)
  defer watcher.close()

  for i in 0..<n {
    @fs.write_text("\{path}/f_\{i}.txt", "mod", create_mode=OpenExisting)
    @fs.remove("\{path}/f_\{i}.txt")
  }
  let events = @async.with_timeout(2000, () => watcher.wait())
  assert_eq(events.length(), n)
  for event in events {
    assert_true(event is Remove(_))
  }
}
