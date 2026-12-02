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
test "pow exponent bit scan edge cases" {
  assert_eq(0N.pow(0N), 1N)
  assert_eq(0N.pow(5N), 0N)
  assert_eq((-3N).pow(3N), -27N)
  assert_eq((-3N).pow(4N), 81N)
  assert_eq(7N.pow(0N, modulus=1N), 0N)
  assert_eq(7N.pow(0N, modulus=19N), 1N)
  assert_eq((-3N).pow(3N, modulus=11N), 6N)
  assert_eq(2N.pow(33N), 8589934592N)
}

///|
test "pow scans multiple exponent limbs" {
  let exp = (1N << 65) + (1N << 32) + 1N
  assert_eq((-3N).pow(exp, modulus=1000000007N), 47886830N)
  assert_eq((-3N).pow(exp, modulus=1000000008N), 623872701N)
}
