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
pub impl Hash for Int8 with fn hash_combine(self : Int8, hasher : Hasher) -> Unit {
  hasher.combine_int(self.to_int())
}

///|
pub impl Default for Int8 with fn default() -> Int8 {
  Int8(0)
}

///|
pub impl Show for Int8 with fn to_string(self : Int8) -> String {
  Int8::to_string(self)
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
/// Returns the absolute value. The minimum value wraps to itself.
pub fn Int8::abs(self : Int8) -> Int8 {
  if self < Int8(0) {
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
pub impl @debug.Debug for Int8 with fn to_repr(self) {
  @debug.Repr::integer(self.to_string())
}

///|
/// Truncates toward zero, saturating to [-128, 127] and mapping NaN to zero.
pub fn Int8::from_double(self : Double) -> Int8 {
  if self.is_nan() {
    Int8(0)
  } else if self <= -128.0 {
    Int8(-128)
  } else if self >= 127.0 {
    Int8(127)
  } else {
    Int8::from_int(self.to_int())
  }
}
