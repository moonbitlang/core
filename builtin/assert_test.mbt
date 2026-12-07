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
#warnings("-deprecated")
test "@test.assert_not_eq raises with equal values" {
  let str = "test"
  @test.assert_raise(() => @test.assert_not_eq(str, str))
}

///|
test "assert_false raises with true" {
  @test.assert_raise(() => assert_false(true))
}

///|
#warnings("-deprecated")
test "@test.assert_eq raises with unequal values" {
  @test.assert_raise(() => @test.assert_eq(1, 2))
}

///|
test "assert_true raises with false" {
  @test.assert_raise(() => assert_true(false))
}
