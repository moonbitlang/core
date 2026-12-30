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
let pos_inf : Double = 0x7ff0_0000_0000_0000UL.reinterpret_as_double()

///|
let neg_inf : Double = 0xfff0_0000_0000_0000UL.reinterpret_as_double()

///|
let nan : Double = 0x7ff8_0000_0000_0000UL.reinterpret_as_double()

///|
let neg_zero : Double = 0x8000_0000_0000_0000UL.reinterpret_as_double()

///|
fn c(re : Double, im : Double) -> @complex.Complex {
  { re, im, }
}

///|
fn c_nan() -> @complex.Complex {
  { re: nan, im: nan, }
}

///|
fn c_inf() -> @complex.Complex {
  { re: pos_inf, im: pos_inf, }
}

///|
fn signbit(x : Double) -> Bool {
  (x.reinterpret_as_uint64() & 0x8000_0000_0000_0000UL) != 0UL
}

///|
fn copysign(f : Double, sign : Double) -> Double {
  let f_bits = f.reinterpret_as_uint64() & 0x7fff_ffff_ffff_ffffUL
  let s_bits = sign.reinterpret_as_uint64() & 0x8000_0000_0000_0000UL
  (f_bits | s_bits).reinterpret_as_double()
}

///|
fn alike(a : Double, b : Double) -> Bool {
  if a.is_nan() && b.is_nan() {
    true
  } else if a == b {
    signbit(a) == signbit(b)
  } else {
    false
  }
}

///|
fn c_alike(a : @complex.Complex, b : @complex.Complex) -> Bool {
  alike(a.re, b.re) && alike(a.im, b.im)
}

///|
let max_val : Double = 0x1.fffffffffffffp1023

///|
let min_subnormal : Double = 0x1.0p-1074

///|
fn tolerance(a : Double, b : Double, e : Double) -> Bool {
  if !a.is_finite() || !b.is_finite() {
    return alike(a, b)
  }
  let mut d = a - b
  if d < 0.0 {
    d = -d
  }
  let mut tol = e
  if b != 0.0 {
    tol = tol * b
    if tol < 0.0 {
      tol = -tol
    }
  }
  d <= tol
}

///|
fn so_close(a : Double, b : Double, e : Double) -> Bool {
  if !a.is_finite() || !b.is_finite() {
    alike(a, b)
  } else if a == 0.0 && b == 0.0 {
    signbit(a) == signbit(b)
  } else if a == b {
    true
  } else {
    tolerance(a, b, e)
  }
}

///|
fn c_so_close(a : @complex.Complex, b : @complex.Complex, e : Double) -> Bool {
  so_close(a.re, b.re, e) && so_close(a.im, b.im, e)
}

///|
let vc : ReadOnlyArray[@complex.Complex] = [
  { re: 4.9790119248836735e+00, im: 7.7388724745781045e+00, },
  { re: 7.7388724745781045e+00, im: -2.7688005719200159e-01, },
  { re: -2.7688005719200159e-01, im: -5.0106036182710749e+00, },
  { re: -5.0106036182710749e+00, im: 9.6362937071984173e+00, },
  { re: 9.6362937071984173e+00, im: 2.9263772392439646e+00, },
  { re: 2.9263772392439646e+00, im: 5.2290834314593066e+00, },
  { re: 5.2290834314593066e+00, im: 2.7279399104360102e+00, },
  { re: 2.7279399104360102e+00, im: 1.8253080916808550e+00, },
  { re: 1.8253080916808550e+00, im: -8.6859247685756013e+00, },
  { re: -8.6859247685756013e+00, im: 4.9790119248836735e+00, },
]

///|
test "basic arithmetic, equality, debug, show, and promoted methods" {
  let a = c(3.0, 4.0)
  let b = c(1.0, -2.0)
  inspect(a + b, content="(4+2i)")
  inspect(a - b, content="(2+6i)")
  inspect(a * b, content="(11-2i)")
  inspect(a / b, content="(-1+2i)")
  inspect(-a, content="(-3-4i)")
  inspect(a.conj(), content="(3-4i)")
  // Promoted methods from extends.mbt
  assert_eq(a.add(b), c(4.0, 2.0))
  assert_eq(a.sub(b), c(2.0, 6.0))
  assert_eq(a.mul(b), c(11.0, -2.0))
  assert_eq(a.div(b), c(-1.0, 2.0))
  assert_eq(a.neg(), c(-3.0, -4.0))
  assert_true(a.equal(c(3.0, 4.0)))
  assert_true(!a.equal(b))
  inspect(a.to_string(), content="(3+4i)")
  inspect(c(3.0, 0.0).to_string(), content="(3+0i)")
  inspect(c(3.0, neg_zero).to_string(), content="(3+0i)")
  inspect(c(3.0, neg_inf).to_string(), content="(3-Infinityi)")
  inspect(c(3.0, pos_inf).to_string(), content="(3+Infinityi)")
  inspect(c(3.0, nan).to_string(), content="(3+NaNi)")
  assert_eq(@complex.Complex(3.0, 4.0), a)
  assert_eq(a.hash(), c(3.0, 4.0).hash())
  assert_eq(c(0.0, neg_zero).hash(), c(neg_zero, 0.0).hash())
  debug_inspect(a, content="{ re: 3, im: 4 }")
}

///|
test "overflow-safe abs and div, C99 Annex G mul and div special cases" {
  // Huge magnitude abs (must not overflow)
  let huge = c(1.0e300, 1.0e300)
  assert_true(so_close(huge.abs(), 1.4142135623730951e300, 1.0e-15))
  // Small normal & true subnormal abs (must not underflow)
  let tiny = c(1.0e-300, 1.0e-300)
  assert_true(so_close(tiny.abs(), 1.4142135623730951e-300, 1.0e-15))
  let sub = c(0x1.0p-1050, 0x1.0p-1050)
  assert_true(so_close(sub.abs(), 1.4142135623730951 * 0x1.0p-1050, 1.0e-6))

  // Overflow-safe complex division (1e300, 1e308, 1e-300, 1e-320, M, q)
  assert_true(
    c_so_close(c(1.0e300, 1.0e300) / c(1.0e300, 1.0e300), c(1.0, 0.0), 1.0e-15),
  )
  assert_true(
    c_so_close(c(1.0e308, 1.0e308) / c(1.0e308, 1.0e308), c(1.0, 0.0), 1.0e-15),
  )
  assert_true(
    c_so_close(c(1.0e308, 1.0e308) / c(1.0, 1.0), c(1.0e308, 0.0), 1.0e-15),
  )
  assert_true(
    c_so_close(c(1.0, 1.0) / c(1.0e308, 1.0e308), c(1.0e-308, 0.0), 1.0e-15),
  )
  assert_true(
    c_so_close(
      c(1.0e-300, 1.0e-300) / c(1.0e-300, 1.0e-300),
      c(1.0, 0.0),
      1.0e-15,
    ),
  )
  assert_true(
    c_so_close(
      c(1.0e-320, 1.0e-320) / c(1.0e-320, 1.0e-320),
      c(1.0, 0.0),
      1.0e-14,
    ),
  )
  assert_true(
    c_so_close(c(1.0e-320, 1.0e-320) / c(1.0, 1.0), c(1.0e-320, 0.0), 1.0e-14),
  )
  // Mixed-magnitude axial division must not flush subnormal components
  assert_true(
    c_alike(
      c(0x1.0p1022, min_subnormal) / c(1.0, 0.0),
      c(0x1.0p1022, min_subnormal),
    ),
  )
  // Baudin-Smith underflow compensation when b*r underflows despite nonzero r
  let bs_under = c(0.0, 0x1.0p-650) / c(0x1.0p-500, 0x1.0p-1000)
  assert_true(c_so_close(bs_under, c(0x1.0p-650, 0x1.0p-150), 1.0e-15))
  // Baudin-Smith underflow compensation when d/c underflows to 0.0
  let bs = c(0.0, 1.0e200) / c(1.0e100, 1.0e-250)
  assert_true(c_so_close(bs, c(1.0e-250, 1.0e100), 1.0e-15))
  // Symmetric case when |d| > |c| and c/d underflows to 0.0
  let bs2 = c(1.0e200, 0.0) / c(1.0e-250, 1.0e100)
  assert_true(c_so_close(bs2, c(1.0e-250, -1.0e100), 1.0e-15))
  // Division with d == 0 and huge numerator / tiny denominator must not produce NaN in im
  let ov = c(1.0e308, 0.0) / c(1.0e-308, 0.0)
  assert_true(ov.re.is_pos_inf() && alike(ov.im, 0.0))

  // C99 Annex G.5.1 Mul: Inf * nonzero finite is Inf with exact component signs
  assert_true(c_alike(c(pos_inf, nan) * c(1.0, 1.0), c(pos_inf, pos_inf)))
  assert_true(c_alike(c(1.0, 1.0) * c(pos_inf, nan), c(pos_inf, pos_inf)))
  assert_true(c_alike(c(pos_inf, 0.0) * c(1.0, 0.0), c(pos_inf, nan)))
  assert_true(c_alike(c(pos_inf, 1.0) * c(0.0, 1.0), c(nan, pos_inf)))
  assert_true(c_alike(c(pos_inf, 0.0) * c(0.0, 0.0), c_nan()))
  assert_true(
    c_alike(c(1.0e308, 1.0e308) * c(1.0e308, nan), c(pos_inf, pos_inf)),
  )
  assert_true(c_alike(c_nan() * c(1.0, 1.0), c_nan()))

  // C99 Annex G.5.1 Div: special cases including huge finite / (Inf, Inf)
  assert_true(c_alike(c(max_val, max_val) / c(pos_inf, pos_inf), c(0.0, 0.0)))
  assert_true(c_alike(c(1.0, 0.0) / c(0.0, 0.0), c(pos_inf, nan)))
  assert_true(c_alike(c(1.0, 0.0) / c(neg_zero, 0.0), c(neg_inf, nan)))
  assert_true(c_alike(c(0.0, 0.0) / c(0.0, 0.0), c_nan()))
  assert_true(c_alike(c(pos_inf, nan) / c(1.0, 1.0), c(pos_inf, neg_inf)))
  assert_true(c_alike(c(pos_inf, 1.0) / c(1.0, 1.0), c(pos_inf, neg_inf)))
  assert_true(c_alike(c(1.0, 1.0) / c(pos_inf, 1.0), c(0.0, 0.0)))
  assert_true(c_alike(c(1.0, 1.0) / c(pos_inf, nan), c(0.0, 0.0)))
  assert_true(c_alike(c(pos_inf, pos_inf) / c(pos_inf, pos_inf), c_nan()))
}

