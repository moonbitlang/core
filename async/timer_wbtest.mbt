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
test "Timer::wait cancellation detaches timer when last waiter leaves" {
  @event_loop.with_event_loop() <| () => {
    let timer = Timer(10_000)
    assert_true(timer.state is Detached)
    assert_true(timer.waiters.is_empty())
    assert_true(with_timeout_opt(20, () => timer.wait()) is None)
    assert_true(timer.state is Detached)
    assert_true(timer.waiters.is_empty())
    // With two waiters, cancelling only the first keeps the timer Running,
    // and cancelling the second detaches it.
    with_task_group() <| group => {
      let first = group.spawn(() => {
        ignore(with_timeout_opt(20, () => timer.wait()))
      })
      let second = group.spawn(() => timer.wait())
      first.wait()
      assert_true(timer.state is Running(_))
      inspect(timer.waiters.length(), content="1")
      second.cancel()
    }
    assert_true(timer.state is Detached)
    assert_true(timer.waiters.is_empty())
    // Already-cancelled coroutine calling `Timer::wait` must also leave Detached.
    with_task_group() <| group => {
      let task = group.spawn(() => {
        ignore(handle_cancellation(() => sleep(1000)))
        ignore(handle_cancellation(() => timer.wait()))
      })
      pause()
      task.cancel()
    }
    assert_true(timer.state is Detached)
    assert_true(timer.waiters.is_empty())
  }
}

///|
test "Timer::wake clears waiters before same-tick Timer::refresh" {
  @event_loop.with_event_loop() <| () => {
    let timer = Timer(200)
    with_task_group() <| group => {
      group.spawn_bg() <| () => {
        timer.wait()
        timer.refresh()
        assert_true(timer.waiters.is_empty())
        assert_true(timer.state is Detached)
      }
      group.spawn_bg(() => timer.wait())
    }
    assert_true(timer.waiters.is_empty())
    assert_true(timer.state is Detached)
    // Also test direct same-tick wake + refresh while a waiter has not yet run defer.
    with_task_group() <| group => {
      group.spawn_bg(() => timer.wait())
      pause()
      inspect(timer.waiters.length(), content="1")
      assert_true(timer.state is Running(_))
      timer.wake(Terminated)
      timer.refresh()
      assert_true(timer.waiters.is_empty())
      assert_true(timer.state is Detached)
    }
    // Subsequent wait on the refreshed timer must observe the refreshed duration.
    let refreshed_at = now()
    timer.wait()
    assert_true(now() - refreshed_at >= 150)
  }
}
