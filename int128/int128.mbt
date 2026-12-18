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
pub impl Hash for Int128 with fn hash_combine(self : Int128, hasher : Hasher) -> Unit {
  hasher.combine_int64(self.to_int64())
  hasher.combine_int64((self >> 64).to_int64())
}

///|
pub impl Default for Int128 with fn default() -> Int128 {
  Int128(0)
}

///|
pub impl Show for Int128 with fn to_string(self : Int128) -> String {
  Int128::to_string(self)
}

///|
/// Returns the absolute value. The minimum value wraps to itself.
pub fn Int128::abs(self : Int128) -> Int128 {
  if self < Int128(0) {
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
/// Formats the value in base 2 through 36, defaulting to decimal.
pub fn Int128::to_string(self : Int128, radix~ : Int32 = 10) -> String {
  self.to_bigint().to_string(radix~)
}

///|
pub impl @debug.Debug for Int128 with fn to_repr(self) {
  @debug.Repr::integer(self.to_string())
}

///|
/// Sign-extends an eight-bit integer to 128 bits.
pub fn Int128::from_int8(self : @int8.Int8) -> Int128 {
  Int128::from_int(self.to_int())
}

///|
/// Keeps the low eight bits and interprets them as signed.
pub fn Int128::to_int8(self : Int128) -> @int8.Int8 {
  @int8.Int8::from_int(self.to_int())
}
