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

// Tests of the correctly rounded sin, cos, asin, acos and atan2. The
// expected results were computed independently, by a Python program in
// 420-bit integer arithmetic that agrees with Chrome's correctly rounded
// functions (from llvm-libc).

///|
/// Checks `f` on each `(argument, result)` pair of bit patterns, and
/// returns the number of failures.
fn check_unary(
  cases : FixedArray[(UInt64, UInt64)],
  f : (Double) -> Double,
) -> Int32 {
  let mut failures = 0
  for case in cases {
    let (x, want) = case
    if f(x.reinterpret_as_double()).reinterpret_as_uint64() != want {
      failures += 1
    }
  }
  failures
}

///|
fn check_binary(
  cases : FixedArray[(UInt64, UInt64, UInt64)],
  f : (Double, Double) -> Double,
) -> Int32 {
  let mut failures = 0
  for case in cases {
    let (y, x, want) = case
    let got = f(y.reinterpret_as_double(), x.reinterpret_as_double())
    if got.reinterpret_as_uint64() != want {
      failures += 1
    }
  }
  failures
}

///|
test "correctly rounded on random arguments" {
  inspect(check_unary(sin_random_cases, sin), content="0")
  inspect(check_unary(cos_random_cases, cos), content="0")
  inspect(check_unary(asin_random_cases, asin), content="0")
  inspect(check_unary(acos_random_cases, acos), content="0")
  inspect(check_binary(atan2_random_cases, atan2), content="0")
}

///|
test "correctly rounded on hard arguments" {
  inspect(check_unary(sin_hard_cases, sin), content="0")
  inspect(check_unary(cos_hard_cases, cos), content="0")
  inspect(check_unary(asin_hard_cases, asin), content="0")
  inspect(check_unary(acos_hard_cases, acos), content="0")
  inspect(check_binary(atan2_hard_cases, atan2), content="0")
}

///|
test "the slow paths agree on random and hard arguments" {
  let slow_sin = (x : Double) => sin_cos_slow(x, false)
  let slow_cos = (x : Double) => sin_cos_slow(x, true)
  // The slow paths of asin and acos take |x| < 1; the public functions
  // answer +-1 directly.
  let slow_asin = (x : Double) => {
    if x.abs() == 1.0 {
      asin(x)
    } else {
      asin_acos_slow(x, false)
    }
  }
  let slow_acos = (x : Double) => {
    if x.abs() == 1.0 {
      acos(x)
    } else {
      asin_acos_slow(x, true)
    }
  }
  for cases in [sin_random_cases, sin_hard_cases] {
    inspect(check_unary(cases, slow_sin), content="0")
  }
  for cases in [cos_random_cases, cos_hard_cases] {
    inspect(check_unary(cases, slow_cos), content="0")
  }
  for cases in [asin_random_cases, asin_hard_cases] {
    inspect(check_unary(cases, slow_asin), content="0")
  }
  for cases in [acos_random_cases, acos_hard_cases] {
    inspect(check_unary(cases, slow_acos), content="0")
  }
  // atan2_slow covers all but tiny angles with x > 0, which atan2_tiny
  // computes exactly.
  let atan2_any = (y : Double, x : Double) => {
    if x > 0.0 && y.abs() < x * 0x1.0p-61 {
      atan2_tiny(y, x)
    } else {
      atan2_slow(y, x)
    }
  }
  for cases in [atan2_random_cases, atan2_hard_cases] {
    inspect(check_binary(cases, atan2_any), content="0")
  }
}

///|
test "the fast paths defer on hard arguments" {
  // The fast paths give up, and leave the work to the slow paths, on
  // arguments whose results lie too close to a midpoint. Those of the hard
  // cases that they decide, they decide correctly.
  let mut deferred = 0
  let mut wrong = 0
  let count = (v : DD, err : Double, want : UInt64) => {
    let r = v.round_within(err)
    if r.is_nan() {
      deferred += 1
    } else if r.reinterpret_as_uint64() != want {
      wrong += 1
    }
  }
  for case in sin_hard_cases {
    let (x, want) = case
    let x = x.reinterpret_as_double()
    if x.abs() >= 0x1.0p-27 {
      let { value: v, err, } = sin_cos_dd(x, false)
      count(v, err, want)
    }
  }
  for case in cos_hard_cases {
    let (x, want) = case
    let { value: v, err, } = sin_cos_dd(x.reinterpret_as_double(), true)
    count(v, err, want)
  }
  for case in asin_hard_cases {
    let (x, want) = case
    let x = x.reinterpret_as_double()
    let v = asin_acos_dd(x, false)
    count(if x < 0.0 { v.neg() } else { v }, v.hi * FAST_PATH_ERROR, want)
  }
  for case in acos_hard_cases {
    let (x, want) = case
    let v = asin_acos_dd(x.reinterpret_as_double(), true)
    count(v, v.hi * FAST_PATH_ERROR, want)
  }
  for case in atan2_hard_cases {
    let (y, x, want) = case
    let y = y.reinterpret_as_double()
    let x = x.reinterpret_as_double()
    if !(x > 0.0 && y.abs() < x * 0x1.0p-61) {
      let v = atan2_dd(y.abs(), x.abs(), x < 0.0)
      count(if y < 0.0 { v.neg() } else { v }, v.hi * FAST_PATH_ERROR, want)
    }
  }
  inspect(wrong, content="0")
  inspect(deferred, content="151")
}

///|
/// A random finite double with an exponent in `lo..=hi`.
fn random_double(rand : @random.Rand, lo : Int32, hi : Int32) -> Double {
  let e = (lo + rand.int(limit=hi - lo + 1) + 1023).to_uint64()
  let bits = (rand.uint64() & 0x800FFFFFFFFFFFFFUL) | (e << 52)
  bits.reinterpret_as_double()
}

///|
test "fast and slow paths agree on random arguments" {
  // A differential test run fresh on every backend: the double-double fast
  // paths against the big-integer slow paths, two independent evaluations.
  let rand = @random.Rand::chacha8(seed=b"correctly rounded trigonometry!!")
  let mut failures = 0
  for i in 0..<300 {
    let x = random_double(rand, -27, if i % 3 == 0 { 1023 } else { 8 })
    if sin(x) != sin_cos_slow(x, false) {
      failures += 1
    }
    if cos(x) != sin_cos_slow(x, true) {
      failures += 1
    }
    let u = random_double(rand, -26, -1)
    if asin(u) != asin_acos_slow(u, false) {
      failures += 1
    }
    if acos(u) != asin_acos_slow(u, true) {
      failures += 1
    }
    let y = random_double(rand, -40, 40)
    let x = random_double(rand, -40, 40)
    if !(x > 0.0 && y.abs() < x * 0x1.0p-61) && atan2(y, x) != atan2_slow(y, x) {
      failures += 1
    }
  }
  inspect(failures, content="0")
}

