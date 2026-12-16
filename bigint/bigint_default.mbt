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

// The default implementation retains 32-bit limbs. In particular, wasm-gc
// cannot currently represent wide arithmetic's multi-value results without a
// performance regression.

///|
/// A big integer represented as an array of UInt limbs.
//
// Design explained:
// - Why use an FixedArray of Int with a len field instead of an Array[Int]?
//   - It follows the principle of least dependency in MoonBit's core.
//   - In our case, we always do one-off array allocation for each BigInt.
// - Why keep a separate len field instead of using limbs.length()?
//   - Since we always do only once array allocation for each BigInt, we
//     often need to estimate the number of limbs needed before allocating.
//     Using len allows us to accommodate leading zeros.
//
// Invariants:
// - len > 0
// - forall 0 <= i < len. 0 <= limbs[i] < radix
// - (exists 0 <= i < len. limbs[i] > 0) => limbs[len-1] > 0
// - (forall 0 <= i < len. limbs[i] == 0) => limbs[0] == 0 and len == 1
// - forall len <= i < limbs.length(). limbs[i] == 0
#valtype
struct BigInt {
  limbs : FixedArray[UInt32] // Note: do not use limbs.length(), use len instead because of leading zeros
  sign : Sign
  len : Int32
}

///|
#derive(Eq, @debug.Debug)
priv enum Sign {
  Positive
  Negative
}

///|
test "internal repr" {
  fn convert(b : BigInt) -> @debug.Repr {
    @debug.Repr::record({
      "limbs": Repr(b.limbs[:b.len]),
      "sign": Repr(b.sign),
      "len": Repr(b.len),
    })
  }
  @debug.debug_inspect(
    [BigInt(0), 1, 2, 3, 4, -1, -2, -3, -4].map(convert),
    content=(
      #|[
      #|  { limbs: <ArrayView: [0]>, sign: Positive, len: 1 },
      #|  { limbs: <ArrayView: [1]>, sign: Positive, len: 1 },
      #|  { limbs: <ArrayView: [2]>, sign: Positive, len: 1 },
      #|  { limbs: <ArrayView: [3]>, sign: Positive, len: 1 },
      #|  { limbs: <ArrayView: [4]>, sign: Positive, len: 1 },
      #|  { limbs: <ArrayView: [1]>, sign: Negative, len: 1 },
      #|  { limbs: <ArrayView: [2]>, sign: Negative, len: 1 },
      #|  { limbs: <ArrayView: [3]>, sign: Negative, len: 1 },
      #|  { limbs: <ArrayView: [4]>, sign: Negative, len: 1 },
      #|]
    ),
  )
}

// Hyper Params

///|
/// Invariants:
/// - ((RADIX - 1)^2 + (RADIX - 1)) must fit in a UInt64
/// - RADIX can only be a power of 2
/// - RADIX_BIT_LEN is multiple of 4
/// - RADIX_BIT_LEN <= 32
const RADIX_BIT_LEN = 32

///|
/// The base of the number system.
const RADIX : UInt64 = 1 << RADIX_BIT_LEN // TODO: This can be generalized once we have const generics

///|
/// The mask to extract the lower `RADIX_BIT_LEN` bits.
const RADIX_MASK : UInt64 = RADIX - 1

///|
/// The ratio of the number of decimal digits to the number of bits.
///
/// This is an upper bound of log10(2) ≈ 0.30103, so `to_string` never
/// underestimates the number of decimal digits it needs. Do not use it to size
/// a buffer that holds bits converted from decimal digits; that needs the
/// opposite bound, `BITS_PER_DECIMAL_DIGIT`.
const DECIMAL_RATIO : Double = 0.302

///|
/// An upper bound of log2(10) ≈ 3.32193, the number of bits per decimal digit.
///
/// A lower bound here (such as `1 / DECIMAL_RATIO` ≈ 3.31126) leaves
/// `from_string_dec` too few limbs for long inputs, and the final carry is lost.
const BITS_PER_DECIMAL_DIGIT : Double = 3.322

///|
/// When to switch to Karatsuba multiplication
const KARATSUBA_THRESHOLD = 50

// Useful bigints.
//
// `zero`/`one` are shared leaf values. BigInt limbs are never mutated in place
// after construction — every operation writes to a freshly allocated array — so
// returning these shared constants from conversions such as `from_uint64` and
// `shr` cannot introduce mutable limb aliasing.

///|
/// The canonical zero: `len == 1`, `limbs[0] == 0`, and `sign == Positive`.
/// Every returned `BigInt` preserves this form, so an observable zero value
/// never carries a negative sign.
let zero : BigInt = {
  limbs: FixedArray::make(1, UInt(0)),
  sign: Positive,
  len: 1,
}

///|
let one : BigInt = {
  limbs: FixedArray::make(1, UInt(1)),
  sign: Positive,
  len: 1,
}

///|
let neg_one : BigInt = { limbs: one.limbs, sign: Negative, len: 1, }

// Conversion Functions

///|
/// Converts a 32-bit signed integer to a BigInt.
///
/// Parameters:
///
/// * `n` : The 32-bit signed integer (`Int`) to be converted.
///
/// Returns a `BigInt` equivalent to the input integer.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(42)
///   inspect(big, content="42")
///   let neg = @bigint.BigInt(-42)
///   inspect(neg, content="-42")
/// }
/// ```
pub fn BigInt::from_int(n : Int32) -> BigInt {
  if n == 0 {
    return zero
  }
  if n == 1 {
    return one
  }
  if n == -1 {
    return neg_one
  }
  let (sign, mag) = if n < 0 {
    (Negative, UInt(0) - n.reinterpret_as_uint())
  } else {
    (Positive, n.reinterpret_as_uint())
  }
  { limbs: [mag], sign, len: 1, }
}

///|
/// Converts an unsigned 32-bit integer to a `BigInt`.
///
/// Parameters:
///
/// * `n` : The unsigned 32-bit integer to be converted.
///
/// Returns a `BigInt` representing the same numerical value as the input.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = UInt(42)
///   inspect(@bigint.BigInt::from_uint(n), content="42")
/// }
/// ```
pub fn BigInt::from_uint(n : UInt32) -> BigInt {
  if n == UInt(0) {
    return zero
  }
  if n == UInt(1) {
    return one
  }
  { limbs: [n], sign: Positive, len: 1, }
}

///|
/// Converts a signed 64-bit integer to a `BigInt`.
///
/// Note: Called directly by the compiler on non-JS targets to lower `BigInt`
/// literals that fit in `Int64`. Keep this unary, non-error, and dependency-minimal.
///
/// Parameters:
///
/// * `n` : A 64-bit signed integer (`Int64`) to be converted.
///
/// Returns a `BigInt` value that represents the same numerical value as the
/// input.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt::from_int64(Int64(9223372036854775807)) // max value of Int64
///   inspect(big, content="9223372036854775807")
///   let neg = @bigint.BigInt::from_int64(Int64(-9223372036854775808)) // min value of Int64
///   inspect(neg, content="-9223372036854775808")
/// }
/// ```
pub fn BigInt::from_int64(n : Int64) -> BigInt {
  if n == Int64(0) {
    return zero
  }
  if n == Int64(1) {
    return one
  }
  if n == Int64(-1) {
    return neg_one
  }
  let (sign, mag) = if n < Int64(0) {
    (Negative, UInt64(0) - n.reinterpret_as_uint64())
  } else {
    (Positive, n.reinterpret_as_uint64())
  }
  let lo = mag.to_uint()
  let hi = (mag >> RADIX_BIT_LEN).to_uint()
  if hi == UInt(0) {
    { limbs: [lo], sign, len: 1, }
  } else {
    { limbs: [lo, hi], sign, len: 2, }
  }
}

///|
/// Converts an unsigned 64-bit integer to a `BigInt`.
///
/// Note: Called directly by the compiler on non-JS targets to lower `BigInt`
/// literals in `[2^63, 2^64 - 1]`. Keep this unary, non-error, and dependency-minimal.
///
/// Parameters:
///
/// * `n` : The unsigned 64-bit integer (`UInt64`) to be converted.
///
/// Returns a new `BigInt` with the same value as the input. The resulting
/// `BigInt` will always have a positive sign since the input is an unsigned
/// integer.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt::from_uint64(UInt64(12345678901234567890))
///   inspect(n, content="12345678901234567890")
///   let zero = @bigint.BigInt::from_uint64(UInt64(0))
///   inspect(zero, content="0")
/// }
/// ```
pub fn BigInt::from_uint64(n : UInt64) -> BigInt {
  if n == UInt64(0) {
    return zero
  }
  if n == UInt64(1) {
    return one
  }
  let lo = n.to_uint()
  let hi = (n >> RADIX_BIT_LEN).to_uint()
  if hi == UInt(0) {
    { limbs: [lo], sign: Positive, len: 1, }
  } else {
    { limbs: [lo, hi], sign: Positive, len: 2, }
  }
}

// Arithmetic Operations

///|
/// Negates a big integer, returning a new big integer with the opposite sign. If
/// the input is zero, returns zero.
///
/// Parameters:
///
/// * `self` : The big integer to negate.
///
/// Returns a new big integer with the opposite sign of the input, or zero if the
/// input is zero.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(-42), content="-42")
///   inspect(-@bigint.BigInt(-42), content="42")
///   inspect(@bigint.BigInt(-0), content="0")
/// }
/// ```
pub impl Neg for BigInt with fn neg(self : BigInt) -> BigInt {
  if self.is_zero() {
    return zero
  }
  { ..self, sign: if self.sign == Positive { Negative } else { Positive }, }
}

