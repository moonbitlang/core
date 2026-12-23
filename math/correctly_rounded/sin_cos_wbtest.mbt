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

// Tests of the correctly rounded sin and cos. The expected results were
// computed independently, by Python programs in big-integer and exact
// rational arithmetic that agree with Chrome's correctly rounded functions
// (from llvm-libc).

///|
/// The bits of `x` in hexadecimal, for failure reports.
fn hex_bits(x : UInt64) -> String {
  let digits = "0123456789abcdef"
  let buf = StringBuilder()
  buf.write_string("0x")
  for i = 15; i >= 0; i = i - 1 {
    buf.write_char(digits[((x >> (4 * i)) & 15UL).to_int()].unsafe_to_char())
  }
  buf.to_string()
}

///|
/// Checks `f` on each `(argument, result)` pair of bit patterns, and
/// reports the first three failures, if any.
fn check_unary(
  cases : FixedArray[(UInt64, UInt64)],
  f : (Double) -> Double,
) -> String {
  let report = StringBuilder()
  let mut failures = 0
  for case in cases {
    let (x, want) = case
    let got = f(x.reinterpret_as_double()).reinterpret_as_uint64()
    if got != want {
      failures += 1
      if failures <= 3 {
        report.write_string(
          "f(\{hex_bits(x)}) = \{hex_bits(got)}, want \{hex_bits(want)}\n",
        )
      }
    }
  }
  report.to_string()
}

///|
test "sin and cos are correctly rounded on random arguments" {
  inspect(check_unary(sin_random_cases, sin), content="")
  inspect(check_unary(cos_random_cases, cos), content="")
}

///|
test "sin and cos are correctly rounded on hard arguments" {
  inspect(check_unary(sin_hard_cases, sin), content="")
  inspect(check_unary(cos_hard_cases, cos), content="")
}

///|
test "sin and cos are correctly rounded at boundaries" {
  inspect(check_unary(sin_boundary_cases, sin), content="")
  inspect(check_unary(cos_boundary_cases, cos), content="")
}

///|
test "the slow paths correct the fast paths" {
  // Hard arguments whose double-double value lies within its error bound of
  // a midpoint: the rounding test must defer, and the slow path give the
  // right result. On the first three the high part of the fast value (as
  // the fast path stands) is the wrong neighbour; the last follows a
  // Payne-Hanek reduction.
  let cases = [
    (false, 0x3f891f34fa3f21b4UL, 0x3f891f0bb0899fc8UL),
    (true, 0x3f891c367d1fe62cUL, 0x3fefff625f114febUL),
    (true, 0x3f89239c380b58c7UL, 0x3fefff6202244043UL),
    (false, 0x7fe000000031f4f9UL, 0x3fef9bbdde42bed8UL),
  ]
  for case in cases {
    let (cosine, x, want) = case
    let x = x.reinterpret_as_double()
    let { value, err, } = sin_cos_dd(x, cosine)
    assert_true(value.round_within(err).is_nan())
    assert_true(sin_cos_slow(x, cosine).reinterpret_as_uint64() == want)
    let got = if cosine { cos(x) } else { sin(x) }
    assert_true(got.reinterpret_as_uint64() == want)
  }
}

///|
test "round_within accounts for the rounding of its endpoints" {
  // Exactly, hi + lo + err lies just above the midpoint between hi and the
  // next double, but lo + err rounds onto it, and the tie goes to hi.
  let v : DD = { hi: 0x1.0000000000002p-1, lo: 0x1.fffff80000000p-55, }
  assert_true(v.round_within(0x1.0000000000002p-76).is_nan())
  let w : DD = { hi: 0x1.0000000000002p-1, lo: 0x1.0p-60, }
  assert_true(w.round_within(0x1.0p-76) == 0x1.0000000000002p-1)
}

///|
test "round_fixed defers near the midpoint below a power of two" {
  // 2^62 * 2^-272 = 2^-210: the double below is 2^-263, 512 units of
  // 2^-272, away, so its midpoint is 256 units below, and the one above
  // 512 units above.
  let p = big(1) << 62
  assert_true(round_fixed(p, 272, 272).is_nan())
  assert_true(round_fixed(p, 272, 200) == 0x1.0p-210)
  // Rounding up carries into the next binade.
  assert_true(round_fixed(p - big(1), 272, 1) == 0x1.0p-210)
  assert_true(round_fixed(p - big(100), 272, 100) == 0x1.0p-210)
  assert_true(round_fixed(p - big(100), 272, 200).is_nan())
  // An exact midpoint is undecided even without error.
  assert_true(round_fixed(p + big(512), 272, 0).is_nan())
}

///|
test "the slow paths of sin and cos agree on random and hard arguments" {
  let slow_sin = (x : Double) => sin_cos_slow(x, false)
  let slow_cos = (x : Double) => sin_cos_slow(x, true)
  for cases in [sin_random_cases, sin_hard_cases] {
    inspect(check_unary(cases, slow_sin), content="")
  }
  for cases in [cos_random_cases, cos_hard_cases] {
    inspect(check_unary(cases, slow_cos), content="")
  }
}

///|
/// Rounds the fast path's value `v` within `err`, and counts the result in
/// `tally`: `[0]` counts arguments left to the slow path, `[1]` wrong
/// results.
fn tally_fast_path(
  tally : FixedArray[Int32],
  v : DD,
  err : Double,
  want : UInt64,
) -> Unit {
  let r = v.round_within(err)
  if r.is_nan() {
    tally[0] += 1
  } else if r.reinterpret_as_uint64() != want {
    tally[1] += 1
  }
}

///|
test "the fast paths of sin and cos defer on hard arguments" {
  // The fast paths give up, and leave the work to the slow paths, on
  // arguments whose results lie too close to a midpoint. Those of the hard
  // cases that they decide, they decide correctly.
  let tally = FixedArray::make(2, 0)
  for case in sin_hard_cases {
    let (x, want) = case
    let x = x.reinterpret_as_double()
    if x.abs() >= 0x1.0p-27 {
      let { value: v, err, } = sin_cos_dd(x, false)
      tally_fast_path(tally, v, err, want)
    }
  }
  for case in cos_hard_cases {
    let (x, want) = case
    let { value: v, err, } = sin_cos_dd(x.reinterpret_as_double(), true)
    tally_fast_path(tally, v, err, want)
  }
  inspect(tally[1], content="0")
  inspect(tally[0], content="51")
}

///|
/// A random finite double with an exponent in `lo..=hi`.
fn random_double(rand : @random.Rand, lo : Int32, hi : Int32) -> Double {
  let e = (lo + rand.int(limit=hi - lo + 1) + 1023).to_uint64()
  let bits = (rand.uint64() & 0x800FFFFFFFFFFFFFUL) | (e << 52)
  bits.reinterpret_as_double()
}

