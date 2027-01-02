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

///|
test "hash" {
  let d1 = 123.456
  let d2 = 789.012
  let d3 = 123.456
  @test.assert_eq(hash(d1), d1.reinterpret_as_int64() |> Hash::hash())
  @test.assert_not_eq(hash(d1), hash(d2))
  @test.assert_eq(hash(d1), hash(d3))
}

///|
test "is_close" {
  inspect(123.1.is_close(123.0, absolute_tolerance=0.1), content="true")
  inspect(123.1.is_close(123.0, relative_tolerance=0.1), content="true")
  inspect(123.1.is_close(100.0, relative_tolerance=0.1), content="false")
  inspect(@double.infinity.is_close(@double.infinity), content="true")
  inspect(@double.infinity.is_close(@double.neg_infinity), content="false")
  inspect(@double.neg_infinity.is_close(@double.infinity), content="false")
  inspect(@double.neg_infinity.is_close(@double.neg_infinity), content="true")
  inspect(@double.not_a_number.is_close(@double.infinity), content="false")
  inspect(@double.not_a_number.is_close(@double.neg_infinity), content="false")
  inspect(@double.not_a_number.is_close(@double.not_a_number), content="false")
  inspect(@double.not_a_number.is_close(123.0), content="false")
  inspect(123.1.is_close(@double.not_a_number), content="false")
  inspect(@double.infinity.is_close(@double.not_a_number), content="false")
  inspect(@double.neg_infinity.is_close(@double.not_a_number), content="false")
  inspect(0.0.is_close(@double.neg_infinity), content="false")
}

///|
test "abs" {
  inspect(0.0.abs().reinterpret_as_uint64(), content="0")
  inspect((-0.0).abs().reinterpret_as_uint64(), content="0")
  inspect(0.1.abs(), content="0.1")
  inspect((-0.1).abs(), content="0.1")
  inspect((0.0 / 0.0).abs(), content="NaN")
  inspect(@double.not_a_number.abs(), content="NaN")
  inspect((-0.0 / 0.0).abs(), content="NaN")
  inspect(-@double.not_a_number.abs(), content="NaN")
  inspect((1.0 / 0.0).abs(), content="Infinity")
  inspect((-1.0 / 0.0).abs(), content="Infinity")
}

///|
test "Double::clamp" {
  inspect(0.5.clamp(min=0.0, max=1.0), content="0.5")
  inspect((-1.0).clamp(min=0.0, max=1.0), content="0")
  inspect(2.0.clamp(min=0.0, max=1.0), content="1")
}

///|
#panic
test "Double::clamp with invalid range" {
  ignore(0.5.clamp(min=1.0, max=0.0))
}

///|
test "Double::lerp" {
  inspect(0.0.lerp(target=10.0, t=0.25), content="2.5")
  inspect(5.0.lerp(target=15.0, t=0.0), content="5")
  inspect(5.0.lerp(target=15.0, t=1.0), content="15")
}

///|
#panic
test "is_close with invalid relative tolerance" {
  ignore(1.0.is_close(1.0, relative_tolerance=-1.0))
}

///|
#panic
test "is_close with invalid absolute tolerance" {
  ignore(1.0.is_close(1.0, absolute_tolerance=-1.0))
}

///|
#panic
test "is_close with invalid relative and absolute tolerances" {
  ignore(1.0.is_close(1.0, relative_tolerance=-1.0, absolute_tolerance=-1.0))
}

///|
fn Double::to_le_bytes_local(self : Double) -> Bytes {
  // self.reinterpret_as_uint64().to_le_bytes()
  let buf = Buffer(capacity=8)
  buf.write_uint64_le(self.reinterpret_as_uint64())
  return buf.to_bytes()
}

///|
fn Double::to_be_bytes_local(self : Double) -> Bytes {
  // self.reinterpret_as_uint64().to_be_bytes()
  let buf = Buffer(capacity=8)
  buf.write_uint64_be(self.reinterpret_as_uint64())
  return buf.to_bytes()
}

///|
test "to_be_bytes with negative number" {
  let d = -123.456
  inspect(
    d.to_be_bytes_local(),
    content=(
      #|b"\xc0^\xdd/\x1a\x9f\xbew"
    ),
  )
}

