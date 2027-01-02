// Copyright 2027 International Digital Economy Academy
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

// Property suite for BigInt, in the same spirit as the immut/hashmap and
// immut/hashset canonicity sweeps. Three layers:
//
// 1. An Int64 oracle: for 64-bit values, every operation must agree with
//    the machine integer result.
// 2. Construction-path invariance: `from_hex` allocates limbs exactly
//    while the decimal `parse_bigint` path allocates slack, so a value has
//    two internal representations. Every operation must return the same
//    result through both — the generalization of the defect fixed in
//    "make bitwise ops depend on value, not construction history".
// 3. Algebraic and two's-complement laws at arbitrary precision, where no
//    oracle exists.

///|
/// Build a hex string (possibly with leading zeros) from a seed stream.
fn hex_of(seeds : ArrayView[Int32]) -> String {
  let digits = "0123456789abcdef"
  let sb = StringBuilder()
  for s in seeds {
    sb.write_char(digits.get_char((s & 0x7fffffff) % 16).unwrap())
  }
  sb.to_string()
}

///|
/// A value built through the exactly-allocating hex path.
fn via_hex(seeds : ArrayView[Int32], negative : Bool) -> @bigint.BigInt {
  let magnitude = try! @bigint.parse_bigint(hex_of(seeds), base=16)
  if negative {
    -magnitude
  } else {
    magnitude
  }
}

///|
/// The same value rebuilt through the decimal string path.
fn via_decimal(v : @bigint.BigInt) -> @bigint.BigInt {
  try! @bigint.parse_bigint(v.to_string())
}

///|
/// The same value rebuilt through zero-padded big-endian octets — the
/// fixed-width buffer shape crypto-style callers pass.
fn via_octets(v : @bigint.BigInt, pad : Int32) -> @bigint.BigInt {
  let magnitude = if v < BigInt(0) { -v } else { v }
  let octets = magnitude.to_octets()
  let padded = magnitude.to_octets(length=octets.length() + pad)
  let rebuilt = @bigint.BigInt::from_octets(padded)
  if v < BigInt(0) {
    -rebuilt
  } else {
    rebuilt
  }
}

///|
/// Deterministic sweep: single-bit values through the exactly-allocating
/// hex path, at every bit position 0..=199 (crossing six limb
/// boundaries). The negation identities pin the sign-extension limb —
/// `p ^ -p = -2p` needs one more limb than `p` exactly at positions
/// `32k - 1`, the class of the "bitwise ops depend on construction
/// history" defect.
test "negation identities for every single-bit value" {
  let digits = "0123456789abcdef"
  for s in 0..<200 {
    let sb = StringBuilder()
    sb.write_char(digits.get_char(1 << (s % 4)).unwrap())
    for _i in 0..<(s / 4) {
      sb.write_char('0')
    }
    let p = @bigint.parse_bigint(sb.to_string(), base=16)
    let q = @bigint.parse_bigint(p.to_string())
    assert_true(p == q)
    for v in ([p, q] : Array[_]) {
      assert_true((v & -v) == p)
      assert_true((v | -v) == -p)
      assert_true((v ^ -v) == BigInt(-2) * p)
    }
  }
}

///|
/// Spread a small generated value across the full 64-bit range while
/// keeping it a deterministic function of the input.
fn spread(v : Int64) -> Int64 {
  v * Int64(6364136223846793005) + Int64(1442695040888963407)
}

