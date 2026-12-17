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
/// Max value constant for this type.
pub const MAX_VALUE : UInt128 = 340282366920938463463374607431768211455

///|
/// Max value constant for this type.
#deprecated("Use `MAX_VALUE` instead")
pub let max_value : UInt128 = 340282366920938463463374607431768211455

///|
/// Min value constant for this type.
pub const MIN_VALUE : UInt128 = 0

///|
/// Min value constant for this type.
#deprecated("Use `MIN_VALUE` instead")
pub let min_value : UInt128 = 0

///|
/// The identity constructor for `UInt128`.
pub fn UInt128::UInt128(self : UInt128) -> UInt128 = "%identity"

///|
pub impl Add for UInt128 with fn add(self : UInt128, that : UInt128) -> UInt128 = "%u128_add"

///|
pub impl Sub for UInt128 with fn sub(self : UInt128, that : UInt128) -> UInt128 = "%u128_sub"

///|
pub impl Mul for UInt128 with fn mul(self : UInt128, that : UInt128) -> UInt128 = "%u128_mul"

///|
pub impl Div for UInt128 with fn div(self : UInt128, that : UInt128) -> UInt128 = "%u128_div"

///|
pub impl Mod for UInt128 with fn mod(self : UInt128, that : UInt128) -> UInt128 = "%u128_mod"

///|
pub impl Shl for UInt128 with fn shl(self : UInt128, that : Int32) -> UInt128 = "%u128_shl"

///|
pub impl Shr for UInt128 with fn shr(self : UInt128, that : Int32) -> UInt128 = "%u128_shr"

///|
pub impl BitAnd for UInt128 with fn land(self : UInt128, that : UInt128) -> UInt128 = "%u128_land"

///|
pub impl BitOr for UInt128 with fn lor(self : UInt128, that : UInt128) -> UInt128 = "%u128_lor"

///|
pub impl BitXOr for UInt128 with fn lxor(self : UInt128, that : UInt128) -> UInt128 = "%u128_lxor"

///|
pub impl Eq for UInt128 with fn equal(self : UInt128, that : UInt128) = "%u128_eq"

///|
pub impl Eq for UInt128 with fn not_equal(self : UInt128, that : UInt128) = "%u128_ne"

///|
pub impl Compare for UInt128 with fn compare(self : UInt128, that : UInt128) = "%u128_compare"

///|
pub impl Hash for UInt128 with fn hash_combine(self : UInt128, hasher : Hasher) -> Unit {
  hasher.combine_int(self.to_uint64().to_int())
  hasher.combine_int((self >> 64).to_uint64().to_int())
}

///|
/// Performs a bitwise NOT operation on a `UInt128` value.
pub fn UInt128::lnot(self : UInt128) -> UInt128 = "%u128_lnot"

///|
pub impl Default for UInt128 with fn default() -> UInt128 {
  0
}

///|
pub impl Show for UInt128 with fn to_string(self : UInt128) -> String {
  UInt128::to_string(self)
}

///|
/// Converts an `Int` value to a `UInt128` value by sign extension.
pub fn UInt128::from_int(self : Int32) -> UInt128 = "%i32_to_u128"

///|
/// Converts a `Byte` value to a `UInt128` value.
pub fn UInt128::from_byte(self : Byte) -> UInt128 = "%byte_to_u128"

///|
/// Converts an `Int64` value to a `UInt128` value by sign extension.
pub fn UInt128::from_int64(self : Int64) -> UInt128 = "%i64_to_u128"

///|
/// Converts a `UInt` value to a `UInt128` value.
pub fn UInt128::from_uint(self : UInt32) -> UInt128 = "%u32_to_u128"

///|
/// Converts a `UInt64` value to a `UInt128` value.
pub fn UInt128::from_uint64(self : UInt64) -> UInt128 = "%u64_to_u128"

///|
/// Converts a `Double` value to a `UInt128` value, saturating out-of-range
/// values and mapping NaN to zero.
pub fn UInt128::from_double(self : Double) -> UInt128 = "%f64_to_u128_saturate"

///|
/// Reinterprets an `Int128` value as a `UInt128` value.
pub fn UInt128::reinterpret_from_int128(self : Int128) -> UInt128 = "%i128.to_u128_reinterpret"

///|
/// Reinterprets a `UInt128` value as an `Int128` value.
pub fn UInt128::reinterpret_as_int128(self : UInt128) -> Int128 = "%u128.to_i128_reinterpret"

///|
/// Converts a `UInt128` value to an `Int` value by truncation.
pub fn UInt128::to_int(self : UInt128) -> Int32 = "%u128_to_i32"

///|
/// Converts a `UInt128` value to a `Byte` value by truncation.
pub fn UInt128::to_byte(self : UInt128) -> Byte = "%u128_to_byte"

///|
/// Converts a `UInt128` value to an `Int64` value by truncation.
pub fn UInt128::to_int64(self : UInt128) -> Int64 = "%u128_to_i64"

///|
/// Converts a `UInt128` value to a `UInt` value by truncation.
pub fn UInt128::to_uint(self : UInt128) -> UInt32 = "%u128_to_u32"

///|
/// Converts a `UInt128` value to a `UInt64` value by truncation.
pub fn UInt128::to_uint64(self : UInt128) -> UInt64 = "%u128_to_u64"

///|
/// Converts a `UInt128` value to a `Double` value.
pub fn UInt128::to_double(self : UInt128) -> Double = "%u128_to_f64"

///|
/// Returns the smaller of two `UInt128` values.
pub fn UInt128::min(self : UInt128, other : UInt128) -> UInt128 {
  if self < other {
    self
  } else {
    other
  }
}

///|
/// Returns the larger of two `UInt128` values.
pub fn UInt128::max(self : UInt128, other : UInt128) -> UInt128 {
  if self > other {
    self
  } else {
    other
  }
}

///|
/// Clamps a `UInt128` value into the inclusive range [`min`, `max`].
pub fn UInt128::clamp(
  self : UInt128,
  min~ : UInt128,
  max~ : UInt128,
) -> UInt128 {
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
/// Counts the leading zero bits in the 128-bit representation of the value.
pub fn UInt128::clz(self : UInt128) -> Int32 = "%u128_clz"

///|
/// Counts the trailing zero bits in the 128-bit representation of the value.
pub fn UInt128::ctz(self : UInt128) -> Int32 = "%u128_ctz"

///|
/// Counts the 1-bits in the 128-bit representation of the value.
pub fn UInt128::popcnt(self : UInt128) -> Int32 = "%u128_popcnt"

///|
fn digit_char(d : Int32) -> Char {
  (d + '0'.to_int()).unsafe_to_char()
}

///|
fn write_decimal(buf : StringBuilder, n : UInt128) -> Unit {
  if n >= 10 {
    write_decimal(buf, n / 10)
  }
  let d = (n % 10).to_int()
  buf.write_char(digit_char(d))
}

///|
/// Converts a `UInt128` value to its decimal string representation.
pub fn UInt128::to_string(self : UInt128) -> String {
  if self == 0 {
    "0"
  } else {
    let buf = StringBuilder()
    write_decimal(buf, self)
    buf.to_string()
  }
}
