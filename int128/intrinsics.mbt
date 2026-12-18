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
#cfg(builtin_integers="true")
pub const MAX_VALUE : Int128 = 170141183460469231731687303715884105727

///|
/// The largest representable value.
#cfg(builtin_integers="true")
pub let max_value : Int128 = MAX_VALUE

///|
/// Min value constant for this type.
#cfg(builtin_integers="true")
pub const MIN_VALUE : Int128 = -170141183460469231731687303715884105728

///|
/// The smallest representable value.
#cfg(builtin_integers="true")
pub let min_value : Int128 = MIN_VALUE

///|
/// The identity constructor for `Int128`.
#cfg(builtin_integers="true")
pub fn Int128::Int128(self : Int128) -> Int128 = "%identity"

///|
#cfg(builtin_integers="true")
pub impl Add for Int128 with fn add(self : Int128, that : Int128) -> Int128 = "%i128_add"

///|
#cfg(builtin_integers="true")
pub impl Sub for Int128 with fn sub(self : Int128, that : Int128) -> Int128 = "%i128_sub"

///|
#cfg(builtin_integers="true")
pub impl Mul for Int128 with fn mul(self : Int128, that : Int128) -> Int128 = "%i128_mul"

///|
#cfg(builtin_integers="true")
pub impl Div for Int128 with fn div(self : Int128, that : Int128) -> Int128 = "%i128_div"

///|
#cfg(builtin_integers="true")
pub impl Mod for Int128 with fn mod(self : Int128, that : Int128) -> Int128 = "%i128_mod"

///|
#cfg(builtin_integers="true")
pub impl Neg for Int128 with fn neg(self : Int128) -> Int128 = "%i128_neg"

///|
#cfg(builtin_integers="true")
pub impl Shl for Int128 with fn shl(self : Int128, that : Int32) -> Int128 = "%i128_shl"

///|
#cfg(builtin_integers="true")
pub impl Shr for Int128 with fn shr(self : Int128, that : Int32) -> Int128 = "%i128_shr"

///|
#cfg(builtin_integers="true")
pub impl BitAnd for Int128 with fn land(self : Int128, that : Int128) -> Int128 = "%i128_land"

///|
#cfg(builtin_integers="true")
pub impl BitOr for Int128 with fn lor(self : Int128, that : Int128) -> Int128 = "%i128_lor"

///|
#cfg(builtin_integers="true")
pub impl BitXOr for Int128 with fn lxor(self : Int128, that : Int128) -> Int128 = "%i128_lxor"

///|
#cfg(builtin_integers="true")
pub impl Eq for Int128 with fn equal(self : Int128, that : Int128) = "%i128_eq"

///|
#cfg(builtin_integers="true")
pub impl Eq for Int128 with fn not_equal(self : Int128, that : Int128) = "%i128_ne"

///|
#cfg(builtin_integers="true")
pub impl Compare for Int128 with fn compare(self : Int128, that : Int128) = "%i128_compare"

///|
/// Performs a bitwise NOT operation on an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::lnot(self : Int128) -> Int128 = "%i128_lnot"

///|
/// Converts an `Int` value to an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::from_int(self : Int32) -> Int128 = "%i32_to_i128"

///|
/// Converts a `Byte` value to an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::from_byte(self : Byte) -> Int128 = "%byte_to_i128"

///|
/// Converts an `Int64` value to an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::from_int64(self : Int64) -> Int128 = "%i64_to_i128"

///|
/// Converts a `UInt` value to an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::from_uint(self : UInt32) -> Int128 = "%u32_to_i128"

///|
/// Converts a `UInt64` value to an `Int128` value.
#cfg(builtin_integers="true")
pub fn Int128::from_uint64(self : UInt64) -> Int128 = "%u64_to_i128"

///|
/// Converts a `Double` value to an `Int128` value, saturating out-of-range
/// values and mapping NaN to zero.
#cfg(builtin_integers="true")
pub fn Int128::from_double(self : Double) -> Int128 = "%f64_to_i128_saturate"

///|
/// Converts an `Int128` value to an `Int` value by truncation.
#cfg(builtin_integers="true")
pub fn Int128::to_int(self : Int128) -> Int32 = "%i128_to_i32"

///|
/// Converts an `Int128` value to a `Byte` value by truncation.
#cfg(builtin_integers="true")
pub fn Int128::to_byte(self : Int128) -> Byte = "%i128_to_byte"

///|
/// Converts an `Int128` value to an `Int64` value by truncation.
#cfg(builtin_integers="true")
pub fn Int128::to_int64(self : Int128) -> Int64 = "%i128_to_i64"

///|
/// Converts an `Int128` value to a `UInt` value by truncation.
#cfg(builtin_integers="true")
pub fn Int128::to_uint(self : Int128) -> UInt32 = "%i128_to_u32"

///|
/// Converts an `Int128` value to a `UInt64` value by truncation.
#cfg(builtin_integers="true")
pub fn Int128::to_uint64(self : Int128) -> UInt64 = "%i128_to_u64"

///|
/// Converts an `Int128` value to a `Double` value.
#cfg(builtin_integers="true")
pub fn Int128::to_double(self : Int128) -> Double = "%i128_to_f64"

///|
/// Counts the leading zero bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int128::clz(self : Int128) -> Int32 = "%i128_clz"

///|
/// Counts the trailing zero bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int128::ctz(self : Int128) -> Int32 = "%i128_ctz"

///|
/// Counts the 1-bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int128::popcnt(self : Int128) -> Int32 = "%i128_popcnt"

///|
/// Widens the complete value without losing precision.
#cfg(builtin_integers="true")
pub fn Int128::to_bigint(self : Int128) -> @bigint.BigInt {
  let hi = @bigint.BigInt::from_int64((self >> 64).to_int64())
  (hi << 64) + @bigint.BigInt::from_uint64(self.to_uint64())
}

///|
/// Keeps the low 128 bits of the input.
#cfg(builtin_integers="true")
pub fn Int128::from_bigint(n : @bigint.BigInt) -> Int128 {
  (Int128::from_uint64((n >> 64).to_uint64()) << 64) |
  Int128::from_uint64(n.to_uint64())
}
