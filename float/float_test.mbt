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
test "show" {
  let f : Float = 3.14159
  inspect(
    f,
    content=(
      #|3.14159
    ),
  )
}

///|
test {
  assert_eq(Float::abs(1.0), 1.0)
  assert_eq(Float::abs(-1.0), 1.0)
  let f : Float = (Default::default() : Float)
  inspect(f.to_string(), content="0")
}

///|
test "abs" {
  inspect(1.0.abs(), content="1")
  inspect((-1.0).abs(), content="1")
  inspect(0.0.abs().reinterpret_as_uint64(), content="0")
  inspect((-0.0).abs().reinterpret_as_uint64(), content="0")
  inspect(@double.not_a_number.abs(), content="NaN")
  inspect((-@double.not_a_number).abs(), content="NaN")
  inspect(@double.infinity.abs(), content="Infinity")
  inspect(@double.neg_infinity.abs(), content="Infinity")
}

///|
test "Float::to_int" {
  inspect(Float(0.0).to_int(), content="0")
  inspect(Float(1.0).to_int(), content="1")
  inspect(Float(1.5).to_int(), content="1")
  inspect(Float(1.9).to_int(), content="1")
  inspect(Float(2.0).to_int(), content="2")
  inspect(Float(2.5).to_int(), content="2")
  inspect(Float(2.9).to_int(), content="2")
  inspect(Float(-1.0).to_int(), content="-1")
  inspect(Float(-1.5).to_int(), content="-1")
  inspect(Float(-1.9).to_int(), content="-1")
  inspect(Float(-2.0).to_int(), content="-2")
  inspect(Float(-2.5).to_int(), content="-2")
  inspect(Float(-2.9).to_int(), content="-2")
  inspect((Float(0.0) / 0.0).to_int(), content="0")
  inspect(@float.not_a_number.to_int(), content="0")
  inspect((Float(1.0) / 0.0).to_int(), content="2147483647")
  inspect(@float.infinity.to_int(), content="2147483647")
  inspect((Float(-1.0) / 0.0).to_int(), content="-2147483648")
  inspect(@float.neg_infinity.to_int(), content="-2147483648")
  inspect(Float(2147483647.0).to_int(), content="2147483647")
  inspect(Float(-2147483648.0).to_int(), content="-2147483648")
  inspect(Float(2147483648.0).to_int(), content="2147483647")
  inspect(Float(-2147483649.0).to_int(), content="-2147483648")
}

///|
#derive(Hash)
priv struct FloatHashInput {
  a : Float
}

///|
test "Hash" {
  let a = FloatHashInput::{ a: 1.0, }
  let h1 = Hasher(seed=0)
  h1.combine(a)
  inspect(h1.finalize(), content="1986884538")
  let h2 = Hasher(seed=0)
  h2.combine(a.a)
  inspect(h2.finalize(), content="1986884538")
  let h3 = Hasher(seed=0)
  h3.combine(Float(2.0))
  inspect(h3.finalize(), content="250978825")
}

///|
test "Float::is_inf/special_values" {
  inspect(@float.infinity.is_inf(), content="true")
  inspect(@float.neg_infinity.is_inf(), content="true")
  inspect(@float.not_a_number.is_inf(), content="false")
  inspect(Float(0.0).is_inf(), content="false")
  inspect(@float.max_value.is_inf(), content="false")
  inspect(@float.min_value.is_inf(), content="false")
  inspect(@float.min_positive.is_inf(), content="false")
}

///|
test "Float::is_finite/special_values" {
  inspect(Float(0.0).is_finite(), content="true")
  inspect(Float(-0.0).is_finite(), content="true")
  inspect(Float(1.5).is_finite(), content="true")
  inspect(@float.max_value.is_finite(), content="true")
  inspect(@float.min_value.is_finite(), content="true")
  inspect(@float.min_positive.is_finite(), content="true")
  // smallest subnormal
  inspect(Float::reinterpret_from_int(1).is_finite(), content="true")
  inspect(@float.infinity.is_finite(), content="false")
  inspect(@float.neg_infinity.is_finite(), content="false")
  inspect(@float.not_a_number.is_finite(), content="false")
  // a NaN with the sign bit and a non-default payload
  inspect(Float::reinterpret_from_int(0xFF800001).is_finite(), content="false")
  // overflow to infinity
  inspect((@float.max_value * Float(2.0)).is_finite(), content="false")
}

