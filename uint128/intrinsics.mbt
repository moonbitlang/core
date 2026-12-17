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
pub const MAX_VALUE : UInt128 = 340282366920938463463374607431768211455

///|
/// The largest representable value.
#cfg(builtin_integers="true")
pub let max_value : UInt128 = MAX_VALUE

///|
/// Min value constant for this type.
#cfg(builtin_integers="true")
pub const MIN_VALUE : UInt128 = 0

///|
/// The smallest representable value.
#cfg(builtin_integers="true")
pub let min_value : UInt128 = MIN_VALUE

///|
/// The identity constructor for `UInt128`.
#cfg(builtin_integers="true")
pub fn UInt128::UInt128(self : UInt128) -> UInt128 = "%identity"

///|
#cfg(builtin_integers="true")
pub impl Add for UInt128 with fn add(self : UInt128, that : UInt128) -> UInt128 = "%u128_add"

///|
#cfg(builtin_integers="true")
pub impl Sub for UInt128 with fn sub(self : UInt128, that : UInt128) -> UInt128 = "%u128_sub"

///|
#cfg(builtin_integers="true")
pub impl Mul for UInt128 with fn mul(self : UInt128, that : UInt128) -> UInt128 = "%u128_mul"

///|
#cfg(builtin_integers="true")
pub impl Div for UInt128 with fn div(self : UInt128, that : UInt128) -> UInt128 = "%u128_div"

///|
#cfg(builtin_integers="true")
pub impl Mod for UInt128 with fn mod(self : UInt128, that : UInt128) -> UInt128 = "%u128_mod"

///|
#cfg(builtin_integers="true")
pub impl Shl for UInt128 with fn shl(self : UInt128, that : Int32) -> UInt128 = "%u128_shl"

///|
#cfg(builtin_integers="true")
pub impl Shr for UInt128 with fn shr(self : UInt128, that : Int32) -> UInt128 = "%u128_shr"

///|
#cfg(builtin_integers="true")
pub impl BitAnd for UInt128 with fn land(self : UInt128, that : UInt128) -> UInt128 = "%u128_land"

///|
#cfg(builtin_integers="true")
pub impl BitOr for UInt128 with fn lor(self : UInt128, that : UInt128) -> UInt128 = "%u128_lor"

///|
#cfg(builtin_integers="true")
pub impl BitXOr for UInt128 with fn lxor(self : UInt128, that : UInt128) -> UInt128 = "%u128_lxor"

///|
#cfg(builtin_integers="true")
pub impl Eq for UInt128 with fn equal(self : UInt128, that : UInt128) = "%u128_eq"

///|
#cfg(builtin_integers="true")
pub impl Eq for UInt128 with fn not_equal(self : UInt128, that : UInt128) = "%u128_ne"

///|
#cfg(builtin_integers="true")
pub impl Compare for UInt128 with fn compare(self : UInt128, that : UInt128) = "%u128_compare"

///|
/// Performs a bitwise NOT operation on a `UInt128` value.
#cfg(builtin_integers="true")
pub fn UInt128::lnot(self : UInt128) -> UInt128 = "%u128_lnot"

///|
/// Converts an `Int` value to a `UInt128` value by sign extension.
#cfg(builtin_integers="true")
pub fn UInt128::from_int(self : Int32) -> UInt128 = "%i32_to_u128"

///|
/// Converts a `Byte` value to a `UInt128` value.
#cfg(builtin_integers="true")
pub fn UInt128::from_byte(self : Byte) -> UInt128 = "%byte_to_u128"

///|
/// Converts an `Int64` value to a `UInt128` value by sign extension.
#cfg(builtin_integers="true")
pub fn UInt128::from_int64(self : Int64) -> UInt128 = "%i64_to_u128"

///|
/// Converts a `UInt` value to a `UInt128` value.
#cfg(builtin_integers="true")
pub fn UInt128::from_uint(self : UInt32) -> UInt128 = "%u32_to_u128"

///|
/// Converts a `UInt64` value to a `UInt128` value.
#cfg(builtin_integers="true")
pub fn UInt128::from_uint64(self : UInt64) -> UInt128 = "%u64_to_u128"

///|
/// Converts a `Double` value to a `UInt128` value, saturating out-of-range
/// values and mapping NaN to zero.
#cfg(builtin_integers="true")
pub fn UInt128::from_double(self : Double) -> UInt128 = "%f64_to_u128_saturate"

///|
/// Reinterprets an `Int128` value as a `UInt128` value.
#cfg(builtin_integers="true")
pub fn UInt128::reinterpret_from_int128(self : @int128.Int128) -> UInt128 = "%i128.to_u128_reinterpret"

///|
/// Reinterprets a `UInt128` value as an `Int128` value.
#cfg(builtin_integers="true")
pub fn UInt128::reinterpret_as_int128(self : UInt128) -> @int128.Int128 = "%u128.to_i128_reinterpret"

///|
/// Converts a `UInt128` value to an `Int` value by truncation.
#cfg(builtin_integers="true")
pub fn UInt128::to_int(self : UInt128) -> Int32 = "%u128_to_i32"

///|
/// Converts a `UInt128` value to a `Byte` value by truncation.
#cfg(builtin_integers="true")
pub fn UInt128::to_byte(self : UInt128) -> Byte = "%u128_to_byte"

///|
/// Converts a `UInt128` value to an `Int64` value by truncation.
#cfg(builtin_integers="true")
pub fn UInt128::to_int64(self : UInt128) -> Int64 = "%u128_to_i64"

///|
/// Converts a `UInt128` value to a `UInt` value by truncation.
#cfg(builtin_integers="true")
pub fn UInt128::to_uint(self : UInt128) -> UInt32 = "%u128_to_u32"

///|
/// Converts a `UInt128` value to a `UInt64` value by truncation.
#cfg(builtin_integers="true")
pub fn UInt128::to_uint64(self : UInt128) -> UInt64 = "%u128_to_u64"

///|
/// Converts a `UInt128` value to a `Double` value.
#cfg(builtin_integers="true")
pub fn UInt128::to_double(self : UInt128) -> Double = "%u128_to_f64"

///|
/// Counts the leading zero bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn UInt128::clz(self : UInt128) -> Int32 = "%u128_clz"

///|
/// Counts the trailing zero bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn UInt128::ctz(self : UInt128) -> Int32 = "%u128_ctz"

///|
/// Counts the 1-bits in the 128-bit representation of the value.
#cfg(builtin_integers="true")
pub fn UInt128::popcnt(self : UInt128) -> Int32 = "%u128_popcnt"

///|
/// Widens the complete value without losing precision.
#cfg(builtin_integers="true")
pub fn UInt128::to_bigint(self : UInt128) -> @bigint.BigInt {
  let hi = @bigint.BigInt::from_uint64((self >> 64).to_uint64())
  (hi << 64) + @bigint.BigInt::from_uint64(self.to_uint64())
}

///|
/// Keeps the low 128 bits of the input.
#cfg(builtin_integers="true")
pub fn UInt128::from_bigint(n : @bigint.BigInt) -> UInt128 {
  (UInt128::from_uint64((n >> 64).to_uint64()) << 64) |
  UInt128::from_uint64(n.to_uint64())
}