///|
test "quickcheck: Int64 oracle for every operation" {
  @quickcheck.check((pair : (Int64, Int64)) => {
    // The generator only produces tiny magnitudes (|v| < size), so check
    // both the raw pair (boundary-ish values around zero) and a spread
    // pair covering the full 64-bit range.
    let (x0, y0) = pair
    let cases : Array[(Int64, Int64)] = [
      (x0, y0),
      (spread(x0), spread(y0)),
      (spread(x0), y0),
    ]
    for c in cases {
      let (x, y) = c
      let a = @bigint.BigInt::from_int64(x)
      let b = @bigint.BigInt::from_int64(y)
      guard (a == b) == (x == y) else { return false }
      let cmp = a.compare(b)
      guard cmp == -1 || cmp == 0 || cmp == 1 else { return false }
      guard cmp == x.compare(y) else { return false }
      guard a.compare_int64(y) == cmp else { return false }
      let y32 = y.to_int()
      guard a.compare_int(y32) == a.compare(@bigint.BigInt::from_int32(y32)) else {
        return false
      }
      let yu64 = y.reinterpret_as_uint64()
      guard a.compare_uint64(yu64) ==
        a.compare(@bigint.BigInt::from_uint64(yu64)) else {
        return false
      }
      let yu32 = yu64.to_uint()
      guard a.compare_uint(yu32) == a.compare(@bigint.BigInt::from_uint32(yu32)) else {
        return false
      }
      guard (a & b) == @bigint.BigInt::from_int64(x & y) else { return false }
      guard (a | b) == @bigint.BigInt::from_int64(x | y) else { return false }
      guard (a ^ b) == @bigint.BigInt::from_int64(x ^ y) else { return false }
      // widen the top halves to keep +, -, *, /, % overflow-free while
      // still spanning the full +/- 2^31 range
      let ix = (x >> 32).to_int().to_int64()
      let iy = (y >> 32).to_int().to_int64()
      let sx = @bigint.BigInt::from_int64(ix)
      let sy = @bigint.BigInt::from_int64(iy)
      guard sx + sy == @bigint.BigInt::from_int64(ix + iy) else { return false }
      guard sx - sy == @bigint.BigInt::from_int64(ix - iy) else { return false }
      guard sx * sy == @bigint.BigInt::from_int64(ix * iy) else { return false }
      if iy != 0 {
        guard sx / sy == @bigint.BigInt::from_int64(ix / iy) else {
          return false
        }
        guard sx % sy == @bigint.BigInt::from_int64(ix % iy) else {
          return false
        }
      }
    }
    true
  })
}

///|
test "quickcheck: every operation is construction-path invariant" {
  @quickcheck.check((input : (Array[Int32], Array[Int32], Bool, Bool)) => {
    let (xs, ys, xneg, yneg) = input
    guard xs.length() > 0 && ys.length() > 0 else { return true }
    let a1 = via_hex(xs, xneg)
    let b1 = via_hex(ys, yneg)
    let a2 = via_decimal(a1)
    let b2 = via_decimal(b1)
    // the two paths must be equal, hash equal, and compare equal
    guard a1 == a2 && b1 == b2 else { return false }
    guard Hash::hash(a1) == Hash::hash(a2) else { return false }
    guard a1.compare(b1) == a2.compare(b2) else { return false }
    // a third path: zero-padded octets must yield the very same value,
    // at every padding amount up to four extra limbs
    for pad in 0..<17 {
      let a3 = via_octets(a1, pad)
      guard a3 == a1 else { return false }
      guard Hash::hash(a3) == Hash::hash(a1) else { return false }
      guard a3.is_zero() == a1.is_zero() else { return false }
      guard (a3 ^ b1) == (a1 ^ b1) else { return false }
      guard a3 + b1 == a1 + b1 else { return false }
    }
    // and every operation must give the same result through both paths
    guard (a1 & b1) == (a2 & b2) else { return false }
    guard (a1 | b1) == (a2 | b2) else { return false }
    guard (a1 ^ b1) == (a2 ^ b2) else { return false }
    guard a1 + b1 == a2 + b2 else { return false }
    guard a1 - b1 == a2 - b2 else { return false }
    guard a1 * b1 == a2 * b2 else { return false }
    if !b1.is_zero() {
      guard a1 / b1 == a2 / b2 else { return false }
      guard a1 % b1 == a2 % b2 else { return false }
    }
    // deterministic shift amounts crossing every limb boundary — the
    // generated xs[0] is structurally always zero (element i is drawn
    // with size i), so shift counts must not come from the generator
    for n in ([0, 1, 31, 32, 33, 63, 64, 100] : Array[Int32]) {
      guard a1 << n == a2 << n else { return false }
      guard a1 >> n == a2 >> n else { return false }
    }
    // representation-independent renderings
    guard a1.to_string() == a2.to_string() else { return false }
    guard a1.to_string(radix=16) == a2.to_string(radix=16) else { return false }
    guard Json(a1) == Json(a2) else { return false }
    true
  })
}