///|
test "is_inf and is_nan follow C99 Annex G / Go math/cmplx" {
  let cases : ReadOnlyArray[(@complex.Complex, Bool, Bool)] = [
    (c(neg_inf, neg_inf), true, false),
    (c(neg_inf, nan), true, false),
    (c(nan, neg_inf), true, false),
    (c(0.0, nan), false, true),
    (c(nan, 0.0), false, true),
    (c(pos_inf, pos_inf), true, false),
    (c(pos_inf, nan), true, false),
    (c(nan, pos_inf), true, false),
    (c(nan, nan), false, true),
    (c(1.0, 2.0), false, false),
  ]
  for entry in cases {
    let (z, want_inf, want_nan) = entry
    assert_eq(z.is_inf(), want_inf)
    assert_eq(z.is_nan(), want_nan)
  }
}

///|
test "Go 1.26.5 reference vectors: abs, conj, phase, to_polar, from_polar" {
  let expected_abs : ReadOnlyArray[Double] = [
    9.2022120669932650313380972e+00, 7.7438239742296106616261394e+00, 5.0182478202557746902556648e+00,
    1.0861137372799545160704002e+01, 1.0070841084922199607011905e+01, 5.9922447613166942183705192e+00,
    5.8978784056736762299945176e+00, 3.2822866700678709020367184e+00, 8.8756430028990417290744307e+00,
    1.0011785496777731986390856e+01,
  ]
  let expected_phase : ReadOnlyArray[Double] = [
    9.9909115046919291062461269e-01, -3.5762575021856971295156489e-02, -1.6259990074019058442232221e+00,
    2.0502936359659111755031062e+00, 2.9483213155446756211881774e-01, 1.0605860367252556281902109e+00,
    4.8084556083358307819310911e-01, 5.8969634164776659423195222e-01, -1.3636647724582455028314573e+00,
    2.6210913895386013290915234e+00,
  ]
  for i in 0..<vc.length() {
    let z = vc[i]
    assert_true(so_close(z.abs(), expected_abs[i], 1.0e-15))
    assert_true(so_close(z.phase(), expected_phase[i], 1.0e-15))
    let (r, th) = z.to_polar()
    assert_true(so_close(r, expected_abs[i], 1.0e-15))
    assert_true(so_close(th, expected_phase[i], 1.0e-15))
    assert_true(
      c_so_close(@complex.Complex::from_polar(r~, theta=th), z, 1.0e-14),
    )
    assert_true(c_alike(z.conj(), c(z.re, -z.im)))
  }
  assert_true(c_nan().abs().is_nan())
  let (nr, nth) = c_nan().to_polar()
  assert_true(nr.is_nan() && nth.is_nan())
}

///|
test "Go 1.26.5 reference vectors: exp, ln, pow, sqrt" {
  let expected_exp : ReadOnlyArray[@complex.Complex] = [
    c(1.669197736864670815125146e+01, 1.4436895109507663689174096e+02),
    c(2.2084389286252583447276212e+03, -6.2759289284909211238261917e+02),
    c(2.227538273122775173434327e-01, 7.2468284028334191250470034e-01),
    c(-6.5182985958153548997881627e-03, -1.39965837915193860879044e-03),
    c(-1.4957286524084015746110777e+04, 3.269676455931135688988042e+03),
    c(9.218158701983105935659273e+00, -1.6223985291084956009304582e+01),
    c(-1.7088175716853040841444505e+02, 7.501382609870410713795546e+01),
    c(-3.852461315830959613132505e+00, 1.4808420423156073221970892e+01),
    c(-4.586775503301407379786695e+00, -4.178501081246873415144744e+00),
    c(4.451337963005453491095747e-05, -1.62977574205442915935263e-04),
  ]
  let expected_log : ReadOnlyArray[@complex.Complex] = [
    c(2.2194438972179194425697051e+00, 9.9909115046919291062461269e-01),
    c(2.0468956191154167256337289e+00, -3.5762575021856971295156489e-02),
    c(1.6130808329853860438751244e+00, -1.6259990074019058442232221e+00),
    c(2.3851910394823008710032651e+00, 2.0502936359659111755031062e+00),
    c(2.3096442270679923004800651e+00, 2.9483213155446756211881774e-01),
    c(1.7904660933974656106951860e+00, 1.0605860367252556281902109e+00),
    c(1.7745926939841751666177512e+00, 4.8084556083358307819310911e-01),
    c(1.1885403350045342425648780e+00, 5.8969634164776659423195222e-01),
    c(2.1833107837679082586772505e+00, -1.3636647724582455028314573e+00),
    c(2.3037629487273259170991671e+00, 2.6210913895386013290915234e+00),
  ]
  let expected_pow : ReadOnlyArray[@complex.Complex] = [
    c(-2.499956739197529585028819e+00, 1.759751724335650228957144e+00),
    c(7.357094338218116311191939e+04, -5.089973412479151648145882e+04),
    c(1.320777296067768517259592e+01, -3.165621914333901498921986e+01),
    c(-3.123287828297300934072149e-07, -1.9849567521490553032502223e-07),
    c(8.0622651468477229614813e+04, -7.80028727944573092944363e+04),
    c(-1.0268824572103165858577141e+00, -4.716844738244989776610672e-01),
    c(-4.35953819012244175753187e+01, 2.2036445974645306917648585e+02),
    c(8.3556092283250594950239e-01, -1.2261571947167240272593282e+01),
    c(1.582292972120769306069625e+03, 1.273564263524278244782512e+04),
    c(6.592208301642122149025369e-08, 2.584887236651661903526389e-08),
  ]
  let expected_sqrt : ReadOnlyArray[@complex.Complex] = [
    c(2.6628203086086130543813948e+00, 1.4531345674282185229796902e+00),
    c(2.7823278427251986247149295e+00, -4.9756907317005224529115567e-02),
    c(1.5397025302089642757361015e+00, -1.6271336573016637535695727e+00),
    c(1.7103411581506875260277898e+00, 2.8170677122737589676157029e+00),
    c(3.1390392472953103383607947e+00, 4.6612625849858653248980849e-01),
    c(2.1117080764822417640789287e+00, 1.2381170223514273234967850e+00),
    c(2.3587032281672256703926939e+00, 5.7827111903257349935720172e-01),
    c(1.7335262588873410476661577e+00, 5.2647258220721269141550382e-01),
    c(2.3131094974708716531499282e+00, -1.8775429304303785570775490e+00),
    c(8.1420535745048086240947359e-01, 3.0575897587277248522656113e+00),
  ]
  let base = c(3.0, 3.0)
  for i in 0..<vc.length() {
    assert_true(c_so_close(vc[i].exp(), expected_exp[i], 2.0e-15))
    assert_true(c_so_close(vc[i].ln(), expected_log[i], 1.0e-15))
    assert_true(c_so_close(base.pow(vc[i]), expected_pow[i], 2.0e-14))
    assert_true(c_so_close(vc[i].sqrt(), expected_sqrt[i], 1.0e-15))
  }
  // Pow(0, y) special cases (including 0^i == 1 per Go math/cmplx.Pow)
  let z0 = c(0.0, 0.0)
  assert_true(c_alike(z0.pow(c(0.0, 0.0)), c(1.0, 0.0)))
  assert_true(c_alike(z0.pow(c(0.0, 1.0)), c(1.0, 0.0)))
  assert_true(
    c_alike(c(neg_zero, neg_zero).pow(c(neg_zero, neg_zero)), c(1.0, 0.0)),
  )
  assert_true(c_alike(z0.pow(c(1.5, 0.0)), c(0.0, 0.0)))
  assert_true(c_alike(z0.pow(c(1.5, nan)), c_nan()))
  assert_true(c_alike(z0.pow(c(-1.5, 0.0)), c(pos_inf, 0.0)))
  assert_true(c_alike(z0.pow(c(-1.5, 1.5)), c_inf()))
  assert_true(z0.pow(c_nan()).is_nan())
  // Must not panic on Pow(0, NaN + Infi)
  assert_true(z0.pow(c(nan, pos_inf)).is_nan())
}