///|
test "the fast and slow paths of sin and cos agree on random arguments" {
  // A differential test run fresh on every backend: the double-double fast
  // paths against the big-integer slow paths, two independent evaluations.
  let rand = @random.Rand::chacha8(seed=b"correctly rounded trigonometry!!")
  let report = StringBuilder()
  for i in 0..<300 {
    let x = random_double(rand, -27, if i % 3 == 0 { 1023 } else { 8 })
    for cosine in [false, true] {
      let fast = if cosine { cos(x) } else { sin(x) }
      let slow = sin_cos_slow(x, cosine)
      if fast != slow {
        report.write_string(
          "\{if cosine { "cos" } else { "sin" }}(\{hex_bits(x.reinterpret_as_uint64())}): fast \{hex_bits(fast.reinterpret_as_uint64())}, slow \{hex_bits(slow.reinterpret_as_uint64())}\n",
        )
      }
    }
  }
  inspect(report.to_string(), content="")
}

///|
/// Random arguments of sin and the correctly rounded results, as bits.
let sin_random_cases : FixedArray[(UInt64, UInt64)] = [
  (0xbec48dd54ddfcaf0UL, 0xbec48dd54ddfb453UL),
  (0x406a91e9723cab96UL, 0xbfec0c547c73ae5eUL),
  (0xc09b5a0394090bbaUL, 0x3fe30472dd9e2906UL),
  (0x438faf765e4744c1UL, 0x3fefaf82ba480a26UL),
  (0x62412814513acc6dUL, 0x3fe9fc9fa5967388UL),
  (0xbfbf8926836d4a1cUL, 0xbfbf74bf69715f5bUL),
  (0x3f59e0cb45f93e1dUL, 0x3f59e0ca91740e1fUL),
  (0x40908edbe64d2720UL, 0xbfeae48f3a4d025fUL),
  (0x4147766e7cf2708aUL, 0x3fde5758bcff40d2UL),
  (0xc32fdad3fadb1181UL, 0xbfe4b696b2cc33aeUL),
  (0x56c2d2058e754fa0UL, 0x3fe3f3002703af59UL),
  (0xc03fea6a9f0cf512UL, 0xbfdeab7f94780bf2UL),
  (0x3efef214227145d7UL, 0x3efef214225dfac2UL),
  (0x401af4aceb6d765fUL, 0x3fdc2b44b7d030b3UL),
  (0xc0a80de062c44504UL, 0xbfc6984f91d51b6eUL),
  (0xc1c7c2e333453ac8UL, 0xbfee60d1f81c191eUL),
  (0xc85e866177f63cbcUL, 0x3fe073d792747ddcUL),
  (0xbeb0470a932581c8UL, 0xbeb0470a93257ef9UL),
  (0x3f50edc82c7ca3a0UL, 0x3f50edc7f9f32693UL),
  (0x4031ee1c34df953aUL, 0xbfe972c746bff2d6UL),
  (0x413098cb61ba20ccUL, 0x3fcfdc5f3b4e2374UL),
  (0x41e623dec8b9d670UL, 0x3fef6456eb69b061UL),
  (0x4f9406512e2ea6aaUL, 0xbfd2712ca77fc31fUL),
  (0xbede6e848e9894c6UL, 0xbede6e848e976f35UL),
  (0x3e69fb58014387c4UL, 0x3e69fb58014387c1UL),
  (0x407b2ba67fa19db3UL, 0x3fedb03433ae19ddUL),
  (0xc0a825631f5de001UL, 0x3fe2f1e3ed177028UL),
  (0x445fbf31d17611a1UL, 0xbfd450839d9cf992UL),
  (0x67dc041cc633046dUL, 0x3fefd70c2c9ccf23UL),
  (0xbfd6855c86c475d4UL, 0xbfd60f1ca8ec1352UL),
  (0xbf5a4723c8a46210UL, 0xbf5a47230ba01bc9UL),
  (0x407eacb3992866b7UL, 0x3fe4bf257b0b3feaUL),
  (0x41181ba1ca143d98UL, 0xbfefac5ec8d56458UL),
  (0x430e04b731bc0290UL, 0xbfe57a13535f80cdUL),
  (0x692153429620e107UL, 0xbfe5432167c43fe4UL),
  (0x3fed93a874d83054UL, 0x3fe98ab936a59011UL),
  (0x3ed9d5f7d451094aUL, 0x3ed9d5f7d45055a7UL),
  (0x406c0431d71af0b2UL, 0xbfec31488d848f41UL),
  (0xc0b7807c95151ea7UL, 0x3fd52521d1aabc55UL),
  (0xc40e6701401435c6UL, 0x3fe7487ea4b07025UL),
  (0xe2f9e60cd7f1d0dcUL, 0x3feff74ae6f23c40UL),
  (0x3fc164733eefca9aUL, 0x3fc156c313801050UL),
  (0xbe41ae39f0ac0c0dUL, 0xbe41ae39f0ac0c0dUL),
  (0xc067ab4da9853522UL, 0xbfe833c81abb1a0dUL),
  (0x4158232a4255dce5UL, 0x3feb40c8df645a11UL),
  (0xc2dd26368dc960bdUL, 0xbfc02341d196ca0bUL),
  (0xde64c09fd1710036UL, 0x3fc7795597019b4cUL),
  (0x3f8f4e09cba19df2UL, 0x3f8f4db9e786d345UL),
  (0xbf92ce8f21f16580UL, 0xbf92ce49d7ae2832UL),
  (0xc081a91aeeb51dbbUL, 0x3fd5db5c95a62b46UL),
  (0xc1547fe6b81e0b48UL, 0x3fdb1297560e618aUL),
  (0xc316f17aef59a28aUL, 0xbfe9a45a8e9fda0aUL),
  (0x6b6636f1d55185deUL, 0xbfef5573580105bcUL),
  (0xbf735ef555a961f4UL, 0xbf735ef09a3a4967UL),
  (0xbf230ad2da68d719UL, 0xbf230ad2d94922edUL),
  (0x4067cb95ada0e487UL, 0x3fee9c892bc5e083UL),
  (0x410195b1724d71c9UL, 0xbfd96faa666e55b6UL),
  (0xc27423834a5f2990UL, 0x3fe7babb3a3ddfa4UL),
  (0xee89e2168aba6f13UL, 0x3fe50ae187e70e91UL),
  (0x3f28f7cc91a5e1b5UL, 0x3f28f7cc8f1d56eaUL),
  (0xbf9f1352e9c32028UL, 0xbf9f121a550bc1abUL),
  (0xc00aec807bd6562bUL, 0x3fcc6b2fb5e35a65UL),
  (0x414b09fe5a00ea84UL, 0xbfef737273595cd4UL),
  (0xc2d70e82508f00caUL, 0xbfe84e45fee2059bUL),
  (0xd50e32a93018bd4eUL, 0x3fe93c251ad4d348UL),
  (0x402f1e8143ae391dUL, 0x3fc2ec66c74cb847UL),
  (0x3eab0f118e7b66c5UL, 0x3eab0f118e7b638bUL),
  (0xc034ecd9feac2314UL, 0xbfec0206fef4eb1eUL),
  (0xc0e28cc0ae9819ffUL, 0xbfee7420a95b5054UL),
  (0xc2024998bc6b008fUL, 0x3febc45b08a40aa0UL),
  (0xdfe71d151642c217UL, 0x3fefeb0d828b27e2UL),
  (0xc000bf3b3267c960UL, 0xbfebbaa801c0b548UL),
  (0x3ff6da6a613f32a4UL, 0x3fefacffa23d7ec8UL),
  (0xc0078551c83b97d4UL, 0xbfc99e0264e91d03UL),
  (0x40a2b0425fb8e935UL, 0xbfef67a29c9f6ad7UL),
  (0x4240ab3edbab3197UL, 0xbfdee9fee4a61fe4UL),
  (0xd2b9633e0703ff79UL, 0xbfe2fb17c9fea27bUL),
  (0xbf5b8b52dd21f268UL, 0xbf5b8b5203739488UL),
  (0xbec3365f52245623UL, 0xbec3365f522443abUL),
  (0xc02a20e94c2340d3UL, 0xbfde90d487905d1eUL),
  (0xc13b72734061b55cUL, 0xbfeb6c72f8325b13UL),
  (0x438edd0c42147bfcUL, 0xbfc782551df9025eUL),
  (0xc7889d8cd264c9fbUL, 0x3feeed002b6a3d25UL),
  (0xbee9a16e950ec5e9UL, 0xbee9a16e950c085aUL),
  (0xbf41219dff01d515UL, 0xbf41219df1ea028eUL),
  (0x401f1c157d103b81UL, 0x3fefe8017fa8a6c9UL),
  (0xc1546894e53f95bdUL, 0xbfdde26ac1178e26UL),
  (0x421a4a4b1f738312UL, 0x3fda96bcf9ede075UL),
  (0xf12bed32ba1e28b4UL, 0x3fed5ab30331cfabUL),
  (0x3f8d856bdb3b4de8UL, 0x3f8d8528db9baeaaUL),
  (0xbf8ced7993ed99bcUL, 0xbf8ced3a8a2afcdeUL),
  (0x4094f9230c5ef083UL, 0xbfe77cc3dccd564fUL),
  (0xc0e996276a5ae4b1UL, 0x3fe047a869f7b32cUL),
  (0x41eace06a371d981UL, 0xbfefaf6325afa5d2UL),
  (0x4c96067472dc5239UL, 0xbfe2a193b2808365UL),
  (0xbeb4e0ac08223a8aUL, 0xbeb4e0ac0822349dUL),
  (0x3f01f989b541d071UL, 0x3f01f989b532b0c7UL),
  (0xc0823a99b8480e72UL, 0x3feb1e5c827a66bbUL),
  (0x4151298b82ac4c38UL, 0xbf9a2c2ccc2db43eUL),
  (0xc2e53f92f74ee87bUL, 0xbfecf1e7986780c0UL),
  (0x6bcf3e9e7dcc0162UL, 0x3fde0a4239a0c490UL),
  (0x3fef81bd49a5e189UL, 0x3feaa84b9dd91487UL),
  (0x3fb9b81fb8a2eafcUL, 0x3fb9ad0db2427f2dUL),
  (0x4052e419402db9c1UL, 0x3fc520a474d492d3UL),
  (0xc12f73fc9d826612UL, 0x3fefaf91614920f0UL),
  (0x424aab8f06cefdcbUL, 0x3feb99789470f856UL),
  (0x67beed662c01eb66UL, 0xbfeff3e72c2acb01UL),
  (0x3f840cd88dced132UL, 0x3f840cc390418a2bUL),
  (0xbe6cbeb042da0b46UL, 0xbe6cbeb042da0b42UL),
  (0x4052531e78d14d00UL, 0xbfeba18636723087UL),
  (0x40abf82268a0dc30UL, 0xbfef36483b788aa5UL),
  (0xc1b9681ab985aafcUL, 0x3fea4c87bcfe8b21UL),
  (0xf89888f8a9cdc935UL, 0x3fc4d1e87d7e1dcaUL),
  (0xbf570d87c78e67cfUL, 0xbf570d8747f0e304UL),
  (0x3f142ec6d407b087UL, 0x3f142ec6d3b20d21UL),
  (0xc02edd27b793c88eUL, 0xbfd17119bcc7c838UL),
  (0x40c1d5f4c10f30edUL, 0x3fe48f0554a99f04UL),
  (0x422c16d0996a9a66UL, 0x3fefaad0ec77b04aUL),
  (0xddb0791716e51214UL, 0x3fee57c340497f2fUL),
  (0xbef2d82ea71486a2UL, 0xbef2d82ea7102b50UL),
]