/// Random arguments of sin and the correctly rounded results, as bits.

///|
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

/// Arguments of sin whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.

///|
let sin_hard_cases : FixedArray[(UInt64, UInt64)] = [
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
  (0x7506ac5b262ca1ffUL, 0x3ff0000000000000UL),
  (0x4480f0cf064dd592UL, 0xbfeb453ab76bf397UL),
  (0x7fe0000000000000UL, 0x3fe205248cbdb760UL),
  (0x3ff921fb54442d18UL, 0x3ff0000000000000UL),
  (0x400921fb54442d18UL, 0x3ca1a62633145c07UL),
  (0x4076300000000000UL, 0xbeff9bd0307d1de3UL),
]

/// Random arguments of cos and the correctly rounded results, as bits.

///|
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

/// Arguments of cos whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.

///|
let cos_hard_cases : FixedArray[(UInt64, UInt64)] = [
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
  (0x7506ac5b262ca1ffUL, 0xbc214ae72e6ba22fUL),
  (0x4480f0cf064dd592UL, 0x3fe0be2cef01c8f4UL),
  (0x7fe0000000000000UL, 0xbfea719f26c232bfUL),
  (0x3ff921fb54442d18UL, 0x3c91a62633145c07UL),
  (0x400921fb54442d18UL, 0xbff0000000000000UL),
  (0x4076300000000000UL, 0xbfefffffffc18e4cUL),
]

/// Random arguments of asin and the correctly rounded results, as bits.

///|
let asin_random_cases : FixedArray[(UInt64, UInt64)] = [
  (0xbfceac0b7e1585bbUL, 0xbfcef9333c0b3427UL),
  (0xbf32d74fb0fd672eUL, 0xbf32d74fb5581ed0UL),
  (0x3fe56114e4fbeb04UL, 0x3fe769b45c66a0e0UL),
  (0xbfeffe1e555c6217UL, 0xbff8ca31452891aaUL),
  (0xbfd57e41522810b8UL, 0xbfd5eb4ffe365395UL),
  (0x3e907d6b2244f8e3UL, 0x3e907d6b2244f912UL),
  (0x3f5ac2e48318eff6UL, 0x3f5ac2e54abd2ad5UL),
  (0x3fefffffffffec3cUL, 0x3ff921fa37bb4a7aUL),
  (0xbfeffffff4adcc52UL, 0xbff92123fd46f0a2UL),
  (0x3fae142a7b7e6aa0UL, 0x3fae189a21df3fc5UL),
  (0x3ec1359c6c8c2809UL, 0x3ec1359c6c8c354fUL),
  (0x3ed4e9469908ba5aUL, 0x3ed4e9469909199aUL),
  (0x3fefffffc32b3359UL, 0x3ff920082a41ee9aUL),
  (0xbfee58291dbd7a82UL, 0xbff3f6a48a2d2dcaUL),
  (0x3fd482158be820a0UL, 0x3fd4e05b44db81edUL),
  (0x3e81856e95ecd4b9UL, 0x3e81856e95ecd4c7UL),
  (0xbe7e8e6552d44276UL, 0xbe7e8e6552d44289UL),
  (0x3fefffffb3e4a89dUL, 0x3ff91fccff89e761UL),
  (0xbfeffffffffffac4UL, 0xbff921fac1d79f18UL),
  (0x3feb61e75efbd4deUL, 0x3ff06e332d8b453fUL),
  (0x3f044255dd545358UL, 0x3f044255dd69faacUL),
  (0x3e943d1078121ea5UL, 0x3e943d1078121efbUL),
  (0x3fefffffffd446e0UL, 0x3ff921e0e138da41UL),
  (0xbfefffffffc86dd6UL, 0xbff921dd82c368b0UL),
  (0x3fee7c9dab091a9eUL, 0x3ff4314fbb1ab77fUL),
  (0x3f3a723b23c996d0UL, 0x3f3a723b2fd458b5UL),
  (0xbefc36bef5b0a6dbUL, 0xbefc36bef5bf45feUL),
  (0x3fefff19821b0981UL, 0x3ff8e540dd40cc52UL),
  (0xbff0000000000000UL, 0xbff921fb54442d18UL),
  (0x3fedabf8560065b6UL, 0x3ff2fddf112e9c00UL),
  (0x3fafc17484b666c8UL, 0x3fafc6ad21ee4debUL),
  (0xbfaf8bdfad576c35UL, 0xbfaf90fe019775caUL),
  (0x3feffffffffffbf4UL, 0x3ff921fad384bc42UL),
  (0xbfefffffc55613c0UL, 0xbff92011237ca56dUL),
  (0x3fda45a9031e593cUL, 0x3fdb128041effdc0UL),
  (0x3f8f38c85ee48b51UL, 0x3f8f3917a30d9cd9UL),
  (0xbe8ec4fbb2e34ba9UL, 0xbe8ec4fbb2e34bf5UL),
  (0x3feffffffffff197UL, 0x3ff921fa615158a5UL),
  (0xbfeffffffffffffcUL, 0xbff921fb4c442d18UL),
  (0xbfe1aeddb0f8a116UL, 0xbfe2bc379b459afcUL),
  (0xbe6f1fc093dde13cUL, 0xbe6f1fc093dde141UL),
  (0xbfe1c7973d2e04b6UL, 0xbfe2d9eb29a805d4UL),
  (0x3fefffffffd08073UL, 0x3ff921dfc2f6b5d5UL),
  (0xbfeffffffffeeb81UL, 0xbff921f72c103610UL),
  (0x3fe95c9c7e78bf96UL, 0x3fed47944cf438f5UL),
  (0xbfd6d982d6c34846UL, 0xbfd75d809651e467UL),
  (0xbea26b928f3e4b8bUL, 0xbea26b928f3e4c8fUL),
  (0x3fefffffffe447a9UL, 0x3ff921e644ebb012UL),
  (0xbfeffffffffff9bbUL, 0xbff921fab40439e0UL),
  (0x3fe7c9e6e9bad3eaUL, 0x3fead1fe165843d6UL),
  (0x3f7eaf5636ebeeeaUL, 0x3f7eaf690657ab9fUL),
  (0xbf72cf92cc38478fUL, 0xbf72cf9721976212UL),
  (0x3feffffffffffc87UL, 0x3ff921fadd007c95UL),
  (0xbfefff18295be6cfUL, 0xbff8e513838bbd0fUL),
  (0xbfb191184e20a340UL, 0xbfb194a1b7eee577UL),
  (0xbfe3bac4e9e03769UL, 0xbfe5425ed6f65344UL),
  (0xbf65b34a875cc3d6UL, 0xbf65b34c3125cfd4UL),
  (0x3feffff3c7878f37UL, 0x3ff913ffa1f21f04UL),
  (0xbfefffffffff4057UL, 0xbff921f7de3dd1d0UL),
  (0xbfe9de81044f093cUL, 0xbfee20571140661cUL),
  (0xbef4f0cf6aac4ecbUL, 0xbef4f0cf6ab2493fUL),
  (0xbf4e4ba13c0844fdUL, 0xbf4e4ba184714d7dUL),
  (0x3ff0000000000000UL, 0x3ff921fb54442d18UL),
  (0xbfeff76615b64240UL, 0xbff866445d78d7c4UL),
  (0xbfe0217c2f1c729cUL, 0xbfe0e80a15dad190UL),
  (0x3f001eb0c12c0684UL, 0x3f001eb0c136ef06UL),
  (0xbecf961025967d1cUL, 0xbecf96102596cf2dUL),
  (0x3fefdeb8528afc91UL, 0x3ff7b0a5f3b466e8UL),
  (0xbfefd00f3a47cde5UL, 0xbff766a29b70490cUL),
  (0xbfefb12ba76a42dcUL, 0xbff6e94b803599d3UL),
  (0xbe815331bc78adaeUL, 0xbe815331bc78adbcUL),
  (0xbec6e4ec278e113eUL, 0xbec6e4ec278e307eUL),
  (0x3feffa4eba27c180UL, 0x3ff88946a3edc6d3UL),
  (0xbff0000000000000UL, 0xbff921fb54442d18UL),
  (0xbfc55cc8eca99858UL, 0xbfc5767efc33dbf9UL),
  (0x3e6b9d68f6361ee2UL, 0x3e6b9d68f6361ee5UL),
  (0xbf14ad1f817af0eaUL, 0xbf14ad1f81d70449UL),
  (0x3ff0000000000000UL, 0x3ff921fb54442d18UL),
  (0xbfec2aa549f70ea9UL, 0xbff13881bb37619bUL),
  (0x3fed12300311237eUL, 0x3ff23bd6ad7b6d3cUL),
  (0x3e9c4e503b01d4f9UL, 0x3e9c4e503b01d5e5UL),
  (0x3f21cc9dbe0ea269UL, 0x3f21cc9dbef9987cUL),
  (0x3fefffc857bc39faUL, 0x3ff90423e1d5570aUL),
  (0xbfeffffffffffcadUL, 0xbff921fadf94256bUL),
  (0xbfdbaff735a373bcUL, 0xbfdca20f43c9ad98UL),
  (0xbedd53f6df72dccaUL, 0xbedd53f6df73e38fUL),
  (0xbf6bde575bdca9d9UL, 0xbf6bde5ae1b57078UL),
  (0x3fefffffffffffefUL, 0x3ff921fb43c61db2UL),
  (0xbfeffffffedc59a0UL, 0xbff921b704a3bcbbUL),
  (0xbfe797b28f5edb00UL, 0xbfea874f1f99f589UL),
  (0xbfbadf423f5ceffaUL, 0xbfbaebf47de9e3d0UL),
  (0xbf3a727926df5128UL, 0xbf3a727932ea67c4UL),
  (0x3fefffffc115242dUL, 0x3ff91fffad8eed64UL),
  (0xbfeffffffffe4cb4UL, 0xbff921f61cfc2d81UL),
  (0x3fe59e8ed5442478UL, 0x3fe7bcb481956ee0UL),
  (0xbec92fb74575169bUL, 0xbec92fb745754036UL),
  (0xbf7f03440db292e2UL, 0xbf7f0357791ff39bUL),
  (0x3feffc14af37771eUL, 0x3ff8a346ace0558dUL),
  (0xbfefffff45dab7e2UL, 0xbff91e9224d4fbe7UL),
  (0xbfcfbd2ca2cdb2b0UL, 0xbfd00969fe8f2fbdUL),
]