///|
test "Float::is_finite agrees with is_nan and is_inf" {
  let values : Array[Float] = [
    0.0,
    -0.0,
    1.0,
    -1.0,
    @float.max_value,
    @float.min_value,
    @float.min_positive,
    Float::reinterpret_from_int(1),
    @float.infinity,
    @float.neg_infinity,
    @float.not_a_number,
    Float::reinterpret_from_int(0x7F800001),
    Float::reinterpret_from_int(0xFFC00000),
  ]
  for x in values {
    assert_true(x.is_finite() == !(x.is_nan() || x.is_inf()))
  }
}

///|
test "@float.Float::is_pos_inf/special_values" {
  inspect(@float.infinity.is_pos_inf(), content="true")
  inspect(@float.neg_infinity.is_pos_inf(), content="false")
  inspect(@float.not_a_number.is_pos_inf(), content="false")
  inspect(@float.max_value.is_pos_inf(), content="false")
  inspect((-@float.max_value).is_pos_inf(), content="false")
  inspect(@float.min_positive.is_pos_inf(), content="false")
  inspect(Float(0.0).is_pos_inf(), content="false")
  inspect(Float(1.0).is_pos_inf(), content="false")
  inspect(Float(-1.0).is_pos_inf(), content="false")
}

///|
test "@float.Float::is_neg_inf" {
  inspect(Float(-1.0).is_neg_inf(), content="false")
  inspect(Float(0.0).is_neg_inf(), content="false")
  inspect(Float(1.0).is_neg_inf(), content="false")
  inspect(@float.neg_infinity.is_neg_inf(), content="true")
  inspect(@float.infinity.is_neg_inf(), content="false")
  inspect(@float.not_a_number.is_neg_inf(), content="false")
  inspect(@float.min_value.is_neg_inf(), content="false")
  inspect((@float.min_value - 1.0e38).is_neg_inf(), content="true")
}

///|
test "@float.Float::is_nan" {
  inspect(Float(0.0).is_nan(), content="false")
  inspect(Float(1.0).is_nan(), content="false")
  inspect(Float(-1.0).is_nan(), content="false")
  inspect(@float.not_a_number.is_nan(), content="true")
  inspect(@float.infinity.is_nan(), content="false")
  inspect(@float.neg_infinity.is_nan(), content="false")
  inspect(@float.max_value.is_nan(), content="false")
  inspect(@float.min_value.is_nan(), content="false")
  inspect(@float.min_positive.is_nan(), content="false")
}

///|
test "Float::default()" {
  inspect((Default::default() : Float), content="0")
}

///|
test "Float::to_be_bytes with various values" {
  let f1 : Float = 0.0
  inspect(f1.to_be_bytes(), content="b\"\\x00\\x00\\x00\\x00\"")
  let f2 : Float = -1.0
  inspect(f2.to_be_bytes(), content="b\"\\xbf\\x80\\x00\\x00\"")
  let f3 : Float = @float.infinity
  inspect(f3.to_be_bytes(), content="b\"\\x7f\\x80\\x00\\x00\"")
  let f4 : Float = @float.not_a_number
  inspect(f4.to_be_bytes(), content="b\"\\x7f\\xc0\\x00\\x00\"")
}

///|
test "to_le_bytes for zero" {
  inspect(
    Float(0.0).to_le_bytes(),
    content=(
      #|b"\x00\x00\x00\x00"
    ),
  )
  inspect(
    Float(-0.0).to_le_bytes(),
    content=(
      #|b"\x00\x00\x00\x80"
    ),
  )
}

///|
test "Float::clamp" {
  inspect(Float(0.5).clamp(min=0.0, max=1.0), content="0.5")
  inspect(Float(-1.0).clamp(min=0.0, max=1.0), content="0")
  inspect(Float(2.0).clamp(min=0.0, max=1.0), content="1")
}

///|
#panic
test "Float::clamp with invalid range" {
  ignore(Float(0.5).clamp(min=1.0, max=0.0))
}