///|
/// Arguments of sin whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.
let sin_hard_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3f891f34fa3f21b4UL, 0x3f891f0bb0899fc8UL),
  (0x7fe000000031f4f9UL, 0x3fef9bbdde42bed8UL),
  (0x3e57137449123ef6UL, 0x3e57137449123ef6UL),
  (0x3e64f747439b348bUL, 0x3e64f747439b3489UL),
  (0x3e68db9cb7511e9eUL, 0x3e68db9cb7511e9bUL),
  (0x3e7184a0aa581920UL, 0x3e7184a0aa58191cUL),
  (0x3e730c7efbee12aeUL, 0x3e730c7efbee12a9UL),
  (0x3e84360a7a7d5069UL, 0x3e84360a7a7d5054UL),
  (0x3e84850bcdbf13a1UL, 0x3e84850bcdbf138bUL),
  (0x3e942bfe8584f27bUL, 0x3e942bfe8584f226UL),
  (0x3e94400c7c5c584aUL, 0x3e94400c7c5c57f4UL),
  (0x3ea42979f762da08UL, 0x3ea42979f762d8b2UL),
  (0x3ea42e8272e7f5dbUL, 0x3ea42e8272e7f485UL),
  (0x3eb428d8bab0b52dUL, 0x3eb428d8bab0afd8UL),
  (0x3eb42a1b2a02c761UL, 0x3eb42a1b2a02c20bUL),
  (0x3ec428b069f12578UL, 0x3ec428b069f11022UL),
  (0x3ec429010acf0b65UL, 0x3ec429010acef60eUL),
  (0x3ed428a655a81551UL, 0x3ed428a655a7bffcUL),
  (0x3ed428ba7e302e3bUL, 0x3ed428ba7e2fd8e4UL),
  (0x3ee428a3d094561dUL, 0x3ee428a3d09300c8UL),
  (0x3ee428a8dabb6674UL, 0x3ee428a8daba111eUL),
  (0x3ef428a32f4fad1eUL, 0x3ef428a32f4a57c8UL),
  (0x3ef428a471d9c1d6UL, 0x3ef428a471d46c7fUL),
  (0x3f0428a30700014aUL, 0x3f0428a306eaabf5UL),
  (0x3f0428a357a28b83UL, 0x3f0428a3578d362cUL),
  (0x7506ac5b262ca1ffUL, 0x3ff0000000000000UL),
  (0x4480f0cf064dd592UL, 0xbfeb453ab76bf397UL),
  (0x7fe0000000000000UL, 0x3fe205248cbdb760UL),
  (0x3ff921fb54442d18UL, 0x3ff0000000000000UL),
  (0x400921fb54442d18UL, 0x3ca1a62633145c07UL),
  (0x4076300000000000UL, 0xbeff9bd0307d1de3UL),
]

