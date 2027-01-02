// Copyright 2027 International Digital Economy Academy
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
let wasm_cat : @async.Lazy[String] = Lazy(() => {
  @test_util.build_wasm_test_program("cat")
})

///|
let wasm_concurrent_stdio_write : @async.Lazy[String] = Lazy(() => {
  @test_util.build_wasm_test_program("concurrent_stdio_write")
})

///|
async test "stdio kind" {
  let prog = @test_util.build_wasm_test_program("stdio_kind")
  let result = @process.run(
    "moonrun",
    [prog, "file-to-pipe"],
    stdin=FromFile("moon.mod"),
    stdout=Collect,
    stderr=Discard,
  )
  inspect(result.exit_code, content="0")
  let out_file = "_build/stdio_kind_out_wasm"
  defer @fs.remove(out_file, allow_missing=true)
  let result = @process.run(
    "moonrun",
    [prog, "duplicate-stdout"],
    stdin=Empty,
    stdout=ToFile(out_file),
    stderr=DuplicateStdout,
  )
  inspect(result.exit_code, content="0")
}

///|
async test "redirect_file" {
  let cat = wasm_cat.wait()
  let out_file = "_build/stdio_file_test_wasm"
  let result = @process.run(
    "moonrun",
    [cat],
    stdin=FromFile("moon.mod"),
    stdout=ToFile(out_file),
  )
  inspect(result.exit_code, content="0")
  assert_eq(@fs.read_binary(out_file), @fs.read_binary("moon.mod"))
}

///|
async test "redirect pipe" {
  @async.with_task_group() <| group => {
    let cat = wasm_cat.wait()
    let child = @process.spawn(
      group,
      "moonrun",
      [cat],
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
async test "stdio cancel" {
  let cat = wasm_cat.wait()
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      "moonrun",
      [cat, "-timeout", "500"],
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
async test "stdout and stderr are the same" {
  let cat = wasm_cat.wait()
  @async.with_task_group <| group => {
    let child = @process.spawn(
      group,
      "moonrun",
      [cat],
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
async test "concurrent stdio write" {
  let prog = wasm_concurrent_stdio_write.wait()
  let result = @process.run("moonrun", [prog], stdout=Collect, stderr=Collect)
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