/// Arguments of asin whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.

///|
let asin_hard_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3e57137449123ef6UL, 0x3e57137449123ef7UL),
  (0x3e64f747439b3489UL, 0x3e64f747439b348aUL),
  (0x3e68db9cb7511e9bUL, 0x3e68db9cb7511e9dUL),
  (0x3e7184a0aa58191cUL, 0x3e7184a0aa58191fUL),
  (0x3e730c7efbee12a9UL, 0x3e730c7efbee12adUL),
  (0x3e806800e629d667UL, 0x3e806800e629d672UL),
  (0x3e80de601024fb7cUL, 0x3e80de601024fb88UL),
  (0x3e901a7eb2c2c6d3UL, 0x3e901a7eb2c2c6ffUL),
  (0x3e9039d88c480f9fUL, 0x3e9039d88c480fcbUL),
  (0x3ea006a7e57a71fcUL, 0x3ea006a7e57a72a7UL),
  (0x3ea00e9d4d48764bUL, 0x3ea00e9d4d4876f7UL),
  (0x3eb001aa7e4096dbUL, 0x3eb001aa7e409987UL),
  (0x3eb003a9d3e039fcUL, 0x3eb003a9d3e03ca8UL),
  (0x3ec0006aa7e3a37aUL, 0x3ec0006aa7e3ae25UL),
  (0x3ec000ea9d3a2272UL, 0x3ec000ea9d3a2d1fUL),
  (0x3ed0001aaa7e12f8UL, 0x3ed0001aaa7e3da4UL),
  (0x3ed0003aa9d36cf3UL, 0x3ed0003aa9d3979fUL),
  (0x3ee00006aaa749f6UL, 0x3ee00006aaa7f4a2UL),
  (0x3ee0000eaa9c9f5dUL, 0x3ee0000eaa9d4a0aUL),
  (0x3ef00001aaa817d2UL, 0x3ef00001aaaac27eUL),
  (0x3ef00003aaa76d26UL, 0x3ef00003aaaa17d2UL),
  (0x3f0000006aa10e49UL, 0x3f0000006aabb8f4UL),
  (0x3f000000eaa1039eUL, 0x3f000000eaabae4bUL),
]

/// Random arguments of acos and the correctly rounded results, as bits.