///|
test "Go 1.26.5 reference vectors: sin, cos, tan, sinh, cosh, tanh" {
  let expected_sin : ReadOnlyArray[@complex.Complex] = [
    c(-1.1073801774240233539648544e+03, 3.024539773002502192425231e+02),
    c(1.0317037521400759359744682e+00, -3.2208979799929570242818e-02),
    c(-2.0501952097271429804261058e+01, -7.2137981348240798841800967e+01),
    c(7.3173638080346338642193078e+03, 2.249219506193664342566248e+03),
    c(-1.964375633631808177565226e+00, -9.0958264713870404464159683e+00),
    c(1.992783647158514838337674e+01, -9.11555769410191350416942e+01),
    c(-6.680335650741921444300349e+00, 3.763353833142432513086117e+00),
    c(1.2794028166657459148245993e+00, -2.7669092099795781155109602e+00),
    c(2.8641693949535259594188879e+03, 7.451234399649871202841615e+02),
    c(-4.893811726244659135553033e+01, -5.371469305562194635957655e+01),
  ]
  let expected_cos : ReadOnlyArray[@complex.Complex] = [
    c(3.024540920601483938336569e+02, 1.1073797572517071650045357e+03),
    c(1.192858682649064973252758e-01, 2.7857554122333065540970207e-01),
    c(7.2144394304528306603857962e+01, -2.0500129667076044169954205e+01),
    c(2.24921952538403984190541e+03, -7.317363745602773587049329e+03),
    c(-9.148222970032421760015498e+00, 1.953124661113563541862227e+00),
    c(-9.116081175857732248227078e+01, -1.992669213569952232487371e+01),
    c(3.795639179042704640002918e+00, 6.623513350981458399309662e+00),
    c(-2.9144840732498869560679084e+00, -1.214620271628002917638748e+00),
    c(-7.45123482501299743872481e+02, 2.8641692314488080814066734e+03),
    c(-5.371977967039319076416747e+01, 4.893348341339375830564624e+01),
  ]
  let expected_tan : ReadOnlyArray[@complex.Complex] = [
    c(-1.928757919086441129134525e-07, 1.0000003267499169073251826e+00),
    c(1.242412685364183792138948e+00, -3.17149693883133370106696e+00),
    c(-4.6745126251587795225571826e-05, -9.9992439225263959286114298e-01),
    c(4.792363401193648192887116e-09, 1.0000000070589333451557723e+00),
    c(2.345740824080089140287315e-03, 9.947733046570988661022763e-01),
    c(-2.396030789494815566088809e-05, 9.9994781345418591429826779e-01),
    c(-7.370204836644931340905303e-03, 1.0043553413417138987717748e+00),
    c(-3.691803847992048527007457e-02, 9.6475071993469548066328894e-01),
    c(-2.781955256713729368401878e-08, -1.000000049848910609006646e+00),
    c(9.4281590064030478879791249e-05, 9.9999119340863718183758545e-01),
  ]
  let expected_sinh : ReadOnlyArray[@complex.Complex] = [
    c(8.34559353341652565758198e+00, 7.2187893208650790476628899e+01),
    c(1.1042192548260646752051112e+03, -3.1379650595631635858792056e+02),
    c(-8.239469336509264113041849e-02, 9.9273668758439489098514519e-01),
    c(7.332295456982297798219401e+01, -1.574585908122833444899023e+01),
    c(-7.4786432301380582103534216e+03, 1.63483823493980029604071e+03),
    c(4.595842179016870234028347e+00, -8.135290105518580753211484e+00),
    c(-8.543842533574163435246793e+01, 3.750798997857594068272375e+01),
    c(-1.918003500809465688017307e+00, 7.4358344619793504041350251e+00),
    c(-2.233816733239658031433147e+00, -2.143519070805995056229335e+00),
    c(-7.797564130187551181105341e+02, -2.8549352346594918614806877e+03),
  ]
  let expected_cosh : ReadOnlyArray[@complex.Complex] = [
    c(8.34638383523018249366948e+00, 7.2181057886425846415112064e+01),
    c(1.10421967379919366952251e+03, -3.1379638689277575379469861e+02),
    c(3.051485206773701584738512e-01, -2.6805384730105297848044485e-01),
    c(-7.33294728684187933370938e+01, 1.574445942284918251038144e+01),
    c(-7.478643293945957535757355e+03, 1.6348382209913353929473321e+03),
    c(4.622316522966235701630926e+00, -8.088695185566375256093098e+00),
    c(-8.544333183278877406197712e+01, 3.7505836120128166455231717e+01),
    c(-1.934457815021493925115198e+00, 7.3725859611767228178358673e+00),
    c(-2.352958770061749348353548e+00, -2.034982010440878358915409e+00),
    c(7.79756457532134748165069e+02, 2.8549350716819176560377717e+03),
  ]
  let expected_tanh : ReadOnlyArray[@complex.Complex] = [
    c(1.0000921981225144748819918e+00, 2.160986245871518020231507e-05),
    c(9.9999967727531993209562591e-01, -1.9953763222959658873657676e-07),
    c(-1.765485739548037260789686e+00, 1.7024216325552852445168471e+00),
    c(-9.999189442732736452807108e-01, 3.64906070494473701938098e-05),
    c(9.9999999224622333738729767e-01, -3.560088949517914774813046e-09),
    c(1.0029324933367326862499343e+00, -4.948790309797102353137528e-03),
    c(9.9996113064788012488693567e-01, -4.226995742097032481451259e-05),
    c(1.0074784189316340029873945e+00, -4.194050814891697808029407e-03),
    c(9.9385534229718327109131502e-01, 5.144217985914355502713437e-02),
    c(-1.0000000491604982429364892e+00, -2.901873195374433112227349e-08),
  ]
  for i in 0..<vc.length() {
    assert_true(c_so_close(vc[i].sin(), expected_sin[i], 2.0e-15))
    assert_true(c_so_close(vc[i].cos(), expected_cos[i], 2.0e-15))
    assert_true(c_so_close(vc[i].tan(), expected_tan[i], 4.0e-15))
    assert_true(c_so_close(vc[i].sinh(), expected_sinh[i], 2.0e-15))
    assert_true(c_so_close(vc[i].cosh(), expected_cosh[i], 2.0e-15))
    assert_true(c_so_close(vc[i].tanh(), expected_tanh[i], 4.0e-15))
  }
}

///|
test "Go 1.26.5 reference vectors: asin, acos, atan, asinh, acosh, atanh" {
  let expected_asin : ReadOnlyArray[@complex.Complex] = [
    c(0.56902834632415098636186476, 2.9138232718554953784519807),
    c(1.5347320506744825455349611, -2.7358584434576260925091256),
    c(-0.054140219438483051139860579, -2.3159537454335901187730929),
    c(-0.47776875817017739283471738, 3.0795576791204117911123886),
    c(1.2745850059041659464064402, 3.0007392508200622519398814),
    c(0.50434073530148095908095852, 2.4872865024796011364747111),
    c(1.0839832522725827423311826, 2.463655912283054555225301),
    c(0.9590986196671391943905465, 1.8734458851737055262693056),
    c(0.20586519875787848611290031, -2.8793528632328795424123832),
    c(-1.0481347217734022116591284, 2.9956543302898767795858704),
  ]
  let expected_acos : ReadOnlyArray[@complex.Complex] = [
    c(1.0017679804707456328694569, -2.9138232718554953784519807),
    c(0.03606427612041407369636057, 2.7358584434576260925091256),
    c(1.6249365462333796703711823, 2.3159537454335901187730929),
    c(2.0485650849650740120660391, -3.0795576791204117911123886),
    c(0.29621132089073067282488147, -3.0007392508200622519398814),
    c(1.0664555914934156601503632, -2.4872865024796011364747111),
    c(0.48681307452231387690013905, -2.463655912283054555225301),
    c(0.6116977071277574248407752, -1.8734458851737055262693056),
    c(1.3649311280370181331184214, 2.8793528632328795424123832),
    c(2.6189310485682988308904501, -2.9956543302898767795858704),
  ]
  let expected_atan : ReadOnlyArray[@complex.Complex] = [
    c(1.5115747079332741358607654, 0.091324403603954494382276776),
    c(1.4424504323482602560806727, -0.0045416132642803911503770933),
    c(-1.5593488703630532674484026, -0.20163295409248362456446431),
    c(-1.5280619472445889867794105, 0.081721556230672003746956324),
    c(1.4759909163240799678221039, 0.028602969320691644358773586),
    c(1.4877353772046548932715555, 0.14566877153207281663773599),
    c(1.4206983927779191889826, 0.076830486127880702249439993),
    c(1.3162236060498933364869556, 0.16031313000467530644933363),
    c(1.5473450684303703578810093, -0.11064907507939082484935782),
    c(-1.4841462340185253987375812, 0.049341850305024399493142411),
  ]
  let expected_asinh : ReadOnlyArray[@complex.Complex] = [
    c(2.9113760469415295679342185, 0.99639459545704326759805893),
    c(2.7441755423994259061579029, -0.035468308789000500601119392),
    c(-2.2962136462520690506126678, -1.5144663565690151885726707),
    c(-3.0771233459295725965402455, 1.0895577967194013849422294),
    c(3.0048366100923647417557027, 0.29346979169819220036454168),
    c(2.4800059370795363157364643, 1.0545868606049165710424232),
    c(2.4718773838309585611141821, 0.47502344364250803363708842),
    c(1.8910743588080159144378396, 0.56882925572563602341139174),
    c(2.8735426423367341878069406, -1.362376149648891420997548),
    c(-2.9981750586172477217567878, 0.5183571985225367505624207),
  ]
  let expected_acosh : ReadOnlyArray[@complex.Complex] = [
    c(2.9138232718554953784519807, 1.0017679804707456328694569),
    c(2.7358584434576260925091256, -0.03606427612041407369636057),
    c(2.3159537454335901187730929, -1.6249365462333796703711823),
    c(3.0795576791204117911123886, 2.0485650849650740120660391),
    c(3.0007392508200622519398814, 0.29621132089073067282488147),
    c(2.4872865024796011364747111, 1.0664555914934156601503632),
    c(2.463655912283054555225301, 0.48681307452231387690013905),
    c(1.8734458851737055262693056, 0.6116977071277574248407752),
    c(2.8793528632328795424123832, -1.3649311280370181331184214),
    c(2.9956543302898767795858704, 2.6189310485682988308904501),
  ]
  let expected_atanh : ReadOnlyArray[@complex.Complex] = [
    c(0.058375027938968509064640438, 1.4793488495105334458167782),
    c(0.12977343497790381229915667, -1.5661009410463561327262499),
    c(-0.010576456067347252072200088, -1.3743698658402284549750563),
    c(-0.042218595678688358882784918, 1.4891433968166405606692604),
    c(0.095218997991316722061828397, 1.5416884098777110330499698),
    c(0.079965459366890323857556487, 1.4252510353873192700350435),
    c(0.15051245471980726221708301, 1.4907432533016303804884461),
    c(0.25082072933993987714470373, 1.392057665392187516442986),
    c(0.022896108815797135846276662, -1.4609224989282864208963021),
    c(-0.08665624101841876130537396, 1.5207902036935093480142159),
  ]
  for i in 0..<vc.length() {
    assert_true(c_so_close(vc[i].asin(), expected_asin[i], 2.0e-15))
    assert_true(c_so_close(vc[i].acos(), expected_acos[i], 1.0e-14))
    assert_true(c_so_close(vc[i].atan(), expected_atan[i], 2.0e-15))
    assert_true(c_so_close(vc[i].asinh(), expected_asinh[i], 2.0e-15))
    assert_true(c_so_close(vc[i].acosh(), expected_acosh[i], 1.0e-14))
    assert_true(c_so_close(vc[i].atanh(), expected_atanh[i], 2.0e-15))
  }
}

