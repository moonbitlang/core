// Copyright 2027 International Digital Economy Academy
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
async test "put after closed" {
  let q = @async.Queue(kind=Unbounded)
  q.close()
  debug_inspect(
    @test.expect_error_async(() => q.put(42)),
    content="QueueAlreadyClosed",
  )
  debug_inspect(
    @test.expect_error_async(() => q.try_put(42)),
    content="QueueAlreadyClosed",
  )
}

///|
async test "get after closed" {
  let q = @async.Queue(kind=Unbounded)
  q.put(42)
  q.close()
  debug_inspect(q.get(), content="42")
  debug_inspect(
    @test.expect_error_async(() => q.get()),
    content="QueueAlreadyClosed",
  )
}

///|
async test "try_get after closed" {
  let q = @async.Queue(kind=Unbounded)
  q.put(42)
  q.close()
  debug_inspect(q.try_get(), content="Some(42)")
  debug_inspect(
    @test.expect_error_async(() => q.try_get()),
    content="QueueAlreadyClosed",
  )
}

///|
async test "get after hard close" {
  let q = @async.Queue(kind=Unbounded)
  q.put(42)
  q.close(clear=true)
  debug_inspect(
    @test.expect_error_async(() => q.get()),
    content="QueueAlreadyClosed",
  )
}

///|
async test "try_get after hard close" {
  let q = @async.Queue(kind=Unbounded)
  q.put(42)
  q.close(clear=true)
  debug_inspect(
    @test.expect_error_async(() => q.try_get()),
    content="QueueAlreadyClosed",
  )
}

///|
async test "close with blocking put" {
  let q = @async.Queue(kind=Blocking(1))
  q.put(1)
  @async.with_task_group() <| group => {
    let start = @async.now()
    group.spawn_bg() <| () => {
      @async.sleep(300)
      q.close()
    }
    debug_inspect(
      @test.expect_error_async(() => q.put(2)),
      content="QueueAlreadyClosed",
    )
    let now = @async.now()
    let duration = (now + 50 - start) / 300
    inspect(duration, content="1")
  }
}

///|
async test "close zero buffered with blocking put" {
  let q = @async.Queue(kind=Blocking(0))
  @async.with_task_group() <| group => {
    let start = @async.now()
    group.spawn_bg() <| () => {
      @async.sleep(300)
      q.close()
    }
    debug_inspect(
      @test.expect_error_async(() => q.put(2)),
      content="QueueAlreadyClosed",
    )
    let now = @async.now()
    let duration = (now + 50 - start) / 300
    inspect(duration, content="1")
  }
}

///|
async test "close with blocking get" {
  let q : @aqueue.Queue[Int32] = Queue(kind=Unbounded)
  @async.with_task_group() <| group => {
    let start = @async.now()
    group.spawn_bg() <| () => {
      @async.sleep(300)
      q.close()
    }
    debug_inspect(
      @test.expect_error_async(() => q.get()),
      content="QueueAlreadyClosed",
    )
    let now = @async.now()
    let duration = (now + 50 - start) / 300
    inspect(duration, content="1")
  }
}

///|
async test "close with completed get" {
  let q : @aqueue.Queue[Int32] = Queue(kind=Unbounded)
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      debug_inspect(
        q.get(),
        content=(
          #|42
        ),
      )
    }
    // let the `get` fire first
    @async.pause()
    q.put(42)
    // here the value we just put is already delivered to `get`
    q.close()
    // one of `get` above and `try_get` here should suceed,
    // the value should not get swallowed.
    debug_inspect(
      @test.expect_error_async(() => q.try_get()),
      content=(
        #|QueueAlreadyClosed
      ),
    )
  }
}

///|
async test "close with completed put on zero-buffered queue" {
  let q : @aqueue.Queue[Int32] = Queue(kind=Blocking(0))
  let mut put_completed = false
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      q.put(42)
      put_completed = true
    }
    // Let `put` block on the zero-buffered queue first.
    @async.pause()
    // Take the value from the blocked writer, then close before it resumes.
    assert_eq(q.get(), 42)
    q.close()
  }
  assert_true(put_completed)
}

///|
async test "close with completed put on full blocking queue" {
  let q : @aqueue.Queue[Int32] = Queue(kind=Blocking(1))
  q.put(1)
  let mut put_completed = false
  @async.with_task_group() <| group => {
    group.spawn_bg() <| () => {
      q.put(2)
      put_completed = true
    }
    // Let `put(2)` block behind the full buffer.
    @async.pause()
    // Drain one slot so `put(2)`'s value is transferred into the buffer,
    // then close before the woken writer resumes.
    assert_eq(q.get(), 1)
    q.close()
    assert_eq(q.get(), 2)
  }
  assert_true(put_completed)
}
