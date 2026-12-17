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
pub const MAX_VALUE : Int8 = 127

///|
/// Max value constant for this type.
#deprecated("Use `MAX_VALUE` instead")
pub let max_value : Int8 = 127

///|
/// Min value constant for this type.
pub const MIN_VALUE : Int8 = -128

///|
/// Min value constant for this type.
#deprecated("Use `MIN_VALUE` instead")
pub let min_value : Int8 = -128

///|
/// The identity constructor for `Int8`.
pub fn Int8::Int8(self : Int8) -> Int8 = "%identity"

///|
pub impl Add for Int8 with fn add(self : Int8, that : Int8) -> Int8 = "%i8_add"

///|
pub impl Sub for Int8 with fn sub(self : Int8, that : Int8) -> Int8 = "%i8_sub"

///|
pub impl Mul for Int8 with fn mul(self : Int8, that : Int8) -> Int8 = "%i8_mul"

///|
pub impl Div for Int8 with fn div(self : Int8, that : Int8) -> Int8 = "%i8_div"

///|
pub impl Mod for Int8 with fn mod(self : Int8, that : Int8) -> Int8 = "%i8_mod"

///|
pub impl Neg for Int8 with fn neg(self : Int8) -> Int8 = "%i8_neg"

///|
pub impl Shl for Int8 with fn shl(self : Int8, that : Int32) -> Int8 = "%i8_shl"

///|
pub impl Shr for Int8 with fn shr(self : Int8, that : Int32) -> Int8 = "%i8_shr"

///|
pub impl BitAnd for Int8 with fn land(self : Int8, that : Int8) -> Int8 = "%i8_land"

///|
pub impl BitOr for Int8 with fn lor(self : Int8, that : Int8) -> Int8 = "%i8_lor"

///|
pub impl BitXOr for Int8 with fn lxor(self : Int8, that : Int8) -> Int8 = "%i8_lxor"

///|
pub impl Eq for Int8 with fn equal(self : Int8, that : Int8) = "%i8_eq"

///|
pub impl Eq for Int8 with fn not_equal(self : Int8, that : Int8) = "%i8_ne"

///|
pub impl Compare for Int8 with fn compare(self : Int8, that : Int8) = "%i8_compare"

///|
pub impl Hash for Int8 with fn hash_combine(self : Int8, hasher : Hasher) -> Unit {
  hasher.combine_int(self.to_int())
}

///|
/// Performs a bitwise NOT operation on an `Int8` value.
pub fn Int8::lnot(self : Int8) -> Int8 = "%i8_lnot"

///|
pub impl Default for Int8 with fn default() -> Int8 {
  0
}

///|
pub impl Show for Int8 with fn to_string(self : Int8) -> String {
  Int8::to_string(self)
}

///|
/// Converts an `Int` value to an `Int8` value by truncation.
pub fn Int8::from_int(self : Int32) -> Int8 = "%i32_to_i8"

///|
/// Converts a `Byte` value to an `Int8` value by truncation.
pub fn Int8::from_byte(self : Byte) -> Int8 = "%byte_to_i8"

///|
/// Converts an `Int64` value to an `Int8` value by truncation.
#cfg(not(target="js"))
pub fn Int8::from_int64(self : Int64) -> Int8 = "%i64_to_i8"

///|
/// Converts an `Int64` value to an `Int8` value by truncation.
#cfg(target="js")
pub fn Int8::from_int64(self : Int64) -> Int8 {
  Int8::from_int(self.to_int())
}

///|
/// Converts a `UInt` value to an `Int8` value by truncation.
pub fn Int8::from_uint(self : UInt32) -> Int8 {
  Int8::from_int(self.reinterpret_as_int())
}

///|
/// Converts a `UInt64` value to an `Int8` value by truncation.
pub fn Int8::from_uint64(self : UInt64) -> Int8 {
  Int8::from_int(self.to_int())
}

///|
/// Converts an `Int8` value to an `Int` value by sign extension.
pub fn Int8::to_int(self : Int8) -> Int32 = "%i8_to_i32"

///|
/// Converts an `Int8` value to a `Byte` by keeping the low 8 bits.
pub fn Int8::to_byte(self : Int8) -> Byte = "%i8_to_byte"

///|
/// Converts an `Int8` value to an `Int64` value by sign extension.
#cfg(not(target="js"))
pub fn Int8::to_int64(self : Int8) -> Int64 = "%i8_to_i64"

///|
/// Converts an `Int8` value to an `Int64` value by sign extension.
#cfg(target="js")
pub fn Int8::to_int64(self : Int8) -> Int64 {
  self.to_int().to_int64()
}

///|
/// Converts an `Int8` value to a `UInt` value by sign extension.
pub fn Int8::to_uint(self : Int8) -> UInt32 {
  self.to_int().reinterpret_as_uint()
}

///|
/// Converts an `Int8` value to a `UInt64` value by sign extension.
pub fn Int8::to_uint64(self : Int8) -> UInt64 {
  self.to_int().to_uint64()
}

///|
/// Converts an `Int8` value to a `Double` value.
pub fn Int8::to_double(self : Int8) -> Double {
  self.to_int().to_double()
}

///|
/// Converts an `Int8` value to a `String`.
pub fn Int8::to_string(self : Int8, radix~ : Int32 = 10) -> String {
  self.to_int().to_string(radix~)
}

///|
/// Return absolute value.
pub fn Int8::abs(self : Int8) -> Int8 {
  if self < 0 {
    -self
  } else {
    self
  }
}

///|
/// Returns the smaller of two `Int8` values.
pub fn Int8::min(self : Int8, other : Int8) -> Int8 {
  if self < other {
    self
  } else {
    other
  }
}

///|
/// Returns the larger of two `Int8` values.
pub fn Int8::max(self : Int8, other : Int8) -> Int8 {
  if self > other {
    self
  } else {
    other
  }
}

///|
/// Clamps an `Int8` value into the inclusive range [`min`, `max`].
pub fn Int8::clamp(self : Int8, min~ : Int8, max~ : Int8) -> Int8 {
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
/// Counts the leading zero bits in the 8-bit representation of the value.
pub fn Int8::clz(self : Int8) -> Int32 = "%i8_clz"

///|
/// Counts the trailing zero bits in the 8-bit representation of the value.
pub fn Int8::ctz(self : Int8) -> Int32 = "%i8_ctz"

///|
/// Counts the 1-bits in the 8-bit representation of the value.
pub fn Int8::popcnt(self : Int8) -> Int32 = "%i8_popcnt"