///|
test "Go 1.26.5 huge real tan (Payne-Hanek range reduction)" {
  let huge_in : ReadOnlyArray[Double] = [
    0x1.0p28,
    0x1.0p29,
    0x1.0p30,
    0x1.0p35,
    -0x1.0p120,
    0x1.0p240,
    0x1.0p300,
    -0x1.0p480,
    1234567891234567.0 * 0x1.0p180,
    -1234567891234567.0 * 0x1.0p300,
  ]
  let tan_huge : ReadOnlyArray[Double] = [
    5.95641897939639421, -0.34551069233430392, -0.78469661331920043, 0.84276385870875983,
    0.40806638884180424, -0.37603456702698076, 4.60901287677810962, 3.39135965054779932,
    -6.76813854009065030, -0.76417695016604922,
  ]
  for i in 0..<huge_in.length() {
    let got = c(huge_in[i], 0.0).tan()
    assert_true(c_so_close(got, c(tan_huge[i], 0.0), 3.0e-15))
  }
}

///|
fn check_sc_conj(
  f : (@complex.Complex) -> @complex.Complex,
  cases : ReadOnlyArray[(@complex.Complex, @complex.Complex)],
) -> Unit raise {
  for entry in cases {
    let (inp, want) = entry
    let got = f(inp)
    assert_true(c_alike(got, want))
    if !inp.im.is_nan() && !want.im.is_nan() {
      let cj_in = inp.conj()
      let cj_want = want.conj()
      if !c_alike(inp, cj_in) {
        assert_true(c_alike(f(cj_in), cj_want))
      }
    }
  }
}

///|
fn check_sc_odd(
  f : (@complex.Complex) -> @complex.Complex,
  cases : ReadOnlyArray[(@complex.Complex, @complex.Complex)],
) -> Unit raise {
  check_sc_conj(f, cases)
  for entry in cases {
    let (inp, want) = entry
    if !inp.re.is_nan() &&
      !inp.im.is_nan() &&
      !want.re.is_nan() &&
      !want.im.is_nan() {
      let neg_in = -inp
      if !c_alike(inp, neg_in) {
        assert_true(c_alike(f(neg_in), -want))
      }
    }
  }
}

///|
fn check_sc_even(
  f : (@complex.Complex) -> @complex.Complex,
  cases : ReadOnlyArray[(@complex.Complex, @complex.Complex)],
) -> Unit raise {
  check_sc_conj(f, cases)
  for entry in cases {
    let (inp, want) = entry
    if !inp.re.is_nan() &&
      !inp.im.is_nan() &&
      !want.re.is_nan() &&
      !want.im.is_nan() {
      let neg_in = -inp
      if !c_alike(inp, neg_in) {
        assert_true(c_alike(f(neg_in), want))
      }
    }
  }
}

///|
test "C99 Annex G special cases: exp, ln, sqrt" {
  let pi = @math.PI
  let pi2 = pi / 2.0
  let pi4 = pi / 4.0
  let exp_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(1.0, 0.0)),
    (c(neg_zero, 0.0), c(1.0, 0.0)),
    (c(1.0, pos_inf), c_nan()),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 0.0), c(pos_inf, 0.0)),
    (
      c(neg_inf, 1.0),
      c(copysign(0.0, @math.cos(1.0)), copysign(0.0, @math.sin(1.0))),
    ),
    (c(pos_inf, 1.0), c(pos_inf * @math.cos(1.0), pos_inf * @math.sin(1.0))),
    (c(neg_inf, pos_inf), c(0.0, 0.0)),
    (c(pos_inf, pos_inf), c(pos_inf, nan)),
    (c(neg_inf, nan), c(0.0, 0.0)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c_nan()),
    (c_nan(), c_nan()),
  ]
  check_sc_conj(fn(z) { z.exp() }, exp_sc)

  let log_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(neg_inf, 0.0)),
    (c(neg_zero, 0.0), c(neg_inf, pi)),
    (c(1.0, pos_inf), c(pos_inf, pi2)),
    (c(1.0, nan), c_nan()),
    (c(neg_inf, 1.0), c(pos_inf, pi)),
    (c(pos_inf, 1.0), c(pos_inf, 0.0)),
    (c(neg_inf, pos_inf), c(pos_inf, 3.0 * pi4)),
    (c(pos_inf, pos_inf), c(pos_inf, pi4)),
    (c(neg_inf, nan), c(pos_inf, nan)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(pos_inf, nan)),
    (c_nan(), c_nan()),
  ]
  check_sc_conj(fn(z) { z.ln() }, log_sc)

  let sqrt_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(neg_zero, 0.0), c(0.0, 0.0)),
    (c(1.0, pos_inf), c(pos_inf, pos_inf)),
    (c(nan, pos_inf), c(pos_inf, pos_inf)),
    (c(1.0, nan), c_nan()),
    (c(neg_inf, 1.0), c(0.0, pos_inf)),
    (c(pos_inf, 1.0), c(pos_inf, 0.0)),
    (c(neg_inf, nan), c(nan, pos_inf)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 1.0), c_nan()),
    (c_nan(), c_nan()),
  ]
  check_sc_conj(fn(z) { z.sqrt() }, sqrt_sc)
}

///|
test "C99 Annex G special cases: sin, cos, tan, sinh, cosh, tanh" {
  let sin_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(0.0, pos_inf), c(0.0, pos_inf)),
    (c(0.0, nan), c(0.0, nan)),
    (c(1.0, pos_inf), c(pos_inf, pos_inf)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 0.0), c(nan, 0.0)),
    (c(pos_inf, 1.0), c_nan()),
    (c(pos_inf, pos_inf), c(nan, pos_inf)),
    (c(pos_inf, nan), c_nan()),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(nan, pos_inf)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.sin() }, sin_sc)

  let sinh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(0.0, pos_inf), c(0.0, nan)),
    (c(0.0, nan), c(0.0, nan)),
    (c(1.0, pos_inf), c_nan()),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 0.0), c(pos_inf, 0.0)),
    (c(pos_inf, 1.0), c(pos_inf * @math.cos(1.0), pos_inf * @math.sin(1.0))),
    (c(pos_inf, pos_inf), c(pos_inf, nan)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c_nan()),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.sinh() }, sinh_sc)

  let cos_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(1.0, neg_zero)),
    (c(0.0, pos_inf), c(pos_inf, neg_zero)),
    (c(0.0, nan), c(nan, 0.0)),
    (c(1.0, pos_inf), c(pos_inf, neg_inf)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 0.0), c(nan, neg_zero)),
    (c(pos_inf, 1.0), c_nan()),
    (c(pos_inf, pos_inf), c(pos_inf, nan)),
    (c(pos_inf, nan), c_nan()),
    (c(nan, 0.0), c(nan, neg_zero)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(pos_inf, nan)),
    (c_nan(), c_nan()),
  ]
  check_sc_even(fn(z) { z.cos() }, cos_sc)

  let cosh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(1.0, 0.0)),
    (c(0.0, pos_inf), c(nan, 0.0)),
    (c(0.0, nan), c(nan, 0.0)),
    (c(1.0, pos_inf), c_nan()),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 0.0), c(pos_inf, 0.0)),
    (c(pos_inf, 1.0), c(pos_inf * @math.cos(1.0), pos_inf * @math.sin(1.0))),
    (c(pos_inf, pos_inf), c(pos_inf, nan)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c_nan()),
    (c_nan(), c_nan()),
  ]
  check_sc_even(fn(z) { z.cosh() }, cosh_sc)

  let tan_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(0.0, nan), c(0.0, nan)),
    (c(1.0, pos_inf), c(0.0, 1.0)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c_nan()),
    (c(pos_inf, pos_inf), c(0.0, 1.0)),
    (c(pos_inf, nan), c_nan()),
    (c(nan, 0.0), c_nan()),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(0.0, 1.0)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.tan() }, tan_sc)

  let tanh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(1.0, pos_inf), c_nan()),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c(1.0, copysign(0.0, @math.sin(2.0)))),
    (c(pos_inf, pos_inf), c(1.0, 0.0)),
    (c(pos_inf, nan), c(1.0, 0.0)),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c_nan()),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.tanh() }, tanh_sc)
}

