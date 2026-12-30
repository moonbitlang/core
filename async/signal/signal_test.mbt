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
let sleep_prog : @async.Lazy[String] = Lazy(() => {
  @test_util.build_test_program("sleep")
})

///|
async test "cancel with default signal" {
  let test_prog = sleep_prog.wait()
  let log = []
  @async.with_task_group() <| group => {
    let child = @process.spawn(group, test_prog, stdout=Collect, [
      "10000", "-use-default-handler", "-print-after-sleep", "normal exit", "-print-finally",
      "before exit",
    ])
    group.spawn_bg() <| () => {
      defer log.push("process terminates")
      let _ = child.wait()
    }
    group.spawn_bg() <| () => {
      defer child.stdout.close()
      while child.stdout.text.read() is Some(data) {
        let data = data.replace_all(old="\r\n", new="\n").trim()
        log.push("from process: \{data}")
      }
    }
    @async.sleep(500)
    child.cancel()
    log.push("cancelling task running process")
  }
  json_inspect(log, content=[
    "cancelling task running process", "from process: before exit", "process terminates",
  ])
}

///|
// On Windows, `CTRL_C_EVENT` cannot be sent to a single process
#cfg(not(platform="windows"))
async test "cancel with ctrl+c" {
  let test_prog = sleep_prog.wait()
  let log = []
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      test_prog,
      stdout=Collect,
      cancel_handler=@process.graceful_cancel(timeout=5000, signal=SIGINT),
      [
        "10000", "-use-default-handler", "-print-after-sleep", "normal exit", "-print-finally",
        "before exit",
      ],
    )
    group.spawn_bg() <| () => {
      defer log.push("process terminates")
      let _ = child.wait()
    }
    group.spawn_bg() <| () => {
      defer child.stdout.close()
      while child.stdout.text.read() is Some(data) {
        let data = data.replace_all(old="\r\n", new="\n").trim()
        log.push("from process: \{data}")
      }
    }
    @async.sleep(500)
    child.cancel()
    log.push("cancelling task running process")
  }
  json_inspect(log, content=[
    "cancelling task running process", "from process: before exit", "process terminates",
  ])
}

///|
// On Windows, `CTRL_CLOSE_EVENT` cannot be sent programmatically
#cfg(not(platform="windows"))
async test "cancel with SIGHUP" {
  let test_prog = sleep_prog.wait()
  let log = []
  @async.with_task_group() <| group => {
    let child = @process.spawn(
      group,
      test_prog,
      stdout=Collect,
      cancel_handler=@process.graceful_cancel(timeout=5000, signal=SIGHUP),
      [
        "10000", "-use-default-handler", "-print-after-sleep", "normal exit", "-print-finally",
        "before exit",
      ],
    )
    group.spawn_bg() <| () => {
      defer log.push("process terminates")
      let _ = child.wait()
    }
    group.spawn_bg() <| () => {
      defer child.stdout.close()
      while child.stdout.text.read() is Some(data) {
        let data = data.replace_all(old="\r\n", new="\n").trim()
        log.push("from process: \{data}")
      }
    }
    @async.sleep(500)
    child.cancel()
    log.push("cancelling task running process")
  }
  json_inspect(log, content=[
    "cancelling task running process", "from process: before exit", "process terminates",
  ])
}

///|
async test "change cancellation signal set in the middle #1" {
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let proc = @process.spawn(
      group,
      test_prog,
      stdin=FeedFromParent,
      stdout=Collect,
      ["2000", "-wait-on-init", "-print-finally", "before exit"],
    )
    defer proc.stdout.close()
    defer proc.stdin.close()
    @async.sleep(250)
    proc.cancel()
    inspect(proc.stdout.text.read_all().trim(), content="before exit")
  }
}

///|
async test "change cancellation signal set in the middle #2" {
  let test_prog = sleep_prog.wait()
  @async.with_task_group() <| group => {
    let proc = @process.spawn(group, test_prog, stdout=Collect, [
      "2000", "-print-after-init", "init", "-print-finally", "before exit",
    ])
    defer proc.stdout.close()
    guard! proc.stdout.text.read() is Some(msg)
    inspect(msg.trim(), content="init")
    @async.sleep(250)
    proc.cancel()
    inspect(
      proc.stdout.text.read_all().trim(),
      content="received termination signal",
    )
  }
}

