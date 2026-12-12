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
/// Returns the minimum of `self` and `other` as IEEE 754-2019 `minimum`
/// defines it.
///
/// Unlike `Double::min`, which ignores a NaN argument and does not
/// order zeros, `minimum`:
///
/// * returns NaN if either argument is NaN, and
/// * treats `-0.0` as less than `0.0`, so `(-0.0).minimum(0.0)` is `-0.0` (the
/// examples divide by the result because `-0.0` prints as `0`).
///
/// This is what JavaScript's `Math.min` and WebAssembly's `f64.min`
/// compute.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(1.0.minimum(2.0), content="1")
///   inspect(1.0 / (-0.0).minimum(0.0), content="-Infinity")
///   inspect(1.0 / 0.0.minimum(-0.0), content="-Infinity")
///   inspect(1.0.minimum(@double.not_a_number), content="NaN")
///   inspect(@double.not_a_number.minimum(@double.neg_infinity), content="NaN")
/// }
/// ```
pub fn Double::minimum(self : Double, other : Double) -> Double {
  if self.is_nan() {
    self
  } else if other.is_nan() {
    other
  } else if self < other {
    self
  } else if other < self {
    other
  } else {
    // Equal, so either both are the same value or they are zeros of
    // opposite signs: take the one with the sign bit set.
    (self.reinterpret_as_uint64() | other.reinterpret_as_uint64()).reinterpret_as_double()
  }
}

///|
/// Returns the maximum of `self` and `other` as IEEE 754-2019 `maximum`
/// defines it.
///
/// Unlike `Double::max`, which ignores a NaN argument and does not
/// order zeros, `maximum`:
///
/// * returns NaN if either argument is NaN, and
/// * treats `-0.0` as less than `0.0`, so `(-0.0).maximum(0.0)` is `0.0`.
///
/// This is what JavaScript's `Math.max` and WebAssembly's `f64.max`
/// compute.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(1.0.maximum(2.0), content="2")
///   inspect(1.0 / (-0.0).maximum(0.0), content="Infinity")
///   inspect(1.0 / 0.0.maximum(-0.0), content="Infinity")
///   inspect(1.0.maximum(@double.not_a_number), content="NaN")
///   inspect(@double.not_a_number.maximum(@double.infinity), content="NaN")
/// }
/// ```
pub fn Double::maximum(self : Double, other : Double) -> Double {
  if self.is_nan() {
    self
  } else if other.is_nan() {
    other
  } else if self > other {
    self
  } else if other > self {
    other
  } else {
    // Equal, so either both are the same value or they are zeros of
    // opposite signs: take the one with the sign bit clear.
    (self.reinterpret_as_uint64() & other.reinterpret_as_uint64()).reinterpret_as_double()
  }
}