///|
test "C99 Annex G special cases: asin, acos, atan, asinh, acosh, atanh" {
  let pi = @math.PI
  let pi2 = pi / 2.0
  let pi4 = pi / 4.0
  let acos_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(pi2, neg_zero)),
    (c(neg_zero, 0.0), c(pi2, neg_zero)),
    (c(0.0, nan), c(pi2, nan)),
    (c(neg_zero, nan), c(pi2, nan)),
    (c(1.0, pos_inf), c(pi2, neg_inf)),
    (c(1.0, nan), c_nan()),
    (c(neg_inf, 1.0), c(pi, neg_inf)),
    (c(pos_inf, 1.0), c(0.0, neg_inf)),
    (c(neg_inf, pos_inf), c(3.0 * pi4, neg_inf)),
    (c(pos_inf, pos_inf), c(pi4, neg_inf)),
    (c(pos_inf, nan), c(nan, neg_inf)),
    (c(neg_inf, nan), c(nan, pos_inf)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(nan, neg_inf)),
    (c_nan(), c_nan()),
  ]
  check_sc_conj(fn(z) { z.acos() }, acos_sc)

  let acosh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, pi2)),
    (c(neg_zero, 0.0), c(0.0, pi2)),
    (c(0.0, nan), c_nan()),
    (c(neg_zero, nan), c_nan()),
    (c(1.0, pos_inf), c(pos_inf, pi2)),
    (c(1.0, nan), c_nan()),
    (c(neg_inf, 1.0), c(pos_inf, pi)),
    (c(pos_inf, 1.0), c(pos_inf, 0.0)),
    (c(neg_inf, pos_inf), c(pos_inf, 3.0 * pi4)),
    (c(pos_inf, pos_inf), c(pos_inf, pi4)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(neg_inf, nan), c(pos_inf, nan)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(pos_inf, nan)),
    (c_nan(), c_nan()),
  ]
  check_sc_conj(fn(z) { z.acosh() }, acosh_sc)

  let asin_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(1.0, pos_inf), c(0.0, pos_inf)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c(pi2, pos_inf)),
    (c(pos_inf, pos_inf), c(pi4, pos_inf)),
    (c(pos_inf, nan), c(nan, pos_inf)),
    (c(nan, 0.0), c_nan()),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(nan, pos_inf)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.asin() }, asin_sc)

  let asinh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(1.0, pos_inf), c(pos_inf, pi2)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c(pos_inf, 0.0)),
    (c(pos_inf, pos_inf), c(pos_inf, pi4)),
    (c(pos_inf, nan), c(pos_inf, nan)),
    (c(nan, 0.0), c(nan, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(pos_inf, nan)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.asinh() }, asinh_sc)

  let atan_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(0.0, nan), c_nan()),
    (c(1.0, 0.0), c(pi4, 0.0)),
    (c(1.0, pos_inf), c(pi2, 0.0)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c(pi2, 0.0)),
    (c(pos_inf, pos_inf), c(pi2, 0.0)),
    (c(pos_inf, nan), c(pi2, 0.0)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(nan, 0.0)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.atan() }, atan_sc)

  let atanh_sc : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(0.0, 0.0), c(0.0, 0.0)),
    (c(0.0, nan), c(0.0, nan)),
    (c(1.0, 0.0), c(pos_inf, 0.0)),
    (c(1.0, pos_inf), c(0.0, pi2)),
    (c(1.0, nan), c_nan()),
    (c(pos_inf, 1.0), c(0.0, pi2)),
    (c(pos_inf, pos_inf), c(0.0, pi2)),
    (c(pos_inf, nan), c(0.0, nan)),
    (c(nan, 1.0), c_nan()),
    (c(nan, pos_inf), c(0.0, pi2)),
    (c_nan(), c_nan()),
  ]
  check_sc_odd(fn(z) { z.atanh() }, atanh_sc)
}

///|
test "branch cut one-sided continuity with signed zeros" {
  let eps = 0x1.0p-52
  let branch_points : ReadOnlyArray[(@complex.Complex, @complex.Complex)] = [
    (c(2.0, 0.0), c(2.0, eps)),
    (c(2.0, neg_zero), c(2.0, -eps)),
    (c(-2.0, 0.0), c(-2.0, eps)),
    (c(-2.0, neg_zero), c(-2.0, -eps)),
    (c(0.0, 2.0), c(eps, 2.0)),
    (c(neg_zero, 2.0), c(-eps, 2.0)),
    (c(0.0, -2.0), c(eps, -2.0)),
    (c(neg_zero, -2.0), c(-eps, -2.0)),
    (c(0.5, 0.0), c(0.5, eps)),
    (c(0.5, neg_zero), c(0.5, -eps)),
    (c(-0.5, 0.0), c(-0.5, eps)),
    (c(-0.5, neg_zero), c(-0.5, -eps)),
  ]
  for pair in branch_points {
    let (on_cut, near_cut) = pair
    assert_true(c_so_close(near_cut.sqrt(), on_cut.sqrt(), 1.0e-12))
    assert_true(c_so_close(near_cut.ln(), on_cut.ln(), 1.0e-12))
    assert_true(c_so_close(near_cut.asin(), on_cut.asin(), 1.0e-12))
    assert_true(c_so_close(near_cut.acos(), on_cut.acos(), 1.0e-12))
    assert_true(c_so_close(near_cut.atan(), on_cut.atan(), 1.0e-12))
    assert_true(c_so_close(near_cut.asinh(), on_cut.asinh(), 1.0e-12))
    assert_true(c_so_close(near_cut.acosh(), on_cut.acosh(), 1.0e-12))
    assert_true(c_so_close(near_cut.atanh(), on_cut.atanh(), 1.0e-12))
  }
  // Explicit signed-zero branch-cut checks
  assert_true(c_alike(c(-4.0, 0.0).sqrt(), c(0.0, 2.0)))
  assert_true(c_alike(c(-4.0, neg_zero).sqrt(), c(0.0, -2.0)))
  assert_true(c_alike(c(-1.0, 0.0).ln(), c(0.0, @math.PI)))
  assert_true(c_alike(c(-1.0, neg_zero).ln(), c(0.0, -@math.PI)))
  assert_true(c_alike(c(0.5, 0.0).acosh(), c(0.0, @math.acos(0.5))))
  assert_true(c_alike(c(0.5, neg_zero).acosh(), c(0.0, -@math.acos(0.5))))
}

///|
test "extreme magnitudes (huge 1e200/1e300 and tiny 1e-300) without spurious overflow/underflow" {
  // Large finite tan/tanh (where cosh(2y) overflows float64)
  assert_true(c_alike(c(1.0, 400.0).tan(), c(0.0, 1.0)))
  assert_true(c_alike(c(1.0, -400.0).tan(), c(0.0, -1.0)))
  assert_true(c_alike(c(400.0, 1.0).tanh(), c(1.0, 0.0)))
  assert_true(c_alike(c(-400.0, 1.0).tanh(), c(-1.0, 0.0)))

  // Large finite inverse trig/hyperbolic (no x*x overflow, no cancellation)
  let big = c(1.0e200, 1.0e200)
  let ln_big_2 = @math.ln(1.0e200) + 1.5 * @math.ln(2.0) // ln(2 * sqrt(2) * 1e200)
  let pi4 = @math.PI / 4.0
  let pi2 = @math.PI / 2.0
  assert_true(c_so_close(big.asinh(), c(ln_big_2, pi4), 1.0e-14))
  assert_true(c_so_close((-big).asinh(), c(-ln_big_2, -pi4), 1.0e-14))
  assert_true(c_so_close(big.asin(), c(pi4, ln_big_2), 1.0e-14))
  assert_true(c_so_close(big.acos(), c(pi4, -ln_big_2), 1.0e-14))
  assert_true(c_so_close(big.acosh(), c(ln_big_2, pi4), 1.0e-14))
  assert_true(c_so_close(big.atan(), c(pi2, 0.5e-200), 1.0e-14))
  assert_true(c_so_close(big.atanh(), c(0.5e-200, pi2), 1.0e-14))

  // Huge sqrt and log
  let huge = c(1.0e300, 1.0e300)
  let sh = huge.sqrt()
  assert_true(sh.re.is_finite() && sh.im.is_finite())
  assert_true(c_so_close(sh * sh, huge, 1.0e-14))
  let lh = huge.ln()
  assert_true(so_close(lh.re, @math.ln(1.0e300) + 0.5 * @math.ln(2.0), 1.0e-14))
  assert_true(so_close(lh.im, pi4, 1.0e-15))

  // Subnormal/tiny inputs
  let tiny = c(1.0e-300, 1.0e-300)
  let st = tiny.sqrt()
  assert_true(c_so_close(st * st, tiny, 1.0e-14))
  assert_true(c_so_close(tiny.asin(), tiny, 1.0e-15))
  assert_true(c_so_close(tiny.asinh(), tiny, 1.0e-15))
  assert_true(c_so_close(tiny.atan(), tiny, 1.0e-15))
  assert_true(c_so_close(tiny.atanh(), tiny, 1.0e-15))
  assert_true(c_so_close(tiny.sin(), tiny, 1.0e-15))
  assert_true(c_so_close(tiny.tan(), tiny, 1.0e-15))
}