///|
test "Float::lerp" {
  inspect(Float(0.0).lerp(target=10.0, t=0.25), content="2.5")
  inspect(Float(5.0).lerp(target=15.0, t=0.0), content="5")
  inspect(Float(5.0).lerp(target=15.0, t=1.0), content="15")
}

///|
test "Float::is_close - infinity should return false" {
  inspect(@float.infinity.is_close(1.0), content="false")
}

///|
#panic
test "Float::is_close negative tolerance" {
  ignore(Float(1.0).is_close(1.0, relative_tolerance=-1.0))
}

///|
#warnings("-deprecated")
test "Float::until basics" {
  debug_inspect(Float(0.0).until(1.0, step=0.5).collect(), content="[0, 0.5]")
  debug_inspect(Float(0.0).until(1.0, step=0.0).collect(), content="[]")
  debug_inspect(
    Float(1.0).until(-1.0, step=-0.5).take(2).collect(),
    content="[1, 0.5]",
  )
}

///|
#warnings("-deprecated")
test "Float::until with NaN step" {
  let values = []
  for x in Float(1.0).until(1.0, step=@float.not_a_number, inclusive=true) {
    values.push(x)
  }
  debug_inspect(values, content="[1]")
}

///|
test "Float::min and Float::max" {
  assert_eq(Float(1.0).min(2.0), 1.0)
  assert_eq(Float(2.0).min(1.0), 1.0)
  assert_eq(Float(1.0).max(2.0), 2.0)
  assert_eq(Float(2.0).max(1.0), 2.0)
}

///|
test "Float::min and Float::max with NaN" {
  let nan = @float.not_a_number
  assert_true(nan.min(1.0).is_nan())
  assert_true(Float(1.0).min(nan).is_nan())
  assert_true(nan.max(1.0).is_nan())
  assert_true(Float(1.0).max(nan).is_nan())
  assert_true(nan.min(nan).is_nan())
  assert_true(nan.max(nan).is_nan())
  assert_true(nan.min(@float.neg_infinity).is_nan())
  assert_true(nan.max(@float.infinity).is_nan())
}

///|
test "Float::min and Float::max quiet signaling NaNs" {
  fn is_quiet_nan(x : Float) -> Bool {
    x.is_nan() && (x.reinterpret_as_uint() & 0x0040_0000U) != 0U
  }

  for bits in [0x7f80_0001U, 0xff80_0001U] {
    let nan = Float::reinterpret_from_uint(bits)
    assert_true(is_quiet_nan(nan.min(1.0)))
    assert_true(is_quiet_nan(Float(1.0).min(nan)))
    assert_true(is_quiet_nan(nan.max(1.0)))
    assert_true(is_quiet_nan(Float(1.0).max(nan)))
    assert_true(is_quiet_nan(nan.min(nan)))
    assert_true(is_quiet_nan(nan.max(nan)))
  }
}

///|
test "Float::min and Float::max follow the order of the values" {
  let values : Array[Float] = [
    @float.neg_infinity,
    @float.min_value,
    -1.5,
    -@float.min_positive,
    -Float::from_double(1.0e-45),
    -0.0,
    0.0,
    Float::from_double(1.0e-45),
    @float.min_positive,
    1.5,
    @float.max_value,
    @float.infinity,
  ]
  let bits = (x : Float) => x.reinterpret_as_uint()
  // `values` is sorted, with -0.0 before 0.0.
  for i, a in values {
    for j, b in values {
      let (lo, hi) = if i <= j { (a, b) } else { (b, a) }
      assert_eq(bits(a.min(b)), bits(lo))
      assert_eq(bits(a.max(b)), bits(hi))
    }
  }
}

///|
test "Float::signum" {
  assert_eq(Float(-2.0).signum(), -1.0)
  assert_eq(Float(1.0).signum(), 1.0)
  assert_eq(Float(0.0).signum(), 0.0)
  assert_true(@float.not_a_number.signum().is_nan())
}

///|
test "Float constructor syntax" {
  inspect(Float(3), content="3")
  inspect(Float(-3.5), content="-3.5")
  inspect(
    Float(3.2),
    content=(
      #|3.2
    ),
  )
  let x : Float = 42
  inspect(Float(x), content="42")
}