///|
/// Adds two arbitrary-precision integers. Handles positive and negative numbers
/// correctly by converting subtraction of negative numbers into addition of
/// positive numbers.
///
/// Parameters:
///
/// * `self` : The first big integer to add.
/// * `other` : The second big integer to add.
///
/// Returns a new `BigInt` that represents the sum of the two input numbers.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(9223372036854775807) // Max value of Int64
///   let b = @bigint.BigInt(1)
///   inspect(a + b, content="9223372036854775808") // Beyond Int64 range
///   inspect(-a + -b, content="-9223372036854775808")
/// }
/// ```
pub impl Add for BigInt with fn add(self : BigInt, other : BigInt) -> BigInt {
  if self.sign == Negative {
    if other.sign == Negative {
      return -(-other + -self)
    } else {
      return other - -self
    }
  } else if other.sign == Negative {
    return self - -other
  }
  let self_len = self.len
  let other_len = other.len
  let limbs = FixedArray::make(1 + max(self_len, other_len), UInt(0))
  let i = for carry = UInt64(0), i = 0; i < self_len ||
             i < other_len ||
             carry != 0; {
    let a = if i < self_len { self.limbs[i].to_uint64() } else { 0 }
    let b = if i < other_len { other.limbs[i].to_uint64() } else { 0 }
    let sum = a + b + carry
    limbs[i] = (sum & RADIX_MASK).to_uint()
    continue sum >> RADIX_BIT_LEN, i + 1
  } nobreak {
    i
  }
  { limbs, sign: Positive, len: i, }
}

///|
/// Subtracts one arbitrary-precision integer from another. Handles positive and
/// negative numbers appropriately.
///
/// Parameters:
///
/// * `self` : The minuend (the number to subtract from).
/// * `other` : The subtrahend (the number to be subtracted).
///
/// Returns a new `BigInt` representing the difference between `self` and
/// `other`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(12345678901234567890)
///   let b = @bigint.BigInt(9876543210987654321)
///   inspect(a - b, content="2469135690246913569")
///   inspect(-a - b, content="-22222222112222222211")
/// }
/// ```
pub impl Sub for BigInt with fn sub(self : BigInt, other : BigInt) -> BigInt {
  // first make sure self and other > 0
  if self.sign == Negative {
    if other.sign == Negative {
      return -other - -self
    } else {
      return -(other + -self)
    }
  } else if other.sign == Negative {
    return self + -other
  }
  // then make sure self >= other
  if self < other {
    return -(other - self)
  }
  let self_len = self.len
  let other_len = other.len
  let limbs = FixedArray::make(max(self_len, other_len), UInt(0))
  let i = for borrow = Int64(0), i = 0; i < self_len ||
             i < other_len ||
             borrow != Int64(0); {
    let a = if i < self_len { self.limbs[i].to_int64() } else { 0 }
    let b = if i < other_len { other.limbs[i].to_int64() } else { 0 }
    let diff = a - b - borrow // 0 <= a < radix, 0 <= b < radix, 0 <= borrow <= 1 => -radix <= diff < radix
    if diff < Int64(0) {
      limbs[i] = (diff + RADIX.reinterpret_as_int64())
        .reinterpret_as_uint64()
        .to_uint() // -radix <= diff < 0, so we don't need to mod by radix
      continue Int64(1), i + 1
    } else {
      limbs[i] = diff.reinterpret_as_uint64().to_uint() // 0 <= diff < radix, so we don't need to mod by radix
      continue Int64(0), i + 1
    }
  } nobreak {
    i
  }
  // Ensure the result has at least one limb with a value of zero if the result is zero
  let i = for i = i; i > 1 && limbs[i - 1] == 0; {
    continue i - 1
  } nobreak {
    i
  }
  { limbs, sign: Positive, len: i, }
}

///|
/// Multiplies two arbitrary-precision integers. Uses the most efficient
/// multiplication algorithm based on the size of the operands:
///
/// * Grade school multiplication for small numbers
/// * Karatsuba multiplication for large numbers
///
/// Parameters:
///
/// * `self` : The first arbitrary-precision integer to multiply.
/// * `other` : The second arbitrary-precision integer to multiply.
///
/// Returns the product of the two numbers. The sign of the result follows the
/// standard multiplication rules: positive if both operands have the same sign,
/// negative otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(12345678901234567890)
///   let b = @bigint.BigInt(-98765432109876543210)
///   inspect(a * b, content="-1219326311370217952237463801111263526900")
///   inspect(a * BigInt(0), content="0")
/// }
/// ```
pub impl Mul for BigInt with fn mul(self : BigInt, other : BigInt) -> BigInt {
  if self.is_zero() || other.is_zero() {
    return zero
  }
  // Specialize the (n-limb) x (1-limb) case. Factorial-style chains hit
  // this on every multiplication, and the general grade-school loop has
  // a per-i branch on `j < other_len` plus carry propagation overhead
  // that disappears here.
  let ret = if other.len == 1 {
    self.mul_single_limb(other.limbs.unsafe_get(0))
  } else if self.len == 1 {
    other.mul_single_limb(self.limbs.unsafe_get(0))
  } else if self.len < KARATSUBA_THRESHOLD || other.len < KARATSUBA_THRESHOLD {
    self.grade_school_mul(other)
  } else {
    self.karatsuba_mul(other)
  }
  { ..ret, sign: if self.sign == other.sign { Positive } else { Negative }, }
}

///|
/// Multiply the magnitude of `self` by a single radix-limb `x`. Returns
/// a `Positive`-signed result regardless of `self.sign` — the caller in
/// `Mul::mul` overwrites `sign` with the correct combined sign. This
/// matches the convention of the other magnitude-only multiply helpers
/// (`grade_school_mul`, `karatsuba_mul`). Do not call directly when a
/// signed product is needed.
///
/// Requires `self` to be non-zero and `x > 0`: with a zero operand the
/// result would be an all-zero magnitude with `len > 1`, breaking the
/// no-leading-zeros invariant. The call site in `Mul::mul` guarantees
/// this via its `is_zero` guard.
fn BigInt::mul_single_limb(self : BigInt, x : UInt32) -> BigInt {
  let n = self.len
  let limbs = FixedArray::make(n + 1, UInt(0))
  let x_u64 = x.to_uint64()
  let mut carry = UInt64(0)
  for i in 0..<n {
    let product = self.limbs[i].to_uint64() * x_u64 + carry
    limbs[i] = (product & RADIX_MASK).to_uint()
    carry = product >> RADIX_BIT_LEN
  }
  let len = if carry == UInt64(0) {
    n
  } else {
    limbs[n] = carry.to_uint()
    n + 1
  }
  { limbs, sign: Positive, len, }
}

// Simplest way to multiply two BigInts.

///|
fn BigInt::grade_school_mul(self : BigInt, other : BigInt) -> BigInt {
  let self_len = self.len
  let other_len = other.len
  let mut len = self_len + other_len
  let limbs = FixedArray::make(len, UInt(0))
  for i in 0..<self_len {
    let mut carry = UInt64(0)
    // Safety of unsafe_get/unsafe_set: row i's partial sum fits in
    // limbs[0..=i+other_len], so the carry flush ends with i + j <=
    // i + other_len < limbs.length(); the self/other reads are guarded
    // by self_len/other_len. The checked version relies on the same
    // invariant to not panic.
    for j = 0; j < other_len || carry != 0; j = j + 1 {
      let product = limbs.unsafe_get(i + j).to_uint64() +
        self.limbs.unsafe_get(i).to_uint64() *
        (if j < other_len { other.limbs.unsafe_get(j).to_uint64() } else { 0 }) +
        carry
      limbs.unsafe_set(i + j, (product & RADIX_MASK).to_uint())
      carry = product >> RADIX_BIT_LEN
    }
  }
  if limbs[self_len + other_len - 1] == 0 {
    len -= 1
  }
  { limbs, sign: Positive, len, }
}

// Karatsuba multiplication

///|
fn BigInt::karatsuba_mul(self : BigInt, other : BigInt) -> BigInt {
  let half = (max(self.len, other.len) + 1) / 2
  let (xl, xh) = self.split(half)
  let (yl, yh) = other.split(half)
  let p1 = xh * yh
  let p2 = xl * yl
  let p3 = (xh + xl) * (yh + yl)
  (p1 << (RADIX_BIT_LEN * 2 * half)) +
  ((p3 - p1 - p2) << (RADIX_BIT_LEN * half)) +
  p2
}

// Get the lower half of the number.

///|
fn BigInt::split(self : BigInt, half : Int32) -> (BigInt, BigInt) {
  if self.len <= half {
    return ({ ..self, sign: Positive, }, zero)
  }
  let lower_len = for i in half>..1 {
    if self.limbs[i] > 0 {
      break i + 1
    }
  } nobreak {
    1
  }
  let lower = FixedArray::make(lower_len, UInt(0))
  lower.unsafe_blit(0, self.limbs, 0, lower_len)
  let upper = FixedArray::make(self.len - half, UInt(0))
  upper.unsafe_blit(0, self.limbs, half, self.len - half)
  (
    { limbs: lower, sign: Positive, len: lower_len, },
    { limbs: upper, sign: Positive, len: self.len - half, },
  )
}

