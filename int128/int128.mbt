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
pub const MAX_VALUE : Int128 = 170141183460469231731687303715884105727

///|
/// Max value constant for this type.
#deprecated("Use `MAX_VALUE` instead")
pub let max_value : Int128 = 170141183460469231731687303715884105727

///|
/// Min value constant for this type.
pub const MIN_VALUE : Int128 = -170141183460469231731687303715884105728

///|
/// Min value constant for this type.
#deprecated("Use `MIN_VALUE` instead")
pub let min_value : Int128 = -170141183460469231731687303715884105728

///|
/// The identity constructor for `Int128`.
pub fn Int128::Int128(self : Int128) -> Int128 = "%identity"

///|
pub impl Add for Int128 with fn add(self : Int128, that : Int128) -> Int128 = "%i128_add"

///|
pub impl Sub for Int128 with fn sub(self : Int128, that : Int128) -> Int128 = "%i128_sub"

///|
pub impl Mul for Int128 with fn mul(self : Int128, that : Int128) -> Int128 = "%i128_mul"

///|
pub impl Div for Int128 with fn div(self : Int128, that : Int128) -> Int128 = "%i128_div"

///|
pub impl Mod for Int128 with fn mod(self : Int128, that : Int128) -> Int128 = "%i128_mod"

///|
pub impl Neg for Int128 with fn neg(self : Int128) -> Int128 = "%i128_neg"

///|
pub impl Shl for Int128 with fn shl(self : Int128, that : Int32) -> Int128 = "%i128_shl"

///|
pub impl Shr for Int128 with fn shr(self : Int128, that : Int32) -> Int128 = "%i128_shr"

///|
pub impl BitAnd for Int128 with fn land(self : Int128, that : Int128) -> Int128 = "%i128_land"

///|
pub impl BitOr for Int128 with fn lor(self : Int128, that : Int128) -> Int128 = "%i128_lor"

///|
pub impl BitXOr for Int128 with fn lxor(self : Int128, that : Int128) -> Int128 = "%i128_lxor"

///|
pub impl Eq for Int128 with fn equal(self : Int128, that : Int128) = "%i128_eq"

///|
pub impl Eq for Int128 with fn not_equal(self : Int128, that : Int128) = "%i128_ne"

///|
pub impl Compare for Int128 with fn compare(self : Int128, that : Int128) = "%i128_compare"

///|
pub impl Hash for Int128 with fn hash_combine(self : Int128, hasher : Hasher) -> Unit {
  hasher.combine_int(self.to_int64().to_int())
  hasher.combine_int((self >> 64).to_int64().to_int())
}

///|
/// Performs a bitwise NOT operation on an `Int128` value.
pub fn Int128::lnot(self : Int128) -> Int128 = "%i128_lnot"

///|
pub impl Default for Int128 with fn default() -> Int128 {
  0
}

///|
pub impl Show for Int128 with fn to_string(self : Int128) -> String {
  Int128::to_string(self)
}

///|
/// Converts an `Int` value to an `Int128` value.
pub fn Int128::from_int(self : Int32) -> Int128 = "%i32_to_i128"

///|
/// Converts a `Byte` value to an `Int128` value.
pub fn Int128::from_byte(self : Byte) -> Int128 = "%byte_to_i128"

///|
/// Converts an `Int64` value to an `Int128` value.
pub fn Int128::from_int64(self : Int64) -> Int128 = "%i64_to_i128"

///|
/// Converts a `UInt` value to an `Int128` value.
pub fn Int128::from_uint(self : UInt32) -> Int128 = "%u32_to_i128"

///|
/// Converts a `UInt64` value to an `Int128` value.
pub fn Int128::from_uint64(self : UInt64) -> Int128 = "%u64_to_i128"

///|
/// Converts a `Double` value to an `Int128` value, saturating out-of-range
/// values and mapping NaN to zero.
pub fn Int128::from_double(self : Double) -> Int128 = "%f64_to_i128_saturate"

///|
/// Converts an `Int128` value to an `Int` value by truncation.
pub fn Int128::to_int(self : Int128) -> Int32 = "%i128_to_i32"

///|
/// Converts an `Int128` value to a `Byte` value by truncation.
pub fn Int128::to_byte(self : Int128) -> Byte = "%i128_to_byte"

///|
/// Converts an `Int128` value to an `Int64` value by truncation.
pub fn Int128::to_int64(self : Int128) -> Int64 = "%i128_to_i64"

///|
/// Converts an `Int128` value to a `UInt` value by truncation.
pub fn Int128::to_uint(self : Int128) -> UInt32 = "%i128_to_u32"

///|
/// Converts an `Int128` value to a `UInt64` value by truncation.
pub fn Int128::to_uint64(self : Int128) -> UInt64 = "%i128_to_u64"

///|
/// Converts an `Int128` value to a `Double` value.
pub fn Int128::to_double(self : Int128) -> Double = "%i128_to_f64"

///|
/// Return absolute value.
pub fn Int128::abs(self : Int128) -> Int128 {
  if self < 0 {
    -self
  } else {
    self
  }
}

///|
/// Returns the smaller of two `Int128` values.
pub fn Int128::min(self : Int128, other : Int128) -> Int128 {
  if self < other {
    self
  } else {
    other
  }
}

///|
/// Returns the larger of two `Int128` values.
pub fn Int128::max(self : Int128, other : Int128) -> Int128 {
  if self > other {
    self
  } else {
    other
  }
}

///|
/// Clamps an `Int128` value into the inclusive range [`min`, `max`].
pub fn Int128::clamp(self : Int128, min~ : Int128, max~ : Int128) -> Int128 {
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
pub fn Int128::clz(self : Int128) -> Int32 = "%i128_clz"

///|
/// Counts the trailing zero bits in the 128-bit representation of the value.
pub fn Int128::ctz(self : Int128) -> Int32 = "%i128_ctz"

///|
/// Counts the 1-bits in the 128-bit representation of the value.
pub fn Int128::popcnt(self : Int128) -> Int32 = "%i128_popcnt"

///|
fn digit_char(d : Int32) -> Char {
  (d + '0'.to_int()).unsafe_to_char()
}

///|
fn write_decimal(buf : StringBuilder, n : Int128) -> Unit {
  if n >= 10 {
    write_decimal(buf, n / 10)
  }
  let d = (n % 10).to_int()
  buf.write_char(digit_char(d))
}

///|
/// Converts an `Int128` value to its decimal string representation.
pub fn Int128::to_string(self : Int128) -> String {
  if self == 0 {
    "0"
  } else if self == MIN_VALUE {
    "-170141183460469231731687303715884105728"
  } else {
    let buf = StringBuilder()
    let mut n = self
    if n < 0 {
      buf.write_char('-')
      n = -n
    }
    write_decimal(buf, n)
    buf.to_string()
  }
}
