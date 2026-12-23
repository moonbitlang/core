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
/// The top fraction bit marks a NaN as quiet.
fn Double::quiet_nan(self : Double) -> Double {
  let quiet_bit = 1UL << 51
  (self.reinterpret_as_uint64() | quiet_bit).reinterpret_as_double()
}

///|
/// Returns the min of `self` and `other`, as IEEE 754-2019 `minimum`
/// defines it:
///
/// * If either argument is NaN, the result is a quiet NaN.
/// * `-0.0` is less than `0.0`, whatever the order of the arguments.
///
/// This is what JavaScript's `Math.min`, Java's `Math.min` and
/// WebAssembly's `f64.min` compute. To skip NaN arguments instead, test for
/// them first: `if x.is_nan() { acc } else { acc.min(x) }`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(2.0.min(1.0), content="1")
///   inspect(1.0.min(@double.not_a_number), content="NaN")
///   inspect(@double.not_a_number.min(@double.neg_infinity), content="NaN")
///   // `-0.0` prints as `0`; dividing by it shows the sign.
///   inspect(1.0 / (-0.0).min(0.0), content="-Infinity")
///   inspect(1.0 / 0.0.min(-0.0), content="-Infinity")
/// }
/// ```
pub fn Double::min(self : Double, other : Double) -> Double {
  if self.is_nan() {
    self.quiet_nan()
  } else if other.is_nan() {
    other.quiet_nan()
  } else if self < other {
    self
  } else if other < self {
    other
  } else if self.reinterpret_as_int64() < 0L {
    // Equal: the same value, or zeros of opposite signs. Take the negative.
    self
  } else {
    other
  }
}

///|
/// Returns the max of `self` and `other`, as IEEE 754-2019 `maximum`
/// defines it:
///
/// * If either argument is NaN, the result is a quiet NaN.
/// * `-0.0` is less than `0.0`, whatever the order of the arguments.
///
/// This is what JavaScript's `Math.max`, Java's `Math.max` and
/// WebAssembly's `f64.max` compute. To skip NaN arguments instead, test for
/// them first: `if x.is_nan() { acc } else { acc.max(x) }`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(2.0.max(1.0), content="2")
///   inspect(1.0.max(@double.not_a_number), content="NaN")
///   inspect(@double.not_a_number.max(@double.infinity), content="NaN")
///   // `-0.0` prints as `0`; dividing by it shows the sign.
///   inspect(1.0 / (-0.0).max(0.0), content="Infinity")
///   inspect(1.0 / 0.0.max(-0.0), content="Infinity")
/// }
/// ```
pub fn Double::max(self : Double, other : Double) -> Double {
  if self.is_nan() {
    self.quiet_nan()
  } else if other.is_nan() {
    other.quiet_nan()
  } else if self > other {
    self
  } else if other > self {
    other
  } else if self.reinterpret_as_int64() < 0L {
    // Equal: the same value, or zeros of opposite signs. Take the positive.
    other
  } else {
    self
  }
}
