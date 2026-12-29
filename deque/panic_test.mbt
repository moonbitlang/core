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
#panic
test "unsafe_pop_front" {
  @deque.from_array(([] : Array[Int32])).unsafe_pop_front()
}

///|
#panic
test "unsafe_pop_back" {
  @deque.from_array(([] : Array[Int32])).unsafe_pop_back()
}

///|
#panic
test "get" {
  @deque.from_array([1, 2, 3])[-1] |> ignore
}

///|
#panic
test "Deque::set" {
  @deque.from_array([1, 2, 3])[-1] = 1
}

///|
#panic
test "insert out of bounds" {
  @deque.from_array([1, 2, 3]).insert(4, 9)
}

///|
#panic
test "remove out of bounds" {
  @deque.from_array([1, 2, 3]).remove(3) |> ignore
}

///|
#panic
test "drain with negative start" {
  @deque.from_array([5, 6]).drain(start=-1) |> ignore
}

///|
#panic
test "drain with start out of bounds" {
  @deque.from_array([5, 6]).drain(start=100) |> ignore
}

///|
#panic
test "drain with negative len" {
  @deque.from_array([5, 6]).drain(start=0, len=-1) |> ignore
}

///|
#panic
test "drain with len exceeding bounds" {
  @deque.from_array([5, 6]).drain(start=1, len=100) |> ignore
}

///|
#panic
test "blit_to with overflowing source range" {
  let source = @deque.from_array([1, 2, 3])
  let destination = @deque.from_array([0])
  source.blit_to(destination, src_offset=0x7fffffff, len=1)
}

///|
#panic
test "drain with overflowing range" {
  @deque.from_array([1, 2, 3]).drain(start=1, len=0x7fffffff) |> ignore
}

///|
#panic
test "shuffle_in_place with a negative random index" {
  let dq = @deque.Deque(["x", "a", "b"], capacity=8)
  // With `head` at slot 1, a negative index used to land on the vacated slot 0.
  dq.pop_front() |> ignore
  dq.shuffle_in_place(rand=_ => -1)
}

///|
#panic
test "shuffle_in_place with a random index above the range" {
  @deque.Deque(
    // `rand(2)` must return 0 or 1; 5 would reach the unwritten slot `head + 5`.
    ["a", "b"],
    capacity=8,
  ).shuffle_in_place(rand=_ => 5)
}

///|
#panic
test "Deque constructor negative capacity" {
  let _ : @deque.Deque[Int32] = Deque([], capacity=-1)
}