///|
test "mathematical identities across quadrants" {
  let one = c(1.0, 0.0)
  let pts : ReadOnlyArray[@complex.Complex] = [
    c(0.5, 0.7),
    c(-0.5, 0.7),
    c(0.5, -0.7),
    c(-0.5, -0.7),
    c(1.2, 0.3),
    c(-0.8, 1.1),
  ]
  for z in pts {
    // exp(log(z)) == z
    assert_true(c_so_close(z.ln().exp(), z, 1.0e-14))
    // sqrt(z)^2 == z
    let s = z.sqrt()
    assert_true(c_so_close(s * s, z, 1.0e-14))
    // sin(asin(z)) == z, cos(acos(z)) == z, tan(atan(z)) == z
    assert_true(c_so_close(z.asin().sin(), z, 1.0e-13))
    assert_true(c_so_close(z.acos().cos(), z, 1.0e-13))
    assert_true(c_so_close(z.atan().tan(), z, 1.0e-13))
    // sinh(asinh(z)) == z, cosh(acosh(z)) == z, tanh(atanh(z)) == z
    assert_true(c_so_close(z.asinh().sinh(), z, 1.0e-13))
    assert_true(c_so_close(z.acosh().cosh(), z, 1.0e-13))
    assert_true(c_so_close(z.atanh().tanh(), z, 1.0e-13))
    // sin^2(z) + cos^2(z) == 1
    let sz = z.sin()
    let cz = z.cos()
    assert_true(c_so_close(sz * sz + cz * cz, one, 1.0e-13))
    // cosh^2(z) - sinh^2(z) == 1
    let shz = z.sinh()
    let chz = z.cosh()
    assert_true(c_so_close(chz * chz - shz * shz, one, 1.0e-13))
  }
  // Euler's identity: e^(i*pi) + 1 == 0
  let euler = c(0.0, @math.PI).exp() + one
  assert_true(euler.abs() < 1.0e-15)
}

///|
test "large asymmetric inputs round trip through asin and acos" {
  let z = c(0x1.0p35, 0x1.0p36)
  for roundtrip in [z.asin().sin(), z.acos().cos()] {
    assert_true((roundtrip.re / z.re - 1.0).abs() < 1.0e-12)
    assert_true((roundtrip.im / z.im - 1.0).abs() < 1.0e-12)
  }
}

///|
test "pow distinguishes an imaginary exponent from zero" {
  let z = c(0.0, 1.0)
  let w = z.pow(z)
  assert_true((w.re - @math.exp(-@math.PI / 2.0)).abs() < 1.0e-14)
  assert_true(w.im.abs() < 1.0e-14)
}

///|
test "pow uses the exponent's real sign for zero and the principal root for one half" {
  let down = c(0.0, -1.0)
  let zero_power = down.pow(c(0.0, neg_zero))
  assert_true(zero_power.im == 0.0 && signbit(zero_power.im))
  let z = c(-4.0, 0.0)
  assert_true(c_alike(z.pow(c(0.5, 0.0)), z.sqrt()))
}

///|
test "hard numerical edge cases: sqrt, ln, exp, pow, trig, invtrig" {
  // sqrt: branch cut with -q, subnormal pure imaginary, and C99 G.6.4.2 (NaN, +0)
  assert_true(c_alike(c(-9.0, -min_subnormal).sqrt(), c(0.0, -3.0)))
  let sq_q = c(0.0, min_subnormal).sqrt()
  assert_true(
    c_so_close(
      sq_q,
      c(1.5717277847026288e-162, 1.5717277847026288e-162),
      1.0e-14,
    ),
  )
  assert_true(c_alike(c(nan, 0.0).sqrt(), c_nan()))

  // log: no premature overflow at (M, M), no subnormal quantization at (q, q),
  // and no unit-circle cancellation at (1, 2^-30)
  let lm = c(max_val, max_val).ln()
  assert_true(c_so_close(lm, c(710.1292864836639, @math.PI / 4.0), 1.0e-14))
  let lq = c(min_subnormal, min_subnormal).ln()
  assert_true(c_so_close(lq, c(-744.0934983311013, @math.PI / 4.0), 1.0e-14))
  let lu = c(1.0, 0x1.0p-30).ln()
  assert_true(so_close(lu.re, 4.336808689942018e-19, 1.0e-14))

  // exp, sin, cosh: no premature overflow before angular factor
  let e710 = c(710.0, @math.PI / 4.0).exp()
  assert_true(
    c_so_close(e710, c(1.5796728482882472e308, 1.5796728482882472e308), 1.0e-13),
  )
  assert_true(c_alike(c(710.0, neg_zero).exp(), c(pos_inf, neg_zero)))
  assert_true(c_alike(c(0.0, 711.0).sin(), c(0.0, pos_inf)))
  let ch711 = c(711.0, 0.001).cosh()
  assert_true(ch711.re.is_pos_inf())
  assert_true(so_close(ch711.im, 3.0363131828126496e305, 1.0e-13))

  // pow: no premature overflow in (M, M)^1 or (2i)^(1024+452i)
  let pm = c(max_val, max_val).pow(c(1.0, 0.0))
  assert_true(c_so_close(pm, c(max_val, max_val), 1.0e-13))
  let p2i = c(0.0, 2.0).pow(c(1024.0, 452.0))
  assert_true(
    c_so_close(p2i, c(0.5270329108119959, -0.6081568192953462), 1.0e-11),
  )

  // tan & tanh: near odd multiple of pi/2 (real axis via @math.tan, complex
  // path exercising tan_series), tan_series cancellation, large angles (M),
  // subnormal tail at 356, and tanh(0, pi/2)
  let t_ph = c(3067449762708522.5, 0.0).tan()
  assert_true(so_close(t_ph.re, 2.106170857545184e16, 1.0e-12))
  let t_ph_c = c(3067449762708522.5, 1.0e-20).tan()
  assert_true(
    c_so_close(t_ph_c, c(21061707641163836.0, 4435955484395.6), 1.0e-12),
  )
  let t_ser = c(1.8, 0.22920367320510343).tan()
  assert_true(
    c_so_close(t_ser, c(-2.105605144035856, 2.258396883871384), 1.0e-13),
  )
  let t_m = c(max_val, 0.0).tan()
  assert_true(so_close(t_m.re, -0.004962015874444894, 1.0e-12))
  let t_minf = c(max_val, pos_inf).tan()
  assert_true(t_minf.re == 0.0 && alike(t_minf.im, 1.0))
  let t356 = c(0.5, 356.0).tan()
  assert_true(
    so_close(t356.re, 1.01952534347276e-309, 1.0e-12) && t356.im == 1.0,
  )
  let th356 = c(356.0, 0.5).tanh()
  assert_true(
    th356.re == 1.0 && so_close(th356.im, 1.01952534347276e-309, 1.0e-12),
  )
  let th_pi2 = c(0.0, @math.PI / 2.0).tanh()
  assert_true(
    alike(th_pi2.re, 0.0) && so_close(th_pi2.im, 1.633123935319537e16, 1.0e-12),
  )

  // invtrig: Hull-Fairgrieve-Tang accuracy near branch cuts & branch points,
  // and atan near poles ±i
  assert_true(
    so_close(c(1.0e-30, 0.5).asinh().re, 1.1547005383792515e-30, 1.0e-14),
  )
  assert_true(
    so_close(c(0.5, 1.0e-30).asin().im, 1.1547005383792515e-30, 1.0e-14),
  )
  let ach_cut = c(0.5, 1.0e-30).acosh()
  assert_true(
    so_close(ach_cut.re, 1.1547005383792515e-30, 1.0e-14) &&
    so_close(ach_cut.im, @math.acos(0.5), 1.0e-14),
  )
  assert_true(
    so_close(c(2.0, 1.0e-20).acos().re, 5.773502691896258e-21, 1.0e-14),
  )
  let ach_bp = c(1.0, 1.0e-50).acosh()
  assert_true(c_so_close(ach_bp, c(1.0e-25, 1.0e-25), 1.0e-14))
  let at_pole = c(0x1.0p-27, 1.0).atan()
  assert_true(so_close(at_pole.re, 0.7853981652600934, 1.0e-14))

  // exp & cosh overflow/underflow boundaries and subnormal factor
  let e_bdry = c(710.0, 0.63562820298331).exp()
  assert_true(so_close(e_bdry.re, 1.7976931348623024e308, 1.0e-14))
  let ch_bdry = c(711.0, 0.937178295257009).cosh()
  assert_true(ch_bdry.re.is_pos_inf())
  assert_true(c_alike(c(-745.0, @math.PI / 4.0).exp(), c(0.0, 0.0)))
  let e_sub = c(1454.0, min_subnormal).exp()
  assert_true(
    e_sub.re.is_pos_inf() && so_close(e_sub.im, 1.438670519025364e308, 1.0e-13),
  )

  // div subnormal b*r and subnormal ratio compensation (Baudin-Smith)
  let d_sub1 = c(0.0, 1.5 * 0x1.0p-650) / c(0x1.0p-500, 0x1.0p-924)
  assert_true(so_close(d_sub1.re, 1.5 * 0x1.0p-574, 1.0e-14))
  let d_sub2 = c(0.0, 0x1.0p1000) / c(2.0, 3.0 * min_subnormal)
  assert_true(so_close(d_sub2.re, 1.5 * 0x1.0p-75, 1.0e-14))

  // tan & tanh with overflowing 2*h near a pole
  let h_pole = 0x1.5a8f263015436p1023
  let th_p = c(h_pole, 0x1.0p-100).tan()
  assert_true(
    c_so_close(th_p, c(-1.365905181160746e15, 1.4717753958274211), 1.0e-12),
  )
  let thh_p = c(0x1.0p-100, h_pole).tanh()
  assert_true(
    c_so_close(thh_p, c(1.4717753958274211, -1.365905181160746e15), 1.0e-12),
  )

  // pow exact first power near branch cut, huge real overflow, and unit-circle ln residual
  assert_true(
    c_alike(c(-1.0, min_subnormal).pow(c(1.0, 0.0)), c(-1.0, min_subnormal)),
  )
  assert_true(c_alike(c(1.0e300, 0.0).pow(c(4.0, 0.0)), c(pos_inf, 0.0)))
  assert_true(
    so_close(c(1.0 - 0x1.0p-53, 0x1.0p-26).ln().re, 0x1.0p-107, 1.0e-14),
  )
  let diag = 0x1.6a09e6p-1
  assert_true(so_close(c(diag, diag).ln().re, -1.7114271182249522e-8, 1.0e-14))
}

