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
test "killed_by_signal keeps first signal" {
  @debug.debug_inspect(killed_by_signal(), content="None")
  let mut observed_during_cancel : Int32? = None
  let result : Result[Unit, Error] = Ok(
    with_event_loop(() => {
      @debug.debug_inspect(killed_by_signal(), content="None")
      @async.pause()
      guard! curr_loop.val is Some(evloop)
      if SIGWINCH >= 0 {
        evloop.handle_completed_job(SIGWINCH | (1 << 31))
        @debug.debug_inspect(killed_by_signal(), content="None")
      }
      let first_sig = 2
      let second_sig = 15
      evloop.handle_completed_job(first_sig | (1 << 31))
      evloop.handle_completed_job(second_sig | (1 << 31))
      @debug.debug_inspect(killed_by_signal(), content="Some(2)")
      let res = @async.handle_cancellation(() => @async.sleep(10_000))
      inspect(res is None, content="true")
      observed_during_cancel = killed_by_signal()
    }),
  ) catch {
    err => Err(err)
  }
  @debug.debug_inspect(observed_during_cancel, content="Some(2)")
  @debug.debug_inspect(killed_by_signal(), content="None")
  guard result is Err(KilledBySignal(sig)) else {
    fail("expected KilledBySignal")
  }
  inspect(sig, content="2")
}

///|
test "set_global_cancellation_signals defers before loop and persists across loops" {
  let prev = global_cancellation_signals.val
  defer {
    global_cancellation_signals.val = prev
  }
  let sig0 = all_signals[0]
  let sig1 = if all_signals[1] >= 0 { all_signals[1] } else { all_signals[0] }
  set_global_cancellation_signals([sig0])
  @debug.debug_inspect(global_signal_handler_started.val, content="false")
  @debug.debug_inspect(curr_loop.val is None, content="true")
  guard global_cancellation_signals.val is Some(saved) && saved == [sig0] else {
    fail("expected configured signal to be saved before event loop")
  }
  with_event_loop(() => {
    @debug.debug_inspect(global_signal_handler_started.val, content="true")
    guard global_cancellation_signals.val is Some(in_loop1) &&
      in_loop1 == [sig0] else {
      fail("expected saved signal inside first event loop")
    }
  })
  @debug.debug_inspect(global_signal_handler_started.val, content="false")
  @debug.debug_inspect(curr_loop.val is None, content="true")
  guard global_cancellation_signals.val is Some(after_loop1) &&
    after_loop1 == [sig0] else {
    fail("expected saved signal preserved after first event loop")
  }
  let killed : Result[Unit, Error] = Ok(
    with_event_loop(() => {
      @debug.debug_inspect(global_signal_handler_started.val, content="true")
      guard global_cancellation_signals.val is Some(in_loop2) &&
        in_loop2 == [sig0] else {
        fail("expected saved signal preserved in second event loop")
      }
      set_global_cancellation_signals([sig1])
      guard global_cancellation_signals.val is Some(updated) &&
        updated == [sig1] else {
        fail("expected mid-loop signal update to take effect immediately")
      }
      @async.pause()
      guard! curr_loop.val is Some(evloop)
      evloop.handle_completed_job(2 | (1 << 31))
      ignore(@async.handle_cancellation(() => @async.sleep(10_000)))
    }),
  ) catch {
    err => Err(err)
  }
  guard killed is Err(KilledBySignal(2)) else {
    fail("expected KilledBySignal(2)")
  }
  @debug.debug_inspect(global_signal_handler_started.val, content="false")
  @debug.debug_inspect(curr_loop.val is None, content="true")
  guard global_cancellation_signals.val is Some(after_loop2) &&
    after_loop2 == [sig1] else {
    fail("expected mid-loop signal update preserved after loop exit")
  }
  set_global_cancellation_signals([sig0])
  @debug.debug_inspect(global_signal_handler_started.val, content="false")
  with_event_loop(() => {
    @debug.debug_inspect(global_signal_handler_started.val, content="true")
    guard global_cancellation_signals.val is Some(in_loop3) &&
      in_loop3 == [sig0] else {
      fail("expected post-loop signal update applied in third event loop")
    }
  })
  @debug.debug_inspect(global_signal_handler_started.val, content="false")
}
