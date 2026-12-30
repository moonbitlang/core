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
test "Timer::wait cancellation cleans up event loop timer" {
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let timer = @async.Timer(10_000)
    assert_true(@async.with_timeout_opt(20, () => timer.wait()) is None)
    inspect(evloop.timers.length(), content="0")
    inspect(evloop.get_next_timeout(), content="-1")
    // Partial cancellation with a second active waiter keeps the timer registered,
    // then cancelling the second waiter removes it.
    @async.with_task_group() <| group => {
      let first = group.spawn(() => {
        ignore(@async.with_timeout_opt(20, () => timer.wait()))
      })
      let second = group.spawn(() => timer.wait())
      first.wait()
      inspect(evloop.timers.length(), content="1")
      second.cancel()
    }
    inspect(evloop.timers.length(), content="0")
    inspect(evloop.get_next_timeout(), content="-1")
    // Calling `Timer::wait` from an already-cancelled coroutine must not leak a timer.
    @async.with_task_group() <| group => {
      let task = group.spawn(() => {
        ignore(@async.handle_cancellation(() => @async.sleep(1000)))
        ignore(@async.handle_cancellation(() => timer.wait()))
      })
      @async.pause()
      task.cancel()
    }
    inspect(evloop.timers.length(), content="0")
    inspect(evloop.get_next_timeout(), content="-1")
  })
}

///|
#cfg(any(target="native", target="wasm"))
test "Timer::wait cancellation does not suppress deadlock detection" {
  let prev = deadlock_handler.val
  defer {
    deadlock_handler.val = prev
  }
  let mut deadlock_detected = false
  let mut deadlock_elapsed = -1L
  let wake_jobs : Array[Job] = []
  defer (for job in wake_jobs {
    job.free()
  })
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let timer = @async.Timer(10_000)
    assert_true(@async.with_timeout_opt(20, () => timer.wait()) is None)
    let start = now()
    @async.with_task_group() <| group => {
      let deadlocked_task = group.spawn(() => @coroutine.suspend())
      set_deadlock_handler(_ => {
        deadlock_detected = true
        deadlock_elapsed = now() - start
        deadlocked_task.cancel()
        // Wake `wait_for_event(timeout=-1)` without incrementing `blocked_tasks`.
        let wake_job_id = evloop.job_id
        evloop.job_id += 1
        let wake_job = Job::sleep(10)
        wake_jobs.push(wake_job)
        evloop.running_workers[wake_job_id] = Worker::spawn(
          wake_job_id, wake_job,
        )
      })
    }
  })
  assert_true(deadlock_detected)
  assert_true(deadlock_elapsed >= 0 && deadlock_elapsed < 1000)
}

///|
#cfg(any(target="native", target="wasm"))
test "Timer::wake + same-tick Timer::refresh leaves zero active event loop timers" {
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let timer = @async.Timer(50)
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        timer.wait()
        timer.refresh()
        inspect(evloop.timers.length(), content="0")
      }
      group.spawn_bg() <| () => { timer.wait() }
    }
    inspect(evloop.timers.length(), content="0")
    inspect(evloop.get_next_timeout(), content="-1")
  })
}