///|
fn parse_sigblk_mask(status_output : String) -> UInt64 raise {
  guard status_output.trim().split(":").to_array() is [key, hex_view] &&
    key.trim() == "SigBlk" else {
    fail("unexpected SigBlk output: \{status_output}")
  }
  let mut mask = 0UL
  for c in hex_view.trim() {
    let digit : UInt64 = match c {
      '0'..<='9' => (c.to_int() - '0'.to_int()).to_uint64()
      'a'..<='f' => (c.to_int() - 'a'.to_int() + 10).to_uint64()
      'A'..<='F' => (c.to_int() - 'A'.to_int() + 10).to_uint64()
      _ => fail("invalid hex digit in SigBlk: \{status_output}")
    }
    mask = (mask << 4) | digit
  }
  mask
}

///|
fn sig_bit(sig_num : Int32) -> UInt64 {
  1UL << (sig_num - 1)
}

///|
#cfg(target="native")
const CHECK_PARENT_SIGBLK_MASK : Bool = true

///|
#cfg(target="wasm")
const CHECK_PARENT_SIGBLK_MASK : Bool = false

///|
async fn assert_parent_sigblk_mask(
  tracked_mask : UInt64,
  expected_parent_mask : UInt64,
) -> Unit {
  if CHECK_PARENT_SIGBLK_MASK {
    let parent_res = @process.run(
      "sh",
      ["-c", "grep '^SigBlk:' /proc/$PPID/status"],
      stdout=Collect,
    )
    assert_eq(parent_res.exit_code, 0)
    let parent_mask = parse_sigblk_mask(parent_res.stdout_text())
    assert_eq(parent_mask & tracked_mask, expected_parent_mask)
  }
}

///|
test "set_global_cancellation_signals before with_event_loop keeps child sigmask clean across loops" {
  defer @signal.set_global_cancellation_signals([
    SIGINT,
    SIGTERM,
    SIGHUP,
    SIGBREAK,
  ])
  @signal.set_global_cancellation_signals([SIGINT])
  async fn verify_sigint_loop() -> Unit {
    if @event_loop.platform is Linux {
      let sigint_bit = sig_bit(@signal.SIGINT.to_int())
      let sigterm_bit = sig_bit(@signal.SIGTERM.to_int())
      let sighup_bit = sig_bit(@signal.SIGHUP.to_int())
      let sigwinch_bit = sig_bit(28)
      let tracked_mask = sigint_bit | sigwinch_bit | sigterm_bit | sighup_bit
      let child_res = @process.run(
        "sh",
        ["-c", "grep '^SigBlk:' /proc/self/status"],
        stdout=Collect,
      )
      assert_eq(child_res.exit_code, 0)
      let child_mask = parse_sigblk_mask(child_res.stdout_text())
      assert_eq(child_mask & tracked_mask, 0UL)
      assert_parent_sigblk_mask(tracked_mask, sigint_bit | sigwinch_bit)
    }
    if !(@event_loop.platform is Windows) {
      @async.with_task_group() <| group => {
        let child = @process.spawn(
          group,
          "sleep",
          ["10"],
          cancel_handler=@process.graceful_cancel(timeout=2000, signal=SIGINT),
        )
        @async.sleep(20)
        child.cancel()
        assert_eq(child.wait(), -@signal.SIGINT.to_int())
      }
    }
  }

  @event_loop.with_event_loop(verify_sigint_loop)
  @event_loop.with_event_loop(verify_sigint_loop)
}

///|
test "set_global_cancellation_signals pre-loop delivery persists across second with_event_loop" {
  defer @signal.set_global_cancellation_signals([
    SIGINT,
    SIGTERM,
    SIGHUP,
    SIGBREAK,
  ])
  @signal.set_global_cancellation_signals([SIGTERM])
  @event_loop.with_event_loop(() => @async.sleep(1))
  let loop2_res : Result[Unit, Error] = Ok(
    @event_loop.with_event_loop(() => {
      if !(@event_loop.platform is Windows) {
        ignore(@process.run("sh", ["-c", "kill -TERM $PPID"]))
        @async.sleep(5000)
      }
    }),
  ) catch {
    err => Err(err)
  }
  if !(@event_loop.platform is Windows) {
    match loop2_res {
      Err(@event_loop.KilledBySignal(sig)) =>
        assert_eq(sig, @signal.SIGTERM.to_int())
      Err(err) =>
        fail(
          "expected KilledBySignal(SIGTERM) in second with_event_loop, got \{err}",
        )
      Ok(_) =>
        fail("expected KilledBySignal(SIGTERM) in second with_event_loop")
    }
  } else if loop2_res is Err(err) {
    fail("unexpected error on Windows: \{err}")
  }
}

