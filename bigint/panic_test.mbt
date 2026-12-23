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
test "panic division by zero" {
  let a = @bigint.BigInt(10)
  let b = @bigint.BigInt(0)
  (a / b) |> ignore
}

///|
test "panic modulo by zero" {
  let a = @bigint.BigInt(10)
  let b = @bigint.BigInt(0)
  (a % b) |> ignore
}

///|
test "panic div_rem by zero" {
  let a = @bigint.BigInt(10)
  let b = @bigint.BigInt(0)
  a.div_rem(b) |> ignore
}

///|
test "panic negative shift left" {
  let a = @bigint.BigInt(10)
  (a << -1) |> ignore
}

///|
test "panic negative shift right" {
  let a = @bigint.BigInt(10)
  (a >> -1) |> ignore
}

///|
test "panic to_string invalid radix" {
  @bigint.BigInt(1).to_string(radix=37) |> ignore
}

///|
test "panic pow negative exponent" {
  let base = @bigint.BigInt(2)
  let exp = @bigint.BigInt(-1)
  base.pow(exp) |> ignore
}

///|
test "panic to_octets negative" {
  @bigint.BigInt(-1).to_octets() |> ignore
}
