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
/// The identity constructor for `BigInt`. Integer literals can be written as
/// `BigInt(3)`.
///
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(3), content="3")
/// }
/// ```
pub fn BigInt::BigInt(self : BigInt) -> BigInt = "%identity"

///|
/// Converts a `BigInt` value to its JSON representation as a string.
///
/// This implementation serializes the `BigInt` by first converting it to its
/// decimal string representation, then wrapping it in a JSON string value. This
/// approach preserves the exact numerical value while ensuring compatibility
/// with JSON parsers that may not natively support arbitrary-precision integers.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted to JSON.
///
/// Returns a `Json` value containing the string representation of the `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(12345678901234567890)
///   let json = Json(big)
///   @debug.debug_inspect(
///     json,
///     content=(
///       #|String("12345678901234567890")
///     ),
///   )
/// }
/// ```
///
pub impl @json.ToJson for BigInt with fn to_json(self : BigInt) -> @json.Json {
  @json.Json::string(self.to_string())
}

///|
pub impl Show for BigInt with fn to_string(self) {
  BigInt::to_string(self)
}

///|
pub impl @json.FromJson for BigInt with fn from_json(json, path) {
  guard json is String(s) else {
    raise JsonDecodeError(
      (path, "BigInt::from_json: expected number in string representation"),
    )
  }
  parse_bigint(s) catch {
    _ =>
      raise JsonDecodeError(
        (path, "BigInt::from_json: invalid number in string representation"),
      )
  }
}

///|
/// Returns the default value `0` for `BigInt`
pub impl Default for BigInt with fn default() {
  zero
}

///|
/// Tests equality between a `BigInt` and an `Int` value.
///
/// Note: Called directly by the compiler on non-JS targets to lower non-zero
/// `Int32` `BigInt` pattern matches.
///
/// This function performs a safe comparison by first checking if the `BigInt`
/// can be converted to an `Int` without overflow, then comparing the converted
/// value with the `Int` parameter. If the `BigInt` is too large or too small to
/// fit in an `Int`, the function returns `false`.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `Int` value to compare against.
///
/// Returns `true` if the `BigInt` and `Int` represent the same numerical value,
/// `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big.equal_int(42), content="true")
///   inspect(big.equal_int(41), content="false")
///   let large = @bigint.BigInt(9223372036854775808) // Beyond Int64 range
///   inspect(large.equal_int(42), content="false")
/// }
/// ```
///
pub fn BigInt::equal_int(self : BigInt, other : Int32) -> Bool {
  can_convert_to_int(self) && self.to_int() == other
}

///|
/// Tests whether a `BigInt` value is equal to an `Int64` value.
///
/// Note: Called directly by the compiler on non-JS targets to lower `Int64`
/// `BigInt` pattern matches outside `Int32` range.
///
/// This function performs an efficient equality check by first verifying if the
/// `BigInt` can be represented as an `Int64` without overflow. If it can be
/// converted, it then compares the converted value with the given `Int64`.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `Int64` value to compare against.
///
/// Returns `true` if the `BigInt` and `Int64` represent the same numerical
/// value, `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt::from_int64(Int64(9223372036854775807)) // Int64 max value
///   inspect(big.equal_int64(Int64(9223372036854775807)), content="true")
///   inspect(big.equal_int64(Int64(42)), content="false")
///   let overflow = @bigint.BigInt(9223372036854775808) // Beyond Int64 range
///   inspect(overflow.equal_int64(Int64(9223372036854775807)), content="false")
/// }
/// ```
///
pub fn BigInt::equal_int64(self : BigInt, other : Int64) -> Bool {
  can_convert_to_int64(self) && self.to_int64() == other
}

///|
/// Tests whether a `BigInt` value is equal to a `UInt` value.
///
/// This is a convenience helper mirroring `equal_int`/`equal_int64` and avoids
/// forcing callers to construct a temporary `BigInt` manually.
pub fn BigInt::equal_uint(self : BigInt, other : UInt32) -> Bool {
  can_convert_to_uint(self) && self.to_uint() == other
}

///|
/// Tests whether a `BigInt` value is equal to a `UInt64` value.
///
/// This is a convenience helper mirroring `equal_int`/`equal_int64` and avoids
/// forcing callers to construct a temporary `BigInt` manually.
pub fn BigInt::equal_uint64(self : BigInt, other : UInt64) -> Bool {
  can_convert_to_uint64(self) && self.to_uint64() == other
}