///|
/// Performs division between two arbitrary-precision integers, following
/// standard arithmetic rules for signed division.
///
/// Parameters:
///
/// * `self` : The dividend big integer.
/// * `other` : The divisor big integer.
///
/// Returns the quotient of the division.
///
/// Throws a panic if the divisor is zero.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(100)
///   let b = @bigint.BigInt(20)
///   inspect(a / b, content="5")
///   inspect(-a / b, content="-5")
///   inspect(a / -b, content="-5")
///   inspect(-a / -b, content="5")
/// }
/// ```
pub impl Div for BigInt with fn div(self : BigInt, other : BigInt) -> BigInt {
  self.div_rem(other).0
}

///|
/// Calculates the modulo (remainder) of dividing one big integer by another.
///
/// Parameters:
///
/// * `self` : The dividend big integer.
/// * `other` : The divisor big integer.
///
/// Returns the remainder of the division operation.
///
/// Throws a panic if `other` is zero.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(42)
///   let b = @bigint.BigInt(5)
///   inspect(a % b, content="2")
///   let c = @bigint.BigInt(-42)
///   let d = @bigint.BigInt(-5)
///   inspect(c % d, content="-2")
/// }
/// ```
pub impl Mod for BigInt with fn mod(self : BigInt, other : BigInt) -> BigInt {
  self.div_rem(other).1
}

///|
/// Returns the truncating quotient and remainder of `self` divided by `other`.
///
/// The quotient rounds toward zero and the remainder has the sign of `self`
/// unless it is zero, matching `(self / other, self % other)`.
///
/// Throws a panic if `other` is zero.
///
/// Example:
///
/// ```mbt check
/// test {
///   @debug.debug_inspect(@bigint.BigInt(7).div_rem(BigInt(3)), content="(2, 1)")
///   @debug.debug_inspect(
///     @bigint.BigInt(-7).div_rem(BigInt(3)),
///     content="(-2, -1)",
///   )
///   @debug.debug_inspect(@bigint.BigInt(7).div_rem(BigInt(-3)), content="(-2, 1)")
///   @debug.debug_inspect(
///     @bigint.BigInt(-7).div_rem(BigInt(-3)),
///     content="(2, -1)",
///   )
/// }
/// ```
pub fn BigInt::div_rem(self : BigInt, other : BigInt) -> (BigInt, BigInt) {
  if other.is_zero() {
    abort("division by zero")
  }
  let a = if self.sign == Negative { -self } else { self }
  let b = if other.sign == Negative { -other } else { other }
  let (q, r) = a.grade_school_div(b)
  (
    if self.sign == other.sign {
      q
    } else {
      -q
    },
    if self.sign == Negative {
      -r
    } else {
      r
    },
  )
}

// Simplest way to divide two BigInts.
// Assumption: other != zero.

///|
fn BigInt::grade_school_div(self : BigInt, other : BigInt) -> (BigInt, BigInt) {
  // Handle edge cases
  if self < other {
    return (zero, self)
  } else if self == other {
    return (one, zero)
  }
  if other.len == 1 {
    let number = other.limbs[0]
    let ret = self.copy()
    if number == 1 {
      return (ret, zero)
    }
    let a = ret.limbs
    let x = number.to_uint64()
    let y = for i in self.len>..0; y = UInt64(0) {
      let y = y << RADIX_BIT_LEN
      let y = y + a[i].to_uint64()
      a[i] = ((y / x) & RADIX_MASK).to_uint()
      continue y % x
    } nobreak {
      y
    }
    if ret.limbs[ret.len - 1] == 0 {
      return (
        { ..ret, len: ret.len - 1, },
        { limbs: FixedArray::make(1, y.to_uint()), sign: Positive, len: 1, },
      )
    }
    return (
      ret,
      { limbs: FixedArray::make(1, y.to_uint()), sign: Positive, len: 1, },
    )
  }

  // Cite: TAOCP Vol. 2, 4.3.1
  let dividend = self
  let divisor = other

  // D1. normalize
  // m = dividend.len - divisor.len
  // left shift dividend & divisor such that
  // - b[b.length() - 1] >= radix / 2
  // - a.length() == self.len + 1
  // where a and b represent the limbs of the adjusted dividend and divisor
  let lshift = max(
    0,
    RADIX_BIT_LEN - (64 - divisor.limbs[divisor.len - 1].to_int64().clz()),
  )
  let a_len = dividend.len
  let dividend = dividend << lshift
  let divisor = divisor << lshift
  let b_len = divisor.len
  let b = FixedArray::make(b_len, UInt64(0))
  for i in 0..<b_len {
    b[i] = divisor.limbs[i].to_uint64()
  }
  let a = FixedArray::make(a_len + 1, UInt64(0))
  for i in 0..<a_len {
    a[i] = dividend.limbs[i].to_uint64()
  }
  if dividend.limbs.length() > a_len {
    a[a_len] = dividend.limbs[a_len].to_uint64()
  }

  // invariant : divisor.limbs.last() >= radix / 2
  // if b[b_len - 1] < radix / 2 {
  //   panic()
  // }
  let a_len = a_len + 1
  // a is the adjusted dividend and b is the adjusted divisor
  let v1 = b[b_len - 1]
  let v2 = b[b_len - 2]
  let q = FixedArray::make(a_len - b_len, UInt(0))
  // D2 - D7 loop through m to 0
  for i in q.length()>..0 {
    let u0 = a[i + b_len]
    let u1 = a[i + b_len - 1]
    let u2 = a[i + b_len - 2]
    // D3 compute qh
    let mut qh = (u0 * RADIX + u1) / v1
    if qh * v2 > RADIX * (u0 * RADIX + u1 - qh * v1) + u2 {
      qh -= 1
    }
    // D4 divident = divident - qh * divisor
    let mut borrow = Int64(0)
    let mut carry = UInt64(0)
    for j in 0..<b_len {
      carry += qh * b[j]
      borrow += a[i + j].reinterpret_as_int64()
      borrow -= (carry & RADIX_MASK).reinterpret_as_int64()
      a[i + j] = (borrow & RADIX_MASK.reinterpret_as_int64()).reinterpret_as_uint64()
      borrow = borrow >> RADIX_BIT_LEN
      carry = carry >> RADIX_BIT_LEN
    }
    borrow += a[i + b_len].reinterpret_as_int64()
    borrow -= carry.reinterpret_as_int64()
    a[i + b_len] = (borrow & RADIX_MASK.reinterpret_as_int64()).reinterpret_as_uint64()
    borrow = borrow >> RADIX_BIT_LEN
    if borrow < Int64(0) {
      carry = UInt64(0)
      for j in 0..<b_len {
        carry += a[i + j]
        carry += b[j]
        a[i + j] = carry & RADIX_MASK
        carry = carry >> RADIX_BIT_LEN
      }
      carry += a[i + b_len]
      a[i + b_len] = carry & RADIX_MASK
      carry = carry >> RADIX_BIT_LEN
      borrow += carry.reinterpret_as_int64()
      qh -= 1
    }
    q[i] = qh.to_uint()
  }
  let len = if q[q.length() - 1] == 0 { q.length() - 1 } else { q.length() }

  // strip leading zeros
  let mut i = a.length() - 1
  while i >= 0 && a[i] == 0 {
    i -= 1
  }
  if i < 0 {
    i = 1
  } else {
    i += 1
  }
  let modulo = FixedArray::make(i, UInt(0))
  for j in 0..<i {
    modulo[j] = a[j].to_uint()
  }
  let modulo = { limbs: modulo, sign: Positive, len: i, }
  ({ limbs: q, sign: Positive, len, }, modulo >> lshift)
}

// Bitwise Operations

///|
/// Performs a left shift operation on a `BigInt` value. Preserves the sign of
/// the original number while shifting only its absolute value.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be shifted.
/// * `n` : The number of positions to shift left. Must be non-negative.
///
/// Returns a new `BigInt` value that is the result of shifting the absolute
/// value of the input left by `n` positions, maintaining the original sign.
///
/// Throws a panic if the shift count is negative.
///
/// Example:
///
/// ```mbt check
/// test {
///   let x = @bigint.BigInt(5)
///   inspect(x << 2, content="20")
///   let y = @bigint.BigInt(-5)
///   inspect(y << 2, content="-20")
/// }
/// ```
pub impl Shl for BigInt with fn shl(self : BigInt, n : Int32) -> BigInt {
  if n < 0 {
    abort("negative shift count")
  }
  if self.is_zero() || n == 0 {
    return self
  }
  let a = self.limbs
  let r = n % RADIX_BIT_LEN
  let lz = n / RADIX_BIT_LEN // number of leading zeros
  let extra = if r == 0 { 0 } else { 1 }
  let alloc_len64 = self.len.to_int64() + lz.to_int64() + extra.to_int64()
  if alloc_len64 > Int64(2147483647) {
    abort("BigInt::shl: result length exceeds Int32::max_value")
  }
  let new_limbs = FixedArray::make(alloc_len64.to_int(), UInt(0))
  let mut len = self.len + lz
  if r != 0 {
    let carry = for i in 0..<self.len; carry = UInt64(0) {
      let carry = carry | (a[i].to_uint64() << r)
      new_limbs[i + lz] = (carry & RADIX_MASK).to_uint()
      continue carry >> RADIX_BIT_LEN
    } nobreak {
      carry
    }
    if carry != 0 {
      new_limbs[self.len + lz] = carry.to_uint()
      len += 1
    }
  } else {
    new_limbs.unsafe_blit(lz, self.limbs, 0, self.len)
  }
  { limbs: new_limbs, sign: self.sign, len, }
}