///|
let acos_random_cases : FixedArray[(UInt64, UInt64)] = [
  (0xbfceac0b7e1585bbUL, 0x3ffd0121bbc5939dUL),
  (0xbf32d74fb0fd672eUL, 0x3ff92328c93f829aUL),
  (0x3fe56114e4fbeb04UL, 0x3feada424c21b950UL),
  (0xbfeffe1e555c6217UL, 0x4008f6164cb65f61UL),
  (0xbfd57e41522810b8UL, 0x3ffe9ccf53d1c1fdUL),
  (0xbc6dd059a1f2ec1eUL, 0x3ff921fb54442d18UL),
  (0x3e907d6b2244f8e3UL, 0x3ff921fb124e808fUL),
  (0x3f5ac2e48318eff6UL, 0x3ff91b4a9af17dceUL),
  (0x3fefffffffffec3cUL, 0x3eb1c88e29df171fUL),
  (0xbfeffffff4adcc52UL, 0x4009218fa8c58eddUL),
  (0x3fae142a7b7e6aa0UL, 0x3ff831368335331aUL),
  (0xbd3359bacdd0551eUL, 0x3ff921fb54442e4eUL),
  (0x3ec1359c6c8c2809UL, 0x3ff921f92d909f87UL),
  (0x3ed4e9469908ba5aUL, 0x3ff921f619f286d6UL),
  (0x3fefffffc32b3359UL, 0x3f3f32a023e7ec59UL),
  (0xbfee58291dbd7a82UL, 0x40068c4fef38ad71UL),
  (0x3fd482158be820a0UL, 0x3ff3e9e4830d4c9dUL),
  (0xbe36fa0aa6716f56UL, 0x3ff921fb55b3cdc3UL),
  (0x3e81856e95ecd4b9UL, 0x3ff921fb31394fecUL),
  (0xbe7e8e6552d44276UL, 0x3ff921fb72d2926bUL),
  (0x3fefffffb3e4a89dUL, 0x3f4172a5d22db990UL),
  (0xbfeffffffffffac4UL, 0x400921fb0b0de618UL),
  (0x3feb61e75efbd4deUL, 0x3fe167904d71cfb3UL),
  (0x3d9caca173e052b9UL, 0x3ff921fb5443ba66UL),
  (0x3f044255dd545358UL, 0x3ff921d2cf987244UL),
  (0x3e943d1078121ea5UL, 0x3ff921fb034feb38UL),
  (0x3fefffffffd446e0UL, 0x3efa730b52d71ca8UL),
  (0xbfefffffffc86dd6UL, 0x400921ec6b83cae4UL),
  (0x3fee7c9dab091a9eUL, 0x3fd3c2ae64a5d665UL),
  (0x3cc617d5d9d2ab90UL, 0x3ff921fb54442d16UL),
  (0x3f3a723b23c996d0UL, 0x3ff9205430912fd3UL),
  (0xbefc36bef5b0a6dbUL, 0x3ff922178b0322d8UL),
  (0x3fefff19821b0981UL, 0x3f8e5d3b81b0630aUL),
  (0xbff0000000000000UL, 0x400921fb54442d18UL),
  (0x3fedabf8560065b6UL, 0x3fd890710c564461UL),
  (0xbc4b8f62b27501adUL, 0x3ff921fb54442d18UL),
  (0x3fafc17484b666c8UL, 0x3ff823c5eb34baa9UL),
  (0xbfaf8bdfad576c35UL, 0x3ffa1e834450e8c7UL),
  (0x3feffffffffffbf4UL, 0x3ea017ee1acdc98eUL),
  (0xbfefffffc55613c0UL, 0x400921063be06943UL),
  (0x3fda45a9031e593cUL, 0x3ff25d5b43c82da8UL),
  (0xbdfcfe6380f44499UL, 0x3ff921fb54612b7cUL),
  (0x3f8f38c85ee48b51UL, 0x3ff8e38924fe11dfUL),
  (0xbe8ec4fbb2e34ba9UL, 0x3ff921fb91ce247eUL),
  (0x3feffffffffff197UL, 0x3eae5e5a8e63d78fUL),
  (0xbfeffffffffffffcUL, 0x400921fb50442d18UL),
  (0xbfe1aeddb0f8a116UL, 0x4001400b90f37d4bUL),
  (0x3da8fd183b6d3a5fUL, 0x3ff921fb54436530UL),
  (0xbe6f1fc093dde13cUL, 0x3ff921fb63d40d62UL),
  (0xbfe1c7973d2e04b6UL, 0x40014778748c1801UL),
  (0x3fefffffffd08073UL, 0x3efb914d77434656UL),
  (0xbfeffffffffeeb81UL, 0x400921f9402a3194UL),
  (0x3fe95c9c7e78bf96UL, 0x3fe4fc625b94213cUL),
  (0x3e3fe0c8494565cdUL, 0x3ff921fb52462094UL),
  (0xbfd6d982d6c34846UL, 0x3ffef95b79d8a632UL),
  (0xbea26b928f3e4b8bUL, 0x3ff921fbe7a0c192UL),
  (0x3fefffffffe447a9UL, 0x3ef50f587d062b63UL),
  (0xbfeffffffffff9bbUL, 0x400921fb0424337cUL),
  (0x3fe7c9e6e9bad3eaUL, 0x3fe771f89230165bUL),
  (0xbce05129aa00856cUL, 0x3ff921fb54442d20UL),
  (0x3f7eaf5636ebeeeaUL, 0x3ff9034beb3dd56dUL),
  (0xbf72cf92cc38478fUL, 0x3ff934caeb65c47aUL),
  (0x3feffffffffffc87UL, 0x3e9dd0ec20d789e7UL),
  (0xbfefff18295be6cfUL, 0x400903876be7f514UL),
  (0xbfb191184e20a340UL, 0x3ffa3b456fc31b70UL),
  (0x3dd9ee29ce58b5cdUL, 0x3ff921fb543db18eUL),
  (0xbfe3bac4e9e03769UL, 0x4001e1955fdfab5dUL),
  (0xbf65b34a875cc3d6UL, 0x3ff92cd4fa5cc000UL),
  (0x3feffff3c7878f37UL, 0x3f6bf764a41c28cbUL),
  (0xbfefffffffff4057UL, 0x400921f99940ff74UL),
  (0xbfe9de81044f093cUL, 0x400419136e723013UL),
  (0x3e02b3545b0e0859UL, 0x3ff921fb541ec670UL),
  (0xbef4f0cf6aac4ecbUL, 0x3ff92210451397cbUL),
  (0xbf4e4ba13c0844fdUL, 0x3ff925c4c874bb42UL),
  (0x3ff0000000000000UL, 0x0000000000000000UL),
  (0xbfeff76615b64240UL, 0x4008c41fd8de826eUL),
  (0xbfe0217c2f1c729cUL, 0x4000cb002f98caf0UL),
  (0x3d6eafb26c7b79fbUL, 0x3ff921fb54441dc0UL),
  (0x3f001eb0c12c0684UL, 0x3ff921db16e2aaaaUL),
  (0xbecf961025967d1cUL, 0x3ff921ff470631cbUL),
  (0x3fefdeb8528afc91UL, 0x3fb7155608fc6301UL),
  (0xbfefd00f3a47cde5UL, 0x4008444ef7da3b12UL),
  (0xbfefb12ba76a42dcUL, 0x400805a36a3ce375UL),
  (0xbe0a8ae6c367b403UL, 0x3ff921fb547942e6UL),
  (0xbe815331bc78adaeUL, 0x3ff921fb76ea9091UL),
  (0xbec6e4ec278e113eUL, 0x3ff921fe30e1b20aUL),
  (0x3feffa4eba27c180UL, 0x3fa316960accc89dUL),
  (0xbff0000000000000UL, 0x400921fb54442d18UL),
  (0xbfc55cc8eca99858UL, 0x3ffbd0cb33caa897UL),
  (0x3d12a1a1198a9feaUL, 0x3ff921fb54442cceUL),
  (0x3e6b9d68f6361ee2UL, 0x3ff921fb4675789dUL),
  (0xbf14ad1f817af0eaUL, 0x3ff9224e08c23474UL),
  (0x3ff0000000000000UL, 0x0000000000000000UL),
  (0xbfec2aa549f70ea9UL, 0x40052d3e87bdc75aUL),
  (0x3fed12300311237eUL, 0x3fdb98929b22ff6fUL),
  (0x3d28b971531dc2a7UL, 0x3ff921fb54442c52UL),
  (0x3e9c4e503b01d4f9UL, 0x3ff921fae30aec2cUL),
  (0x3f21cc9dbe0ea269UL, 0x3ff9216cef56354cUL),
  (0x3fefffc857bc39faUL, 0x3f7dd7726ed60e87UL),
  (0xbfeffffffffffcadUL, 0x400921fb19ec2941UL),
  (0xbfdbaff735a373bcUL, 0x4000253f929b4c3fUL),
  (0x3c9350faa0838bd6UL, 0x3ff921fb54442d18UL),
  (0xbedd53f6df72dccaUL, 0x3ff92202a941e4f5UL),
  (0xbf6bde575bdca9d9UL, 0x3ff92fea81b507d1UL),
  (0x3fefffffffffffefUL, 0x3e707e0f66afed08UL),
  (0xbfeffffffedc59a0UL, 0x400921d92c73f4e9UL),
  (0xbfe797b28f5edb00UL, 0x400332d1720893eeUL),
  (0xbc59a0c124b9dae5UL, 0x3ff921fb54442d18UL),
  (0xbfbadf423f5ceffaUL, 0x3ffad0ba9c22cb55UL),
  (0xbf3a727926df5128UL, 0x3ff923a27bd75bbfUL),
  (0x3fefffffc115242dUL, 0x3f3fba6b53fb4108UL),
  (0xbfeffffffffe4cb4UL, 0x400921f8b8a02d4cUL),
  (0x3fe59e8ed5442478UL, 0x3fea874226f2eb50UL),
  (0xbcb9a469096e4fa4UL, 0x3ff921fb54442d1aUL),
  (0xbec92fb74575169bUL, 0x3ff921fe7a3b15c7UL),
  (0xbf7f03440db292e2UL, 0x3ff940feabbd4d0cUL),
  (0x3feffc14af37771eUL, 0x3f9fad29d8f5e2e2UL),
  (0xbfefffff45dab7e2UL, 0x40092046bc8c9480UL),
  (0xbfcfbd2ca2cdb2b0UL, 0x3ffd2455d3e7f908UL),
  (0xbd7507fb7cf1746fUL, 0x3ff921fb54444220UL),
]

