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
async test "basic wait" {
  let log = StringBuilder()
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| root => {
    root.spawn_bg() <| () => {
      for i in 0..<2 {
        @async.sleep(750)
        log <+ "\{(i + 1) * 750}ms tick\n"
      }
    }
    @async.sleep(10)
    let result = @process.run(test_prog, ["750"])
    log <+ "process completed with \{result.exit_code}\n"
  }
  inspect(
    log.to_string(),
    content=(
      #|750ms tick
      #|process completed with 0
      #|1500ms tick
      #|
    ),
  )
}

///|
async test "wait exitcode" {
  let result = @process.run(shell, ["-c", "exit 42"])
  inspect(result.exit_code, content="42")
}

///|
async test "accepted exit code" {
  let test_prog = sleep_prog.wait()
  let args : ReadOnlyArray[String] = ["0", "-exit-code", "42"]
  let result = @process.run(test_prog, args, accepted_exit_code=code => {
    code == 42
  })
  inspect(result.exit_code, content="42")
  try
    @process.run(test_prog, args, accepted_exit_code=code => code == 0)
  catch {
    @process.CommandFailed(code, program~, args~) => {
      inspect(code, content="42")
      inspect(program == test_prog, content="true")
      inspect(args.length(), content="3")
    }
    _ => fail("unexpected error")
  } noraise {
    _ => fail("expected the exit code to be rejected")
  }
}

///|
async test "wait_pid" {
  let log = StringBuilder()
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      for _ in 0..<2 {
        @async.sleep(800)
        log <+ "tick\n"
      }
    }
    let proc = @process.spawn_orphan(test_prog, ["1000", "-exit-code", "42"])
    defer proc.close()
    let exit_code = proc.wait()
    log <+ "process terminated with \{exit_code}\n"
  }
  inspect(
    log.to_string(),
    content=(
      #|tick
      #|process terminated with 42
      #|tick
      #|
    ),
  )
}

///|
async test "spawn without standard handles on Windows" {
  guard @event_loop.platform is Windows else {  }
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  let result = @process.run(spawn, stdout=Collect, stderr=Collect, [
    "-no-stdio", "-orphan", sleep, "0",
  ])
  inspect(result.exit_code, content="0")
  inspect(result.stdout_text().trim(), content="0")
  inspect(result.stderr_text().trim(), content="")
  let result = @process.run(spawn, stdout=Collect, stderr=Collect, [
    "-no-stdio", "-orphan", sleep, "0", "-print-after-sleep", "message",
  ])
  inspect(result.exit_code, content="0")
  inspect(result.stdout_text().trim(), content="1")
  inspect(result.stderr_text().trim(), content="")
}

///|
async test "wait exitcode STILL_ACTIVE" {
  guard @event_loop.platform is Windows else {  }
  // `259` is the special value for `STILL_ACTIVE`,
  // wihch is returned by `GetExitCodeProcess` when the process is still running on Windows.
  // However, 259 can also be a valid exit code,
  // so we should not use it to determine whether the process has exited or not.
  let result = @process.run(shell, ["-c", "exit 259"])
  inspect(result.exit_code, content="259")
}

///|
async test "signal exit code" {
  guard !(@event_loop.platform is Windows) else {  }
  let sleep = sleep_prog.wait()
  @async.with_task_group <| group => {
    let proc = @process.spawn(
      group,
      sleep,
      ["1000", "-use-default-handler"],
      cancel_handler=@process.graceful_cancel(timeout=1000, signal=SIGINT),
    )
    group.spawn_bg(no_wait=true) <| () => {
      @async.sleep(100)
      proc.cancel()
    }
    let exit_code = proc.wait()
    assert_eq(exit_code, -@signal.SIGINT.to_int())
  }
}

///|
async test "wait_pid rejects non-positive pid without reaping other children" {
  let sleep = sleep_prog.wait()
  @async.with_task_group <| group => {
    let child = @process.spawn(group, sleep, ["200"])
    let seq = @process.Cmd::sequence([Cmd(sleep, ["200"]), Cmd(sleep, ["0"])]).spawn(
      group,
    )
    assert_eq(seq.pid, 0)
    let err0 = @test.expect_error_async(() => @process.wait_pid(seq.pid))
    assert_true(err0.to_string().contains("@process.wait_pid()"))
    let err_neg1 = @test.expect_error_async(() => @process.wait_pid(-1))
    assert_true(err_neg1.to_string().contains("@process.wait_pid()"))
    let err_neg_pgid = @test.expect_error_async(() => {
      @process.wait_pid(-child.pid)
    })
    assert_true(err_neg_pgid.to_string().contains("@process.wait_pid()"))
    inspect(child.wait(), content="0")
    inspect(seq.wait(), content="0")
  }
}