///|
/// Performs arithmetic right shift operation on a big integer value. The shift
/// operation preserves the sign of the number while shifting the absolute value
/// right by `n` bits. For negative numbers, the result is rounded towards
/// negative infinity.
///
/// Parameters:
///
/// * `self` : The big integer value to be shifted.
/// * `n` : The number of bits to shift right. Must be non-negative.
///
/// Returns a new `BigInt` value that represents the result of shifting `self`
/// right by `n` bits.
///
/// Throws a panic if `n` is negative.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(1024)
///   inspect(n >> 3, content="128")
///   let neg = @bigint.BigInt(-1024)
///   inspect(neg >> 3, content="-128")
/// }
/// ```
pub impl Shr for BigInt with fn shr(self : BigInt, n : Int32) -> BigInt {
  if n < 0 {
    abort("negative shift count")
  }
  let r = n % RADIX_BIT_LEN
  let lz = n / RADIX_BIT_LEN
  if lz >= self.len {
    match self.sign {
      Positive => return zero
      Negative => return -one
    }
  }
  let mut new_len = self.len - lz
  if r == 0 {
    let new_limbs = FixedArray::make(new_len, UInt(0))
    new_limbs.unsafe_blit(0, self.limbs, lz, new_len)
    let result = { limbs: new_limbs, sign: self.sign, len: new_len, }
    if self.sign == Negative {
      for i in 0..<lz {
        if self.limbs[i] != 0 {
          return result - 1
        }
      }
    }
    result
  } else {
    let new_limbs = FixedArray::make(new_len, UInt(0))
    let a = self.limbs
    let carry = for i in self.len>..lz; carry = UInt64(0) {
      let x = a[i].to_uint64()
      new_limbs[i - lz] = ((x >> r) | carry).to_uint()
      continue (x << (RADIX_BIT_LEN - r)) & RADIX_MASK
    } nobreak {
      carry
    }
    if new_len > 1 && new_limbs[new_len - 1] == 0 {
      new_len -= 1
    }
    if self.sign == Negative {
      let mut has_remainder = carry != UInt64(0)
      if !has_remainder {
        for i in 0..<lz {
          if self.limbs[i] != 0 {
            has_remainder = true
            break
          }
        }
      }
      if has_remainder {
        return { limbs: new_limbs, sign: self.sign, len: new_len, } - 1
      }
    }
    { limbs: new_limbs, sign: self.sign, len: new_len, }
  }
}

// Comparison Operations

///|
/// Checks whether a `BigInt` value is equal to zero.
///
/// Note: Called directly by the compiler on non-JS targets to lower `0`
/// `BigInt` pattern matches.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be checked.
///
/// Returns `true` if the `BigInt` is zero, `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(0).is_zero(), content="true")
///   inspect(@bigint.BigInt(42).is_zero(), content="false")
///   inspect(@bigint.BigInt(-1).is_zero(), content="false")
/// }
/// ```
pub fn BigInt::is_zero(self : BigInt) -> Bool {
  self.len == 1 && self.limbs[0] == 0
}

///|
/// Compares two arbitrary-precision integers and returns their relative order.
///
/// Parameters:
///
/// * `self` : The first arbitrary-precision integer to compare.
/// * `other` : The second arbitrary-precision integer to compare.
///
/// Returns `-1`, `0`, or `1` across all backends:
///
/// * `-1` if `self` is less than `other`
/// * `0` if `self` equals `other`
/// * `1` if `self` is greater than `other`
///
/// Although the general `Compare` trait only requires the sign of the result,
/// `BigInt::compare` guarantees exact `-1`, `0`, or `1` return values.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(42)
///   let b = @bigint.BigInt(24)
///   let c = @bigint.BigInt(-42)
///   inspect(a.compare(b), content="1") // 42 > 24
///   inspect(b.compare(a), content="-1") // 24 < 42
///   inspect(c.compare(a), content="-1") // -42 < 42
///   inspect(a.compare(a), content="0") // 42 = 42
/// }
/// ```
pub impl Compare for BigInt with fn compare(self, other) {
  if self.sign != other.sign {
    return if self.sign == Positive { 1 } else { -1 }
  }
  let self_len = self.len
  let other_len = other.len
  if self_len != other_len {
    // More limbs means a larger magnitude, which orders the other way round
    // for negative values.
    return if (self_len > other_len) == (self.sign == Positive) {
      1
    } else {
      -1
    }
  }
  for i in self_len>..0 {
    let a = self.limbs[i]
    let b = other.limbs[i]
    if a != b {
      return if (a > b) == (self.sign == Positive) { 1 } else { -1 }
    }
  }
  0
}

///|
/// Compares two `BigInt` values for equality. Returns true if both numbers have
/// the same sign and magnitude.
///
/// Parameters:
///
/// * `self` : The first `BigInt` value to compare.
/// * `other` : The second `BigInt` value to compare.
///
/// Returns `true` if the two `BigInt` values are equal, `false` otherwise.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(123456789)
///   let b = @bigint.BigInt(123456789)
///   let c = @bigint.BigInt(-123456789)
///   inspect(a == b, content="true")
///   inspect(a == c, content="false")
/// }
/// ```
pub impl Eq for BigInt with fn equal(self, other) {
  if self.sign != other.sign || self.len != other.len {
    return false
  }
  for i in 0..<self.len {
    if self.limbs[i] != other.limbs[i] {
      return false
    }
  }
  true
}

///|
/// Converts a `BigInt` value to a string representation in the specified radix.
///
/// Parameters:
///
/// * `self` : The `BigInt` value to convert to a string.
/// * `radix` : The base to use for formatting (2 to 36). Defaults to 10.
///
/// Returns a string containing the representation of the number in the given
/// radix, with a leading minus sign for negative numbers. Digits above 9 use
/// lowercase letters (`a` to `z`).
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(12345678901234567890)
///   inspect(n.to_string(), content="12345678901234567890")
///   inspect(n.to_string(radix=16), content="ab54a98ceb1f0ad2")
///   let neg = @bigint.BigInt(-42)
///   inspect(neg.to_string(), content="-42")
///   let zero = @bigint.BigInt(0)
///   inspect(zero.to_string(), content="0")
/// }
/// ```
pub fn BigInt::to_string(self : BigInt, radix~ : Int32 = 10) -> String {
  if radix < 2 || radix > 36 {
    abort("radix must be between 2 and 36")
  }
  if radix != 10 {
    return self.to_string_radix(radix)
  }
  // This function first converts the BigInt to a decimal representation, with a radix of 2^(`decimal_radix_bit_len`).
  // Then it converts the decimal representation to a string slot by slot.
  if self.is_zero() {
    return "0"
  }
  let decimal_radix_bit_len = 19 - 1 - (1 + RADIX_BIT_LEN) / 3 // < len(9,223,372,036,854,775,807) - len(2^RADIX_BIT_LEN). len means the number of digits in decimal.
  let decimal_mask = Int64(10_000_000) // 10^(decimal_radix_bit_len). TODO: compute it when we have power function.
  // The following value should fit well into an Int without precision loss.
  // This is an approximation of the number of slots needed to represent the decimal value.
  let decimal_len = unchecked_double_to_int(
    (self.len.to_int64() * RADIX_BIT_LEN.to_int64()).to_double() *
    DECIMAL_RATIO /
    decimal_radix_bit_len.to_double() +
    1,
  )
  let v = Array::make(decimal_len, Int64(0))
  let mut v_idx = 0
  for i in self.len>..0 {
    let mut x = self.limbs[i].to_int64()
    for j in 0..<v_idx {
      let y = (v[j] << RADIX_BIT_LEN) | x
      x = y / decimal_mask
      v[j] = y % decimal_mask
    }
    while x > Int64(0) {
      v[v_idx] = x % decimal_mask
      v_idx += 1
      x /= decimal_mask
    }
  }
  // Materialize the decimal digits into a pre-sized buffer, filling from the
  // least-significant end, so the result is built with a single allocation
  // instead of the O(n^2) prepending string concatenations this used to do.
  let cap = v_idx * decimal_radix_bit_len + 1 // +1 for an optional sign
  let chars = FixedArray::make(cap, '0')
  let mut pos = cap
  // Lower slots each contribute exactly `decimal_radix_bit_len` digits,
  // zero-padded (the most-significant slot is handled separately to avoid leading zeros).
  for i in 0..<(v_idx - 1) {
    let mut x = v[i]
    for _ in 0..<decimal_radix_bit_len {
      pos -= 1
      chars[pos] = char_from_digit((x % Int64(10)).to_int())
      x /= Int64(10)
    }
  }
  // The most-significant slot is emitted without leading zeros. `v_idx >= 1`
  // and the top slot is non-zero (guarded by the is_zero() check above).
  for x = v[v_idx - 1]; x > Int64(0); x = x / Int64(10) {
    pos -= 1
    chars[pos] = char_from_digit((x % Int64(10)).to_int())
  }
  if self.sign == Negative {
    pos -= 1
    chars[pos] = '-'
  }
  String::from_array(chars[pos:])
}