/// Arguments of acos whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.

///|
let acos_hard_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3ce78d313198a2e0UL, 0x3ff921fb54442d0dUL),
  (0x3ce58d313198a2e0UL, 0x3ff921fb54442d0eUL),
  (0x3ce38d313198a2e0UL, 0x3ff921fb54442d0fUL),
  (0x3ce18d313198a2e0UL, 0x3ff921fb54442d10UL),
  (0x3cdf1a62633145c0UL, 0x3ff921fb54442d11UL),
  (0x3cdb1a62633145c0UL, 0x3ff921fb54442d12UL),
  (0x3cd71a62633145c0UL, 0x3ff921fb54442d13UL),
  (0x3cd31a62633145c0UL, 0x3ff921fb54442d14UL),
  (0x3cce34c4c6628b81UL, 0x3ff921fb54442d14UL),
  (0x3cc634c4c6628b81UL, 0x3ff921fb54442d15UL),
  (0x3cbc69898cc51702UL, 0x3ff921fb54442d16UL),
  (0x3ca8d313198a2e03UL, 0x3ff921fb54442d18UL),
  (0xbc8cb3b399d747f2UL, 0x3ff921fb54442d18UL),
  (0xbcb39676733ae8feUL, 0x3ff921fb54442d19UL),
  (0xbcc1cb3b399d747fUL, 0x3ff921fb54442d1aUL),
  (0xbcc9cb3b399d747fUL, 0x3ff921fb54442d1bUL),
  (0xbcd0e59d9cceba40UL, 0x3ff921fb54442d1dUL),
  (0xbcd4e59d9cceba40UL, 0x3ff921fb54442d1eUL),
  (0xbcd8e59d9cceba40UL, 0x3ff921fb54442d1fUL),
  (0xbcdce59d9cceba40UL, 0x3ff921fb54442d20UL),
  (0xbce072cece675d20UL, 0x3ff921fb54442d21UL),
  (0xbce272cece675d20UL, 0x3ff921fb54442d22UL),
  (0xbce472cece675d20UL, 0x3ff921fb54442d23UL),
  (0xbce672cece675d20UL, 0x3ff921fb54442d24UL),
]

/// Random arguments of atan2 and the correctly rounded results, as bits.

