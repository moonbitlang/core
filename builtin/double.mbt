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
/// The identity constructor for `Double`, allowing values to be written using
/// constructor syntax, e.g. `Double(3.2)`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(Double(3.2), content="3.2")
/// }
/// ```
pub fn Double::Double(self : Double) -> Double = "%identity"

///|
/// Returns the absolute value of a double-precision floating-point number.
///
/// Parameters:
///
/// * `value` : The double-precision floating-point number to compute the
/// absolute value of.
///
/// Returns the absolute value of the input number by clearing its sign bit, so
/// the result is never negative. In particular, `(-0.0).abs()` is `0.0`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect((-2.5).abs(), content="2.5")
///   inspect(3.14.abs(), content="3.14")
///   inspect(0.0.abs(), content="0")
/// }
/// ```
pub fn Double::abs(self : Double) -> Double = "%f64.abs"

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
pub fn Double::min(self : Double, other : Double) -> Double = "%f64.min"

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
pub fn Double::max(self : Double, other : Double) -> Double = "%f64.max"

///|
/// Clamps the value between `min` and `max` (inclusive).
///
/// Parameters:
///
/// * `self` : The value to clamp.
/// * `min` : The lower bound of the range.
/// * `max` : The upper bound of the range.
///
/// Returns `min` if `self < min`, `max` if `self > max`, and `self` otherwise.
/// A NaN `self` is returned unchanged.
/// Aborts if `min` is greater than `max`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(0.5.clamp(min=0.0, max=1.0), content="0.5")
///   inspect((-1.0).clamp(min=0.0, max=1.0), content="0")
///   inspect(2.0.clamp(min=0.0, max=1.0), content="1")
/// }
/// ```
pub fn Double::clamp(self : Double, min~ : Double, max~ : Double) -> Double {
  guard! min <= max
  if self < min {
    min
  } else if self > max {
    max
  } else {
    self
  }
}

///|
/// Performs linear interpolation from `self` to `target` by factor `t`.
///
/// The interpolation formula is `self + (target - self) * t`.
///
/// Parameters:
///
/// * `self` : The start value.
/// * `target` : The end value.
/// * `t` : The interpolation factor.
///
/// Returns the interpolated value.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(0.0.lerp(target=10.0, t=0.25), content="2.5")
///   inspect(5.0.lerp(target=15.0, t=0.0), content="5")
///   inspect(5.0.lerp(target=15.0, t=1.0), content="15")
/// }
/// ```
pub fn Double::lerp(self : Double, target~ : Double, t~ : Double) -> Double {
  self + (target - self) * t
}

///|
/// Returns the sign of the double.
/// - If the double is positive, returns 1.0.
/// - If the double is negative, returns -1.0.
/// - Otherwise, returns the double itself (0.0, -0.0 and NaN).
pub fn Double::signum(self : Double) -> Double {
  if self < 0.0 {
    -1.0
  } else if self > 0.0 {
    1.0
  } else {
    self // handles 0.0, -0.0, NaN
  }
}

///|
/// Checks whether a double-precision floating-point number represents a "Not a
/// Number" (NaN) value.
///
/// Parameters:
///
/// * `number` : A double-precision floating-point value to be checked.
///
/// Returns `true` if the number is NaN, `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@double.not_a_number.is_nan(), content="true")
///   inspect(42.0.is_nan(), content="false")
///   inspect((0.0 / 0.0).is_nan(), content="true")
/// }
/// ```
pub fn Double::is_nan(self : Double) -> Bool {
  // only NaNs satisfy f != f.
  self != self
}

///|
/// Checks whether a double-precision floating-point number represents positive
/// or negative infinity.
///
/// Parameters:
///
/// * `value` : The double-precision floating-point number to check.
///
/// Returns `true` if the value is either positive or negative infinity, `false`
/// otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@double.infinity.is_inf(), content="true")
///   inspect(@double.neg_infinity.is_inf(), content="true")
///   inspect(42.0.is_inf(), content="false")
/// }
/// ```
pub fn Double::is_inf(self : Double) -> Bool {
  self > double_max_value || self < double_min_value
}

///|
/// Checks whether a double-precision floating-point number is positive infinity.
///
/// Parameters:
///
/// * `value` : The double-precision floating-point number to check.
///
/// Returns `true` if the number is positive infinity, `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@double.infinity.is_pos_inf(), content="true")
///   inspect(@double.neg_infinity.is_pos_inf(), content="false")
///   inspect(42.0.is_pos_inf(), content="false") // TODO: better formatter
/// }
/// ```
pub fn Double::is_pos_inf(self : Double) -> Bool {
  self > double_max_value
}