///|
/// Compares a `BigInt` with an `Int` and returns their relative order.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `Int` value to compare against.
///
/// Returns `-1`, `0`, or `1` across all backends (matching
/// `self.compare(BigInt::from_int(other))`):
///
/// * `-1` if `self` is less than `other`
/// * `0` if `self` equals `other`
/// * `1` if `self` is greater than `other`
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big.compare_int(24), content="1") // 42 > 24
///   inspect(big.compare_int(42), content="0") // 42 = 42
///   inspect(big.compare_int(100), content="-1") // 42 < 100
/// }
/// ```
///
pub fn BigInt::compare_int(self : BigInt, other : Int32) -> Int32 {
  guard can_convert_to_int(self) else {
    return if is_neg(self) { -1 } else { 1 }
  }
  let self = self.to_int()
  Int32::compare(self, other)
}

///|
/// Compares a `BigInt` with an `Int64` and returns their relative order.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `Int64` value to compare against.
///
/// Returns `-1`, `0`, or `1` across all backends (matching
/// `self.compare(BigInt::from_int64(other))`):
///
/// * `-1` if `self` is less than `other`
/// * `0` if `self` equals `other`
/// * `1` if `self` is greater than `other`
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big.compare_int64(Int64(24)), content="1") // 42 > 24
///   inspect(big.compare_int64(Int64(42)), content="0") // 42 = 42
///   inspect(big.compare_int64(Int64(100)), content="-1") // 42 < 100
/// }
/// ```
pub fn BigInt::compare_int64(self : BigInt, other : Int64) -> Int32 {
  guard can_convert_to_int64(self) else {
    return if is_neg(self) { -1 } else { 1 }
  }
  let self = self.to_int64()
  Int64::compare(self, other)
}

///|
/// Compares a `BigInt` with a `UInt` and returns their relative order.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `UInt` value to compare against.
///
/// Returns `-1`, `0`, or `1` across all backends (matching
/// `self.compare(BigInt::from_uint(other))`):
///
/// * `-1` if `self` is less than `other`
/// * `0` if `self` equals `other`
/// * `1` if `self` is greater than `other`
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big.compare_uint(UInt(24)), content="1") // 42 > 24
///   inspect(big.compare_uint(UInt(42)), content="0") // 42 = 42
///   inspect(big.compare_uint(UInt(100)), content="-1") // 42 < 100
/// }
/// ```
pub fn BigInt::compare_uint(self : BigInt, other : UInt32) -> Int32 {
  guard can_convert_to_uint(self) else {
    return if is_neg(self) { -1 } else { 1 }
  }
  UInt32::compare(self.to_uint(), other)
}

///|
/// Compares a `BigInt` with a `UInt64` and returns their relative order.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to compare.
/// * `other` : The `UInt64` value to compare against.
///
/// Returns `-1`, `0`, or `1` across all backends (matching
/// `self.compare(BigInt::from_uint64(other))`):
///
/// * `-1` if `self` is less than `other`
/// * `0` if `self` equals `other`
/// * `1` if `self` is greater than `other`
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big.compare_uint64(UInt64(24)), content="1") // 42 > 24
///   inspect(big.compare_uint64(UInt64(42)), content="0") // 42 = 42
///   inspect(big.compare_uint64(UInt64(100)), content="-1") // 42 < 100
/// }
/// ```
pub fn BigInt::compare_uint64(self : BigInt, other : UInt64) -> Int32 {
  guard can_convert_to_uint64(self) else {
    return if is_neg(self) { -1 } else { 1 }
  }
  UInt64::compare(self.to_uint64(), other)
}

///|
test "can_convert_to_int" {
  assert_true(can_convert_to_int(BigInt(0)))
  assert_true(can_convert_to_int(BigInt(1)))
  assert_true(can_convert_to_int(BigInt(-1)))
  assert_true(can_convert_to_int(BigInt(2147483647))) // Int.max_value
  assert_true(can_convert_to_int(BigInt(-2147483648))) // Int.min_value
  assert_false(can_convert_to_int(BigInt(2147483648))) // Int.max_value + 1
  assert_false(can_convert_to_int(BigInt(-2147483649))) // Int.min_value - 1
  assert_false(can_convert_to_int(BigInt(4294967295))) // 2^32 - 1
  assert_false(can_convert_to_int(BigInt(-4294967295))) // -(2^32 - 1)
  assert_false(can_convert_to_int(BigInt(4294967296))) // 2^32
  assert_false(can_convert_to_int(BigInt(-4294967296))) // -2^32
}

