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
test "last None" {
  assert_true((List([]) : @list.List[Int32]).last() == None)
}

///|
#panic
test "nth_exn" {
  @list.List([]).unsafe_nth(0)
}

///|
#panic
test "@list.exn with empty list" {
  @list.List([]).unsafe_head()
}

///|
#panic
test "@list.unsafe_maximum with empty list" {
  inspect((List([]) : @list.List[Int32]).unsafe_maximum())
}

///|
#panic
test "@list.unsafe_minimum with empty list" {
  inspect((List([]) : @list.List[Int32]).unsafe_minimum())
}

///|
test "unsafe_head with non-empty list" {
  // Test the non-panic path of unsafe_head to cover line 407
  let list = @list.List([1, 2, 3])
  inspect(list.unsafe_head(), content="1")
}

///|
#panic
test "unsafe_last with empty list" {
  @list.List(
    // Test the panic path of unsafe_last to cover line 469
    [],
  ).unsafe_last()
}
