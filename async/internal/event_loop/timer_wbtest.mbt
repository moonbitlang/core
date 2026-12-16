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
fn make_expired_timer(
  evloop : EventLoop,
  id : Int32,
  expire_time : Int64,
  fired : Array[Int32],
  self_cancel~ : Bool,
) -> Timer {
  let rec : Array[Timer] = []
  let timer = {
    timer_id: id,
    expire_time,
    callback: () => {
      fired.push(id)
      if self_cancel && rec is [t] {
        t.cancel()
      }
    },
  }
  rec.push(timer)
  evloop.timers.insert(timer)
  timer
}

///|
#cfg(any(target="native", target="wasm"))
test "handle_timers does not double-fire on AVL rotate_l" {
  let fired = []
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let past = now() - 100
    // Insertion order 1, 2, 3, 4 produces tree: 2(left=1, right=3(right=4)).
    // Removing 1 triggers rotate_l(2), which used to make SortedSet::iter() fire 2 twice.
    let _ = make_expired_timer(evloop, 1, past + 1, fired, self_cancel=true)
    let t2 = make_expired_timer(evloop, 2, past + 2, fired, self_cancel=false)
    let _ = make_expired_timer(evloop, 3, past + 3, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 4, past + 4, fired, self_cancel=true)
    evloop.handle_timers()
    inspect(evloop.timers.length(), content="0")
    t2.cancel()
  })
  @json.json_inspect(fired, content=[1, 2, 3, 4])
}

///|
#cfg(any(target="native", target="wasm"))
test "handle_timers does not skip timer on AVL rotate_rl" {
  let fired = []
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let past = now() - 100
    // Insertion order 11, 10, 14, 9, 12, 15, 13 makes removing 9 trigger rotate_rl(11),
    // which used to skip expired timer 12 during SortedSet::iter() traversal.
    let t11 = make_expired_timer(
      evloop,
      11,
      past + 11,
      fired,
      self_cancel=false,
    )
    let _ = make_expired_timer(evloop, 10, past + 10, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 14, past + 14, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 9, past + 9, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 12, past + 12, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 15, past + 15, fired, self_cancel=true)
    let _ = make_expired_timer(evloop, 13, past + 13, fired, self_cancel=true)
    evloop.handle_timers()
    inspect(evloop.timers.length(), content="0")
    t11.cancel()
  })
  @json.json_inspect(fired, content=[9, 10, 11, 12, 13, 14, 15])
}

///|
#cfg(any(target="native", target="wasm"))
test "handle_timers handles cancellation, immediate additions, and future timers" {
  let fired : Array[String] = []
  with_event_loop(() => {
    guard! curr_loop.val is Some(evloop)
    let past = now() - 100
    let future = Timer::new(10_000, () => fired.push("future-initial"))
    let cancelled_during_cb = make_expired_timer(
      evloop,
      20,
      past + 20,
      [],
      self_cancel=true,
    )
    let cancelled_box : Array[Timer] = [cancelled_during_cb]
    let added_future : Array[Timer] = []
    let t1 = {
      timer_id: 10,
      expire_time: past + 10,
      callback: () => {
        fired.push("t1")
        if cancelled_box is [c] {
          c.cancel()
        }
        added_future.push(Timer::new(10_000, () => fired.push("future-added")))
        let immediate = {
          timer_id: 15,
          expire_time: past + 15,
          callback: () => fired.push("immediate"),
        }
        evloop.timers.insert(immediate)
      },
    }
    let t3 = {
      timer_id: 30,
      expire_time: past + 30,
      callback: () => fired.push("t3"),
    }
    evloop.timers.insert(t1)
    evloop.timers.insert(t3)
    evloop.handle_timers()
    inspect(evloop.timers.length(), content="2")
    future.cancel()
    for t in added_future {
      t.cancel()
    }
    inspect(evloop.timers.length(), content="0")
  })
  @json.json_inspect(fired, content=["t1", "immediate", "t3"])
}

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
