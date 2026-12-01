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
async test "cancel `@process.run()`" {
  let test_prog = sleep_prog.wait()
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let (r, w) = @process.read_from_process()
    let task = group.spawn(() => {
      defer log <+ "process terminates\n"
      defer w.close()
      @process.run(
        test_prog,
        ["10000", "-print-after-init", "started"],
        stdout=Shared(w),
      )
    })
    defer r.close()
    debug_inspect(
      r.text.read_until("\n"),
      content=(
        #|Some("started")
      ),
    )
    log <+ "cancelling task running process\n"
    task.cancel()
    while r.text.read() is Some(data) {
      let data = data.replace_all(old="\r\n", new="\n")
      log <+ "from process: \{data}"
    }
  }
  inspect(
    log.to_string(),
    content=(
      #|cancelling task running process
      #|from process: received termination signal
      #|process terminates
      #|
    ),
  )
}

///|
async test "cancel process timeout" {
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      test_prog,
      ["-swallow-cancel-signal", "10000"],
      stdout=Collect,
      cancel_handler=@process.graceful_cancel(timeout=500),
    )
    let t_receive_graceful_termination = group.spawn(() => {
      defer child.stdout.close()
      guard! child.stdout.text.read() is Some(data)
      let data = data.trim_end(chars="\r\n")
      let t = @async.now()
      inspect(data, content="received termination signal")
      t
    })
    @async.sleep(500)
    child.cancel()
    match @event_loop.platform {
      Linux | MacOS => inspect(child.wait(), content="-9")
      Windows => inspect(child.wait(), content="1")
      @event_loop.Platform::.. => panic()
    }
    let t_process_terminates = @async.now()
    let t = t_process_terminates - t_receive_graceful_termination.wait()
    inspect((t + 50) / 250, content="2")
  }
}

///|
async test "cancel process hard" {
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      test_prog,
      ["10000"],
      stdout=Collect,
      cancel_handler=@process.hard_cancel(),
    )
    group.spawn_bg() <| () => {
      defer child.stdout.close()
      inspect(child.stdout.text.read_all(), content="")
    }
    @async.sleep(500)
    child.cancel()
    match @event_loop.platform {
      Linux | MacOS => inspect(child.wait(), content="-9")
      Windows => inspect(child.wait(), content="1")
      @event_loop.Platform::.. => panic()
    }
  }
}

///|
async test "rejected exit after cancellation fails wait only" {
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      test_prog,
      ["10000"],
      cancel_handler=@process.hard_cancel(),
      accepted_exit_code=_ => false,
    )
    child.cancel()
    guard @test.expect_error_async(() => child.wait())
      is @process.CommandFailed(_, program~, ..) else {
      fail("unexpected error")
    }
    inspect(program == test_prog, content="true")
  }
}

///|
async test "orphan process" {
  let log = StringBuilder()
  @async.with_task_group() <| group => {
    let proc = @process.spawn_orphan(
      shell,
      ["-c", "\{write_stdout} first; sleep 1; \{write_stdout} second"],
      stdout=Collect,
    )
    let wait_task = group.spawn() <| () => {
      defer log <+ "process terminates\n"
      let _ = proc.wait()
    }
    defer proc.close()
    defer proc.stdout.close()
    inspect(@utf8.decode(proc.stdout.read_exactly(5)), content="first")
    wait_task.cancel()
    log <+ "cancelling task running process\n"
    inspect(proc.stdout.text.read_all(), content="second")
  }
  inspect(
    log.to_string(),
    content=(
      #|cancelling task running process
      #|process terminates
      #|
    ),
  )
}

///|
#cfg(platform="windows")
async test "kill children on hard cancel" {
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  @async.with_task_group <| group => {
    let child = @process.spawn(
      group,
      spawn,
      [sleep, "450", "-print-after-sleep", "after sleep"],
      stdout=Collect,
      cancel_handler=@process.hard_cancel(),
    )
    defer child.stdout.close()
    @async.sleep(300)
    child.cancel()
    inspect(child.stdout.text.read_all().trim(), content="")
  }
}

///|
async test "do not kill orphan children on hard cancel" {
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  @async.with_task_group <| group => {
    let child = @process.spawn(
      group,
      spawn,
      ["-orphan", sleep, "450", "-print-after-sleep", "after sleep"],
      stdout=Collect,
      cancel_handler=@process.hard_cancel(),
    )
    defer child.stdout.close()
    @async.sleep(300)
    child.cancel()
    inspect(child.stdout.text.read_all().trim(), content="after sleep")
  }
}

///|
async test "graceful cancel forwards global cancellation signal" {
  guard !(@event_loop.platform is Windows) else {  }
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  let cases : ReadOnlyArray[(@signal.Signal, String)] = [
    (SIGINT, "SIGINT"),
    (SIGTERM, "SIGTERM"),
    (SIGHUP, "SIGHUP"),
  ]
  for case in cases {
    let (sig, expected) = case
    @async.with_task_group() <| group => {
      let parent = @process.spawn(
        group,
        spawn,
        [sleep, "10000", "-print-after-init", "ready", "-report-signal"],
        stdout=Collect,
        cancel_handler=@process.graceful_cancel(timeout=5000, signal=sig),
      )
      defer parent.stdout.close()
      assert_eq(parent.stdout.text.read_until("\n"), Some("ready"))
      parent.cancel()
      assert_eq(parent.stdout.text.read_all().trim(), expected)
      assert_eq(parent.wait(), -sig.to_int())
    }
  }
}

///|
async test "graceful cancel explicit signal overrides global cancellation signal" {
  guard !(@event_loop.platform is Windows) else {  }
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let parent = @process.spawn(
      group,
      spawn,
      [
        "-cancel-signal", "SIGTERM", sleep, "10000", "-print-after-init", "ready",
        "-report-signal",
      ],
      stdout=Collect,
      cancel_handler=@process.graceful_cancel(timeout=5000, signal=SIGINT),
    )
    defer parent.stdout.close()
    debug_inspect(
      parent.stdout.text.read_until("\n"),
      content=(
        #|Some("ready")
      ),
    )
    parent.cancel()
    inspect(parent.stdout.text.read_all().trim(), content="SIGTERM")
    assert_eq(parent.wait(), -@signal.SIGINT.to_int())
  }
}

///|
async test "graceful cancel keeps first global cancellation signal" {
  guard !(@event_loop.platform is Windows) else {  }
  let spawn = spawn_prog.wait()
  let sleep = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let parent = @process.spawn(
      group,
      spawn,
      [
        "-cancel-timeout", "500", sleep, "10000", "-print-after-init", "ready", "-report-signal",
        "-swallow-cancel-signal",
      ],
      stdout=Collect,
      cancel_handler=@process.graceful_cancel(timeout=5000, signal=SIGINT),
    )
    defer parent.stdout.close()
    debug_inspect(
      parent.stdout.text.read_until("\n"),
      content=(
        #|Some("ready")
      ),
    )
    parent.cancel()
    debug_inspect(
      parent.stdout.text.read_until("\n"),
      content=(
        #|Some("SIGINT")
      ),
    )
    let kill_result = @process.run("kill", ["-s", "TERM", "\{parent.pid}"])
    inspect(kill_result.exit_code, content="0")
    inspect(parent.stdout.text.read_all().trim(), content="")
    assert_eq(parent.wait(), -@signal.SIGINT.to_int())
  }
}