///|
fn BigInt::to_string_radix(self : BigInt, radix : Int32) -> String {
  if self.is_zero() {
    return "0"
  }
  match pow2_shift(radix) {
    Some(shift) => self.to_string_radix_pow2(shift)
    None => {
      // Same limb-by-limb conversion as the radix-10 path in to_string:
      // convert to base chunk = radix^chunk_len using only Int64 division,
      // then emit chunk_len digits per slot. This replaces one full BigInt
      // division per output digit with one Int64 division per digit.
      let radix64 = radix.to_int64()
      // Largest radix^chunk_len such that (slot << RADIX_BIT_LEN) | limb
      // still fits in Int64 (slots stay below 2^(63 - RADIX_BIT_LEN)).
      let chunk_limit = Int64(0x7FFF_FFFF_FFFF_FFFF) >> RADIX_BIT_LEN
      let mut chunk = radix64
      let mut chunk_len = 1
      while chunk <= chunk_limit / radix64 {
        chunk = chunk * radix64
        chunk_len += 1
      }
      // Digits in radix >= 3 never exceed the bit count, so this bounds the
      // number of slots.
      let slots64 = self.len.to_int64() *
        RADIX_BIT_LEN.to_int64() /
        chunk_len.to_int64() +
        Int64(2)
      if slots64 > Int64(2147483647) {
        abort("BigInt::to_string: string length exceeds Int32::max_value")
      }
      let slots = slots64.to_int()
      let v = Array::make(slots, Int64(0))
      let mut v_idx = 0
      for i in self.len>..0 {
        let mut x = self.limbs[i].to_int64()
        for j in 0..<v_idx {
          let y = (v[j] << RADIX_BIT_LEN) | x
          x = y / chunk
          v[j] = y % chunk
        }
        while x > Int64(0) {
          v[v_idx] = x % chunk
          v_idx += 1
          x /= chunk
        }
      }
      let cap64 = v_idx.to_int64() * chunk_len.to_int64() + Int64(1) // +1 for an optional sign
      if cap64 > Int64(2147483647) {
        abort("BigInt::to_string: string length exceeds Int32::max_value")
      }
      let cap = cap64.to_int()
      let chars = FixedArray::make(cap, '0')
      let mut pos = cap
      // Lower slots each contribute exactly chunk_len digits, zero-padded.
      for i in 0..<(v_idx - 1) {
        let mut x = v[i]
        for _ in 0..<chunk_len {
          pos -= 1
          chars[pos] = char_from_digit((x % radix64).to_int())
          x /= radix64
        }
      }
      // The most-significant slot is emitted without leading zeros; it is
      // non-zero because self is non-zero.
      for x = v[v_idx - 1]; x > Int64(0); x = x / radix64 {
        pos -= 1
        chars[pos] = char_from_digit((x % radix64).to_int())
      }
      if self.sign == Negative {
        pos -= 1
        chars[pos] = '-'
      }
      String::from_array(chars[pos:])
    }
  }
}

///|
fn radix_pow2_digit_len(bit_len : Int64, shift : Int32) -> Int64 {
  let shift64 = shift.to_int64()
  (bit_len + shift64 - Int64(1)) / shift64
}

///|
fn BigInt::to_string_radix_pow2(self : BigInt, shift : Int32) -> String {
  let is_negative = self.sign == Negative
  let value = if is_negative { -self } else { self }
  let radix_bits = RADIX_BIT_LEN.to_int64()
  let bit_len = value.len.to_int64() * radix_bits -
    value.limbs[value.len - 1].clz().to_int64()
  let shift64 = shift.to_int64()
  let digit_len64 = radix_pow2_digit_len(bit_len, shift)
  let total_len64 = digit_len64 +
    (if is_negative { Int64(1) } else { Int64(0) })
  if total_len64 > Int64(2147483647) {
    abort("BigInt::to_string: string length exceeds Int32::max_value")
  }
  let digit_len = digit_len64.to_int()
  let builder = StringBuilder(capacity=total_len64.to_int())
  if is_negative {
    builder.write_char('-')
  }
  let mask = (UInt64(1) << shift) - UInt64(1)
  for pos in digit_len>..0 {
    let bit_index = pos.to_int64() * shift64
    let limb_index = (bit_index / radix_bits).to_int()
    let offset = (bit_index % radix_bits).to_int()
    let mut chunk = value.limbs[limb_index].to_uint64() >> offset
    if offset + shift > RADIX_BIT_LEN && limb_index + 1 < value.len {
      chunk = chunk |
        (value.limbs[limb_index + 1].to_uint64() << (RADIX_BIT_LEN - offset))
    }
    let digit = (chunk & mask).to_int()
    builder.write_char(char_from_digit(digit))
  }
  builder.to_string()
}

///|
fn BigInt::from_string_radix(input : StringView, radix : Int32) -> BigInt raise {
  match pow2_shift(radix) {
    Some(shift) => BigInt::from_string_radix_pow2(input, radix, shift)
    None => {
      let (sign, digits) : (Sign, StringView) = match input {
        ['-', .. rest] => (Negative, rest)
        rest => (Positive, rest)
      }
      if digits.is_empty() {
        syntax_err()
      }
      let base = BigInt::from_int(radix)
      let acc = for cu in digits.code_units(); acc = zero {
        guard digit_from_char(cu) is Some(digit) && digit < radix else {
          syntax_err()
        }
        continue acc * base + BigInt::from_int(digit)
      } nobreak {
        acc
      }
      if sign == Negative {
        -acc
      } else {
        acc
      }
    }
  }
}

///|
fn BigInt::from_string_radix_pow2(
  input : StringView,
  radix : Int32,
  shift : Int32,
) -> BigInt raise {
  let (sign, digits) : (Sign, StringView) = match input {
    ['-', .. rest] => (Negative, rest)
    rest => (Positive, rest)
  }
  if digits.is_empty() {
    syntax_err()
  }
  // Skip leading zeros and validate the first non-zero digit before allocating
  // `limbs` so malformed huge inputs fail fast.
  let first = for i, cu in digits.code_units() {
    if cu != '0' {
      guard digit_from_char(cu) is Some(digit) && digit < radix else {
        syntax_err()
      }
      break i
    }
  } nobreak {
    return zero
  }
  let len = digits.length()
  let digits_count = len - first
  let shift64 = shift.to_int64()
  let radix_bits = RADIX_BIT_LEN.to_int64()
  let total_bits = digits_count.to_int64() * shift64
  let b_len = ((total_bits + radix_bits - Int64(1)) / radix_bits).to_int()
  let limbs = FixedArray::make(b_len, UInt(0))
  for i in len>..first; bit_pos = Int64(0) {
    guard digit_from_char(digits.unsafe_get(i)) is Some(digit) && digit < radix else {
      syntax_err()
    }
    let limb_index = (bit_pos / radix_bits).to_int()
    let offset = (bit_pos % radix_bits).to_int()
    let val = digit.reinterpret_as_uint().to_uint64()
    limbs[limb_index] = (limbs[limb_index].to_uint64() | (val << offset)).to_uint()
    if offset + shift > RADIX_BIT_LEN {
      let hi = val >> (RADIX_BIT_LEN - offset)
      limbs[limb_index + 1] = (limbs[limb_index + 1].to_uint64() | hi).to_uint()
    }
    continue bit_pos + shift64
  }
  let b_len = normalize_len(limbs, b_len)
  let sign = if b_len == 1 && limbs[0] == 0 { Positive } else { sign }
  { limbs, sign, len: b_len, }
}

///|
/// Parses a string into a `BigInt` using the specified base (2 to 36).
///
/// Returns an error if the input is malformed or the base is invalid.
#internal(internal, "use `@string.parse_bigint` instead")
#doc(hidden)
pub fn parse_bigint(str : StringView, base~ : Int32 = 10) -> BigInt raise {
  if base < 2 || base > 36 {
    base_err()
  }
  if base != 10 {
    return BigInt::from_string_radix(str, base)
  }
  BigInt::from_string_dec(str)
}

///|
/// The number of decimal digits `from_string_dec` consumes per step:
/// 10^9 is the largest power of ten below `RADIX`.
const DECIMAL_LIMB_CHUNK_DIGITS = 9

///|
/// Returns the number of limbs `from_string_dec` allocates for an input of
/// `len` characters.
///
/// The input is less than 10^len, which needs at most
/// ceil(len * log2(10)) <= floor(len * BITS_PER_DECIMAL_DIGIT) + 1 bits.
fn decimal_limb_capacity(len : Int32) -> Int32 {
  (
    unchecked_double_to_int(len.to_double() * BITS_PER_DECIMAL_DIGIT) +
    1 +
    RADIX_BIT_LEN
  ) /
  RADIX_BIT_LEN +
  1
}

///|
/// Parses a decimal string.
///
/// The digits are consumed in chunks of up to `DECIMAL_LIMB_CHUNK_DIGITS`.
/// Each chunk multiplies the limbs in use by 10^chunk_length and adds the
/// chunk, so the work per chunk is proportional to the current magnitude,
/// not to the final one.
fn BigInt::from_string_dec(input : StringView) -> BigInt raise {
  let (sign, start) : (Sign, Int32) = match input {
    ['-', ..] => (Negative, 1)
    _ => (Positive, 0)
  }
  let len = input.length()
  if start == len {
    syntax_err()
  }
  let digits = len - start
  let b = FixedArray::make(decimal_limb_capacity(digits), UInt(0))
  // The first chunk takes the leftover digits so that the rest are full.
  let first_take = match digits % DECIMAL_LIMB_CHUNK_DIGITS {
    0 => DECIMAL_LIMB_CHUNK_DIGITS
    r => r
  }
  let used = for i = start, take = first_take, used = 0 {
    if i >= len {
      break used
    }
    let (chunk, scale) = for k in 0..<take; chunk = UInt64(0), scale = UInt64(1) {
      let x = input.unsafe_get(i + k).to_int() - '0'
      if x < 0 || x > 9 {
        syntax_err()
      }
      continue chunk * UInt64(10) + x.reinterpret_as_uint().to_uint64(),
        scale * UInt64(10)
    } nobreak {
      (chunk, scale)
    }
    // limb * scale + carry <= (2^32 - 1) * 10^9 + 10^9 < 2^64, and the carry
    // out of the top limb is below 10^9 + 1 < 2^32.
    let mut carry = chunk
    for j in 0..<used {
      carry += b[j].to_uint64() * scale
      b[j] = (carry & RADIX_MASK).to_uint()
      carry = carry >> RADIX_BIT_LEN
    }
    if carry != UInt64(0) {
      // `decimal_limb_capacity` leaves room for every limb this can create.
      b[used] = carry.to_uint()
      continue i + take, DECIMAL_LIMB_CHUNK_DIGITS, used + 1
    }
    continue i + take, DECIMAL_LIMB_CHUNK_DIGITS, used
  }
  // `zero` itself is initialized through this function, so build the zero
  // value here instead of returning it.
  if used == 0 {
    return { limbs: b, sign: Positive, len: 1, }
  }
  { limbs: b, sign, len: used, }
}

