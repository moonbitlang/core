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
let cat : @async.Lazy[String] = Lazy(() => @test_util.build_test_program("cat"))

///|
#cfg(any(target="native", target="wasm"))
let concurrent_stdio_write : @async.Lazy[String] = Lazy(() => {
  @test_util.build_test_program("concurrent_stdio_write")
})

///|
#cfg(any(target="native", target="wasm"))
let stdio_kind : @async.Lazy[String] = Lazy(() => {
  @test_util.build_test_program("stdio_kind")
})

///|
#cfg(any(target="native", target="wasm"))
async test "redirect_file" {
  let cat = cat.wait()
  let out_file = "_build/stdio_file_test"
  let result = @process.run(
    cat,
    [],
    stdin=FromFile("moon.mod"),
    stdout=ToFile(out_file),
  )
  inspect(result.exit_code, content="0")
  assert_eq(@fs.read_binary(out_file), @fs.read_binary("moon.mod"))
}

///|
#cfg(any(target="native", target="wasm"))
async test "redirect pipe" {
  @async.with_task_group() <| group => {
    let cat = cat.wait()
    let child = @process.spawn(
      group,
      cat,
      [],
      stdin=FeedFromParent,
      stdout=Collect,
    )
    group.spawn_bg() <| () => {
      defer child.stdin.close()
      child.stdin.write(b"abcd\n")
      @async.sleep(50)
      child.stdin.write(b"defg\n")
    }
    defer child.stdout.close()
    inspect(
      child.stdout.text.read_all(),
      content=(
        #|abcd
        #|defg
        #|
      ),
    )
    inspect(child.wait(), content="0")
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "stdio cancel" {
  let cat = cat.wait()
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      cat,
      ["-timeout", "500"],
      stdin=FeedFromParent,
      stdout=Collect,
      stderr=Collect,
    )
    defer child.stdin.close()
    defer child.stdout.close()
    defer child.stderr.close()
    child.stdin.write(b"abcd")
    debug_inspect(
      child.stdout.text.read(),
      content=(
        #|Some("abcd")
      ),
    )
    @async.sleep(750)
    assert_eq(child.stdout.text.read_all(), "")
    inspect(
      child.stderr.text.read_all().trim(chars="\r\n"),
      content="TimeoutError",
    )
    inspect(child.wait(), content="1")
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "stdout and stderr are the same" {
  let cat = cat.wait()
  @async.with_task_group <| group => {
    let child = @process.spawn(
      group,
      cat,
      [],
      stdin=FeedFromParent,
      stdout=Collect,
      stderr=DuplicateStdout,
    )
    defer child.stdout.close()
    {
      defer child.stdin.close()
      child.stdin.write(b"abcd")
    }
    inspect(
      child.stdout.text.read_all(),
      content=(
        #|abcd
      ),
    )
  }
}

///|
#cfg(any(target="native", target="wasm"))
async test "concurrent stdio write" {
  let prog = concurrent_stdio_write.wait()
  let result = @process.run(prog, [], stdout=Collect, stderr=Collect)
  inspect(result.exit_code, content="0")
  inspect(
    result.stdout_text().iter().filter(c => c is 'a').count(),
    content="100",
  )
  inspect(
    result.stdout_text().iter().filter(c => c is 'b').count(),
    content="100",
  )
  inspect(
    result.stderr_text().iter().filter(c => c is 'a').count(),
    content="100",
  )
  inspect(
    result.stderr_text().iter().filter(c => c is 'b').count(),
    content="100",
  )
}

///|
#cfg(any(target="native", target="wasm"))
async test "stdio kind" {
  let prog = stdio_kind.wait()
  let result = @process.run(
    prog,
    [],
    stdin=FromFile("moon.mod"),
    stdout=Collect,
    stderr=Discard,
  )
  inspect(result.exit_code, content="0")
  inspect(
    result.stdout_text().trim(),
    content="stdin=Regular stdout=Pipe stderr=CharDevice",
  )
  let out_file = "_build/stdio_kind_out"
  let result = @process.run(
    prog,
    [],
    stdin=Empty,
    stdout=ToFile(out_file),
    stderr=DuplicateStdout,
  )
  inspect(result.exit_code, content="0")
  inspect(
    @fs.read_text(out_file).trim(),
    content="stdin=CharDevice stdout=Regular stderr=Regular",
  )
}

///|
#cfg(any(target="native", target="wasm"))
test "stdio kind sync" {
  let stdin_kind : @fs.FileKind = @stdio.stdin.kind()
  let stdout_kind : @fs.FileKind = @stdio.stdout.kind()
  let stderr_kind : @fs.FileKind = @stdio.stderr.kind()
  assert_false(stdin_kind is Unknown)
  assert_false(stdout_kind is Unknown)
  assert_false(stderr_kind is Unknown)
}