///|
test "equal signed zero values hash equally" {
  inspect(Hash::hash(0.0F) == Hash::hash(-0.0F), content="true")
  let map : Map[Float, Int32] = { 0.0F: 42 }
  inspect(map.get(-0.0F) == Some(42), content="true")
}

///|
/// Reference conversion with a single round-to-nearest-even, using integer
/// arithmetic only. Returns the bits of the `Float`.
fn ref_uint64_to_float_bits(x : UInt64) -> UInt32 {
  if x == 0UL {
    return 0
  }
  let n = 64 - x.clz()
  let mut e = n - 1
  let mut m = if n <= 24 {
    x << (24 - n)
  } else {
    let k = n - 24
    let q = x >> k
    let r = x & ((1UL << k) - 1UL)
    let half = 1UL << (k - 1)
    if r > half || (r == half && (q & 1UL) == 1UL) {
      q + 1UL
    } else {
      q
    }
  }
  if m == 1UL << 24 {
    m = m >> 1
    e += 1
  }
  ((e + 127).reinterpret_as_uint() << 23) | (m.to_uint() & 0x7fffffU)
}

///|
test "Float::from_int64 and from_uint64 round once" {
  // 2^53 + 2^29 + 1 and 2^62 + 2^38 + 1 round down if converted to Double first
  inspect(
    Float::from_int64(9007199791611905L).reinterpret_as_uint(),
    content="1509949441",
  )
  inspect(
    Float::from_int64(4611686293305294849L).reinterpret_as_uint(),
    content="1585446913",
  )
  inspect(
    Float::from_uint64(9007199791611905UL).reinterpret_as_uint(),
    content="1509949441",
  )
  inspect(
    Float::from_int64(-9007199791611905L).reinterpret_as_uint(),
    content="3657433089",
  )
  // Values just above a binary32 tie, where the bits lost by a first rounding
  // to Double decide the direction
  let mut seed = 0x9e3779b97f4a7c15UL
  for a in 54..<64 {
    for _ in 0..<64 {
      seed = seed * 6364136223846793005UL + 1442695040888963407UL
      let mant = (seed >> 41) | (1UL << 23)
      let tie = (mant << (a - 23)) | (1UL << (a - 24))
      for
        low in [1UL, (1UL << (a - 53)) - 1UL, seed & ((1UL << (a - 53)) - 1UL)] {
        for x in [tie, tie | low, tie - low] {
          let expected = ref_uint64_to_float_bits(x)
          assert_eq(Float::from_uint64(x).reinterpret_as_uint(), expected)
          if a < 63 {
            let i = x.reinterpret_as_int64()
            assert_eq(Float::from_int64(i).reinterpret_as_uint(), expected)
            assert_eq(
              Float::from_int64(-i).reinterpret_as_uint(),
              expected | 0x80000000U,
            )
          }
        }
      }
    }
  }
  inspect(
    Float::from_int64(-9223372036854775808L).reinterpret_as_uint(),
    content="3741319168",
  )
  inspect(
    Float::from_uint64(18446744073709551615UL).reinterpret_as_uint(),
    content="1602224128",
  )
}

///|
test "Float to_int64, to_uint, to_uint64 saturate like the Double versions" {
  let values : Array[Float] = [
    0.0, -0.0, 1.5, -1.5, 16777216.0, 2147483648.0, 4294967296.0, 9223372036854775808.0,
    18446744073709551616.0, -9223372036854775808.0, @float.max_value, @float.min_value,
    @float.infinity, @float.neg_infinity, @float.not_a_number,
  ]
  for x in values {
    let d = x.to_double()
    assert_eq(x.to_int64(), d.to_int64())
    assert_eq(x.to_uint(), d.to_uint())
    assert_eq(x.to_uint64(), d.to_uint64())
  }
  inspect(
    Float(9223372036854775808.0).to_int64(),
    content="9223372036854775807",
  )
  inspect(
    Float(-9223372036854775808.0).to_int64(),
    content="-9223372036854775808",
  )
  inspect(Float(4294967296.0).to_uint(), content="4294967295")
  inspect(Float(4294967040.0).to_uint(), content="4294967040")
  inspect(Float(-0.5).to_uint64(), content="0")
}
