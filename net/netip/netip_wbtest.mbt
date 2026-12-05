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
test "bounded_string_capacity avoids Int32 overflow on huge zone lengths" {
  inspect(bounded_string_capacity(15, 0, 0), content="15")
  inspect(bounded_string_capacity(15, 0, 6), content="21")
  inspect(bounded_string_capacity(39, 4, 0), content="44")
  inspect(bounded_string_capacity(39, 4, 8), content="52")
  inspect(bounded_string_capacity(39, 984, 0), content="1024")
  inspect(bounded_string_capacity(39, 985, 0), content="1024")
  inspect(bounded_string_capacity(39, 2147483608, 0), content="1024")
  inspect(bounded_string_capacity(39, 2147483608, 8), content="1024")
  inspect(bounded_string_capacity(39, 2147483647, 8), content="1024")
  inspect(bounded_string_capacity(22, 2147483647, 8), content="1024")
}
