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