///|
test "can_convert_to_int64" {
  assert_true(can_convert_to_int64(BigInt(0)))
  assert_true(can_convert_to_int64(BigInt(1)))
  assert_true(can_convert_to_int64(BigInt(-1)))
  assert_true(can_convert_to_int64(BigInt(2147483647))) // Int.max_value
  assert_true(can_convert_to_int64(BigInt(-2147483648))) // Int.min_value
  assert_true(can_convert_to_int64(BigInt(2147483648))) // Int.max_value + 1
  assert_true(can_convert_to_int64(BigInt(-2147483649))) // Int.min_value - 1
  assert_true(can_convert_to_int64(BigInt(4294967295))) // 2^32 - 1
  assert_true(can_convert_to_int64(BigInt(-4294967295))) // -(2^32 - 1)
  assert_true(can_convert_to_int64(BigInt(4294967296))) // 2^32
  assert_true(can_convert_to_int64(BigInt(-4294967296))) // -2^32
  assert_true(can_convert_to_int64(BigInt(9223372036854775807))) // Int64.max_value
  assert_true(can_convert_to_int64(BigInt(-9223372036854775808))) // Int64.min_value
  assert_false(can_convert_to_int64(BigInt(9223372036854775808))) // Int64.max_value + 1
  assert_false(can_convert_to_int64(BigInt(-9223372036854775809))) // Int64.min_value - 1
  assert_false(can_convert_to_int64(BigInt(18446744073709551615))) // 2^64 - 1
  assert_false(can_convert_to_int64(BigInt(-18446744073709551615))) // -(2^64 - 1)
  assert_false(can_convert_to_int64(BigInt(18446744073709551616))) // 2^64
  assert_false(can_convert_to_int64(BigInt(-18446744073709551616))) // -2^64
}

///|
test "can_convert_to_uint" {
  assert_true(can_convert_to_uint(0N))
  assert_true(can_convert_to_uint(-0N))
  assert_true(can_convert_to_uint(1N))
  assert_false(can_convert_to_uint(-1N))
  assert_true(can_convert_to_uint(2147483647N)) // Int.max_value
  assert_true(can_convert_to_uint(2147483648N)) // 2^31
  assert_true(can_convert_to_uint(4294967295N)) // 2^32 - 1 (UInt.max_value)
  assert_false(can_convert_to_uint(-4294967295N)) // -(2^32 - 1)
  assert_false(can_convert_to_uint(4294967296N)) // 2^32
  assert_false(can_convert_to_uint(-4294967296N)) // -2^32
  assert_false(can_convert_to_uint(18446744073709551615N)) // 2^64 - 1
  assert_false(can_convert_to_uint(18446744073709551616N)) // 2^64
}

///|
test "can_convert_to_uint64" {
  assert_true(can_convert_to_uint64(0N))
  assert_true(can_convert_to_uint64(-0N))
  assert_true(can_convert_to_uint64(1N))
  assert_false(can_convert_to_uint64(-1N))
  assert_true(can_convert_to_uint64(4294967295N)) // 2^32 - 1
  assert_true(can_convert_to_uint64(4294967296N)) // 2^32
  assert_true(can_convert_to_uint64(9223372036854775807N)) // Int64.max_value
  assert_true(can_convert_to_uint64(9223372036854775808N)) // 2^63
  assert_true(can_convert_to_uint64(18446744073709551615N)) // 2^64 - 1 (UInt64.max_value)
  assert_false(can_convert_to_uint64(-18446744073709551615N)) // -(2^64 - 1)
  assert_false(can_convert_to_uint64(18446744073709551616N)) // 2^64
  assert_false(can_convert_to_uint64(-18446744073709551616N)) // -2^64
  assert_false(can_convert_to_uint64(1N << 128))
}

///|
/// Implements the `Hash` trait for `BigInt` type by providing a `hash_combine`
/// method that combines a BigInt value with a hasher using the computed hash.
///
/// Parameters:
///
/// * `self`: The BigInt value to be hashed.
/// * `hasher`: The hasher object that will be used to combine the BigInt hash
///   into its internal state.
///
/// Example:
///
/// ```mbt check
/// test {
///   let hasher = Hasher(seed=0)
///   let big = @bigint.BigInt(12345)
///   hasher.combine(big)
///   inspect(hasher.finalize(), content="890579181")
/// }
/// ```
pub impl Hash for BigInt with fn hash_combine(self, hasher) {
  hasher.combine(self.signum())
  self.hash_magnitude_words(hasher)
}

///|
fn BigInt::signum(self : Self) -> Int32 {
  if self.is_zero() {
    0
  } else if is_neg(self) {
    -1
  } else {
    1
  }
}