///|
fn BigInt::copy(self : BigInt) -> BigInt {
  let new_limbs = FixedArray::make(self.len, UInt(0))
  new_limbs.unsafe_blit(0, self.limbs, 0, self.len)
  { limbs: new_limbs, sign: self.sign, len: self.len, }
}

///|
/// Normalizes the len field by finding the highest non-zero limb.
/// Ensures that the BigInt invariant is maintained: if all limbs are 0, len must be 1.
fn normalize_len(limbs : FixedArray[UInt32], max_len : Int32) -> Int32 {
  let mut actual_len = max_len
  while actual_len > 1 && limbs[actual_len - 1] == UInt(0) {
    actual_len -= 1
  }
  actual_len
}

///|
fn[T : Compare] max(a : T, b : T) -> T {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// Computes the result of raising a `BigInt` to the power of another `BigInt`,
/// with an optional modulus.
///
/// When a modulus is provided, computes the modular exponentiation using the
/// square-and-multiply algorithm. This is particularly useful in cryptographic
/// applications where direct exponentiation would result in numbers too large to
/// handle efficiently.
///
/// Parameters:
///
/// * `self` : The base number to be raised to a power.
/// * `exp` : The exponent (must be non-negative).
/// * `modulus` : Optional modulus for modular exponentiation (must be positive
/// if provided).
///
/// Returns the result of the exponentiation, or the result modulo `modulus` if a
/// modulus is provided.
///
/// Throws:
///
/// * Aborts if the exponent is negative.
/// * Aborts if the provided modulus is zero or negative.
///
/// Example:
///
/// ```mbt check
/// test {
///   let base = @bigint.BigInt(3)
///   let exp = @bigint.BigInt(4)
///   inspect(base.pow(exp), content="81")
///   inspect(base.pow(exp, modulus=BigInt(10)), content="1")
/// }
/// ```
pub fn BigInt::pow(self : BigInt, exp : BigInt, modulus? : BigInt) -> BigInt {
  if exp.sign == Negative {
    abort("negative exponent")
  }
  match modulus {
    None => {
      if exp.is_zero() {
        return one
      }
      if self.is_zero() {
        return zero
      }
      if self == one {
        return one
      }
      if self == neg_one {
        return if (exp.limbs[0] & UInt(1)) == UInt(0) { one } else { neg_one }
      }
      let top = exp.limbs[exp.len - 1]
      let top_bits = RADIX_BIT_LEN - top.clz()
      let mut result = self
      for b in (top_bits - 1)>..0 {
        result = result * result
        if ((top >> b) & UInt(1)) != UInt(0) {
          result = result * self
        }
      }
      for i in (exp.len - 1)>..0 {
        let word = exp.limbs[i]
        for b in RADIX_BIT_LEN>..0 {
          result = result * result
          if ((word >> b) & UInt(1)) != UInt(0) {
            result = result * self
          }
        }
      }
      result
    }
    Some(modulus) => {
      guard! !(modulus.is_zero() || modulus.sign == Negative)
      if modulus == one {
        return zero
      }
      if exp.is_zero() {
        return one
      }
      let r = self % modulus
      let base = if r.sign == Negative { r + modulus } else { r }
      if base.is_zero() {
        return zero
      }
      if base == one {
        return one
      }
      if base == modulus - one {
        return if (exp.limbs[0] & UInt(1)) == UInt(0) { one } else { base }
      }
      let top = exp.limbs[exp.len - 1]
      let top_bits = RADIX_BIT_LEN - top.clz()
      let mut result = base
      for b in (top_bits - 1)>..0 {
        result = result * result % modulus
        if ((top >> b) & UInt(1)) != UInt(0) {
          result = result * base % modulus
        }
      }
      for i in (exp.len - 1)>..0 {
        let word = exp.limbs[i]
        for b in RADIX_BIT_LEN>..0 {
          result = result * result % modulus
          if ((word >> b) & UInt(1)) != UInt(0) {
            result = result * base % modulus
          }
        }
      }
      result
    }
  }
}

///|
fn from_octets_limbs_len(byte_len : Int32) -> Int32 {
  let bytes_per_limb = RADIX_BIT_LEN / 8
  let full_limbs = byte_len / bytes_per_limb
  if byte_len % bytes_per_limb == 0 {
    full_limbs
  } else {
    full_limbs + 1
  }
}

///|
/// Converts a big-endian byte sequence to a `BigInt` value with an optional
/// sign. Interprets the input bytes as a big-endian representation of an
/// unsigned integer, and applies the specified sign to create the final `BigInt`
/// value.
///
/// Parameters:
///
/// * `input` : A sequence of bytes representing the magnitude of the number in
/// big-endian order. An empty sequence represents a zero magnitude.
/// * `signum` : An integer specifying the sign of the resulting number
/// (default: 1). A positive value creates a positive number, a negative value
/// creates a negative number, and 0 returns zero regardless of the input bytes.
///
/// Returns a `BigInt` value representing the number encoded in the byte sequence
/// with the specified sign.
///
/// An empty byte sequence yields zero for any `signum`, matching the behavior
/// of Java's `BigInteger`, Python's `int.from_bytes`, and Rust's `num-bigint`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let bytes = b"\x01\x02\x03" // Represents 0x010203
///   let positive = @bigint.BigInt::from_octets(bytes)
///   let negative = @bigint.BigInt::from_octets(bytes, signum=-1)
///   inspect(positive, content="66051")
///   inspect(negative, content="-66051")
///   inspect(@bigint.BigInt::from_octets(b""), content="0")
/// }
/// ```
pub fn BigInt::from_octets(input : BytesView, signum~ : Int32 = 1) -> BigInt {
  let len = input.length() // number of bytes
  if signum == 0 {
    return zero
  } else if signum < 0 {
    return -BigInt::from_octets(input)
  }
  if len == 0 {
    return zero
  }
  let byte_per_limb = RADIX_BIT_LEN / 8
  let div = len / byte_per_limb
  let head_len = len % byte_per_limb // number of bytes in the most significant limb
  let limbs_len = from_octets_limbs_len(len)
  let limbs = FixedArray::make(limbs_len, UInt(0))
  // head at most significant limb
  for i in 0..<head_len {
    limbs[limbs_len - 1] = (limbs[limbs_len - 1] << 8) | input[i].to_uint()
  }
  // tail: at RADIX_BIT_LEN == 32 a limb is exactly one big-endian 32-bit word,
  // so the shift-accumulate loop collapses to a single u32be read. That
  // constant is pinned by a test in bigint_default_wbtest.mbt, so narrowing it
  // fails there rather than silently mis-decoding here.
  for i in 0..<div {
    guard! input[len - byte_per_limb - i * byte_per_limb:] is [u32be(word), ..]
    limbs[i] = word
  }
  { limbs, sign: Positive, len: normalize_len(limbs, limbs_len), }
}

///|
fn octets_byte_length(len : Int32, top_limb : UInt32) -> Int64 {
  let head_bits = RADIX_BIT_LEN - top_limb.clz()
  let tail_len = len - 1
  ((head_bits + 7) / 8).to_int64() +
  tail_len.to_int64() * (RADIX_BIT_LEN / 8).to_int64()
}

///|
/// Converts a non-negative arbitrary-precision integer to a big-endian byte
/// sequence. The output can be padded with leading zeros to meet a specified
/// length requirement, but only if the actual length is less than the requested
/// length.
///
/// Parameters:
///
/// * `self` : The arbitrary-precision integer to convert. Must be non-negative.
/// * `length` : Optional minimum length of the output byte sequence. If
/// provided, must be positive. Defaults to 1 if not specified.
///
/// Returns a byte sequence representing the number in big-endian order, possibly
/// padded with leading zeros to reach the specified length.
///
/// Throws a panic if:
///
/// * The input number is negative
/// * The specified length is negative or zero
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(0xabcdef)
///   inspect(n.to_octets(length=4), content="b\"\\x00\\xab\\xcd\\xef\"")
///   let m = @bigint.BigInt(0)
///   inspect(m.to_octets(), content="b\"\\x00\"")
/// }
/// ```
pub fn BigInt::to_octets(self : BigInt, length? : Int32) -> Bytes {
  let length = match length {
    None => 1
    Some(l) => if l <= 0 { abort("negative length") } else { l }
  }
  if self.is_zero() {
    return Bytes::make(max(1, length), b'\x00')
  }
  if self.sign == Negative {
    abort("negative BigInt")
  }
  let len64 = octets_byte_length(self.len, self.limbs[self.len - 1])
  if len64 > Int64(2147483647) {
    abort("BigInt::to_octets: length exceeds Int32::max_value")
  }
  let len = max(length, len64.to_int())
  let result = FixedArray::make(len, b'\x00')
  for i in 0..<len {
    if i / 4 >= self.len {
      break
    }
    result[len - 1 - i] = ((self.limbs[i / 4] >> (i % 4 * 8)) & UInt(0xff))
      .reinterpret_as_int()
      .to_byte()
  }
  unsafe_fixedarray_to_bytes(result)
}

///|
/// Performs a bitwise AND operation between two arbitrary-precision integers.
///
/// The operation is performed using two's complement representation, which means
/// it handles both positive and negative numbers correctly. For negative
/// numbers, the function first converts them to their two's complement form,
/// performs the AND operation, and then converts the result back if necessary.
///
/// Parameters:
///
/// * `self` : The first arbitrary-precision integer operand.
/// * `other` : The second arbitrary-precision integer operand.
///
/// Returns a new `BigInt` representing the result of the bitwise AND operation.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(42) // 0b101010
///   let b = @bigint.BigInt(-12) // ~0b1011 + 1
///   inspect(a & b, content="32") // 0b100000
///   let a = @bigint.BigInt(-8) // ~0b111 + 1
///   let b = @bigint.BigInt(-4) // ~0b11 + 1
///   inspect(a & b, content="-8") // ~0b1011 + 1
/// }
/// ```
pub impl BitAnd for BigInt with fn land(self : BigInt, other : BigInt) -> BigInt {
  let max_length = if self.len < other.len {
    other.len + 1
  } else {
    self.len + 1
  }
  // Extend the limbs to store the sign bits
  let x_limbs = FixedArray::make(max_length, UInt(0))
  x_limbs.unsafe_blit(0, self.limbs, 0, self.len)
  let y_limbs = FixedArray::make(max_length, UInt(0))
  y_limbs.unsafe_blit(0, other.limbs, 0, other.len)

  // Calculate the complement code per 2
  if self.sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] += 1
      if x_limbs[i] != UInt(0x0) {
        break
      }
    }
  }
  if other.sign == Negative {
    for i in 0..<y_limbs.length() {
      y_limbs[i] = y_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<y_limbs.length() {
      y_limbs[i] += 1
      if y_limbs[i] != UInt(0x0) {
        break
      }
    }
  }

  // Bit Ops
  for i in 0..<x_limbs.length() {
    x_limbs[i] = x_limbs[i] & y_limbs[i]
  }

  // Check whether the result is either positive or negative
  let new_sign = if x_limbs[x_limbs.length() - 1] == UInt(0xFFFFFFFF) {
    Negative
  } else {
    Positive
  }

  // Restore as true code
  if new_sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] -= 1
      if x_limbs[i] != UInt(0xFFFFFFFF) {
        break
      }
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
  }

  // return the result
  let limbs = FixedArray::make(max_length, UInt(0))
  limbs.unsafe_blit(0, x_limbs, 0, max_length)
  { limbs, sign: new_sign, len: normalize_len(limbs, max_length), }
}

