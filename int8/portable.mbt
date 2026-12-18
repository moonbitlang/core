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
/// A signed 8-bit integer.
#cfg(not(builtin_integers="true"))
#valtype
struct Int8 {
  value : Int32
}

///|
/// The largest representable value.
#cfg(not(builtin_integers="true"))
pub let max_value : Int8 = { value: 127, }

///|
/// The smallest representable value.
#cfg(not(builtin_integers="true"))
pub let min_value : Int8 = { value: -128, }

///|
/// Constructs a value from an in-range integer.
#cfg(not(builtin_integers="true"))
pub fn Int8::Int8(n : Int32) -> Int8 {
  guard! n >= min_value.value && n <= max_value.value
  { value: n, }
}

///|
/// Keeps the low eight bits and interprets them as signed.
#cfg(not(builtin_integers="true"))
pub fn Int8::from_int(n : Int32) -> Int8 {
  { value: n << 24 >> 24, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Add for Int8 with fn add(self, that) {
  Int8::from_int(self.value + that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Sub for Int8 with fn sub(self, that) {
  Int8::from_int(self.value - that.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mul for Int8 with fn mul(self, that) {
  Int8::from_int(self.value * that.value)
}

///|
#cfg(not(builtin_integers="true"))
fn check_divisor(x : Int8, y : Int8) -> Unit {
  guard y.value != 0 else { abort("division by zero") }
  guard x != min_value || y.value != -1 else {
    abort("signed division overflow")
  }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Div for Int8 with fn div(self, that) {
  check_divisor(self, that)
  { value: self.value / that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Mod for Int8 with fn mod(self, that) {
  check_divisor(self, that)
  { value: self.value % that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Neg for Int8 with fn neg(self) {
  Int8::from_int(-self.value)
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shl for Int8 with fn shl(self, n) {
  Int8::from_int(self.value << (n & 7))
}

///|
#cfg(not(builtin_integers="true"))
pub impl Shr for Int8 with fn shr(self, n) {
  { value: self.value >> (n & 7), }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitAnd for Int8 with fn land(self, that) {
  { value: self.value & that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitOr for Int8 with fn lor(self, that) {
  { value: self.value | that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl BitXOr for Int8 with fn lxor(self, that) {
  { value: self.value ^ that.value, }
}

///|
#cfg(not(builtin_integers="true"))
pub impl Eq for Int8 with fn equal(self, that) {
  self.value == that.value
}

///|
#cfg(not(builtin_integers="true"))
pub impl Compare for Int8 with fn compare(self, that) {
  self.value.compare(that.value)
}

///|
/// Flips every bit of the value.
#cfg(not(builtin_integers="true"))
pub fn Int8::lnot(self : Int8) -> Int8 {
  { value: self.value.lnot(), }
}

///|
/// Reinterprets the byte as signed.
#cfg(not(builtin_integers="true"))
pub fn Int8::from_byte(self : Byte) -> Int8 {
  Int8::from_int(self.to_int())
}

///|
/// Keeps the low eight bits.
#cfg(not(builtin_integers="true"))
pub fn Int8::from_int64(self : Int64) -> Int8 {
  Int8::from_int(self.to_int())
}

///|
/// Widens by sign extension.
#cfg(not(builtin_integers="true"))
pub fn Int8::to_int(self : Int8) -> Int32 {
  self.value
}

///|
/// Keeps the low eight bits.
#cfg(not(builtin_integers="true"))
pub fn Int8::to_byte(self : Int8) -> Byte {
  self.value.to_byte()
}

///|
/// Widens by sign extension.
#cfg(not(builtin_integers="true"))
pub fn Int8::to_int64(self : Int8) -> Int64 {
  self.value.to_int64()
}

///|
/// Counts leading zeros in the eight-bit representation.
#cfg(not(builtin_integers="true"))
pub fn Int8::clz(self : Int8) -> Int32 {
  self.to_byte().clz()
}

///|
/// Counts trailing zeros in the eight-bit representation.
#cfg(not(builtin_integers="true"))
pub fn Int8::ctz(self : Int8) -> Int32 {
  self.to_byte().ctz()
}

///|
/// Counts set bits in the eight-bit representation.
#cfg(not(builtin_integers="true"))
pub fn Int8::popcnt(self : Int8) -> Int32 {
  self.to_byte().popcnt()
}