///|
test "to_le_bytes with infinity" {
  inspect(
    (1.0 / 0.0).to_le_bytes_local(),
    content=(
      #|b"\x00\x00\x00\x00\x00\x00\xf0\x7f"
    ),
  )
}

///|
test "Int::to_double with additional cases" {
  inspect((0).to_double(), content="0")
  inspect((-42).to_double(), content="-42")
  inspect((2147483647).to_double(), content="2147483647")
  inspect((-2147483648).to_double(), content="-2147483648")
}

///|
test "Int::to_double exact values" {
  @test.assert_eq((1).to_double(), 1.0)
  @test.assert_eq((0).to_double(), 0.0)
  @test.assert_eq((100000).to_double(), 1.0e5)
}

///|
test "Double::abs" {
  let d = -1.0
  @test.assert_eq(d.abs(), 1.0)
  @test.assert_eq(1.0.abs(), 1.0)
}

///|
test "Double::signum" {
  let d = -2.0
  @test.assert_eq(d.signum(), -1.0)
  @test.assert_eq(1.0.signum(), 1.0)
  @test.assert_eq(0.0.signum(), 0.0)
  assert_true(@double.not_a_number.signum().is_nan())
}

///|
test "Double::is_nan" {
  assert_true(@double.not_a_number.is_nan())
  assert_false(0.0.is_nan())
  assert_false(12345.678.is_nan())
  assert_false(@double.infinity.is_nan())
  assert_false(@double.neg_infinity.is_nan())
}

///|
test "Double::is_inf" {
  assert_true(@double.infinity.is_inf())
  assert_true(@double.neg_infinity.is_inf())
  assert_false(0.0.is_inf())
  assert_false(12345.678.is_inf())
}

///|
test "Double::is_finite" {
  inspect(0.0.is_finite(), content="true")
  inspect((-0.0).is_finite(), content="true")
  inspect(12345.678.is_finite(), content="true")
  inspect(@double.max_value.is_finite(), content="true")
  inspect(@double.min_value.is_finite(), content="true")
  inspect(@double.min_positive.is_finite(), content="true")
  // smallest subnormal
  inspect(1L.reinterpret_as_double().is_finite(), content="true")
  inspect(@double.infinity.is_finite(), content="false")
  inspect(@double.neg_infinity.is_finite(), content="false")
  inspect(@double.not_a_number.is_finite(), content="false")
  // a NaN with the sign bit and a non-default payload
  inspect(
    0xFFF0_0000_0000_0001L.reinterpret_as_double().is_finite(),
    content="false",
  )
  // overflow to infinity
  inspect((@double.max_value * 2.0).is_finite(), content="false")
  inspect((0.0 / 0.0).is_finite(), content="false")
}

///|
test "Double::is_finite agrees with is_nan and is_inf" {
  let values = [
    0.0,
    -0.0,
    1.0,
    -1.0,
    @double.max_value,
    @double.min_value,
    @double.min_positive,
    1L.reinterpret_as_double(),
    @double.infinity,
    @double.neg_infinity,
    @double.not_a_number,
    0x7FF0_0000_0000_0001L.reinterpret_as_double(),
    0xFFF8_0000_0000_0000L.reinterpret_as_double(),
  ]
  for x in values {
    @test.assert_eq(x.is_finite(), !(x.is_nan() || x.is_inf()))
  }
}

///|
test "Double::is_pos_inf" {
  assert_true(@double.infinity.is_pos_inf())
  assert_false(@double.neg_infinity.is_pos_inf())
  assert_false(0.0.is_pos_inf())
  assert_false(12345.678.is_pos_inf())
}

///|
test "Double::is_neg_inf" {
  assert_false(@double.infinity.is_neg_inf())
  assert_true(@double.neg_infinity.is_neg_inf())
  assert_false(0.0.is_neg_inf())
  assert_false(12345.678.is_neg_inf())
}

///|
test "min equal to neg max" {
  assert_true(@double.min_value == -@double.max_value)
}