///|
/// Performs a bitwise OR operation between two arbitrary-precision integers,
/// following two's complement representation for negative numbers.
///
/// Parameters:
///
/// * `self` : The first arbitrary-precision integer operand.
/// * `other` : The second arbitrary-precision integer operand.
///
/// Returns a new `BigInt` representing the result of the bitwise OR operation.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(42)
///   let b = @bigint.BigInt(-12)
///   inspect(a | b, content="-2")
///   let c = @bigint.BigInt(-8)
///   let d = @bigint.BigInt(-4)
///   inspect(c | d, content="-4")
/// }
/// ```
pub impl BitOr for BigInt with fn lor(self : BigInt, other : BigInt) -> BigInt {
  let max_length = if self.len < other.len {
    other.len + 1
  } else {
    self.len + 1
  }
  // Extend the limbs to store the sign bits
  let x_limbs = FixedArray::make(max_length, UInt(0))
  x_limbs.unsafe_blit(0, self.limbs, 0, self.len)
  let y_limbs = FixedArray::make(max_length, UInt(0))
  y_limbs.unsafe_blit(0, other.limbs, 0, other.len)

  // Calculate the complement code per 2
  if self.sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] += 1
      if x_limbs[i] != UInt(0x0) {
        break
      }
    }
  }
  if other.sign == Negative {
    for i in 0..<y_limbs.length() {
      y_limbs[i] = y_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<y_limbs.length() {
      y_limbs[i] += 1
      if y_limbs[i] != UInt(0x0) {
        break
      }
    }
  }

  // Bit Ops
  for i in 0..<x_limbs.length() {
    x_limbs[i] = x_limbs[i] | y_limbs[i]
  }

  // Check whether the result is either positive or negative
  let new_sign = if x_limbs[x_limbs.length() - 1] == UInt(0xFFFFFFFF) {
    Negative
  } else {
    Positive
  }

  // Restore as true code
  if new_sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] -= 1
      if x_limbs[i] != UInt(0xFFFFFFFF) {
        break
      }
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
  }

  // return the result
  let limbs = FixedArray::make(max_length, UInt(0))
  limbs.unsafe_blit(0, x_limbs, 0, max_length)
  { limbs, sign: new_sign, len: normalize_len(limbs, max_length), }
}

///|
/// Performs a bitwise XOR operation between two `BigInt` values, treating them
/// as two's complement binary numbers.
///
/// Parameters:
///
/// * `self` : The first `BigInt` operand.
/// * `other` : The second `BigInt` operand.
///
/// Returns a new `BigInt` value representing the bitwise XOR of the two
/// operands.
///
/// Example:
///
/// ```mbt check
/// test {
///   let a = @bigint.BigInt(42)
///   let b = @bigint.BigInt(-7)
///   inspect(a ^ b, content="-45")
///   let a = @bigint.BigInt(42)
///   inspect(a ^ a, content="0") // XOR with self gives 0
/// }
/// ```
pub impl BitXOr for BigInt with fn lxor(self : BigInt, other : BigInt) -> BigInt {
  let max_length = if self.len < other.len {
    other.len + 1
  } else {
    self.len + 1
  }
  // Extend the limbs to store the sign bits
  let x_limbs = FixedArray::make(max_length, UInt(0))
  x_limbs.unsafe_blit(0, self.limbs, 0, self.len)
  let y_limbs = FixedArray::make(max_length, UInt(0))
  y_limbs.unsafe_blit(0, other.limbs, 0, other.len)

  // Calculate the complement code per 2
  if self.sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] += 1
      if x_limbs[i] != UInt(0x0) {
        break
      }
    }
  }
  if other.sign == Negative {
    for i in 0..<y_limbs.length() {
      y_limbs[i] = y_limbs[i] ^ UInt(0xFFFFFFFF)
    }
    for i in 0..<y_limbs.length() {
      y_limbs[i] += 1
      if y_limbs[i] != UInt(0x0) {
        break
      }
    }
  }

  // Bit Ops
  for i in 0..<x_limbs.length() {
    x_limbs[i] = x_limbs[i] ^ y_limbs[i]
  }

  // Check whether the result is either positive or negative
  let new_sign = if x_limbs[x_limbs.length() - 1] == UInt(0xFFFFFFFF) {
    Negative
  } else {
    Positive
  }

  // Restore as true code
  if new_sign == Negative {
    for i in 0..<x_limbs.length() {
      x_limbs[i] -= 1
      if x_limbs[i] != UInt(0xFFFFFFFF) {
        break
      }
    }
    for i in 0..<x_limbs.length() {
      x_limbs[i] = x_limbs[i] ^ UInt(0xFFFFFFFF)
    }
  }

  // return the result
  let limbs = FixedArray::make(max_length, UInt(0))
  limbs.unsafe_blit(0, x_limbs, 0, max_length)
  { limbs, sign: new_sign, len: normalize_len(limbs, max_length), }
}

///|
/// Converts a `BigInt` to a 32-bit signed integer (`Int`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a 32-bit signed integer representing the lower 32 bits of the input
/// `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(2147483648) // 2^31
///   inspect(big.to_int(), content="-2147483648") // Overflow to Int.min_value
/// }
/// ```
pub fn BigInt::to_int(self : BigInt) -> Int32 {
  self.to_uint().reinterpret_as_int()
}

///|
/// Converts a `BigInt` to an unsigned 32-bit integer (`UInt`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a `UInt` value representing the lower 32 bits of the input `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(42)
///   inspect(n.to_uint(), content="42")
///   let neg = @bigint.BigInt(-1)
///   inspect(neg.to_uint(), content="4294967295") // 2^32 - 1
/// }
/// ```
pub fn BigInt::to_uint(self : BigInt) -> UInt32 {
  // Truncation to the low 32 bits is a ring homomorphism, so for a
  // negative value it is the wrapping negation of the magnitude's low
  // limb. (Adding one modulus and reading the limb would be wrong
  // whenever the sum is still negative, i.e. whenever |self| > 2^32.)
  if self.sign == Negative {
    UInt(0) - self.limbs[0]
  } else {
    self.limbs[0]
  }
}

///|
/// Converts a `BigInt` to a signed 64-bit integer (`Int64`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a 64-bit signed integer (`Int64`) representing the lower 64 bits of
/// the input `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let big = @bigint.BigInt(9223372036854775807) // max value of Int64
///   inspect(big.to_int64(), content="9223372036854775807")
///   let bigger = big + 1
///   inspect(bigger.to_int64(), content="-9223372036854775808") // Overflow to Int64.min_value
/// }
/// ```
pub fn BigInt::to_int64(self : BigInt) -> Int64 {
  self.to_uint64().reinterpret_as_int64()
}