///|
test "is_finite, Default, div signed zeros, and review regression coverage" {
  // Default and is_finite
  let zero : @complex.Complex = Default::default()
  assert_true(c_alike(zero, c(0.0, 0.0)))
  assert_true(c(3.0, -4.0).is_finite())
  assert_true(!c(pos_inf, 0.0).is_finite())
  assert_true(!c(0.0, neg_inf).is_finite())
  assert_true(!c(nan, 0.0).is_finite())
  assert_true(!c(0.0, nan).is_finite())
  assert_true(!c(pos_inf, nan).is_finite())

  // div signed-zero underflow & extreme subnormal/Inf cases
  assert_true(c_alike(c(0.0, 1.0e-300) / c(-1.0, 1.0e-300), c(0.0, -1.0e-300)))
  assert_true(
    c_alike(c(neg_zero, -1.0e-300) / c(1.0, 1.0e-300), c(neg_zero, -1.0e-300)),
  )
  assert_true(
    c_so_close(
      c(min_subnormal, min_subnormal) / c(min_subnormal, min_subnormal),
      c(1.0, 0.0),
      1.0e-15,
    ),
  )
  assert_true(c_alike(c(1.0, 1.0) / c(nan, pos_inf), c(0.0, neg_zero)))
  assert_true(c_alike(c(pos_inf, 1.0) / c(1.0, 0.0), c(pos_inf, nan)))
  assert_true((c(1.0, nan) / c(pos_inf, 1.0)).is_nan())
  assert_true((c(0.0, 0.0) / c(neg_zero, 0.0)).is_nan())
  assert_true(
    c_so_close(
      c(0x1.0p-1000, 0x1.0p-1000) / c(0x1.0p20, 0x1.0p20),
      c(0x1.0p-1020, 0.0),
      1.0e-15,
    ),
  )

  // atan / atanh huge-input signed-zero symmetry & pole/subnormal fallback branches
  let at_huge_neg = c(-0x1.0p501, -0x1.0p-600).atan()
  assert_true(c_alike(at_huge_neg, c(-@math.PI / 2.0, neg_zero)))
  assert_true(c_alike(-at_huge_neg, c(0x1.0p501, 0x1.0p-600).atan()))
  assert_true(c_alike(c(2.0e200, 1.0e-150).atan(), c(@math.PI / 2.0, 0.0)))
  assert_true(
    c_alike(c(2.0e200, -1.0e-150).atan(), c(@math.PI / 2.0, neg_zero)),
  )
  assert_true(
    c_alike(c(-1.0e-150, 2.0e200).atanh(), c(neg_zero, @math.PI / 2.0)),
  )
  assert_true(c_alike(c(0.0, 1.0).atan(), c(0.0, pos_inf)))
  let at_0_2 = c(0.0, 2.0).atan()
  assert_true(
    so_close(at_0_2.re, @math.PI / 2.0, 1.0e-15) &&
    so_close(at_0_2.im, 0.5 * @math.ln(3.0), 1.0e-14),
  )
  let at_near_pole = c(0x1.0p-520, 1.0).atan()
  assert_true(
    so_close(at_near_pole.re, @math.PI / 4.0, 1.0e-15) &&
    at_near_pole.im.is_finite() &&
    at_near_pole.im > 100.0,
  )
  let at_tiny_re = c(0x1.0p-600, 1.0 - 0x1.0p-53).atan()
  assert_true(at_tiny_re.re > 0.0 && at_tiny_re.im.is_finite())
  let at_tiny_im = c(0x1.0p-200, 0x1.0p-501).atan()
  assert_true(
    so_close(at_tiny_im.re, 0x1.0p-200, 1.0e-15) &&
    so_close(at_tiny_im.im, 0x1.0p-501, 1.0e-15),
  )

  // asin_acos_q1 subnormal branch-point paths & sqrt subnormal edge
  let ac_bp = c(1.0, min_subnormal).acos()
  assert_true(
    so_close(ac_bp.re, min_subnormal.sqrt(), 1.0e-14) &&
    so_close(ac_bp.im, -min_subnormal.sqrt(), 1.0e-14),
  )
  let ach_sub = c(1.0, min_subnormal).acosh()
  assert_true(
    so_close(ach_sub.re, min_subnormal.sqrt(), 1.0e-14) &&
    so_close(ach_sub.im, min_subnormal.sqrt(), 1.0e-14),
  )
  let ac_above = c(1.0 + 0x1.0p-52, min_subnormal).acos()
  assert_true(ac_above.re > 0.0 && ac_above.im < 0.0)
  let as_sub = c(0.5, min_subnormal).asin()
  assert_true(
    so_close(as_sub.re, @math.asin(0.5), 1.0e-15) &&
    so_close(as_sub.im, min_subnormal / 0.75.sqrt(), 1.0e-14),
  )
  let sq_sub = c(5.0, 3.0 * min_subnormal).sqrt()
  assert_true(
    so_close(sq_sub.re, 5.0.sqrt(), 1.0e-15) && sq_sub.im == min_subnormal,
  )

  // Missing C99 Annex G special-value entries
  assert_true(c_alike(c(0.0, nan).asin(), c(0.0, nan)))
  assert_true(c_alike(c(nan, 0.0).atan(), c(nan, 0.0)))
  assert_true(c_alike(c(0.0, pos_inf).atan(), c(@math.PI / 2.0, 0.0)))
  assert_true(c_alike(c(nan, 0.0).atanh(), c(nan, nan)))
  assert_true(c_alike(c(pos_inf, 0.0).atanh(), c(0.0, @math.PI / 2.0)))
  assert_true(c_alike(c(0.0, pos_inf).atanh(), c(0.0, @math.PI / 2.0)))
  assert_true(c_alike(c(0.0, pos_inf).tan(), c(0.0, 1.0)))
  assert_true(c_alike(c(pos_inf, 0.0).tan(), c_nan()))
  assert_true(c_alike(c(0.0, pos_inf).tanh(), c_nan()))
  assert_true(c_alike(c(0.0, nan).tanh(), c_nan()))
  assert_true(c_alike(c(pos_inf, 0.0).tanh(), c(1.0, 0.0)))
  assert_true(c_alike(c(neg_inf, 0.0).exp(), c(0.0, 0.0)))
  assert_true(c_alike(c(neg_inf, neg_zero).exp(), c(0.0, neg_zero)))
  assert_true(c_alike(c(0.0, nan).sqrt(), c_nan()))
  assert_true(c_alike(c(neg_zero, nan).sqrt(), c_nan()))
  assert_true(c_alike(c(pos_inf, 0.0).sqrt(), c(pos_inf, 0.0)))
  assert_true(c_alike(c(neg_inf, 0.0).sqrt(), c(0.0, pos_inf)))

  // pow fast paths, non-finite inputs, and rect special values
  let z = c(3.0, 4.0)
  assert_true(c_alike(z.pow(c(0.5, 0.0)), z.sqrt()))
  assert_true(c_alike(z.pow(c(-1.0, 0.0)), c(1.0, 0.0) / z))
  assert_true(c_alike(z.pow(c(2.0, 0.0)), z * z))
  assert_true(c_alike(z.pow(c(0.0, 0.0)), c(1.0, 0.0)))
  assert_true(c_nan().pow(c(0.0, 0.0)).is_nan())
  let p_big = c(max_val, max_val).pow(c(0.75, 0.0))
  assert_true(p_big.is_finite() && p_big.re > 0.0 && p_big.im > 0.0)
  // Unit-circle pow with large real exponent must not lose |z|-1 to hypot rounding
  let p_unit = c(1.0, 1.0e-8).pow(c(1.0e16, 0.0))
  assert_true(
    c_so_close(p_unit, c(-0.5991207262759938, 1.5360130806101786), 1.0e-12),
  )
  let r_inf = @complex.Complex::from_polar(r=pos_inf, theta=0.0)
  assert_true(r_inf.re.is_pos_inf() && r_inf.im.is_nan())
  assert_true(@complex.Complex::from_polar(r=0.0, theta=pos_inf).is_nan())

  // Large-argument tan/tanh signed zero, Eq IEEE edge cases, Show edge cases
  assert_true(c_alike(c(neg_zero, 400.0).tan(), c(neg_zero, 1.0)))
  assert_true(c_alike(c(400.0, neg_zero).tanh(), c(1.0, neg_zero)))
  assert_true(c(nan, 1.0) != c(nan, 1.0))
  assert_true(c(0.0, neg_zero) == c(neg_zero, 0.0))
  inspect(c(neg_zero, neg_zero).to_string(), content="(0+0i)")
  inspect(c(neg_inf, pos_inf).to_string(), content="(-Infinity+Infinityi)")
}