///|
test "set_global_cancellation_signals updates mid-loop and after loop ends" {
  defer @signal.set_global_cancellation_signals([
    SIGINT,
    SIGTERM,
    SIGHUP,
    SIGBREAK,
  ])
  @signal.set_global_cancellation_signals([SIGINT])
  let loop1_res : Result[Unit, Error] = Ok(
    @event_loop.with_event_loop(() => {
      if @event_loop.platform is Linux {
        let sigint_bit = sig_bit(@signal.SIGINT.to_int())
        let sigterm_bit = sig_bit(@signal.SIGTERM.to_int())
        let sighup_bit = sig_bit(@signal.SIGHUP.to_int())
        let sigwinch_bit = sig_bit(28)
        let tracked_mask = sigint_bit | sigterm_bit | sighup_bit | sigwinch_bit
        assert_parent_sigblk_mask(tracked_mask, sigint_bit | sigwinch_bit)
      }
      @signal.set_global_cancellation_signals([SIGTERM])
      if @event_loop.platform is Linux {
        let sigint_bit = sig_bit(@signal.SIGINT.to_int())
        let sigterm_bit = sig_bit(@signal.SIGTERM.to_int())
        let sighup_bit = sig_bit(@signal.SIGHUP.to_int())
        let sigwinch_bit = sig_bit(28)
        let tracked_mask = sigint_bit | sigterm_bit | sighup_bit | sigwinch_bit
        assert_parent_sigblk_mask(tracked_mask, sigterm_bit | sigwinch_bit)
        let child_res = @process.run(
          "sh",
          ["-c", "grep '^SigBlk:' /proc/self/status"],
          stdout=Collect,
        )
        assert_eq(child_res.exit_code, 0)
        let child_mask = parse_sigblk_mask(child_res.stdout_text())
        assert_eq(child_mask & tracked_mask, 0UL)
      }
      if !(@event_loop.platform is Windows) {
        ignore(@process.run("sh", ["-c", "kill -TERM $PPID"]))
        @async.sleep(5000)
      }
    }),
  ) catch {
    err => Err(err)
  }
  if !(@event_loop.platform is Windows) {
    match loop1_res {
      Err(@event_loop.KilledBySignal(sig)) =>
        assert_eq(sig, @signal.SIGTERM.to_int())
      Err(err) =>
        fail(
          "expected KilledBySignal after mid-loop update to SIGTERM, got \{err}",
        )
      Ok(_) => fail("expected KilledBySignal after mid-loop update to SIGTERM")
    }
  } else if loop1_res is Err(err) {
    fail("unexpected error on Windows: \{err}")
  }
  @signal.set_global_cancellation_signals([SIGHUP])
  @event_loop.with_event_loop(() => {
    if @event_loop.platform is Linux {
      let sigint_bit = sig_bit(@signal.SIGINT.to_int())
      let sigterm_bit = sig_bit(@signal.SIGTERM.to_int())
      let sighup_bit = sig_bit(@signal.SIGHUP.to_int())
      let sigwinch_bit = sig_bit(28)
      let tracked_mask = sigint_bit | sigterm_bit | sighup_bit | sigwinch_bit
      let child_res = @process.run(
        "sh",
        ["-c", "grep '^SigBlk:' /proc/self/status"],
        stdout=Collect,
      )
      assert_eq(child_res.exit_code, 0)
      let child_mask = parse_sigblk_mask(child_res.stdout_text())
      assert_eq(child_mask & tracked_mask, 0UL)
      assert_parent_sigblk_mask(tracked_mask, sighup_bit | sigwinch_bit)
    }
    if !(@event_loop.platform is Windows) {
      @async.with_task_group() <| group => {
        let child = @process.spawn(
          group,
          "sleep",
          ["10"],
          cancel_handler=@process.graceful_cancel(timeout=2000, signal=SIGHUP),
        )
        @async.sleep(20)
        child.cancel()
        assert_eq(child.wait(), -@signal.SIGHUP.to_int())
      }
    }
  })
}