///|
/// Random arguments of cos and the correctly rounded results, as bits.
let cos_random_cases : FixedArray[(UInt64, UInt64)] = [
  (0xbec48dd54ddfcaf0UL, 0x3fefffffffff9662UL),
  (0x406a91e9723cab96UL, 0x3fdecf229158fe28UL),
  (0xc09b5a0394090bbaUL, 0xbfe9bc6780aa299cUL),
  (0x438faf765e4744c1UL, 0x3fc1e6279ee36121UL),
  (0x62412814513acc6dUL, 0x3fe2ac5204a06ec9UL),
  (0xbfbf8926836d4a1cUL, 0x3fefc1ec0fbf4a4eUL),
  (0x3f59e0cb45f93e1dUL, 0x3feffffd6252f119UL),
  (0x40908edbe64d2720UL, 0xbfe157c95c285224UL),
  (0x4147766e7cf2708aUL, 0x3fec2ce6bd6e6611UL),
  (0xc32fdad3fadb1181UL, 0x3fe8644f90fb816fUL),
  (0x56c2d2058e754fa0UL, 0xbfe905439fc91f13UL),
  (0xc03fea6a9f0cf512UL, 0x3fec1616626519a4UL),
  (0x3efef214227145d7UL, 0x3fefffffffc425e6UL),
  (0x401af4aceb6d765fUL, 0x3fecbbd5049e05c9UL),
  (0xc0a80de062c44504UL, 0x3fef7f5b58d20b66UL),
  (0xc1c7c2e333453ac8UL, 0x3fd41dbb12708febUL),
  (0xc85e866177f63cbcUL, 0xbfeb7253553ef5aaUL),
  (0xbeb0470a932581c8UL, 0x3fefffffffffef71UL),
  (0x3f50edc82c7ca3a0UL, 0x3feffffee16a1fddUL),
  (0x4031ee1c34df953aUL, 0x3fe3668a687b32f2UL),
  (0x413098cb61ba20ccUL, 0xbfeefe2a120a38baUL),
  (0x41e623dec8b9d670UL, 0x3fc8d57f612d6af8UL),
  (0x4f9406512e2ea6aaUL, 0x3feea485163b6542UL),
  (0xbede6e848e9894c6UL, 0x3feffffffffc61e9UL),
  (0x3e69fb58014387c4UL, 0x3feffffffffffff5UL),
  (0x407b2ba67fa19db3UL, 0x3fd7e22b2a8b2b87UL),
  (0xc0a825631f5de001UL, 0x3fe9ca13d910c96fUL),
  (0x445fbf31d17611a1UL, 0xbfee585df978d028UL),
  (0x67dc041cc633046dUL, 0x3fb990ccf7cb2af1UL),
  (0xbfd6855c86c475d4UL, 0x3fee0a04ebcb0c10UL),
  (0xbf5a4723c8a46210UL, 0x3feffffd4d790014UL),
  (0x407eacb3992866b7UL, 0x3fe85d08986b4dc9UL),
  (0x41181ba1ca143d98UL, 0xbfc23e3d38dfea92UL),
  (0x430e04b731bc0290UL, 0xbfe7b8e49e61c48fUL),
  (0x692153429620e107UL, 0xbfe7ea304e9d774aUL),
  (0x3fed93a874d83054UL, 0x3fe346f91a93019aUL),
  (0x3ed9d5f7d451094aUL, 0x3feffffffffd6483UL),
  (0x406c0431d71af0b2UL, 0xbfde470c2673de70UL),
  (0xc0b7807c95151ea7UL, 0xbfee33f86362acb7UL),
  (0xc40e6701401435c6UL, 0xbfe5f3baeaeafe72UL),
  (0xe2f9e60cd7f1d0dcUL, 0xbfa799b301b47e06UL),
  (0x3fc164733eefca9aUL, 0x3fefb47e166dab64UL),
  (0xbe41ae39f0ac0c0dUL, 0x3ff0000000000000UL),
  (0xc067ab4da9853522UL, 0x3fe4ef3647ff6f4eUL),
  (0x4158232a4255dce5UL, 0xbfe0c56813d5730dUL),
  (0xc2dd26368dc960bdUL, 0xbfefbea1f7231009UL),
  (0xde64c09fd1710036UL, 0xbfef7510ab9b289cUL),
  (0x3f8f4e09cba19df2UL, 0x3fefff0b01ae4d23UL),
  (0xbf92ce8f21f16580UL, 0x3feffe9e4fc020f3UL),
  (0xc081a91aeeb51dbbUL, 0x3fee137872ad454eUL),
  (0xc1547fe6b81e0b48UL, 0x3fecfefa29f75f30UL),
  (0xc316f17aef59a28aUL, 0xbfe324d4335c1446UL),
  (0x6b6636f1d55185deUL, 0xbfc9fb8cd0c5d21cUL),
  (0xbf735ef555a961f4UL, 0x3fefffe88c48a082UL),
  (0xbf230ad2da68d719UL, 0x3feffffffa5590faUL),
  (0x4067cb95ada0e487UL, 0xbfd2a5eaafebebc6UL),
  (0x410195b1724d71c9UL, 0x3fed5d3542046f51UL),
  (0xc27423834a5f2990UL, 0xbfe5780b572b40aaUL),
  (0xee89e2168aba6f13UL, 0x3fe81bbd7edeb470UL),
  (0x3f28f7cc91a5e1b5UL, 0x3feffffff6426722UL),
  (0xbf9f1352e9c32028UL, 0x3feffc3a636ed984UL),
  (0xc00aec807bd6562bUL, 0xbfef338b01243c24UL),
  (0x414b09fe5a00ea84UL, 0x3fc79becb2bb0c3dUL),
  (0xc2d70e82508f00caUL, 0xbfe4d06e5974ae3bUL),
  (0xd50e32a93018bd4eUL, 0x3fe3ad66362b7acdUL),
  (0x402f1e8143ae391dUL, 0xbfefa5fb32109192UL),
  (0x3eab0f118e7b66c5UL, 0x3feffffffffff48fUL),
  (0xc034ecd9feac2314UL, 0xbfdef489804f296bUL),
  (0xc0e28cc0ae9819ffUL, 0xbfd3a79a8561cbadUL),
  (0xc2024998bc6b008fUL, 0xbfdfcfbea8365183UL),
  (0xdfe71d151642c217UL, 0x3fb24ba91f9ec74bUL),
  (0xc000bf3b3267c960UL, 0xbfdff18429eb703eUL),
  (0x3ff6da6a613f32a4UL, 0x3fc22cc0757321f9UL),
  (0xc0078551c83b97d4UL, 0xbfef5a434d2f1706UL),
  (0x40a2b0425fb8e935UL, 0xbfc89279a042a553UL),
  (0x4240ab3edbab3197UL, 0x3fec04effec3b752UL),
  (0xd2b9633e0703ff79UL, 0x3fe9c34eb2f1100dUL),
  (0xbf5b8b52dd21f268UL, 0x3feffffd0950bdfaUL),
  (0xbec3365f52245623UL, 0x3fefffffffffa3b9UL),
  (0xc02a20e94c2340d3UL, 0x3fec1d5a0bd21185UL),
  (0xc13b72734061b55cUL, 0xbfe07da13cac361eUL),
  (0x438edd0c42147bfcUL, 0xbfef74a52765cf1dUL),
  (0xc7889d8cd264c9fbUL, 0xbfd0717f054955f2UL),
  (0xbee9a16e950ec5e9UL, 0x3feffffffff5bc4aUL),
  (0xbf41219dff01d515UL, 0x3fefffffb6a1269dUL),
  (0x401f1c157d103b81UL, 0x3fb39444d6136ff9UL),
  (0xc1546894e53f95bdUL, 0xbfec4c1393834c8dUL),
  (0x421a4a4b1f738312UL, 0x3fed1b92bbb58448UL),
  (0xf12bed32ba1e28b4UL, 0x3fd97b3cf5f73d9fUL),
  (0x3f8d856bdb3b4de8UL, 0x3fefff2620f90191UL),
  (0xbf8ced7993ed99bcUL, 0x3fefff2ecd2b4533UL),
  (0x4094f9230c5ef083UL, 0xbfe5bbc4bcdce19dUL),
  (0xc0e996276a5ae4b1UL, 0x3feb8c9f804ac062UL),
  (0x41eace06a371d981UL, 0xbfc1e9a5c09ba063UL),
  (0x4c96067472dc5239UL, 0xbfea04548ef5256fUL),
  (0xbeb4e0ac08223a8aUL, 0x3fefffffffffe4c2UL),
  (0x3f01f989b541d071UL, 0x3fefffffffaf3a1eUL),
  (0xc0823a99b8480e72UL, 0x3fe0fcd932b0c4e5UL),
  (0x4151298b82ac4c38UL, 0xbfeffd52e2a0ffeaUL),
  (0xc2e53f92f74ee87bUL, 0x3fdb4a52a743415fUL),
  (0x6bcf3e9e7dcc0162UL, 0xbfec4185b2f46f45UL),
  (0x3fef81bd49a5e189UL, 0x3fe1b3df072d9508UL),
  (0x3fb9b81fb8a2eafcUL, 0x3fefd6b13c2ee208UL),
  (0x4052e419402db9c1UL, 0x3fef8fa2f0964e7cUL),
  (0xc12f73fc9d826612UL, 0xbfc1e48888e8565cUL),
  (0x424aab8f06cefdcbUL, 0xbfe031d6db0e15ceUL),
  (0x67beed662c01eb66UL, 0x3fabd075e9527c8cUL),
  (0x3f840cd88dced132UL, 0x3fefff9b7f95d068UL),
  (0xbe6cbeb042da0b46UL, 0x3feffffffffffff3UL),
  (0x4052531e78d14d00UL, 0xbfe0241582f36f0aUL),
  (0x40abf82268a0dc30UL, 0x3fcc3ae6593e80deUL),
  (0xc1b9681ab985aafcUL, 0xbfe23b1bbf85d5e7UL),
  (0xf89888f8a9cdc935UL, 0xbfef92e7edb5b522UL),
  (0xbf570d87c78e67cfUL, 0x3feffffdec90e8d1UL),
  (0x3f142ec6d407b087UL, 0x3feffffffe68a863UL),
  (0xc02edd27b793c88eUL, 0xbfeec9ea3a3f1383UL),
  (0x40c1d5f4c10f30edUL, 0xbfe885b25ab6da7fUL),
  (0x422c16d0996a9a66UL, 0x3fc26935ad003bc9UL),
  (0xddb0791716e51214UL, 0xbfd4541fbe32812eUL),
  (0xbef2d82ea71486a2UL, 0x3fefffffffe9ce2eUL),
]