///|
test "Double::min and Double::max" {
  @test.assert_eq(1.0.min(2.0), 1.0)
  @test.assert_eq(2.0.min(1.0), 1.0)
  @test.assert_eq(1.0.max(2.0), 2.0)
  @test.assert_eq(2.0.max(1.0), 2.0)
}

///|
test "Double::min and Double::max with NaN" {
  let nan = @double.not_a_number
  assert_true(nan.min(1.0).is_nan())
  assert_true(1.0.min(nan).is_nan())
  assert_true(nan.max(1.0).is_nan())
  assert_true(1.0.max(nan).is_nan())
  assert_true(nan.min(nan).is_nan())
  assert_true(nan.max(nan).is_nan())
  assert_true(nan.min(@double.neg_infinity).is_nan())
  assert_true(nan.max(@double.infinity).is_nan())
}

///|
test "Double::min and Double::max quiet signaling NaNs" {
  fn is_quiet_nan(x : Double) -> Bool {
    x.is_nan() && (x.reinterpret_as_uint64() & 0x0008_0000_0000_0000UL) != 0UL
  }

  for bits in [0x7ff0_0000_0000_0001UL, 0xfff0_0000_0000_0001UL] {
    let nan = bits.reinterpret_as_double()
    assert_true(is_quiet_nan(nan.min(1.0)))
    assert_true(is_quiet_nan(1.0.min(nan)))
    assert_true(is_quiet_nan(nan.max(1.0)))
    assert_true(is_quiet_nan(1.0.max(nan)))
    assert_true(is_quiet_nan(nan.min(nan)))
    assert_true(is_quiet_nan(nan.max(nan)))
  }
}

///|
test "equal double signed zero values hash equally" {
  inspect(Hash::hash(0.0) == Hash::hash(-0.0), content="true")
  let map : Map[Double, Int32] = { 0.0: 42 }
  inspect(map.get(-0.0) == Some(42), content="true")
}

///|
/// The deprecated `Double::pow` keeps its own copy of the fdlibm port; see the
/// test of the same name in `math/pow_test.mbt`. The js backend calls
/// `Math.pow` instead, so its results depend on the JavaScript engine.
#cfg(not(target="js"))
#warnings("-deprecated")
test "pow keeps the low-order correction term" {
  inspect(10.0.pow(-4.0), content="0.0001")
  inspect(5.0.pow(-4.0), content="0.0016")
  inspect(20.0.pow(-4.0), content="0.00000625")
}

///|
/// The deprecated `Double::pow` has its own copy of the fdlibm port; see the
/// test of the same name in `math/pow_test.mbt`. The js backend calls
/// `Math.pow` instead, so its results depend on the JavaScript engine.
#cfg(not(target="js"))
#warnings("-deprecated")
test "pow is accurate for huge exponents and bases near one" {
  inspect(0.9999999.pow(4.0e9), content="1.9151316969188544e-174")
  inspect(0.9999999.pow(-7.0e9), content="1.0142671797745821e+304")
  inspect(1.0000002.pow(2.5e9), content="1.4035216706298683e+217")
  inspect(1.0000002.pow(-3.0e9), content="2.650556418628319e-261")
  inspect((-0.9999999).pow(3000000001.0), content="-5.148123298093857e-131")
}

///|
test "Double::min and Double::max follow the order of the values" {
  let values : Array[Double] = [
    @double.neg_infinity,
    @double.min_value,
    -1.5,
    -@double.min_positive,
    -5.0e-324,
    -0.0,
    0.0,
    5.0e-324,
    @double.min_positive,
    1.5,
    @double.max_value,
    @double.infinity,
  ]
  let bits = (x : Double) => x.reinterpret_as_uint64()
  // `values` is sorted, with -0.0 before 0.0.
  for i, a in values {
    for j, b in values {
      let (lo, hi) = if i <= j { (a, b) } else { (b, a) }
      assert_eq(bits(a.min(b)), bits(lo))
      assert_eq(bits(a.max(b)), bits(hi))
      assert_true(a.min(@double.not_a_number).is_nan())
      assert_true(@double.not_a_number.max(b).is_nan())
    }
  }
}