///|
/// Converts a `BigInt` value to an unsigned 16-bit integer (`UInt16`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a `UInt16` value representing the lower 16 bits of the input
/// `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(42)
///   inspect(n.to_uint16(), content="42")
///   let neg = @bigint.BigInt(-1)
///   inspect(neg.to_uint16(), content="65535") // 2^16 - 1
/// }
/// ```
///
pub fn BigInt::to_uint16(self : BigInt) -> UInt16 {
  self.to_int().to_uint16()
}

///|
/// Converts a `BigInt` value to a signed 16-bit integer (`Int16`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a 16-bit signed integer representing the lower 16 bits of the input
/// `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(42)
///   inspect(n.to_int16(), content="42")
///   let neg = @bigint.BigInt(-1)
///   inspect(neg.to_int16(), content="-1")
///   let big = @bigint.BigInt(32768) // 2^15
///   inspect(big.to_int16(), content="-32768") // Overflow to Int16.min_value
/// }
/// ```
///
pub fn BigInt::to_int16(self : BigInt) -> @int16.Int16 {
  @int16.Int16::from_int(self.to_int())
}

///|
pub impl @debug.Debug for BigInt with fn to_repr(self) {
  @debug.Repr::integer(self.to_string())
}

///|
fn digit_from_char(x : UInt16) -> Int32? {
  match x {
    '0'..<='9' => Some(x.to_int() - '0')
    'A'..<='Z' => Some(x.to_int() + (10 - 'A'))
    'a'..<='z' => Some(x.to_int() + (10 - 'a'))
    _ => None
  }
}

///|
#cfg(not(target="js"))
fn char_from_digit(d : Int32) -> Char {
  if d < 10 {
    (d + '0').unsafe_to_char()
  } else {
    (d - 10 + 'a').unsafe_to_char()
  }
}

///|
fn pow2_shift(radix : Int32) -> Int32? {
  if radix >= 2 && (radix & (radix - 1)) == 0 {
    Some(radix.ctz())
  } else {
    None
  }
}

///|
/// Returns the absolute value of a `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(-42).abs(), content="42")
///   inspect(@bigint.BigInt(42).abs(), content="42")
///   inspect(@bigint.BigInt(0).abs(), content="0")
/// }
/// ```
pub fn BigInt::abs(self : BigInt) -> BigInt {
  if is_neg(self) {
    -self
  } else {
    self
  }
}

///|
/// Converts a `BigInt` to the nearest `Double`, rounding ties to even.
///
/// Values whose magnitude rounds to 2^1024 or more give positive or negative
/// infinity.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(42).to_double(), content="42")
///   inspect(@bigint.BigInt(-42).to_double(), content="-42")
///   // 2^53 + 1 is not representable; it rounds to the even neighbour 2^53.
///   inspect(
///     @bigint.BigInt(9007199254740993).to_double(),
///     content="9007199254740992",
///   )
///   inspect((@bigint.BigInt(1) << 1024).to_double(), content="Infinity")
/// }
/// ```
pub fn BigInt::to_double(self : BigInt) -> Double {
  if self.is_zero() {
    return 0.0
  }
  let negative = is_neg(self)
  let mag = self.abs()
  let bits = mag.bit_length()
  let magnitude = if bits <= 53 {
    // Fits in the 53-bit significand, so the conversion is exact.
    mag.to_uint64().to_double()
  } else {
    // Keep 54 bits: the 53-bit significand plus one rounding bit. Any 1-bit
    // shifted out below those is the sticky bit.
    let shift = bits - 54
    let top = (mag >> shift).to_uint64()
    let sticky = mag.ctz() < shift
    let mut significand = top >> 1
    let mut exponent = shift + 1
    if (top & UInt64(1)) != UInt64(0) &&
      (sticky || (significand & UInt64(1)) != UInt64(0)) {
      significand += UInt64(1)
      if significand == UInt64(1) << 53 {
        significand = significand >> 1
        exponent += 1
      }
    }
    // The value is `significand * 2^exponent` with `significand` in
    // [2^52, 2^53), i.e. `1.f * 2^(52 + exponent)`.
    let unbiased = 52 + exponent
    if unbiased > 1023 {
      UInt64(0x7FF0000000000000).reinterpret_as_double()
    } else {
      (((unbiased + 1023).to_uint64() << 52) |
      (significand & UInt64(0x000FFFFFFFFFFFFF))).reinterpret_as_double()
    }
  }
  if negative {
    -magnitude
  } else {
    magnitude
  }
}
