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
#panic
test "get on empty tree should panic" {
  let tree : Tree[Int32] = Empty
  tree.get(0, 5) |> ignore
}

///|
#panic
test "leaf count whose element count overflows" {
  tree_len_of_leaf_count(67_108_864) |> ignore
}
