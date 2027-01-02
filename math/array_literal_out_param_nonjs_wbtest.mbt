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

// Windows native release (clang-cl) was seen to read back the initial zeros
// of an `[0.0, 0.0]` literal after a callee filled it, while `Array::make`
// worked. Each test below fails if that happens.

///|
fn fill_pair(x : Double, y : Array[Double]) -> Int32 {
  y[0] = x * 2.0
  y[1] = x + 1.0
  3
}

///|
test "a callee fills an array literal" {
  let y = [0.0, 0.0]
  let n = fill_pair(5.0, y)
  inspect(n, content="3")
  inspect(y[0], content="10")
  inspect(y[1], content="6")
}

///|
/// The shape of fdlibm `sin`: the literal, an early return, then `rem_pio2`.
fn reduce_into_literal(x : Double) -> (Int32, Double, Double) {
  let y = [0.0, 0.0]
  if x.abs() <= PI_OVER_4 {
    return (0, x, 0.0)
  }
  let n = rem_pio2(x, y)
  (n, y[0], y[1])
}

///|
fn reduce_into_make(x : Double) -> (Int32, Double, Double) {
  let y = Array::make(2, 0.0)
  if x.abs() <= PI_OVER_4 {
    return (0, x, 0.0)
  }
  let n = rem_pio2(x, y)
  (n, y[0], y[1])
}

///|
test "rem_pio2 fills an array literal" {
  let (n, hi, lo) = reduce_into_literal(2.0)
  inspect(n, content="1")
  inspect(
    hi,
    content=(
      #|0.4292036732051034
    ),
  )
  inspect(
    lo,
    content=(
      #|-5.721188722588272e-18
    ),
  )
}

///|
test "rem_pio2 fills an array literal and Array::make alike" {
  for x in [2.0, -3.0, 10.0, 100.0, 1.0e6, 1.0e9, 1.0e300] {
    let (n1, hi1, lo1) = reduce_into_literal(x)
    let (n2, hi2, lo2) = reduce_into_make(x)
    assert_true(
      n1 == n2 && hi1 == hi2 && lo1 == lo2,
      msg="x = \{x}: literal (\{n1}, \{hi1}, \{lo1}), Array::make (\{n2}, \{hi2}, \{lo2})",
    )
  }
}