///|
test "quickcheck: algebraic and two's-complement laws" {
  @quickcheck.check((input : (Array[Int32], Array[Int32], Array[Int32], Bool)) => {
    let (xs, ys, zs, neg) = input
    guard xs.length() > 0 && ys.length() > 0 && zs.length() > 0 else {
      return true
    }
    let a = via_hex(xs, neg)
    let b = via_hex(ys, !neg)
    let c = via_hex(zs, neg)
    let zero = @bigint.BigInt(0)
    let neg_one = @bigint.BigInt(-1)
    // ring laws
    guard a + b == b + a else { return false }
    guard a + b + c == a + (b + c) else { return false }
    guard a * b == b * a else { return false }
    guard a * (b + c) == a * b + a * c else { return false }
    guard a + b - b == a else { return false }
    guard a - a == zero else { return false }
    guard @bigint.BigInt::pow(a, BigInt(2)) == a * a else { return false }
    // truncated division laws
    if !b.is_zero() {
      guard a / b * b + a % b == a else { return false }
      let r = a % b
      let abs_r = if r < zero { -r } else { r }
      let abs_b = if b < zero { -b } else { b }
      guard abs_r < abs_b else { return false }
      guard -a / b == -(a / b) else { return false }
      guard -a % b == -(a % b) else { return false }
    }
    // bitwise laws (two's complement at arbitrary precision)
    guard (a & b) == (b & a) else { return false }
    guard (a | b) == (b | a) else { return false }
    guard (a ^ b) == (b ^ a) else { return false }
    guard (a & b & c) == (a & (b & c)) else { return false }
    guard (a | b | c) == (a | (b | c)) else { return false }
    guard (a ^ b ^ c) == (a ^ (b ^ c)) else { return false }
    guard (a ^ b ^ b) == a else { return false }
    guard (a & a) == a && (a | a) == a && (a ^ a) == zero else { return false }
    guard (a & zero) == zero && (a | zero) == a && (a ^ zero) == a else {
      return false
    }
    // complement identity and De Morgan: ~x == x ^ -1 == -x - 1
    guard (a ^ neg_one) == -a - BigInt(1) else { return false }
    guard ((a & b) ^ neg_one) == ((a ^ neg_one) | (b ^ neg_one)) else {
      return false
    }
    // absorption
    guard (a & (a | b)) == a && (a | (a & b)) == a else { return false }
    // negation identities: the lowest set bit governs all three
    if !a.is_zero() {
      let l = a & -a
      guard (l & (l - BigInt(1))) == zero else { return false }
      guard (a | -a) == -l else { return false }
      guard (a ^ -a) == BigInt(-2) * l else { return false }
    }
    // shifts: compose, cancel, and floor decomposition — deterministic
    // amounts crossing limb boundaries (the generated heads are
    // structurally always zero, so shift counts must not come from them)
    for m in ([0, 1, 31, 32, 33] : Array[Int32]) {
      for n in ([0, 1, 31, 32, 33, 64] : Array[Int32]) {
        guard a << m << n == a << (m + n) else { return false }
      }
    }
    for n in ([0, 1, 5, 31, 32, 33, 63, 64, 100] : Array[Int32]) {
      guard a << n >> n == a else { return false }
      let mask = (@bigint.BigInt(1) << n) - BigInt(1)
      guard (a >> n << n) + (a & mask) == a else { return false }
    }
    // round trips
    guard (try! @bigint.parse_bigint(a.to_string(radix=16), base=16)) == a else {
      return false
    }
    guard (try! @bigint.parse_bigint(a.to_string())) == a else { return false }
    guard @json.from_json(Json(a)) == a else { return false }
    true
  })
}