///|
/// Converts a `BigInt` to an unsigned 64-bit integer (`UInt64`).
///
/// Parameters:
///
/// * `self` : The `BigInt` value to be converted.
///
/// Returns a `UInt64` value representing the lower 64 bits of the input
/// `BigInt`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let n = @bigint.BigInt(12345678901234567890)
///   inspect(n.to_uint64(), content="12345678901234567890")
///   let neg = @bigint.BigInt(-1)
///   inspect(neg.to_uint64(), content="18446744073709551615") // 2^64 - 1
/// }
/// ```
pub fn BigInt::to_uint64(self : BigInt) -> UInt64 {
  let len = 64 / RADIX_BIT_LEN
  let len = if self.len < len { self.len } else { len }
  let mut result = UInt64(0)
  for i in len>..0 {
    result = result << RADIX_BIT_LEN
    result = result | (self.limbs[i].to_uint64() & RADIX_MASK)
  }
  // Truncation to the low 64 bits is a ring homomorphism, so for a
  // negative value it is the wrapping negation of the magnitude's low
  // bits. (Adding one modulus and reading the limbs would be wrong
  // whenever the sum is still negative, i.e. whenever |self| > 2^64.)
  if self.sign == Negative {
    UInt64(0) - result
  } else {
    result
  }
}

///|
/// Returns the number of bits required to represent a `BigInt` value in two's
/// complement format, excluding the sign bit.
///
/// Parameters:
///
/// * `self` : The `BigInt` value whose bit length is to be calculated.
///
/// Example:
///
/// ```mbt check
/// test {
///   let pos = @bigint.BigInt(16) // 10000
///   inspect(pos.bit_length(), content="5")
///   let neg = @bigint.BigInt(-16) // 
///   inspect(neg.bit_length(), content="4")
///   let zero = @bigint.BigInt(0)
///   inspect(zero.bit_length(), content="0")
/// }
/// ```
pub fn BigInt::bit_length(self : BigInt) -> Int32 {
  if self.len == 0 {
    return 0
  }
  let mut bit_length = (self.len - 1) * RADIX_BIT_LEN +
    (RADIX_BIT_LEN - self.limbs[self.len - 1].clz())
  if self.sign == Negative {
    // check if this number is a power of two
    let mut total_bits = 0
    for i in 0..<self.len {
      total_bits += self.limbs[i].popcnt()
    }
    if total_bits == 1 {
      bit_length -= 1
    }
  }
  bit_length
}

///|
/// Returns the number of trailing zero bits in the binary representation of 
/// the absolute value of this BigInt.
///
/// Example:
/// ```mbt check
/// test {
///   inspect(@bigint.BigInt(8).ctz(), content="3") // 0b1000
///   inspect(@bigint.BigInt(12).ctz(), content="2") // 0b1100
///   inspect(@bigint.BigInt(0).ctz(), content="0")
/// }
/// ```
pub fn BigInt::ctz(self : BigInt) -> Int32 {
  if self.is_zero() {
    return 0
  }

  // Find first non-zero limb
  let i = for i = 0; i < self.len && self.limbs[i] == 0; {
    continue i + 1
  } nobreak {
    i
  }
  RADIX_BIT_LEN * i + self.limbs[i].ctz()
}

///|
fn unchecked_double_to_int(d : Double) -> Int32 = "%f64_to_i32"

///|
fn unsafe_fixedarray_to_bytes(arr : FixedArray[Byte]) -> Bytes = "%identity"

///|
/// Tests equality between a `BigInt` and an `Int` value.
///
/// Note: Called directly by the compiler on non-JS targets to lower non-zero
/// `Int32` `BigInt` pattern matches.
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
#inline
pub fn BigInt::equal_int(self : BigInt, other : Int32) -> Bool {
  if self.len != 1 {
    false
  } else if other < 0 {
    self.sign == Negative &&
    self.limbs.unsafe_get(0) == UInt(0) - other.reinterpret_as_uint()
  } else {
    self.sign == Positive &&
    self.limbs.unsafe_get(0) == other.reinterpret_as_uint()
  }
}

///|
/// Tests whether a `BigInt` value is equal to an `Int64` value.
///
/// Note: Called directly by the compiler on non-JS targets to lower `Int64`
/// `BigInt` pattern matches outside `Int32` range.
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
#inline
pub fn BigInt::equal_int64(self : BigInt, other : Int64) -> Bool {
  let mag = if other < Int64(0) {
    if self.sign != Negative {
      return false
    }
    UInt64(0) - other.reinterpret_as_uint64()
  } else {
    if self.sign != Positive {
      return false
    }
    other.reinterpret_as_uint64()
  }
  if self.len == 1 {
    self.limbs.unsafe_get(0).to_uint64() == mag
  } else if self.len == 2 {
    (
      (self.limbs.unsafe_get(1).to_uint64() << 32) |
      self.limbs.unsafe_get(0).to_uint64()
    ) ==
    mag
  } else {
    false
  }
}

///|
/// Tests whether a `BigInt` value is equal to a `UInt` value.
#inline
pub fn BigInt::equal_uint(self : BigInt, other : UInt32) -> Bool {
  self.sign == Positive && self.len == 1 && self.limbs.unsafe_get(0) == other
}

///|
/// Tests whether a `BigInt` value is equal to a `UInt64` value.
#inline
pub fn BigInt::equal_uint64(self : BigInt, other : UInt64) -> Bool {
  if self.sign == Negative {
    false
  } else if self.len == 1 {
    self.limbs.unsafe_get(0).to_uint64() == other
  } else if self.len == 2 {
    (
      (self.limbs.unsafe_get(1).to_uint64() << 32) |
      self.limbs.unsafe_get(0).to_uint64()
    ) ==
    other
  } else {
    false
  }
}

///|
/// Compares a `BigInt` with an `Int` and returns their relative order.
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
#inline
pub fn BigInt::compare_int(self : BigInt, other : Int32) -> Int32 {
  if self.sign == Negative {
    if other >= 0 || self.len > 1 {
      -1
    } else {
      UInt32::compare(
        UInt(0) - other.reinterpret_as_uint(),
        self.limbs.unsafe_get(0),
      )
    }
  } else if other < 0 || self.len > 1 {
    1
  } else {
    UInt32::compare(self.limbs.unsafe_get(0), other.reinterpret_as_uint())
  }
}

///|
/// Compares a `BigInt` with an `Int64` and returns their relative order.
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
#inline
pub fn BigInt::compare_int64(self : BigInt, other : Int64) -> Int32 {
  if self.sign == Negative {
    if other >= Int64(0) {
      return -1
    }
    let other_mag = UInt64(0) - other.reinterpret_as_uint64()
    if self.len == 1 {
      UInt64::compare(other_mag, self.limbs.unsafe_get(0).to_uint64())
    } else if self.len == 2 {
      let self_mag = (self.limbs.unsafe_get(1).to_uint64() << 32) |
        self.limbs.unsafe_get(0).to_uint64()
      UInt64::compare(other_mag, self_mag)
    } else {
      -1
    }
  } else {
    if other < Int64(0) {
      return 1
    }
    let other_mag = other.reinterpret_as_uint64()
    if self.len == 1 {
      UInt64::compare(self.limbs.unsafe_get(0).to_uint64(), other_mag)
    } else if self.len == 2 {
      let self_mag = (self.limbs.unsafe_get(1).to_uint64() << 32) |
        self.limbs.unsafe_get(0).to_uint64()
      UInt64::compare(self_mag, other_mag)
    } else {
      1
    }
  }
}

///|
/// Compares a `BigInt` with a `UInt` and returns their relative order.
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
#inline
pub fn BigInt::compare_uint(self : BigInt, other : UInt32) -> Int32 {
  if self.sign == Negative {
    -1
  } else if self.len > 1 {
    1
  } else {
    UInt32::compare(self.limbs.unsafe_get(0), other)
  }
}

///|
/// Compares a `BigInt` with a `UInt64` and returns their relative order.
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
#inline
pub fn BigInt::compare_uint64(self : BigInt, other : UInt64) -> Int32 {
  if self.sign == Negative {
    -1
  } else if self.len == 1 {
    UInt64::compare(self.limbs.unsafe_get(0).to_uint64(), other)
  } else if self.len == 2 {
    let value = (self.limbs.unsafe_get(1).to_uint64() << 32) |
      self.limbs.unsafe_get(0).to_uint64()
    UInt64::compare(value, other)
  } else {
    1
  }
}

///|
#inline
fn is_neg(x : BigInt) -> Bool {
  x.sign == Negative
}

///|
#inline
fn exceeds_1024_bits(x : BigInt) -> Bool {
  x.len > 32
}

///|
test "limb length" {
  inspect(BigInt(0).len, content="1")
  inspect(BigInt(1).len, content="1")
  inspect(BigInt(-1).len, content="1")
  inspect(BigInt(2147483647).len, content="1") // Int.max_value
  inspect(BigInt(-2147483648).len, content="1") // Int.min_value
  inspect(BigInt(2147483648).len, content="1") // Int.max_value + 1
  inspect(BigInt(-2147483649).len, content="1") // Int.min_value - 1
  inspect(BigInt(4294967295).len, content="1") // 2^32 - 1
  inspect(BigInt(-4294967295).len, content="1") // -(2^32 - 1)
  inspect(BigInt(4294967296).len, content="2") // 2^32
  inspect(BigInt(-4294967296).len, content="2") // -2^32
}

///|
fn BigInt::hash_magnitude_words(self : Self, hasher : Hasher) -> Unit {
  for i in 0..<self.len {
    hasher.combine(self.limbs.unsafe_get(i))
  }
}