///|
/// Arguments of cos whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.
let cos_hard_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3f891c367d1fe62cUL, 0x3fefff625f114febUL),
  (0x3f89239c380b58c7UL, 0x3fefff6202244043UL),
  (0x3e53988e1409212fUL, 0x3feffffffffffffeUL),
  (0x3e594c583ada5b53UL, 0x3feffffffffffffdUL),
  (0x3e60f876ccdf6cdaUL, 0x3feffffffffffffbUL),
  (0x3e62c2fc595456a7UL, 0x3feffffffffffffbUL),
  (0x3e703f81f636b80cUL, 0x3feffffffffffff0UL),
  (0x3e70bbb307acafdcUL, 0x3fefffffffffffeeUL),
  (0x3e800ff807f60deeUL, 0x3fefffffffffffbfUL),
  (0x3e802fb8d4e30f4aUL, 0x3fefffffffffffbfUL),
  (0x3e9003ff801ff60eUL, 0x3fefffffffffff00UL),
  (0x3e900bfb835cd95aUL, 0x3feffffffffffefeUL),
  (0x3ea000fff8008021UL, 0x3feffffffffffbffUL),
  (0x3ea002ffb80d7d02UL, 0x3feffffffffffbfeUL),
  (0x3eb0003fff8002abUL, 0x3fefffffffffefffUL),
  (0x3eb000bffb8036a8UL, 0x3fefffffffffeffeUL),
  (0x3ec0000ffff802b3UL, 0x3fefffffffffbfffUL),
  (0x3ec0002fffb80383UL, 0x3fefffffffffbffeUL),
  (0x3ed00003ffff8aabUL, 0x3feffffffffeffffUL),
  (0x3ed0000bfffb8aaeUL, 0x3feffffffffeffffUL),
  (0x3ee00001000022abUL, 0x3feffffffffbffffUL),
  (0x3ee00002ffffe2abUL, 0x3feffffffffbfffeUL),
  (0x3ef000004000aa2bUL, 0x3fefffffffefffffUL),
  (0x3ef00000c000a62bUL, 0x3fefffffffeffffeUL),
  (0x3f0000001002aaa3UL, 0x3fefffffffbfffffUL),
  (0x3f0000003002aa63UL, 0x3fefffffffbffffeUL),
  (0x7506ac5b262ca1ffUL, 0xbc214ae72e6ba22fUL),
  (0x4480f0cf064dd592UL, 0x3fe0be2cef01c8f4UL),
  (0x7fe0000000000000UL, 0xbfea719f26c232bfUL),
  (0x3ff921fb54442d18UL, 0x3c91a62633145c07UL),
  (0x400921fb54442d18UL, 0xbff0000000000000UL),
  (0x4076300000000000UL, 0xbfefffffffc18e4cUL),
]

