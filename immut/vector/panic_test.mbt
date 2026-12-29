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
test "set with out-of-bounds index" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let v1 = v.set(10, 10) // This should trigger the panic in set function
  debug_inspect(v1, content="ImmutableVec::[1, 2, 3, 4, 5]")
}

///|
#panic
test "set with negative index" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let v1 = v.set(-1, 10) // This should trigger the panic in set function
  debug_inspect(v1, content="ImmutableVec::[1, 2, 3, 4, 5]")
}

///|
#panic
test "set with empty vector" {
  let v = @vector.empty()
  let v1 = v.set(0, 10) // This should trigger the panic in set function
  debug_inspect(v1, content="ImmutableVec::[]")
}

///|
#panic
test "at with negative index" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  v[-1] |> ignore
}

///|
#panic
test "at with out-of-bounds index" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  v[5] |> ignore
}

///|
#panic
test "at on empty vector" {
  let v : @vector.Vector[Int32] = @vector.empty()
  v[0] |> ignore
}

///|
#panic
test "concat length overflow" {
  let mut v = @vector.singleton(true)
  for _ in 0..<30 {
    v = v.concat(v)
  }
  v.concat(v) |> ignore
}

///|
#panic
test "push length overflow" {
  let mut v = @vector.singleton(true)
  for _ in 0..<30 {
    v = v.concat(v).push(true)
  }
  v.push(true) |> ignore
}
