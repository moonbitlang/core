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
#external
priv type TimeoutTracker

///|
extern "js" fn install_timeout_tracker() -> TimeoutTracker =
  #| () => {
  #|   const origSetTimeout = globalThis.setTimeout;
  #|   const origClearTimeout = globalThis.clearTimeout;
  #|   const longTimers = new Set();
  #|   const captured = new Set();
  #|   let capturing = false;
  #|   globalThis.setTimeout = (fn, delay, ...args) => {
  #|     let handle;
  #|     handle = origSetTimeout(() => {
  #|       longTimers.delete(handle);
  #|       captured.delete(handle);
  #|       return fn(...args);
  #|     }, delay);
  #|     if (delay >= 500000) longTimers.add(handle);
  #|     if (capturing) captured.add(handle);
  #|     return handle;
  #|   };
  #|   globalThis.clearTimeout = (handle) => {
  #|     longTimers.delete(handle);
  #|     captured.delete(handle);
  #|     return origClearTimeout(handle);
  #|   };
  #|   const countRefed = (set) => {
  #|     let n = 0;
  #|     for (const h of set) {
  #|       if (typeof h?.hasRef !== "function" || h.hasRef()) n++;
  #|     }
  #|     return n;
  #|   };
  #|   return {
  #|     longCount: () => countRefed(longTimers),
  #|     beginCapture: () => {
  #|       captured.clear();
  #|       capturing = true;
  #|     },
  #|     endCapture: () => {
  #|       capturing = false;
  #|     },
  #|     capturedCount: () => countRefed(captured),
  #|     restore: () => {
  #|       globalThis.setTimeout = origSetTimeout;
  #|       globalThis.clearTimeout = origClearTimeout;
  #|     },
  #|   };
  #| }

///|
extern "js" fn TimeoutTracker::long_count(self : TimeoutTracker) -> Int32 =
  #| (tracker) => tracker.longCount()

///|
extern "js" fn TimeoutTracker::begin_capture(self : TimeoutTracker) -> Unit =
  #| (tracker) => tracker.beginCapture()

///|
extern "js" fn TimeoutTracker::end_capture(self : TimeoutTracker) -> Unit =
  #| (tracker) => tracker.endCapture()

///|
extern "js" fn TimeoutTracker::captured_count(self : TimeoutTracker) -> Int32 =
  #| (tracker) => tracker.capturedCount()

///|
extern "js" fn TimeoutTracker::restore(self : TimeoutTracker) -> Unit =
  #| (tracker) => tracker.restore()

///|
async test "Timer::wait cancellation and wake/refresh clear Node.js timeout handles" {
  let tracker = install_timeout_tracker()
  defer tracker.restore()
  assert_eq(tracker.long_count(), 0)
  // Single waiter cancelled via timeout must clear the underlying Node.js Timeout.
  let long_timer = @async.Timer(600_000)
  assert_eq(tracker.long_count(), 0)
  assert_true(@async.with_timeout_opt(20, () => long_timer.wait()) is None)
  assert_eq(tracker.long_count(), 0)
  // Partial cancellation keeps one Timeout handle active until the last waiter cancels.
  @async.with_task_group() <| group => {
    let first = group.spawn(() => {
      ignore(@async.with_timeout_opt(20, () => long_timer.wait()))
    })
    let second = group.spawn(() => long_timer.wait())
    first.wait()
    assert_eq(tracker.long_count(), 1)
    second.cancel()
  }
  assert_eq(tracker.long_count(), 0)
  // Calling `Timer::wait` from an already-cancelled coroutine must not leak a Timeout handle.
  @async.with_task_group() <| group => {
    let task = group.spawn(() => {
      ignore(@async.handle_cancellation(() => @async.sleep(1000)))
      ignore(@async.handle_cancellation(() => long_timer.wait()))
    })
    @async.pause()
    task.cancel()
  }
  assert_eq(tracker.long_count(), 0)
  // `Timer::wake` + same-tick `Timer::refresh` must not schedule a new Timeout handle.
  let short_timer = @async.Timer(50)
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      short_timer.wait()
      tracker.begin_capture()
      short_timer.refresh()
      tracker.end_capture()
      assert_eq(tracker.captured_count(), 0)
    }
    group.spawn_bg() <| () => { short_timer.wait() }
  }
  assert_eq(tracker.captured_count(), 0)
}