///|
/// Arguments of sin at the boundaries of its code paths (shortcuts for tiny
/// arguments, the switch between the two argument reductions, subnormals,
/// the largest double) and next to (k + 1/2) pi/128 and to multiples of
/// pi/2, with the correctly rounded results.
let sin_boundary_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3e4fffffffffffffUL, 0x3e4fffffffffffffUL),
  (0x3e50000000000000UL, 0x3e50000000000000UL),
  (0x3e50000000000001UL, 0x3e50000000000001UL),
  (0x3e3fffffffffffffUL, 0x3e3fffffffffffffUL),
  (0x3e40000000000000UL, 0x3e40000000000000UL),
  (0x3e40000000000001UL, 0x3e40000000000001UL),
  (0x416fffffffffffffUL, 0xbfe8f22f84d42da2UL),
  (0x4170000000000000UL, 0xbfe8f22f8433d6eeUL),
  (0x4170000000000001UL, 0xbfe8f22f82f32986UL),
  (0x7fefffffffffffffUL, 0x3f7452fc98b34e97UL),
  (0x0000000000000001UL, 0x0000000000000001UL),
  (0x000fffffffffffffUL, 0x000fffffffffffffUL),
  (0x0010000000000000UL, 0x0010000000000000UL),
  (0x3f8921fb54442d17UL, 0x3f8921d1fcdec783UL),
  (0x3f8921fb54442d18UL, 0x3f8921d1fcdec784UL),
  (0x3f8921fb54442d19UL, 0x3f8921d1fcdec785UL),
  (0x3fa2d97c7f3321d1UL, 0x3fa2d865759455ccUL),
  (0x3fa2d97c7f3321d2UL, 0x3fa2d865759455cdUL),
  (0x3fa2d97c7f3321d3UL, 0x3fa2d865759455ceUL),
  (0x3ff8efb75d9ba4bdUL, 0x3fefff62169b92dbUL),
  (0x3ff8efb75d9ba4beUL, 0x3fefff62169b92dbUL),
  (0x3ff8efb75d9ba4bfUL, 0x3fefff62169b92dbUL),
  (0x3ff9543f4aecb571UL, 0x3fefff62169b92dbUL),
  (0x3ff9543f4aecb572UL, 0x3fefff62169b92dbUL),
  (0x3ff9543f4aecb573UL, 0x3fefff62169b92dbUL),
  (0x400908d958efe8eaUL, 0x3f8921d1fcdec8b3UL),
  (0x400908d958efe8ebUL, 0x3f8921d1fcdec7b3UL),
  (0x400908d958efe8ecUL, 0x3f8921d1fcdec6b3UL),
  (0x4019156a569a0b01UL, 0xbf8921d1fcdec8f9UL),
  (0x4019156a569a0b02UL, 0xbf8921d1fcdec6f9UL),
  (0x4019156a569a0b03UL, 0xbf8921d1fcdec4f9UL),
  (0x40388e53afb51c8eUL, 0xbfe1734d63dedb6dUL),
  (0x40388e53afb51c8fUL, 0xbfe1734d63dedb52UL),
  (0x40388e53afb51c90UL, 0xbfe1734d63dedb37UL),
  (0x416ffffffff0a1ecUL, 0xbfe8fbcca455a037UL),
  (0x416ffffffff0a1edUL, 0xbfe8fbcca3b5a96cUL),
  (0x416ffffffff0a1eeUL, 0xbfe8fbcca315b2a1UL),
  (0x3ff921fb54442d17UL, 0x3ff0000000000000UL),
  (0x3ff921fb54442d18UL, 0x3ff0000000000000UL),
  (0x3ff921fb54442d19UL, 0x3ff0000000000000UL),
  (0x400921fb54442d17UL, 0x3cc469898cc51702UL),
  (0x400921fb54442d18UL, 0x3ca1a62633145c07UL),
  (0x400921fb54442d19UL, 0xbcb72cece675d1fdUL),
  (0x4012d97c7f3321d1UL, 0xbff0000000000000UL),
  (0x4012d97c7f3321d2UL, 0xbff0000000000000UL),
  (0x4012d97c7f3321d3UL, 0xbff0000000000000UL),
  (0x401921fb54442d17UL, 0xbcd469898cc51702UL),
  (0x401921fb54442d18UL, 0xbcb1a62633145c07UL),
  (0x401921fb54442d19UL, 0x3cc72cece675d1fdUL),
  (0x4137f7ec53a8d490UL, 0xbdf7ab35f183a5a5UL),
  (0x4137f7ec53a8d491UL, 0xbddeacd7c60e9693UL),
  (0x4137f7ec53a8d492UL, 0x3de0a9941cf8b4b6UL),
  (0xbe4fffffffffffffUL, 0xbe4fffffffffffffUL),
  (0xbe50000000000000UL, 0xbe50000000000000UL),
  (0xbe50000000000001UL, 0xbe50000000000001UL),
  (0xbe3fffffffffffffUL, 0xbe3fffffffffffffUL),
  (0xbe40000000000000UL, 0xbe40000000000000UL),
  (0xbe40000000000001UL, 0xbe40000000000001UL),
  (0xc16fffffffffffffUL, 0x3fe8f22f84d42da2UL),
  (0xc170000000000000UL, 0x3fe8f22f8433d6eeUL),
  (0xc170000000000001UL, 0x3fe8f22f82f32986UL),
  (0xffefffffffffffffUL, 0xbf7452fc98b34e97UL),
  (0x8000000000000001UL, 0x8000000000000001UL),
  (0x800fffffffffffffUL, 0x800fffffffffffffUL),
  (0x8010000000000000UL, 0x8010000000000000UL),
  (0xbf8921fb54442d17UL, 0xbf8921d1fcdec783UL),
  (0xbf8921fb54442d18UL, 0xbf8921d1fcdec784UL),
  (0xbf8921fb54442d19UL, 0xbf8921d1fcdec785UL),
  (0xbfa2d97c7f3321d1UL, 0xbfa2d865759455ccUL),
  (0xbfa2d97c7f3321d2UL, 0xbfa2d865759455cdUL),
  (0xbfa2d97c7f3321d3UL, 0xbfa2d865759455ceUL),
  (0xbff8efb75d9ba4bdUL, 0xbfefff62169b92dbUL),
  (0xbff8efb75d9ba4beUL, 0xbfefff62169b92dbUL),
  (0xbff8efb75d9ba4bfUL, 0xbfefff62169b92dbUL),
  (0xbff9543f4aecb571UL, 0xbfefff62169b92dbUL),
  (0xbff9543f4aecb572UL, 0xbfefff62169b92dbUL),
  (0xbff9543f4aecb573UL, 0xbfefff62169b92dbUL),
  (0xc00908d958efe8eaUL, 0xbf8921d1fcdec8b3UL),
  (0xc00908d958efe8ebUL, 0xbf8921d1fcdec7b3UL),
  (0xc00908d958efe8ecUL, 0xbf8921d1fcdec6b3UL),
  (0xc019156a569a0b01UL, 0x3f8921d1fcdec8f9UL),
  (0xc019156a569a0b02UL, 0x3f8921d1fcdec6f9UL),
  (0xc019156a569a0b03UL, 0x3f8921d1fcdec4f9UL),
  (0xc0388e53afb51c8eUL, 0x3fe1734d63dedb6dUL),
  (0xc0388e53afb51c8fUL, 0x3fe1734d63dedb52UL),
  (0xc0388e53afb51c90UL, 0x3fe1734d63dedb37UL),
  (0xc16ffffffff0a1ecUL, 0x3fe8fbcca455a037UL),
  (0xc16ffffffff0a1edUL, 0x3fe8fbcca3b5a96cUL),
  (0xc16ffffffff0a1eeUL, 0x3fe8fbcca315b2a1UL),
  (0xbff921fb54442d17UL, 0xbff0000000000000UL),
  (0xbff921fb54442d18UL, 0xbff0000000000000UL),
  (0xbff921fb54442d19UL, 0xbff0000000000000UL),
  (0xc00921fb54442d17UL, 0xbcc469898cc51702UL),
  (0xc00921fb54442d18UL, 0xbca1a62633145c07UL),
  (0xc00921fb54442d19UL, 0x3cb72cece675d1fdUL),
  (0xc012d97c7f3321d1UL, 0x3ff0000000000000UL),
  (0xc012d97c7f3321d2UL, 0x3ff0000000000000UL),
  (0xc012d97c7f3321d3UL, 0x3ff0000000000000UL),
  (0xc01921fb54442d17UL, 0x3cd469898cc51702UL),
  (0xc01921fb54442d18UL, 0x3cb1a62633145c07UL),
  (0xc01921fb54442d19UL, 0xbcc72cece675d1fdUL),
  (0xc137f7ec53a8d490UL, 0x3df7ab35f183a5a5UL),
  (0xc137f7ec53a8d491UL, 0x3ddeacd7c60e9693UL),
  (0xc137f7ec53a8d492UL, 0xbde0a9941cf8b4b6UL),
]

