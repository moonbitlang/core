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
/// An unsigned 128-bit integer.
#cfg(not(builtin_integers="true"))
#valtype
struct UInt128 {
  value : @bigint.BigInt
}

///|
/// The largest representable value.
#cfg(not(builtin_integers="true"))
pub let max_value : UInt128 = {
  value: 340282366920938463463374607431768211455,
}

///|
/// The smallest representable value.
#cfg(not(builtin_integers="true"))
pub let min_value : UInt128 = { value: 0, }

///|
/// Constructs a value from an in-range integer.
#cfg(not(builtin_integers="true"))
pub fn UInt128::UInt128(n : @bigint.BigInt) -> UInt128 {
  guard! n >= min_value.value && n <= max_value.value
  { value: n, }
}

///|
/// Widens the complete value without losing precision.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_bigint(self : UInt128) -> @bigint.BigInt {
  self.value
}

///|
/// Keeps the low 128 bits of the input.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_bigint(n : @bigint.BigInt) -> UInt128 {
  { value: n & max_value.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Add for UInt128 with fn add(self, that) {
  UInt128::from_bigint(self.value + that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Sub for UInt128 with fn sub(self, that) {
  UInt128::from_bigint(self.value - that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mul for UInt128 with fn mul(self, that) {
  UInt128::from_bigint(self.value * that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Div for UInt128 with fn div(self, that) {
  { value: self.value / that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mod for UInt128 with fn mod(self, that) {
  { value: self.value % that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shl for UInt128 with fn shl(self, n) {
  UInt128::from_bigint(self.value << (n & 127))
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shr for UInt128 with fn shr(self, n) {
  { value: self.value >> (n & 127), }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitAnd for UInt128 with fn land(self, that) {
  { value: self.value & that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitOr for UInt128 with fn lor(self, that) {
  { value: self.value | that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitXOr for UInt128 with fn lxor(self, that) {
  { value: self.value ^ that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Eq for UInt128 with fn equal(self, that) {
  self.value == that.value
}

///|
#cfg(not(builtin_integers="true"))
pub impl Compare for UInt128 with fn compare(self, that) {
  self.value.compare(that.value)
}

///|
/// Flips every bit of the value.
#cfg(not(builtin_integers="true"))
pub fn UInt128::lnot(self : UInt128) -> UInt128 {
  { value: self.value ^ max_value.value, }
}

///|
/// Sign-extends a 32-bit integer to 128 bits.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_int(self : Int32) -> UInt128 {
  UInt128::from_bigint(@bigint.BigInt::from_int(self))
}

///|
/// Truncates to the width of `Int32`.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_int(self : UInt128) -> Int32 {
  self.value.to_int()
}

///|
/// Widens a `Byte` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_byte(self : Byte) -> UInt128 {
  { value: @bigint.BigInt::from_int(self.to_int()), }
}

///|
/// Truncates to the width of `Byte`.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_byte(self : UInt128) -> Byte {
  self.value.to_int().to_byte()
}

///|
/// Sign-extends a 64-bit integer to 128 bits.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_int64(self : Int64) -> UInt128 {
  UInt128::from_bigint(@bigint.BigInt::from_int64(self))
}

///|
/// Truncates to the width of `Int64`.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_int64(self : UInt128) -> Int64 {
  self.value.to_int64()
}

///|
/// Widens a `UInt32` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_uint(self : UInt32) -> UInt128 {
  { value: @bigint.BigInt::from_uint(self), }
}

///|
/// Truncates to the width of `UInt32`.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_uint(self : UInt128) -> UInt32 {
  self.value.to_uint()
}

///|
/// Widens a `UInt64` value by zero extension.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_uint64(self : UInt64) -> UInt128 {
  { value: @bigint.BigInt::from_uint64(self), }
}

///|
/// Truncates to the width of `UInt64`.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_uint64(self : UInt128) -> UInt64 {
  self.value.to_uint64()
}

///|
/// Rounds to the nearest representable double.
#cfg(not(builtin_integers="true"))
pub fn UInt128::to_double(self : UInt128) -> Double {
  self.value.to_double()
}

///|
/// Truncates toward zero, saturates out-of-range inputs, and maps NaN to zero.
#cfg(not(builtin_integers="true"))
pub fn UInt128::from_double(self : Double) -> UInt128 {
  if self.is_nan() || self <= 0.0 {
    min_value
  } else if self >= 0x1.0p128 {
    max_value
  } else {
    // Split the magnitude at an exact power of two before truncating.
    let hi = (self / 0x1.0p64).to_uint64()
    let lo = (self - hi.to_double() * 0x1.0p64).to_uint64()
    let n = (@bigint.BigInt::from_uint64(hi) << 64) +
      @bigint.BigInt::from_uint64(lo)
    { value: n, }
  }
}

///|
/// Reinterprets the same 128 bits as unsigned.
#cfg(not(builtin_integers="true"))
pub fn UInt128::reinterpret_from_int128(self : @int128.Int128) -> UInt128 {
  UInt128::from_bigint(self.to_bigint())
}

///|
/// Reinterprets the same 128 bits as signed.
#cfg(not(builtin_integers="true"))
pub fn UInt128::reinterpret_as_int128(self : UInt128) -> @int128.Int128 {
  @int128.Int128::from_bigint(self.value)
}

///|
/// Counts leading zeros, returning 128 for zero.
#cfg(not(builtin_integers="true"))
pub fn UInt128::clz(self : UInt128) -> Int32 {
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
pub fn UInt128::ctz(self : UInt128) -> Int32 {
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
pub fn UInt128::popcnt(self : UInt128) -> Int32 {
  self.to_uint64().popcnt() + (self.value >> 64).to_uint64().popcnt()
}