///|
let atan2_random_cases : FixedArray[(UInt64, UInt64, UInt64)] = [
  (0xc138f2c8aa502ad1UL, 0xc12a73e0bcefbf5bUL, 0xc000775661e248b9UL),
  (0x4084fce28260a6f8UL, 0xbeebfe31215b4fa1UL, 0x3ff921fb5999f4deUL),
  (0xbb4c65386de5d461UL, 0x43ac6c5fddb273edUL, 0xb78ff7f21a8c60dbUL),
  (0x26a476b5cc4e0f2bUL, 0x19223760ed6ba1c6UL, 0x3ff921fb54442d18UL),
  (0x807a9384643655f2UL, 0x0091a1d7d4d30218UL, 0xbfd71023ba54d1f1UL),
  (0x811e602cb74e9f23UL, 0xc2c2ec7103ba38c8UL, 0xc00921fb54442d18UL),
  (0xc06d218ee64f1da1UL, 0x3f88f854f9ed2980UL, 0xbff921c478882dd8UL),
  (0xbf82f02bdf6e07a4UL, 0x3e5998aecdc237c2UL, 0xbff921f8a0421db8UL),
  (0x3cf92ff4603e7ca5UL, 0x401eb16b2c6e65b0UL, 0x3cca4284cb8f6ab0UL),
  (0x677602933948fd99UL, 0xa43efa3a75efa9e9UL, 0x3ff921fb54442d18UL),
  (0x809dd01df006bf0fUL, 0x8039721a4e6aa51cUL, 0xbff9589a7080f3feUL),
  (0x00b029595daf4db1UL, 0xc05e2d436c0280bcUL, 0x400921fb54442d18UL),
  (0x400695f408489509UL, 0x3f02b12bced3c9c1UL, 0x3ff921ee1665da23UL),
  (0x3f4f566c063870f7UL, 0xbf99df8775d00a29UL, 0x4008d4807cf4dc35UL),
  (0xbfd6c3db05b02e28UL, 0xc32e326a87bc3beaUL, 0xc00921fb54442d18UL),
  (0xabb24829121ec8b3UL, 0x79acff0acd071b55UL, 0x8000000000000000UL),
  (0x81780e654e11cc85UL, 0x815f59fa04dbaf53UL, 0xbffe2c1792bfce69UL),
  (0x00db43ebcd610abbUL, 0xc2a7ddff73132f6eUL, 0x400921fb54442d18UL),
  (0x3e6009e6c6fe6b31UL, 0xbfdd7ffddac28663UL, 0x400921fb4b913e7bUL),
  (0xc0b03b95273281d9UL, 0x41029cff8c3987dcUL, 0xbf9be685d423306eUL),
  (0x3d456306f1d2d059UL, 0x40310eca4e60916cUL, 0x3d040f838097e164UL),
  (0x41dd7ed5e3b2efaeUL, 0x287125624865accfUL, 0x3ff921fb54442d18UL),
  (0x80f73fd6a0e85c07UL, 0x0116a69067c35acaUL, 0xbfd01378e5a9008fUL),
  (0x0096a3d89a9c70b2UL, 0xc02ac3e05471fad3UL, 0x400921fb54442d18UL),
  (0x3f6c73e09b35dfd4UL, 0x3fa2e5e561a5a07fUL, 0x3fb804c82cae7e77UL),
  (0x40f87e90a836e89fUL, 0xbf5b303ba596d764UL, 0x3ff921fb58b4ccffUL),
  (0x3b1c805edb4cb5f8UL, 0xc274d3806b1abb75UL, 0x400921fb54442d18UL),
  (0x03ab2096ce099829UL, 0x9c03ed6e1d3e5377UL, 0x400921fb54442d18UL),
  (0x81450439545ed2a6UL, 0x003415da30154229UL, 0xbff921f3af00d622UL),
  (0x80ad6bdbe2ccaeecUL, 0x402fbc94040b72cbUL, 0x806daa5cb016474bUL),
  (0x3ef66ca9f76670a9UL, 0x40b2872bf2ab148eUL, 0x3e335d6440bbbf54UL),
  (0x3f1fe2b13167fddbUL, 0x4021e5231e205163UL, 0x3eec8245bcce0413UL),
  (0x3c8236a7fe2459c1UL, 0x43fd2e234c629409UL, 0x3873f9390d17f06bUL),
  (0x9fec6a53d51f4e18UL, 0xd06f418988fa0626UL, 0xc00921fb54442d18UL),
  (0x809b83fb2f3fda5cUL, 0x00e75dee1108f503UL, 0xbfa2d50ab5bfb0f4UL),
  (0x80825d931ad018d6UL, 0xc38e159d3238ad3cUL, 0xc00921fb54442d18UL),
  (0x41494c649b5c0995UL, 0xc15f61cff31dcb17UL, 0x40061149e170eb11UL),
  (0xbe595eb818ee9a0eUL, 0x416ba78ad23c2f53UL, 0xbcdd5b478f5e4b44UL),
  (0x3ea5f981692d7b54UL, 0x4373988c63449406UL, 0x3b21f13649b34a3aUL),
  (0x92a883a92adfb85cUL, 0x15970cbc46b49763UL, 0xbd0104413568e427UL),
  (0x00feda3177efc027UL, 0x002668521abad1d2UL, 0x3ff9219e5d6fbcb9UL),
  (0x01058359d48640e4UL, 0x43b7cd8d18596900UL, 0x0000000000000074UL),
  (0xbe2aa71b66ef75acUL, 0x3e3ddb8dff031a8eUL, 0xbfdaddfa131d6f9eUL),
  (0x403c57fc72d47bf6UL, 0x3fef67f09824229fUL, 0x3ff894357f9bb592UL),
  (0x3c9b6fbf2305c583UL, 0x443abb272019efa3UL, 0x38506c186105e53bUL),
  (0x8c2bdec5de603409UL, 0xdfe5b1ccf1904e0bUL, 0xc00921fb54442d18UL),
  (0x0123c62621e8b512UL, 0x00298acc573be812UL, 0x3ff921e6a97254cdUL),
  (0x80f146f69011986dUL, 0xc183ec176adc67e8UL, 0xc00921fb54442d18UL),
  (0xc161974ae0fdeeb2UL, 0xc06137c2a5d3c136UL, 0xbff9220afd5fd8b1UL),
  (0x40e6edf4edc1adfdUL, 0x411d36dc4f6c2ffaUL, 0x3fb9092b6c5c1afdUL),
  (0x3bb5d83b48af1ed1UL, 0x415b12ff6ecd1f81UL, 0x3a49d1a9c8547503UL),
  (0x9d7d7f97db2e9104UL, 0x6adc1a4f34d99642UL, 0x8000000000000000UL),
  (0x00bd5451b0596f7cUL, 0x80559b719cf95d93UL, 0x3ff9512107ef0aaaUL),
  (0x003f304187aaeb64UL, 0xc2d68064eef1ef2aUL, 0x400921fb54442d18UL),
  (0x3f597cd3db7d46baUL, 0xbf3dd92638a7d3d9UL, 0x3ffdb092efe32d87UL),
  (0x4049cdbd42189573UL, 0xbebc91e010a86f52UL, 0x3ff921fb5d1fb8d3UL),
  (0x3c337129036ab2b6UL, 0x4349c43a3f80590bUL, 0x38d8253ea43eb50cUL),
  (0xb0abcf232740b95cUL, 0x6849ae5cfbc92d68UL, 0x88515368930b834cUL),
  (0x011b05e1096c293fUL, 0x8022e3ebcb802db5UL, 0x3ff92211b2db8750UL),
  (0x00f844a7bece6e1aUL, 0x42300373b1e25fceUL, 0x0000000060fdb214UL),
  (0xbeefc3118793bc9fUL, 0xbe69aa58c916cc02UL, 0xbff92ee91c0d7319UL),
  (0x3e527cf534e3fa37UL, 0x40fd12e8bc73faf6UL, 0x3d44594e51236fe0UL),
  (0xbe2ddcd0ddae16d8UL, 0x42b0f48ec03a33b4UL, 0xbb6c2e169971ea7aUL),
  (0x4435e1badb98299eUL, 0x941844e01bd0e004UL, 0x3ff921fb54442d18UL),
  (0x80c19eeab6446f04UL, 0x0109145ccee1a188UL, 0xbfa677f741cc8e57UL),
  (0x804e0ed74330a22eUL, 0x43889a137df17ef8UL, 0x8000000000000000UL),
  (0xc18d753a9a41db1dUL, 0x3e2c72696fcead20UL, 0xbff921fb54442d18UL),
  (0xc0a6290a96f70de7UL, 0x416c70e1fb7fea93UL, 0xbf28eef4bd739175UL),
  (0x3c1b8c71f0430418UL, 0xc2f389ed24d40051UL, 0x400921fb54442d18UL),
  (0xea94c2a1b54c01a4UL, 0xaef65e4e57c017e4UL, 0xbff921fb54442d18UL),
  (0x81687d99b26b6fb8UL, 0x810a467ebba7873dUL, 0xbff966a3a9124e6bUL),
  (0x00ba505f02be310aUL, 0x437fb066ae249f6dUL, 0x0000000000000035UL),
  (0x3fdf6a5109ac7568UL, 0xbf1eb0168a23015bUL, 0x3ff922f566b5584dUL),
  (0xc0fdb233615c23cfUL, 0xbf98cdf5819d72e3UL, 0xbff921fb89b9635fUL),
  (0x3c2e92a3214858afUL, 0xc0d677fa8a51ca3fUL, 0x400921fb54442d18UL),
  (0x01f2a47c137a0dc7UL, 0x5635367fb4e16c32UL, 0x0000000000000000UL),
  (0x813f5c36984870ceUL, 0x807e123e1e5667fcUL, 0xbff922f0cea538b6UL),
  (0x00184d369959bafcUL, 0x403cde8b7c781e64UL, 0x0000d77ee5d59c7fUL),
  (0x407b1f7b3b3ccdabUL, 0xc1113d4ebfc340d4UL, 0x40091ed5cc1f8b75UL),
  (0xbf4aaf5f05d5d487UL, 0xc100e39695eb5c56UL, 0xc00921fb5379eee2UL),
  (0xbb21f0de5f827c8aUL, 0x4379cd145d413606UL, 0xb796405715380de0UL),
  (0x3913ed2814067a98UL, 0x21bf1c7a9a757b4cUL, 0x3ff921fb54442d18UL),
  (0x8093eb57f31dd6c4UL, 0x806851f36c219d1aUL, 0xbffb8e4fecadedfeUL),
  (0x0162361edf733c19UL, 0xc2722ed3a8d259e4UL, 0x400921fb54442d18UL),
  (0xc05f5af1ec3e2e48UL, 0x418453a03e4c1b1dUL, 0xbec8ae5b68513b37UL),
  (0xc0731d9169769bd9UL, 0x3e70196495f935daUL, 0xbff921fb5436b36bUL),
  (0x3bf7381d1b381dcbUL, 0x436c4bcaed9b0000UL, 0x387a4231a6e26aa4UL),
  (0x923bb5339fb680d1UL, 0x0b068f1c1489546eUL, 0xbff921fb54442d18UL),
  (0x016c366c02a43a36UL, 0x80733229f3130062UL, 0x3ff922111a22867aUL),
  (0x00d5bd83c8527e7dUL, 0x408b303ac08a4b1bUL, 0x00399675783d7e53UL),
  (0xbf8347a45dd232d8UL, 0x40d5b6cb0703a25fUL, 0xbe9c69a95e7fecccUL),
  (0xbeb1e6710e720a0fUL, 0xbee7b8b62be4e3d2UL, 0xc008616009140afdUL),
  (0x3d9976089e00679dUL, 0xc4b2198846711ac8UL, 0x400921fb54442d18UL),
  (0x3a2df71bdaaa303fUL, 0x54cd14f48d83af3eUL, 0x25507c6c53db2665UL),
  (0x00644d7a1902a435UL, 0x002fbbbbc371b613UL, 0x3ff7931d947c5a77UL),
  (0x00cd93c05489249fUL, 0xc35c2caf9a6207d3UL, 0x400921fb54442d18UL),
  (0xc03dbf106ca0f685UL, 0xc011e9bfcf5874faUL, 0xbffb86084f1b7d3fUL),
  (0x407da17830422626UL, 0xc00bb9a594a3c555UL, 0x3ff93fec5d27261cUL),
  (0x3eb7bbee1f77c23bUL, 0xc2659149edb3ad0bUL, 0x400921fb54442d18UL),
  (0xe43a3a6cc8ed92cdUL, 0x665e1c14f70da95dUL, 0xbdcbdff5ed65eb2eUL),
  (0x00c3d156245de140UL, 0x0178e39f77c139b0UL, 0x3f397acabab405c5UL),
  (0x80160f18db900599UL, 0x4284116f8b376fabUL, 0x80000000000008cbUL),
  (0xbf09c98714e0733bUL, 0x3f5a32fd60c960c9UL, 0xbf9f7ca55989c077UL),
  (0x3f6fbdb8cebab7e6UL, 0x3fc2add7dc745b7aUL, 0x3f9b2ea4916a6186UL),
  (0x3dd4f555b8024ab4UL, 0x44dadaf3aa70afa5UL, 0x38e8f92ec5197002UL),
  (0xbc4df92db78be27aUL, 0x7cffc0cd3232052dUL, 0x80000078d356c44dUL),
  (0x80b62cb06b512976UL, 0x00fb412361896aeeUL, 0xbfaa036159cda51fUL),
  (0x80af7859ba57b6baUL, 0xc2d9dd953a8183d2UL, 0xc00921fb54442d18UL),
  (0x3f707ee4b7d52266UL, 0xbe55f9f07f53e7ddUL, 0x3ff92200a87ce102UL),
  (0x3fc02911d9337a17UL, 0x3e92df0b0b25a040UL, 0x3ff921f8fe617b90UL),
  (0xbe690356961616dbUL, 0xc4123cf323611c0dUL, 0xc00921fb54442d18UL),
  (0x392922b454df0d60UL, 0xc250952f9e56b5c0UL, 0x400921fb54442d18UL),
  (0x01085666ab7de918UL, 0x80ed463447692d18UL, 0x3ffdce75eaad37eaUL),
  (0x0017391fe079b4c4UL, 0x40e74e05c0aece8dUL, 0x0000001fe34e0960UL),
  (0xc09c8e1466fdfca0UL, 0x40cd193e98b07e4aUL, 0xbfbf3effe304b3d5UL),
  (0x40050a97da4988baUL, 0x3f814ae1de6d3e75UL, 0x3ff914d51c6cb5c3UL),
  (0x3d1fbf1780481259UL, 0xc4d8fca477817919UL, 0x400921fb54442d18UL),
  (0x632e9ed80dbada0eUL, 0xb619d671b7f4c4b1UL, 0x3ff921fb54442d18UL),
  (0x00c6370ccd1c74beUL, 0x013ecb50459a4fb8UL, 0x3f7715acc6f019c3UL),
  (0x80b35389dd803fc7UL, 0x424bfa6fe430d1daUL, 0x800000000161ab8bUL),
]

