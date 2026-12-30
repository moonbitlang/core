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
