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
test "fma special values" {
  let inf = @double.infinity
  let nan = @double.not_a_number
  inspect(2.0.fma(3.0, 4.0), content="10")
  inspect(0.0.fma(inf, 1.0), content="NaN")
  inspect(inf.fma(2.0, -inf), content="NaN")
  inspect(inf.fma(2.0, inf), content="Infinity")
  inspect(2.0.fma(3.0, -inf), content="-Infinity")
  inspect(nan.fma(0.0, 1.0), content="NaN")
  inspect(1.0.fma(1.0, nan), content="NaN")
  inspect(
    @double.max_value.fma(2.0, -@double.max_value),
    content="1.7976931348623157e+308",
  )
  inspect(@double.max_value.fma(1.0 + 0x1.0p-52, 0.0), content="Infinity")
  // Signed zeros: an exact zero sum is +0, a product that underflows keeps
  // its sign.
  let sign = (x : Double) => x.reinterpret_as_int64() < 0L
  inspect(sign(1.0.fma(1.0, -1.0)), content="false")
  inspect(sign((-0.0).fma(1.0, -0.0)), content="true")
  inspect(sign(0.0.fma(-1.0, 0.0)), content="false")
  inspect(sign(0x1.0p-600.fma(-0x1.0p-600, 0.0)), content="true")
  inspect(sign((-0x1.0p-600).fma(-0x1.0p-600, -0.0)), content="false")
  // Subnormal results.
  inspect(0x1.0p-537.fma(0x1.0p-537, 0.0), content="5e-324")
  inspect(0x1.8p-538.fma(0x1.0p-537, 0.0), content="5e-324")
  inspect(
    0x1.0p-1022.fma(0.5, 0x1.0p-1074),
    content=(
      #|1.112536929253601e-308
    ),
  )
}

///|
test "fma quiets a signaling NaN addend" {
  let quiet_bit = 0x0008_0000_0000_0000UL
  let quiet = (x : Double) => {
    x.is_nan() && (x.reinterpret_as_uint64() & quiet_bit) != 0
  }
  for z in [0x7ff0_0000_0000_0001UL, 0xfff0_0000_0000_0001UL] {
    let addend = z.reinterpret_as_double()
    inspect(quiet(addend), content="false")
    inspect(quiet(1.0.fma(1.0, addend)), content="true")
    inspect(quiet(0x1.0p-1074.fma(-3.0, addend)), content="true")
  }
  inspect(1.0.fma(1.0, @double.infinity), content="Infinity")
  inspect(1.0.fma(1.0, @double.neg_infinity), content="-Infinity")
}

///|
/// A random finite double whose magnitude is between `2^lo` and `2^hi`, and
/// whose significand keeps only its top `bits` bits.
fn random_double(
  rand : @random.Rand,
  lo~ : Int32,
  hi~ : Int32,
  bits~ : Int32,
) -> Double {
  let exponent = (lo + rand.int(limit=hi - lo + 1) + 1023).to_uint64()
  let mantissa = rand.uint64() >> 12 >> (52 - bits + 1) << (52 - bits + 1)
  let sign = if rand.boolean() { 1UL << 63 } else { 0 }
  (sign | (exponent << 52) | mantissa).reinterpret_as_double()
}

///|
fn test_rand() -> @random.Rand {
  @random.Rand::chacha8(seed=b"fused multiply-add test seed 32b")
}

///|
test "fma of an exact product rounds the sum once" {
  // With 26-bit significands the product is exact, so `a * b + c` has a
  // single rounding and must equal `fma`.
  let rand = test_rand()
  for _ in 0..<20000 {
    let a = random_double(rand, lo=-300, hi=300, bits=26)
    let b = random_double(rand, lo=-300, hi=300, bits=26)
    let c = random_double(rand, lo=-700, hi=700, bits=53)
    assert_eq(
      a.fma(b, c).reinterpret_as_uint64(),
      (a * b + c).reinterpret_as_uint64(),
    )
  }
}

///|
test "fma gives the exact rounding error of a product" {
  // Dekker's algorithm computes the error of `a * b` exactly from 26-bit
  // halves when nothing overflows or underflows; `fma(a, b, -(a * b))` is
  // the same value.
  let split = (x : Double) => {
    let t = 134217729.0 * x
    let hi = t - (t - x)
    (hi, x - hi)
  }
  let rand = test_rand()
  for _ in 0..<20000 {
    let a = random_double(rand, lo=-400, hi=400, bits=53)
    let b = random_double(rand, lo=-400, hi=400, bits=53)
    let p = a * b
    let (ah, al) = split(a)
    let (bh, bl) = split(b)
    let error = ah * bh - p + ah * bl + al * bh + al * bl
    assert_eq(a.fma(b, -p), error)
  }
}

///|
test "fma symmetries" {
  let rand = test_rand()
  for _ in 0..<20000 {
    let a = random_double(rand, lo=-1022, hi=1023, bits=53)
    let b = random_double(rand, lo=-1022, hi=1023, bits=53)
    let c = random_double(rand, lo=-1022, hi=1023, bits=53)
    let r = a.fma(b, c)
    assert_eq(b.fma(a, c).reinterpret_as_uint64(), r.reinterpret_as_uint64())
    if r != 0.0 && !r.is_nan() {
      // Rounding to nearest is symmetric about zero.
      assert_eq(
        (-a).fma(b, -c).reinterpret_as_uint64(),
        (-r).reinterpret_as_uint64(),
      )
    }
  }
}