///|
/// Checks whether a double-precision floating-point number is negative infinity.
///
/// Parameters:
///
/// * `self` : The double-precision floating-point number to check.
///
/// Returns a boolean value indicating whether the number is negative infinity.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect((-1.0 / 0.0).is_neg_inf(), content="true")
///   inspect(42.0.is_neg_inf(), content="false")
///   inspect((1.0 / 0.0).is_neg_inf(), content="false") // positive infinity
/// }
/// ```
pub fn Double::is_neg_inf(self : Double) -> Bool {
  self < double_min_value
}

///|
/// Checks whether a double-precision floating-point number is finite, that is,
/// neither NaN nor positive or negative infinity.
///
/// Parameters:
///
/// * `self` : The double-precision floating-point number to check.
///
/// Returns `true` if the number is finite, `false` if it is NaN or infinite.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(42.0.is_finite(), content="true")
///   inspect(@double.max_value.is_finite(), content="true")
///   inspect(@double.infinity.is_finite(), content="false")
///   inspect(@double.neg_infinity.is_finite(), content="false")
///   inspect(@double.not_a_number.is_finite(), content="false")
/// }
/// ```
pub fn Double::is_finite(self : Double) -> Bool {
  // NaN fails both comparisons.
  self >= double_min_value && self <= double_max_value
}

///|
pub impl Hash for Double with fn hash_combine(self, hasher) {
  hasher.combine_double(self)
}

///|
/// Converts a double-precision floating-point number to its string
/// representation.
///
/// Parameters:
///
/// * `self`: The double-precision floating-point number to be converted.
///
/// Returns a string representation of the double-precision floating-point
/// number.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(42.0.to_string(), content="42")
///   inspect(3.14159.to_string(), content="3.14159")
///   inspect((-0.0).to_string(), content="0")
///   inspect(@double.not_a_number.to_string(), content="NaN")
/// }
/// ```
///
#intrinsic("%f64.to_string")
pub fn Double::to_string(self : Double) -> String {
  ryu_to_string(self)
}

///|
pub impl Show for Double with fn to_string(self) {
  Double::to_string(self)
}

///|
/// Determines whether two floating-point numbers are approximately equal within
/// specified tolerances.
/// The implementation follows the algorithm described in PEP 485 for Python's
/// `math.isclose()`.
///
/// Parameters:
///
/// * `self` : The first floating-point number to compare.
/// * `other` : The second floating-point number to compare.
/// * `relative_tolerance` : The relative tolerance for the comparison. Must be
/// non-negative. Defaults to 1e-9.
/// * `absolute_tolerance` : The absolute tolerance for the comparison. Must be
/// non-negative. Defaults to 0.0.
///
/// Returns whether the two numbers are considered approximately equal. Returns
/// `true` if the numbers are exactly equal or if they are within either the
/// relative or absolute tolerance. Returns `false` if the numbers are not
/// exactly equal and either of them is infinite.
///
/// Example:
///
/// ```mbt check
/// test {
///   let x = 1.0
///   let y = 1.000000001
///   inspect(x.is_close(y), content="false")
///   inspect(x.is_close(y, relative_tolerance=1.0e-10), content="false")
///   inspect(@double.infinity.is_close(@double.infinity), content="true")
/// }
/// ```
pub fn Double::is_close(
  self : Self,
  other : Self,
  relative_tolerance~ : Self = 1.0e-09,
  absolute_tolerance~ : Self = 0.0,
) -> Bool {
  if relative_tolerance < 0.0 || absolute_tolerance < 0.0 {
    abort("Tolerances must be non-negative")
  }
  if self == other {
    return true
  }
  if self.is_inf() || other.is_inf() {
    return false
  }
  let diff = (other - self).abs()
  return (
      diff <= (relative_tolerance * other).abs() ||
      diff <= (relative_tolerance * self).abs()
    ) ||
    diff <= absolute_tolerance
}

///|
/// Converts a double-precision floating-point number to a sequence of bytes in
/// big-endian byte order (most significant byte first).
///
/// Parameters:
///
/// * `self` : The double-precision floating-point number to be converted.
///
/// Returns a sequence of 8 bytes representing the double-precision
/// floating-point number in big-endian byte order.
///
#deprecated
#doc(hidden)
pub fn Double::to_be_bytes(self : Double) -> Bytes {
  self.reinterpret_as_uint64().to_be_bytes()
}

///|
/// Converts a double-precision floating-point number to a sequence of bytes in
/// little-endian order (least significant byte first).
///
/// Parameters:
///
/// * `self` : A double-precision floating-point number to be converted.
///
/// Returns a sequence of 8 bytes representing the double-precision
/// floating-point number in little-endian order.
///
#deprecated
#doc(hidden)
pub fn Double::to_le_bytes(self : Double) -> Bytes {
  self.reinterpret_as_uint64().to_le_bytes()
}
