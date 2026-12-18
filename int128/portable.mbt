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

// Portable representation for toolchains without the integer builtins.

///|
/// A signed 128-bit integer.
#cfg(not(builtin_integers="true"))
#valtype
struct Int128 {
  value : @bigint.BigInt
}

///|
/// The largest representable value.
#cfg(not(builtin_integers="true"))
pub let max_value : Int128 = { value: 170141183460469231731687303715884105727, }

///|
/// The smallest representable value.
#cfg(not(builtin_integers="true"))
pub let min_value : Int128 = {
  value: -170141183460469231731687303715884105728,
}

///|
/// Constructs a value from an in-range integer.
#cfg(not(builtin_integers="true"))
pub fn Int128::Int128(n : @bigint.BigInt) -> Int128 {
  guard! n >= min_value.value && n <= max_value.value
  { value: n, }
}

///|
/// Widens the complete value without losing precision.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_bigint(self : Int128) -> @bigint.BigInt {
  self.value
}

///|
#cfg(not(builtin_integers="true"))
let modulus : @bigint.BigInt = 1N << 128

///|
#cfg(not(builtin_integers="true"))
let mask : @bigint.BigInt = modulus - 1

///|
/// Keeps the low 128 bits of the input.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_bigint(n : @bigint.BigInt) -> Int128 {
  let bits = n & mask
  if bits > max_value.value {
    { value: bits - modulus, }
  } else {
    { value: bits, }
  }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Add for Int128 with fn add(self, that) {
  Int128::from_bigint(self.value + that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Sub for Int128 with fn sub(self, that) {
  Int128::from_bigint(self.value - that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mul for Int128 with fn mul(self, that) {
  Int128::from_bigint(self.value * that.value)
}

///|
#cfg(not(builtin_integers="true"))
fn check_divisor(x : Int128, y : Int128) -> Unit {
  guard y.value != 0 else { abort("division by zero") }
  guard x != min_value || y.value != -1 else {
    abort("signed division overflow")
  }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Div for Int128 with fn div(self, that) {
  check_divisor(self, that)
  { value: self.value / that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mod for Int128 with fn mod(self, that) {
  check_divisor(self, that)
  { value: self.value % that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Neg for Int128 with fn neg(self) {
  Int128::from_bigint(-self.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shl for Int128 with fn shl(self, n) {
  Int128::from_bigint(self.value << (n & 127))
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shr for Int128 with fn shr(self, n) {
  { value: self.value >> (n & 127), }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitAnd for Int128 with fn land(self, that) {
  { value: self.value & that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitOr for Int128 with fn lor(self, that) {
  { value: self.value | that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitXOr for Int128 with fn lxor(self, that) {
  { value: self.value ^ that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Eq for Int128 with fn equal(self, that) {
  self.value == that.value
}

///|
#cfg(not(builtin_integers="true"))
pub impl Compare for Int128 with fn compare(self, that) {
  self.value.compare(that.value)
}

///|
/// Flips every bit of the value.
#cfg(not(builtin_integers="true"))
pub fn Int128::lnot(self : Int128) -> Int128 {
  { value: -self.value - 1, }
}

///|
/// Sign-extends a 32-bit integer to 128 bits.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_int(self : Int32) -> Int128 {
  { value: @bigint.BigInt::from_int(self), }
}

///|
/// Truncates to the width of `Int32`.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_int(self : Int128) -> Int32 {
  self.value.to_int()
}

///|
/// Widens a `Byte` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_byte(self : Byte) -> Int128 {
  { value: @bigint.BigInt::from_int(self.to_int()), }
}

///|
/// Truncates to the width of `Byte`.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_byte(self : Int128) -> Byte {
  self.value.to_int().to_byte()
}

///|
/// Sign-extends a 64-bit integer to 128 bits.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_int64(self : Int64) -> Int128 {
  { value: @bigint.BigInt::from_int64(self), }
}

///|
/// Truncates to the width of `Int64`.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_int64(self : Int128) -> Int64 {
  self.value.to_int64()
}

///|
/// Widens a `UInt32` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_uint(self : UInt32) -> Int128 {
  { value: @bigint.BigInt::from_uint(self), }
}

///|
/// Truncates to the width of `UInt32`.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_uint(self : Int128) -> UInt32 {
  self.value.to_uint()
}

///|
/// Widens a `UInt64` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_uint64(self : UInt64) -> Int128 {
  { value: @bigint.BigInt::from_uint64(self), }
}

///|
/// Truncates to the width of `UInt64`.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_uint64(self : Int128) -> UInt64 {
  self.value.to_uint64()
}

///|
/// Rounds to the nearest representable double.
#cfg(not(builtin_integers="true"))
pub fn Int128::to_double(self : Int128) -> Double {
  self.value.to_double()
}

///|
/// Truncates toward zero, saturates out-of-range inputs, and maps NaN to zero.
#cfg(not(builtin_integers="true"))
pub fn Int128::from_double(self : Double) -> Int128 {
  if self.is_nan() {
    Int128(0)
  } else if self <= -0x1.0p127 {
    min_value
  } else if self >= 0x1.0p127 {
    max_value
  } else {
    // Split the magnitude at an exact power of two before truncating.
    let x = self.abs()
    let hi = (x / 0x1.0p64).to_uint64()
    let lo = (x - hi.to_double() * 0x1.0p64).to_uint64()
    let n = (@bigint.BigInt::from_uint64(hi) << 64) +
      @bigint.BigInt::from_uint64(lo)
    { value: if self < 0.0 { -n } else { n }, }
  }
}

///|
/// Counts leading zeros, returning 128 for zero.
#cfg(not(builtin_integers="true"))
pub fn Int128::clz(self : Int128) -> Int32 {
  let hi = (self.value >> 64).to_uint64()
  if hi == 0UL {
    64 + self.to_uint64().clz()
  } else {
    hi.clz()
  }
}

///|
/// Counts trailing zeros, returning 128 for zero.
#cfg(not(builtin_integers="true"))
pub fn Int128::ctz(self : Int128) -> Int32 {
  let lo = self.to_uint64()
  if lo == 0UL {
    64 + (self.value >> 64).to_uint64().ctz()
  } else {
    lo.ctz()
  }
}

///|
/// Counts the set bits in the 128-bit representation.
#cfg(not(builtin_integers="true"))
pub fn Int128::popcnt(self : Int128) -> Int32 {
  self.to_uint64().popcnt() + (self.value >> 64).to_uint64().popcnt()
}