/// Arguments of atan2 whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.

///|
let atan2_hard_cases : FixedArray[(UInt64, UInt64, UInt64)] = [
  (0x3e5250bfe1b082f5UL, 0x3ff0000000000000UL, 0x3e5250bfe1b082f5UL),
  (0x3e60a402fcc79299UL, 0x3ff0000000000000UL, 0x3e60a402fcc79297UL),
  (0x3e63bacd6561ff5fUL, 0x3ff0000000000000UL, 0x3e63bacd6561ff5dUL),
  (0x3e702a3ad2ef6f4bUL, 0x3ff0000000000000UL, 0x3e702a3ad2ef6f46UL),
  (0x3e711733d66373c1UL, 0x3ff0000000000000UL, 0x3e711733d66373bbUL),
  (0x3e844a04a39fe23bUL, 0x3ff0000000000000UL, 0x3e844a04a39fe210UL),
  (0x3e847184937d004aUL, 0x3ff0000000000000UL, 0x3e847184937d001dUL),
  (0x3e943105bfeff77eUL, 0x3ff0000000000000UL, 0x3e943105bfeff6d3UL),
  (0x3e943b0cb845dc6fUL, 0x3ff0000000000000UL, 0x3e943b0cb845dbc3UL),
  (0x3ea42abc52920f8cUL, 0x3ff0000000000000UL, 0x3ea42abc52920ce0UL),
  (0x3ea42d40904814cdUL, 0x3ff0000000000000UL, 0x3ea42d4090481220UL),
  (0x3eb429295a4c2de1UL, 0x3ff0000000000000UL, 0x3eb429295a4c2336UL),
  (0x3eb429ca91f504a7UL, 0x3ff0000000000000UL, 0x3eb429ca91f4f9faUL),
  (0x3ec428c492652d92UL, 0x3ff0000000000000UL, 0x3ec428c4926502e7UL),
  (0x3ec428ece2d41fc0UL, 0x3ff0000000000000UL, 0x3ec428ece2d3f513UL),
  (0x3ed428ab5fce40feUL, 0x3ff0000000000000UL, 0x3ed428ab5fcd9652UL),
  (0x3ed428b574124d70UL, 0x3ff0000000000000UL, 0x3ed428b57411a2c3UL),
  (0x3ee428a5131fce25UL, 0x3ff0000000000000UL, 0x3ee428a5131d2379UL),
  (0x3ee428a798335651UL, 0x3ff0000000000000UL, 0x3ee428a79830aba4UL),
  (0x3ef428a37ff813f2UL, 0x3ff0000000000000UL, 0x3ef428a37fed6946UL),
  (0x3ef428a4213d1e4eUL, 0x3ff0000000000000UL, 0x3ef428a4213273a2UL),
  (0x3f0428a31b401b8dUL, 0x3ff0000000000000UL, 0x3f0428a31b1570e1UL),
  (0x3f0428a3439160aaUL, 0x3ff0000000000000UL, 0x3f0428a34366b5fdUL),
  (0x3ff0000000000000UL, 0x3ce78d313198a2e0UL, 0x3ff921fb54442d0dUL),
  (0xbff0000000000000UL, 0x3ce78d313198a2e0UL, 0xbff921fb54442d0dUL),
  (0x3ff0000000000000UL, 0x3ce58d313198a2e0UL, 0x3ff921fb54442d0eUL),
  (0xbff0000000000000UL, 0x3ce58d313198a2e0UL, 0xbff921fb54442d0eUL),
  (0x3ff0000000000000UL, 0x3ce38d313198a2e0UL, 0x3ff921fb54442d0fUL),
  (0xbff0000000000000UL, 0x3ce38d313198a2e0UL, 0xbff921fb54442d0fUL),
  (0x3ff0000000000000UL, 0x3ce18d313198a2e0UL, 0x3ff921fb54442d10UL),
  (0xbff0000000000000UL, 0x3ce18d313198a2e0UL, 0xbff921fb54442d10UL),
  (0x3ff0000000000000UL, 0x3cdf1a62633145c0UL, 0x3ff921fb54442d11UL),
  (0xbff0000000000000UL, 0x3cdf1a62633145c0UL, 0xbff921fb54442d11UL),
  (0x3ff0000000000000UL, 0x3cdb1a62633145c0UL, 0x3ff921fb54442d12UL),
  (0xbff0000000000000UL, 0x3cdb1a62633145c0UL, 0xbff921fb54442d12UL),
  (0x3ff0000000000000UL, 0x3cd71a62633145c0UL, 0x3ff921fb54442d13UL),
  (0xbff0000000000000UL, 0x3cd71a62633145c0UL, 0xbff921fb54442d13UL),
  (0x3ff0000000000000UL, 0x3cd31a62633145c0UL, 0x3ff921fb54442d14UL),
  (0xbff0000000000000UL, 0x3cd31a62633145c0UL, 0xbff921fb54442d14UL),
  (0x3ff0000000000000UL, 0x3cce34c4c6628b81UL, 0x3ff921fb54442d14UL),
  (0xbff0000000000000UL, 0x3cce34c4c6628b81UL, 0xbff921fb54442d14UL),
  (0x3ff0000000000000UL, 0x3cc634c4c6628b81UL, 0x3ff921fb54442d15UL),
  (0xbff0000000000000UL, 0x3cc634c4c6628b81UL, 0xbff921fb54442d15UL),
  (0x3ff0000000000000UL, 0x3cbc69898cc51702UL, 0x3ff921fb54442d16UL),
  (0xbff0000000000000UL, 0x3cbc69898cc51702UL, 0xbff921fb54442d16UL),
  (0x3ff0000000000000UL, 0x3ca8d313198a2e03UL, 0x3ff921fb54442d18UL),
  (0xbff0000000000000UL, 0x3ca8d313198a2e03UL, 0xbff921fb54442d18UL),
  (0x3ff0000000000000UL, 0xbc8cb3b399d747f2UL, 0x3ff921fb54442d18UL),
  (0xbff0000000000000UL, 0xbc8cb3b399d747f2UL, 0xbff921fb54442d18UL),
  (0x3ff0000000000000UL, 0xbcb39676733ae8feUL, 0x3ff921fb54442d19UL),
  (0xbff0000000000000UL, 0xbcb39676733ae8feUL, 0xbff921fb54442d19UL),
  (0x3ff0000000000000UL, 0xbcc1cb3b399d747fUL, 0x3ff921fb54442d1aUL),
  (0xbff0000000000000UL, 0xbcc1cb3b399d747fUL, 0xbff921fb54442d1aUL),
  (0x3cde34c4c6628b81UL, 0xbff0000000000000UL, 0x400921fb54442d14UL),
  (0x3cd634c4c6628b81UL, 0xbff0000000000000UL, 0x400921fb54442d15UL),
  (0x3ccc69898cc51702UL, 0xbff0000000000000UL, 0x400921fb54442d16UL),
  (0x3cb8d313198a2e03UL, 0xbff0000000000000UL, 0x400921fb54442d18UL),
]
