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
pub const MAX_VALUE : Int8 = 127

///|
/// The largest representable value.
#cfg(builtin_integers="true")
pub let max_value : Int8 = MAX_VALUE

///|
/// Min value constant for this type.
#cfg(builtin_integers="true")
pub const MIN_VALUE : Int8 = -128

///|
/// The smallest representable value.
#cfg(builtin_integers="true")
pub let min_value : Int8 = MIN_VALUE

///|
/// The identity constructor for `Int8`.
#cfg(builtin_integers="true")
pub fn Int8::Int8(self : Int8) -> Int8 = "%identity"

///|
#cfg(builtin_integers="true")
pub impl Add for Int8 with fn add(self : Int8, that : Int8) -> Int8 = "%i8_add"

///|
#cfg(builtin_integers="true")
pub impl Sub for Int8 with fn sub(self : Int8, that : Int8) -> Int8 = "%i8_sub"

///|
#cfg(builtin_integers="true")
pub impl Mul for Int8 with fn mul(self : Int8, that : Int8) -> Int8 = "%i8_mul"

///|
#cfg(builtin_integers="true")
pub impl Div for Int8 with fn div(self : Int8, that : Int8) -> Int8 = "%i8_div"

///|
#cfg(builtin_integers="true")
pub impl Mod for Int8 with fn mod(self : Int8, that : Int8) -> Int8 = "%i8_mod"

///|
#cfg(builtin_integers="true")
pub impl Neg for Int8 with fn neg(self : Int8) -> Int8 = "%i8_neg"

///|
#cfg(builtin_integers="true")
pub impl Shl for Int8 with fn shl(self : Int8, that : Int32) -> Int8 = "%i8_shl"

///|
#cfg(builtin_integers="true")
pub impl Shr for Int8 with fn shr(self : Int8, that : Int32) -> Int8 = "%i8_shr"

///|
#cfg(builtin_integers="true")
pub impl BitAnd for Int8 with fn land(self : Int8, that : Int8) -> Int8 = "%i8_land"

///|
#cfg(builtin_integers="true")
pub impl BitOr for Int8 with fn lor(self : Int8, that : Int8) -> Int8 = "%i8_lor"

///|
#cfg(builtin_integers="true")
pub impl BitXOr for Int8 with fn lxor(self : Int8, that : Int8) -> Int8 = "%i8_lxor"

///|
#cfg(builtin_integers="true")
pub impl Eq for Int8 with fn equal(self : Int8, that : Int8) = "%i8_eq"

///|
#cfg(builtin_integers="true")
pub impl Eq for Int8 with fn not_equal(self : Int8, that : Int8) = "%i8_ne"

///|
#cfg(builtin_integers="true")
pub impl Compare for Int8 with fn compare(self : Int8, that : Int8) = "%i8_compare"

///|
/// Performs a bitwise NOT operation on an `Int8` value.
#cfg(builtin_integers="true")
pub fn Int8::lnot(self : Int8) -> Int8 = "%i8_lnot"

///|
/// Converts an `Int` value to an `Int8` value by truncation.
#cfg(builtin_integers="true")
pub fn Int8::from_int(self : Int32) -> Int8 = "%i32_to_i8"

///|
/// Converts a `Byte` value to an `Int8` value by truncation.
#cfg(builtin_integers="true")
pub fn Int8::from_byte(self : Byte) -> Int8 = "%byte_to_i8"

///|
/// Converts an `Int64` value to an `Int8` value by truncation.
#cfg(builtin_integers="true")
pub fn Int8::from_int64(self : Int64) -> Int8 = "%i64_to_i8"

///|
/// Converts an `Int8` value to an `Int` value by sign extension.
#cfg(builtin_integers="true")
pub fn Int8::to_int(self : Int8) -> Int32 = "%i8_to_i32"

///|
/// Converts an `Int8` value to a `Byte` by keeping the low 8 bits.
#cfg(builtin_integers="true")
pub fn Int8::to_byte(self : Int8) -> Byte = "%i8_to_byte"

///|
/// Converts an `Int8` value to an `Int64` value by sign extension.
#cfg(builtin_integers="true")
pub fn Int8::to_int64(self : Int8) -> Int64 = "%i8_to_i64"

///|
/// Counts the leading zero bits in the 8-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int8::clz(self : Int8) -> Int32 = "%i8_clz"

///|
/// Counts the trailing zero bits in the 8-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int8::ctz(self : Int8) -> Int32 = "%i8_ctz"

///|
/// Counts the 1-bits in the 8-bit representation of the value.
#cfg(builtin_integers="true")
pub fn Int8::popcnt(self : Int8) -> Int32 = "%i8_popcnt"