///|
/// Arguments of cos at the boundaries of its code paths (shortcuts for tiny
/// arguments, the switch between the two argument reductions, subnormals,
/// the largest double) and next to (k + 1/2) pi/128 and to multiples of
/// pi/2, with the correctly rounded results.
let cos_boundary_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3e4fffffffffffffUL, 0x3fefffffffffffffUL),
  (0x3e50000000000000UL, 0x3fefffffffffffffUL),
  (0x3e50000000000001UL, 0x3fefffffffffffffUL),
  (0x3e3fffffffffffffUL, 0x3ff0000000000000UL),
  (0x3e40000000000000UL, 0x3ff0000000000000UL),
  (0x3e40000000000001UL, 0x3ff0000000000000UL),
  (0x416fffffffffffffUL, 0x3fe40ad67e777b1eUL),
  (0x4170000000000000UL, 0x3fe40ad67f3f0c9aUL),
  (0x4170000000000001UL, 0x3fe40ad680ce2f92UL),
  (0x7fefffffffffffffUL, 0xbfefffe62ecfab75UL),
  (0x0000000000000001UL, 0x3ff0000000000000UL),
  (0x000fffffffffffffUL, 0x3ff0000000000000UL),
  (0x0010000000000000UL, 0x3ff0000000000000UL),
  (0x3f8921fb54442d17UL, 0x3fefff62169b92dbUL),
  (0x3f8921fb54442d18UL, 0x3fefff62169b92dbUL),
  (0x3f8921fb54442d19UL, 0x3fefff62169b92dbUL),
  (0x3fa2d97c7f3321d1UL, 0x3feffa72effef75dUL),
  (0x3fa2d97c7f3321d2UL, 0x3feffa72effef75dUL),
  (0x3fa2d97c7f3321d3UL, 0x3feffa72effef75dUL),
  (0x3ff8efb75d9ba4bdUL, 0x3f8921d1fcdec80fUL),
  (0x3ff8efb75d9ba4beUL, 0x3f8921d1fcdec78fUL),
  (0x3ff8efb75d9ba4bfUL, 0x3f8921d1fcdec70fUL),
  (0x3ff9543f4aecb571UL, 0xbf8921d1fcdec6c9UL),
  (0x3ff9543f4aecb572UL, 0xbf8921d1fcdec749UL),
  (0x3ff9543f4aecb573UL, 0xbf8921d1fcdec7c9UL),
  (0x400908d958efe8eaUL, 0xbfefff62169b92dbUL),
  (0x400908d958efe8ebUL, 0xbfefff62169b92dbUL),
  (0x400908d958efe8ecUL, 0xbfefff62169b92dbUL),
  (0x4019156a569a0b01UL, 0x3fefff62169b92dbUL),
  (0x4019156a569a0b02UL, 0x3fefff62169b92dbUL),
  (0x4019156a569a0b03UL, 0x3fefff62169b92dbUL),
  (0x40388e53afb51c8eUL, 0x3fead2bc9e21d4f9UL),
  (0x40388e53afb51c8fUL, 0x3fead2bc9e21d50bUL),
  (0x40388e53afb51c90UL, 0x3fead2bc9e21d51cUL),
  (0x416ffffffff0a1ecUL, 0x3fe3fed952c5d5b8UL),
  (0x416ffffffff0a1edUL, 0x3fe3fed9538db41eUL),
  (0x416ffffffff0a1eeUL, 0x3fe3fed954559283UL),
  (0x3ff921fb54442d17UL, 0x3cb469898cc51702UL),
  (0x3ff921fb54442d18UL, 0x3c91a62633145c07UL),
  (0x3ff921fb54442d19UL, 0xbca72cece675d1fdUL),
  (0x400921fb54442d17UL, 0xbff0000000000000UL),
  (0x400921fb54442d18UL, 0xbff0000000000000UL),
  (0x400921fb54442d19UL, 0xbff0000000000000UL),
  (0x4012d97c7f3321d1UL, 0xbcd34f272993d141UL),
  (0x4012d97c7f3321d2UL, 0xbcaa79394c9e8a0aUL),
  (0x4012d97c7f3321d3UL, 0x3cc961b1acd85d7dUL),
  (0x401921fb54442d17UL, 0x3ff0000000000000UL),
  (0x401921fb54442d18UL, 0x3ff0000000000000UL),
  (0x401921fb54442d19UL, 0x3ff0000000000000UL),
  (0x4137f7ec53a8d490UL, 0x3ff0000000000000UL),
  (0x4137f7ec53a8d491UL, 0x3ff0000000000000UL),
  (0x4137f7ec53a8d492UL, 0x3ff0000000000000UL),
  (0xbe4fffffffffffffUL, 0x3fefffffffffffffUL),
  (0xbe50000000000000UL, 0x3fefffffffffffffUL),
  (0xbe50000000000001UL, 0x3fefffffffffffffUL),
  (0xbe3fffffffffffffUL, 0x3ff0000000000000UL),
  (0xbe40000000000000UL, 0x3ff0000000000000UL),
  (0xbe40000000000001UL, 0x3ff0000000000000UL),
  (0xc16fffffffffffffUL, 0x3fe40ad67e777b1eUL),
  (0xc170000000000000UL, 0x3fe40ad67f3f0c9aUL),
  (0xc170000000000001UL, 0x3fe40ad680ce2f92UL),
  (0xffefffffffffffffUL, 0xbfefffe62ecfab75UL),
  (0x8000000000000001UL, 0x3ff0000000000000UL),
  (0x800fffffffffffffUL, 0x3ff0000000000000UL),
  (0x8010000000000000UL, 0x3ff0000000000000UL),
  (0xbf8921fb54442d17UL, 0x3fefff62169b92dbUL),
  (0xbf8921fb54442d18UL, 0x3fefff62169b92dbUL),
  (0xbf8921fb54442d19UL, 0x3fefff62169b92dbUL),
  (0xbfa2d97c7f3321d1UL, 0x3feffa72effef75dUL),
  (0xbfa2d97c7f3321d2UL, 0x3feffa72effef75dUL),
  (0xbfa2d97c7f3321d3UL, 0x3feffa72effef75dUL),
  (0xbff8efb75d9ba4bdUL, 0x3f8921d1fcdec80fUL),
  (0xbff8efb75d9ba4beUL, 0x3f8921d1fcdec78fUL),
  (0xbff8efb75d9ba4bfUL, 0x3f8921d1fcdec70fUL),
  (0xbff9543f4aecb571UL, 0xbf8921d1fcdec6c9UL),
  (0xbff9543f4aecb572UL, 0xbf8921d1fcdec749UL),
  (0xbff9543f4aecb573UL, 0xbf8921d1fcdec7c9UL),
  (0xc00908d958efe8eaUL, 0xbfefff62169b92dbUL),
  (0xc00908d958efe8ebUL, 0xbfefff62169b92dbUL),
  (0xc00908d958efe8ecUL, 0xbfefff62169b92dbUL),
  (0xc019156a569a0b01UL, 0x3fefff62169b92dbUL),
  (0xc019156a569a0b02UL, 0x3fefff62169b92dbUL),
  (0xc019156a569a0b03UL, 0x3fefff62169b92dbUL),
  (0xc0388e53afb51c8eUL, 0x3fead2bc9e21d4f9UL),
  (0xc0388e53afb51c8fUL, 0x3fead2bc9e21d50bUL),
  (0xc0388e53afb51c90UL, 0x3fead2bc9e21d51cUL),
  (0xc16ffffffff0a1ecUL, 0x3fe3fed952c5d5b8UL),
  (0xc16ffffffff0a1edUL, 0x3fe3fed9538db41eUL),
  (0xc16ffffffff0a1eeUL, 0x3fe3fed954559283UL),
  (0xbff921fb54442d17UL, 0x3cb469898cc51702UL),
  (0xbff921fb54442d18UL, 0x3c91a62633145c07UL),
  (0xbff921fb54442d19UL, 0xbca72cece675d1fdUL),
  (0xc00921fb54442d17UL, 0xbff0000000000000UL),
  (0xc00921fb54442d18UL, 0xbff0000000000000UL),
  (0xc00921fb54442d19UL, 0xbff0000000000000UL),
  (0xc012d97c7f3321d1UL, 0xbcd34f272993d141UL),
  (0xc012d97c7f3321d2UL, 0xbcaa79394c9e8a0aUL),
  (0xc012d97c7f3321d3UL, 0x3cc961b1acd85d7dUL),
  (0xc01921fb54442d17UL, 0x3ff0000000000000UL),
  (0xc01921fb54442d18UL, 0x3ff0000000000000UL),
  (0xc01921fb54442d19UL, 0x3ff0000000000000UL),
  (0xc137f7ec53a8d490UL, 0x3ff0000000000000UL),
  (0xc137f7ec53a8d491UL, 0x3ff0000000000000UL),
  (0xc137f7ec53a8d492UL, 0x3ff0000000000000UL),
]
