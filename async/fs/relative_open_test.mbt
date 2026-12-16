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
async test "relative open" {
  let old_path = "_build/relative_open_test"
  let new_path = "_build/relative_open_test_renamed"
  @fs.mkdir(old_path)
  defer @fs.remove(old_path, allow_missing=true, recursive=true)
  defer @fs.remove(new_path, allow_missing=true, recursive=true)
  @fs.write_text("\{old_path}/file", "abcd")
  let dir = @fs.opendir(old_path)
  defer dir.close()
  json_inspect(dir.read_all(), content=["file"])
  @fs.rename(old_path, new_path)
  match @test.expect_error_async(() => @fs.read_text("\{old_path}/file")) {
    @os_error.OsError(NotFound, ..) => ()
    err =>
      raise Failure("incorrect error when accessing out-dated old path: \{err}")
  }
  inspect(@fs.read_text("\{new_path}/file"), content="abcd")
  let file = dir.open("file", mode=ReadOnly)
  defer file.close()
  inspect(file.text.read_all(), content="abcd")
}

///|
async test "relative remove" {
  let old_path = "_build/relative_remove_test"
  let new_path = "_build/relative_remove_test_renamed"
  @fs.mkdir(old_path)
  defer @fs.remove(old_path, allow_missing=true, recursive=true)
  defer @fs.remove(new_path, allow_missing=true, recursive=true)
  @fs.write_text("\{old_path}/file", "abcd")
  let dir = @fs.opendir(old_path)
  defer dir.close()
  json_inspect(dir.read_all(), content=["file"])
  @fs.rename(old_path, new_path)
  match @test.expect_error_async(() => @fs.read_text("\{old_path}/file")) {
    @os_error.OsError(NotFound, ..) => ()
    err =>
      raise Failure("incorrect error when accessing out-dated old path: \{err}")
  }
  inspect(@fs.read_text("\{new_path}/file"), content="abcd")
  dir.remove("file")
  assert_false(@fs.exists("\{new_path}/file"))
}

///|
async test "closed Directory::open and Directory::remove do not touch CWD" {
  let dir_path = "_build/closed_dir_cwd_guard_dir"
  let victim = "_build/closed_dir_cwd_victim.txt"
  let create_victim = "_build/closed_dir_cwd_create_victim.txt"
  @fs.remove(dir_path, recursive=true, allow_missing=true)
  @fs.remove(victim, allow_missing=true)
  @fs.remove(create_victim, allow_missing=true)
  @fs.mkdir(dir_path, recursive=true)
  @fs.write_text(victim, "keep")
  defer @fs.remove(dir_path, recursive=true, allow_missing=true)
  defer @fs.remove(victim, allow_missing=true)
  defer @fs.remove(create_victim, allow_missing=true)

  let dir = @fs.opendir(dir_path)
  dir.close()

  assert_true(
    @test.expect_error_async(() => dir.open(victim, mode=ReadOnly))
    is @os_error.OsError(_),
  )
  assert_true(
    @test.expect_error_async(() => {
      dir.open(create_victim, mode=WriteOnly, create_mode=CreateNew)
    })
    is @os_error.OsError(_),
  )
  assert_false(@fs.exists(create_victim))

  assert_true(
    @test.expect_error_async(() => dir.remove(victim)) is @os_error.OsError(_),
  )
  assert_true(
    @test.expect_error_async(() => dir.remove(victim, allow_missing=true))
    is @os_error.OsError(_),
  )
  assert_true(
    @test.expect_error_async(() => {
      dir.remove("_build/closed_dir_nonexistent", allow_missing=true)
    })
    is @os_error.OsError(_),
  )
  assert_true(@fs.exists(victim))
  inspect(@fs.read_text(victim), content="keep")
}

///|
async test "closed File::as_dir raises OsError instead of wrapping invalid_fd" {
  let dir_path = "_build/closed_file_as_dir_test"
  @fs.remove(dir_path, recursive=true, allow_missing=true)
  @fs.mkdir(dir_path, recursive=true)
  defer @fs.remove(dir_path, recursive=true, allow_missing=true)

  let dir_file = @fs.open(dir_path, mode=ReadOnly)
  guard! dir_file.kind() is Directory
  dir_file.close()
  assert_true(
    @test.expect_error(() => dir_file.as_dir()) is @os_error.OsError(_),
  )
}