///|
test "Complex::mul scaling (#5130): overflow, spurious NaN, underflow, mixed scales, signed zero, and pow" {
  // #5130: intermediate a*c overflows Double::max_value while result is finite
  let z_5130 = c(1.35e154, 4.0e153)
  let sq_5130 = z_5130 * z_5130
  assert_true(sq_5130.is_finite())
  assert_true(c_so_close(sq_5130, c(1.6625e308, 1.08e308), 1.0e-15))
  let sq_5130_conj = z_5130.conj() * z_5130.conj()
  assert_true(c_so_close(sq_5130_conj, c(1.6625e308, -1.08e308), 1.0e-15))

  // Spurious NaN from Inf - Inf when intermediate products overflow
  let z_nan_ov = c(1.5e154, 1.49e154)
  let sq_nan_ov = z_nan_ov * z_nan_ov
  assert_true(so_close(sq_nan_ov.re, 2.99e306, 1.0e-13))
  assert_true(sq_nan_ov.im.is_pos_inf())
  // Both intermediates exceed Double::max_value but cancel to exact finite power of 2
  assert_true(
    c_alike(
      c(0x1.0p512, 0x1.fffffffffffffp511) * c(0x1.0p512, 0x1.0p512),
      c(0x1.0p971, pos_inf),
    ),
  )
  assert_true(
    c_alike(
      c(0x1.0p600, 0x1.0p600 - 0x1.0p548) * c(0x1.0p425, -0x1.0p425),
      c(pos_inf, -0x1.0p973),
    ),
  )
  assert_true(
    c_alike(c(1.0e308, 1.0e308) * c(1.0e308, 1.0e308), c(0.0, pos_inf)),
  )
  assert_true(
    c_alike(c(-1.0e300, 1.0e300) * c(1.0e300, 1.0e300), c(neg_inf, 0.0)),
  )

  // Spurious underflow & subnormal precision preservation
  assert_true(
    c_alike(
      c(0x1.0p-600, 0x1.0p-600) * c(0x1.0p-475, 0x1.0p-475),
      c(0.0, min_subnormal),
    ),
  )
  assert_true(
    c_alike(
      c(0x1.0p-600, -0x1.0p-600) * c(0x1.0p-475, 0x1.0p-475),
      c(min_subnormal, 0.0),
    ),
  )
  assert_true(
    c_alike(
      c(0x1.8p-600, 0x1.0p-600) * c(0x1.0p-475, 0x1.0p-475),
      c(0.0, min_subnormal),
    ),
  )
  assert_true(
    c_alike(
      c(0x1.0p-100, 0x1.0p-100) * c(0x1.0p-975, 0x1.0p-975),
      c(0.0, min_subnormal),
    ),
  )
  // Ties-to-even subnormal rounding without intermediate subnormal quantization
  assert_true(
    c_alike(
      c(0x1.8p-520, 0x1.0p-520) * c(0x1.0p-554, 0x1.0p-554),
      c(0.0, 0x1.0p-1073),
    ),
  )

  // Mixed extreme scales (huge * tiny, huge + tiny within same operand)
  assert_true(
    c_so_close(c(1.0e200, 0.0) * c(1.0e-250, 0.0), c(1.0e-50, 0.0), 1.0e-15),
  )
  assert_true(
    c_alike(c(1.0e200, 1.0e-200) * c(1.0e200, 1.0e-200), c(pos_inf, 2.0)),
  )
  assert_true(
    c_alike(c(2.0e200, 1.0e-200) * c(1.0e-200, 1.0e200), c(1.0, pos_inf)),
  )
  assert_true(
    c_so_close(
      c(1.0e308, 1.0e-100) * c(1.0e-100, 1.0e-100),
      c(1.0e208, 1.0e208),
      1.0e-15,
    ),
  )
  let mixed_308 = c(1.0e308, 1.0e-300) * c(1.0e-308, 1.0e308)
  assert_true(
    so_close(mixed_308.re, -99999999.0, 1.0e-15) && mixed_308.im.is_pos_inf(),
  )
  assert_true(
    c_alike(c(max_val, min_subnormal) * c(1.0, 1.0), c(max_val, max_val)),
  )
  assert_true(
    c_alike(c(0x1.0p1023, 0.0) * c(0x1.0p-1074, 0.0), c(0x1.0p-51, 0.0)),
  )
  assert_true(
    c_alike(
      c(0x1.0p1023, 0x1.0p1023) * c(0x1.0p-1074, -0x1.0p-1074),
      c(0x1.0p-50, 0.0),
    ),
  )

  // Signed zeros across extreme scales and underflow
  assert_true(c_alike(c(neg_zero, 0.0) * c(1.0e308, 0.0), c(neg_zero, 0.0)))
  assert_true(
    c_alike(c(neg_zero, neg_zero) * c(1.0e308, 1.0e308), c(0.0, neg_zero)),
  )
  assert_true(
    c_alike(c(neg_zero, 1.0e-300) * c(1.0, 1.0e-300), c(neg_zero, 1.0e-300)),
  )
  assert_true(
    c_alike(c(neg_zero, -1.0e-300) * c(1.0, 1.0e-300), c(0.0, -1.0e-300)),
  )
  assert_true(
    c_alike(c(neg_zero, -1.0e-300) * c(1.0e-300, neg_zero), c(neg_zero, 0.0)),
  )
  assert_true(
    c_alike(c(neg_zero, -1.0e-300) * c(1.0e-300, 0.0), c(0.0, neg_zero)),
  )
  assert_true(
    c_alike(
      c(-1.0e-300, 1.0e-300) * c(1.0e-300, 1.1e-300),
      c(neg_zero, neg_zero),
    ),
  )
  assert_true(
    c_alike(c(1.0e-300, neg_zero) * c(1.0e-300, neg_zero), c(0.0, neg_zero)),
  )
  assert_true(
    c_alike(c(-1.0e-300, 1.0e-300) * c(1.0e-300, 1.0e-300), c(neg_zero, 0.0)),
  )
  assert_true(c_alike(c(-1.0, neg_zero) * c(0.0, 0.0), c(0.0, neg_zero)))

  // C99 Annex G.5.1 Inf/NaN interactions with large/tiny finite operands
  assert_true(
    c_alike(c(1.5e154, 1.49e154) * c(1.5e154, nan), c(pos_inf, pos_inf)),
  )
  assert_true(
    c_alike(c(1.5e154, 1.49e154) * c(nan, 1.5e154), c(neg_inf, pos_inf)),
  )
  assert_true(c_alike(c(1.0e308, 0.0) * c(1.0e308, nan), c(pos_inf, nan)))
  assert_true(c_alike(c(1.0e308, 1.0e308) * c(1.0, nan), c_nan()))
  assert_true(c_alike(c(pos_inf, 1.0e308) * c(1.0e-320, nan), c(pos_inf, nan)))
  assert_true(
    c_alike(c(pos_inf, 1.0e308) * c(1.0e-308, -1.0e-308), c(pos_inf, neg_inf)),
  )
  assert_true(c_alike(c(neg_inf, 1.0) * c(1.0, neg_zero), c(neg_inf, nan)))
  assert_true(
    c_alike(c(pos_inf, pos_inf) * c(1.0e-320, 1.0e-320), c(nan, pos_inf)),
  )

  // Complex::pow(2) delegates to self * self and inherits #5130 fix
  let p_5130 = z_5130.pow(c(2.0, 0.0))
  assert_true(p_5130.is_finite())
  assert_true(c_so_close(p_5130, c(1.6625e308, 1.08e308), 1.0e-15))
  let p_nan_ov = z_nan_ov.pow(c(2.0, 0.0))
  assert_true(
    so_close(p_nan_ov.re, 2.99e306, 1.0e-13) && p_nan_ov.im.is_pos_inf(),
  )
  assert_true(
    c_alike(c(0x1.5p-538, 0x1.5p-538).pow(c(2.0, 0.0)), c(0.0, min_subnormal)),
  )
  assert_true(
    c_so_close(
      c(0x1.8p-520, 0x1.0p-520).pow(c(2.0, 0.0)),
      c(1.25 * 0x1.0p-1040, 3.0 * 0x1.0p-1040),
      1.0e-14,
    ),
  )
  assert_true(c_alike(c(1.0e200, 1.0e-200).pow(c(2.0, 0.0)), c(pos_inf, 2.0)))
}
