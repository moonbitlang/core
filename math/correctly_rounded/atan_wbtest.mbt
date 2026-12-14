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

// Tests of the correctly rounded asin, acos and atan2. The expected results
// were computed as for sin and cos (`trig_cr_nonjs_wbtest.mbt`).

///|
/// Checks `f` on each `(y, x, result)` triple of bit patterns, and reports
/// the first three failures, if any.
fn check_binary(
  cases : FixedArray[(UInt64, UInt64, UInt64)],
  f : (Double, Double) -> Double,
) -> String {
  let report = StringBuilder()
  let mut failures = 0
  for case in cases {
    let (y, x, want) = case
    let got = f(y.reinterpret_as_double(), x.reinterpret_as_double()).reinterpret_as_uint64()
    if got != want {
      failures += 1
      if failures <= 3 {
        report.write_string(
          "f(\{hex_bits(y)}, \{hex_bits(x)}) = \{hex_bits(got)}, want \{hex_bits(want)}\n",
        )
      }
    }
  }
  report.to_string()
}

///|
test "asin, acos and atan2 are correctly rounded on random arguments" {
  inspect(check_unary(asin_random_cases, asin), content="")
  inspect(check_unary(acos_random_cases, acos), content="")
  inspect(check_binary(atan2_random_cases, atan2), content="")
}

///|
test "asin, acos and atan2 are correctly rounded on hard arguments" {
  inspect(check_unary(asin_hard_cases, asin), content="")
  inspect(check_unary(acos_hard_cases, acos), content="")
  inspect(check_binary(atan2_hard_cases, atan2), content="")
}

///|
test "asin, acos and atan2 are correctly rounded at boundaries" {
  inspect(check_unary(asin_boundary_cases, asin), content="")
  inspect(check_unary(acos_boundary_cases, acos), content="")
  inspect(check_binary(atan2_boundary_cases, atan2), content="")
}

///|
test "the slow paths of asin, acos and atan2 agree on random and hard arguments" {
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
  for cases in [asin_random_cases, asin_hard_cases] {
    inspect(check_unary(cases, slow_asin), content="")
  }
  for cases in [acos_random_cases, acos_hard_cases] {
    inspect(check_unary(cases, slow_acos), content="")
  }
  for cases in [atan2_random_cases, atan2_hard_cases, atan2_boundary_cases] {
    inspect(check_binary(cases, atan2_slow), content="")
  }
}

///|
test "the fast paths of asin, acos and atan2 defer on hard arguments" {
  let tally = FixedArray::make(2, 0)
  for case in asin_hard_cases {
    let (x, want) = case
    let x = x.reinterpret_as_double()
    let v = asin_acos_dd(x, false)
    tally_fast_path(
      tally,
      if x < 0.0 {
        v.neg()
      } else {
        v
      },
      v.hi * FAST_PATH_ERROR,
      want,
    )
  }
  for case in acos_hard_cases {
    let (x, want) = case
    let v = asin_acos_dd(x.reinterpret_as_double(), true)
    tally_fast_path(tally, v, v.hi * FAST_PATH_ERROR, want)
  }
  for case in atan2_hard_cases {
    let (y, x, want) = case
    let y = y.reinterpret_as_double()
    let x = x.reinterpret_as_double()
    if !(x > 0.0 && y.abs() < x * 0x1.0p-61) {
      let v = atan2_dd(y.abs(), x.abs(), x < 0.0)
      tally_fast_path(
        tally,
        if y < 0.0 {
          v.neg()
        } else {
          v
        },
        v.hi * FAST_PATH_ERROR,
        want,
      )
    }
  }
  inspect(tally[1], content="0")
  inspect(tally[0], content="107")
}

///|
test "the fast and slow paths of asin, acos and atan2 agree on random arguments" {
  let rand = @random.Rand::chacha8(seed=b"correctly rounded arctangents!!!")
  let report = StringBuilder()
  let bits = (v : Double) => hex_bits(v.reinterpret_as_uint64())
  let check = (call : String, fast : Double, slow : Double) => {
    if fast != slow {
      report.write_string("\{call}: fast \{bits(fast)}, slow \{bits(slow)}\n")
    }
  }
  for _ in 0..<300 {
    let u = random_double(rand, -26, -1)
    check("asin(\{bits(u)})", asin(u), asin_acos_slow(u, false))
    check("acos(\{bits(u)})", acos(u), asin_acos_slow(u, true))
    let y = random_double(rand, -40, 40)
    let x = random_double(rand, -40, 40)
    check("atan2(\{bits(y)}, \{bits(x)})", atan2(y, x), atan2_slow(y, x))
  }
  inspect(report.to_string(), content="")
}

///|
/// Random arguments of asin and the correctly rounded results, as bits.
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

///|
/// Arguments of asin whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.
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

///|
/// Random arguments of acos and the correctly rounded results, as bits.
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

///|
/// Arguments of acos whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.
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

///|
/// Random arguments of atan2 and the correctly rounded results, as bits.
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

///|
/// Arguments of atan2 whose results lie close to a midpoint between two doubles
/// (most within 2^-40 ulp), and the correctly rounded results.
let atan2_hard_cases : FixedArray[(UInt64, UInt64, UInt64)] = [
  (0x431123218657a940UL, 0x433cdcda25a11d0dUL, 0x3fc2dcbdb2fba200UL),
  (0x433fabb9938e24b7UL, 0xc33f6c828eb6789eUL, 0x4002d1789aa8829aUL),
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
  // Found by Codex: about 3.5e-34 ulp from the midpoint below pi/2.
  (0x467779e1aafd8c20UL, 0x43323642eb58361fUL, 0x3ff921fb54442d18UL),
]

///|
/// Arguments of asin at the boundaries of its code paths (the shortcut for
/// tiny arguments, +-1 and their neighbours, subnormals) and elsewhere of
/// interest, with the correctly rounded results.
let asin_boundary_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3e4fffffffffffffUL, 0x3e4fffffffffffffUL),
  (0x3e50000000000000UL, 0x3e50000000000000UL),
  (0x3e50000000000001UL, 0x3e50000000000001UL),
  (0x3e3fffffffffffffUL, 0x3e3fffffffffffffUL),
  (0x3e40000000000000UL, 0x3e40000000000000UL),
  (0x3e40000000000001UL, 0x3e40000000000001UL),
  (0x3fdfffffffffffffUL, 0x3fe0c152382d7365UL),
  (0x3fe0000000000000UL, 0x3fe0c152382d7366UL),
  (0x3fe0000000000001UL, 0x3fe0c152382d7367UL),
  (0x3fefffffffffffffUL, 0x3ff921fb50442d18UL),
  (0x3feffffffffffffeUL, 0x3ff921fb4e9c057fUL),
  (0x3ff0000000000000UL, 0x3ff921fb54442d18UL),
  (0x0000000000000001UL, 0x0000000000000001UL),
  (0x000fffffffffffffUL, 0x000fffffffffffffUL),
  (0x0010000000000000UL, 0x0010000000000000UL),
  (0x01a56e1fc2f8f359UL, 0x01a56e1fc2f8f359UL),
  (0x3fe6666666666666UL, 0x3fe8d00e692afd95UL),
  (0x3fe8000000000000UL, 0x3feb235315c680dcUL),
  (0x3f90000000000000UL, 0x3f90002aabdde94cUL),
  (0x3fef800000000000UL, 0x3ff64cf55148366fUL),
  (0x3fefff2e48e8a71eUL, 0x3ff8e80e1a01556aUL),
  (0xbe4fffffffffffffUL, 0xbe4fffffffffffffUL),
  (0xbe50000000000000UL, 0xbe50000000000000UL),
  (0xbe50000000000001UL, 0xbe50000000000001UL),
  (0xbe3fffffffffffffUL, 0xbe3fffffffffffffUL),
  (0xbe40000000000000UL, 0xbe40000000000000UL),
  (0xbe40000000000001UL, 0xbe40000000000001UL),
  (0xbfdfffffffffffffUL, 0xbfe0c152382d7365UL),
  (0xbfe0000000000000UL, 0xbfe0c152382d7366UL),
  (0xbfe0000000000001UL, 0xbfe0c152382d7367UL),
  (0xbfefffffffffffffUL, 0xbff921fb50442d18UL),
  (0xbfeffffffffffffeUL, 0xbff921fb4e9c057fUL),
  (0xbff0000000000000UL, 0xbff921fb54442d18UL),
  (0x8000000000000001UL, 0x8000000000000001UL),
  (0x800fffffffffffffUL, 0x800fffffffffffffUL),
  (0x8010000000000000UL, 0x8010000000000000UL),
  (0x81a56e1fc2f8f359UL, 0x81a56e1fc2f8f359UL),
  (0xbfe6666666666666UL, 0xbfe8d00e692afd95UL),
  (0xbfe8000000000000UL, 0xbfeb235315c680dcUL),
  (0xbf90000000000000UL, 0xbf90002aabdde94cUL),
  (0xbfef800000000000UL, 0xbff64cf55148366fUL),
  (0xbfefff2e48e8a71eUL, 0xbff8e80e1a01556aUL),
]

///|
/// Arguments of acos at the boundaries of its code paths (+-1 and their
/// neighbours) and elsewhere of interest (tiny and subnormal arguments), with the correctly rounded results. `acos(-0.7)` is one where
/// fdlibm (`@math.acos` on native and Wasm) is an ulp off.
let acos_boundary_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3e4fffffffffffffUL, 0x3ff921fb50442d18UL),
  (0x3e50000000000000UL, 0x3ff921fb50442d18UL),
  (0x3e50000000000001UL, 0x3ff921fb50442d18UL),
  (0x3e3fffffffffffffUL, 0x3ff921fb52442d18UL),
  (0x3e40000000000000UL, 0x3ff921fb52442d18UL),
  (0x3e40000000000001UL, 0x3ff921fb52442d18UL),
  (0x3fdfffffffffffffUL, 0x3ff0c152382d7366UL),
  (0x3fe0000000000000UL, 0x3ff0c152382d7366UL),
  (0x3fe0000000000001UL, 0x3ff0c152382d7365UL),
  (0x3fefffffffffffffUL, 0x3e50000000000000UL),
  (0x3feffffffffffffeUL, 0x3e56a09e667f3bcdUL),
  (0x3ff0000000000000UL, 0x0000000000000000UL),
  (0x0000000000000001UL, 0x3ff921fb54442d18UL),
  (0x000fffffffffffffUL, 0x3ff921fb54442d18UL),
  (0x0010000000000000UL, 0x3ff921fb54442d18UL),
  (0x01a56e1fc2f8f359UL, 0x3ff921fb54442d18UL),
  (0x3fe6666666666666UL, 0x3fe973e83f5d5c9bUL),
  (0x3fe8000000000000UL, 0x3fe720a392c1d955UL),
  (0x3f90000000000000UL, 0x3ff8e1faa994b573UL),
  (0x3fef800000000000UL, 0x3fc6a83017dfb54eUL),
  (0x3fefff2e48e8a71eUL, 0x3f8cf69d216bd74bUL),
  (0xbe4fffffffffffffUL, 0x3ff921fb58442d18UL),
  (0xbe50000000000000UL, 0x3ff921fb58442d18UL),
  (0xbe50000000000001UL, 0x3ff921fb58442d18UL),
  (0xbe3fffffffffffffUL, 0x3ff921fb56442d18UL),
  (0xbe40000000000000UL, 0x3ff921fb56442d18UL),
  (0xbe40000000000001UL, 0x3ff921fb56442d18UL),
  (0xbfdfffffffffffffUL, 0x4000c152382d7365UL),
  (0xbfe0000000000000UL, 0x4000c152382d7366UL),
  (0xbfe0000000000001UL, 0x4000c152382d7366UL),
  (0xbfefffffffffffffUL, 0x400921fb52442d18UL),
  (0xbfeffffffffffffeUL, 0x400921fb5170194bUL),
  (0xbff0000000000000UL, 0x400921fb54442d18UL),
  (0x8000000000000001UL, 0x3ff921fb54442d18UL),
  (0x800fffffffffffffUL, 0x3ff921fb54442d18UL),
  (0x8010000000000000UL, 0x3ff921fb54442d18UL),
  (0x81a56e1fc2f8f359UL, 0x3ff921fb54442d18UL),
  (0xbfe6666666666666UL, 0x4002c501446cd5f1UL),
  (0xbfe8000000000000UL, 0x400359d26f93b6c3UL),
  (0xbf90000000000000UL, 0x3ff961fbfef3a4bdUL),
  (0xbfef800000000000UL, 0x4007b77852c631c3UL),
  (0xbfefff2e48e8a71eUL, 0x40090504b722c141UL),
]

///|
/// Arguments of atan2 at the boundaries of its code paths, with the
/// correctly rounded results: quotients halfway between subnormals (and the
/// largest subnormal), the tiny-angle threshold `|y| = x 2^-61`, `|y|` near
/// `|x|` in every quadrant, and widely separated exponents.
let atan2_boundary_cases : FixedArray[(UInt64, UInt64, UInt64)] = [
  (0x0000000000000001UL, 0x4000000000000000UL, 0x0000000000000000UL),
  (0x8000000000000001UL, 0x4000000000000000UL, 0x8000000000000000UL),
  (0x0000000000000003UL, 0x4000000000000000UL, 0x0000000000000001UL),
  (0x8000000000000003UL, 0x4000000000000000UL, 0x8000000000000001UL),
  (0x0000000000000007UL, 0x4000000000000000UL, 0x0000000000000003UL),
  (0x8000000000000007UL, 0x4000000000000000UL, 0x8000000000000003UL),
  (0x001fffffffffffffUL, 0x4000000000000000UL, 0x000fffffffffffffUL),
  (0x801fffffffffffffUL, 0x4000000000000000UL, 0x800fffffffffffffUL),
  (0x3c1fffffffffffffUL, 0x3ff0000000000000UL, 0x3c1fffffffffffffUL),
  (0x3c20000000000000UL, 0x3ff0000000000000UL, 0x3c20000000000000UL),
  (0x3c20000000000001UL, 0x3ff0000000000000UL, 0x3c20000000000001UL),
  (0x3fefffffffffffffUL, 0x3ff0000000000000UL, 0x3fe921fb54442d18UL),
  (0x3ff0000000000000UL, 0x3ff0000000000000UL, 0x3fe921fb54442d18UL),
  (0x3ff0000000000001UL, 0x3ff0000000000000UL, 0x3fe921fb54442d19UL),
  (0x3fe8000000000000UL, 0x3ff0000000000000UL, 0x3fe4978fa3269ee1UL),
  (0x3f90000000000000UL, 0x3ff0000000000000UL, 0x3f8fff555bbb729bUL),
  (0x3fef800000000000UL, 0x3ff0000000000000UL, 0x3fe8e17aa99cc05eUL),
  (0x3fefffffffffffffUL, 0xbff0000000000000UL, 0x4002d97c7f3321d2UL),
  (0x3ff0000000000000UL, 0xbff0000000000000UL, 0x4002d97c7f3321d2UL),
  (0x3ff0000000000001UL, 0xbff0000000000000UL, 0x4002d97c7f3321d2UL),
  (0x3fe8000000000000UL, 0xbff0000000000000UL, 0x4003fc176b7a8560UL),
  (0x3f90000000000000UL, 0xbff0000000000000UL, 0x400901fbfee871a6UL),
  (0x3fef800000000000UL, 0xbff0000000000000UL, 0x4002e99ca9dcfd01UL),
  (0x01a56e1fc2f8f359UL, 0x7e37e43c8800759cUL, 0x0000000000000000UL),
  (0x7e37e43c8800759cUL, 0x01a56e1fc2f8f359UL, 0x3ff921fb54442d18UL),
  (0x01a56e1fc2f8f359UL, 0xfe37e43c8800759cUL, 0x400921fb54442d18UL),
  (0x0170000000000000UL, 0xbff0000000000000UL, 0x400921fb54442d18UL),
  (0x7fefffffffffffffUL, 0x7fefffffffffffffUL, 0x3fe921fb54442d18UL),
  (0x0000000000000001UL, 0x0000000000000001UL, 0x3fe921fb54442d18UL),
  (0x0000000000000001UL, 0x8000000000000001UL, 0x4002d97c7f3321d2UL),
  (0xbc1fffffffffffffUL, 0x3ff0000000000000UL, 0xbc1fffffffffffffUL),
  (0xbc20000000000000UL, 0x3ff0000000000000UL, 0xbc20000000000000UL),
  (0xbc20000000000001UL, 0x3ff0000000000000UL, 0xbc20000000000001UL),
  (0xbfefffffffffffffUL, 0x3ff0000000000000UL, 0xbfe921fb54442d18UL),
  (0xbff0000000000000UL, 0x3ff0000000000000UL, 0xbfe921fb54442d18UL),
  (0xbff0000000000001UL, 0x3ff0000000000000UL, 0xbfe921fb54442d19UL),
  (0xbfe8000000000000UL, 0x3ff0000000000000UL, 0xbfe4978fa3269ee1UL),
  (0xbf90000000000000UL, 0x3ff0000000000000UL, 0xbf8fff555bbb729bUL),
  (0xbfef800000000000UL, 0x3ff0000000000000UL, 0xbfe8e17aa99cc05eUL),
  (0xbfefffffffffffffUL, 0xbff0000000000000UL, 0xc002d97c7f3321d2UL),
  (0xbff0000000000000UL, 0xbff0000000000000UL, 0xc002d97c7f3321d2UL),
  (0xbff0000000000001UL, 0xbff0000000000000UL, 0xc002d97c7f3321d2UL),
  (0xbfe8000000000000UL, 0xbff0000000000000UL, 0xc003fc176b7a8560UL),
  (0xbf90000000000000UL, 0xbff0000000000000UL, 0xc00901fbfee871a6UL),
  (0xbfef800000000000UL, 0xbff0000000000000UL, 0xc002e99ca9dcfd01UL),
  (0x81a56e1fc2f8f359UL, 0x7e37e43c8800759cUL, 0x8000000000000000UL),
  (0xfe37e43c8800759cUL, 0x01a56e1fc2f8f359UL, 0xbff921fb54442d18UL),
  (0x81a56e1fc2f8f359UL, 0xfe37e43c8800759cUL, 0xc00921fb54442d18UL),
  (0x8170000000000000UL, 0xbff0000000000000UL, 0xc00921fb54442d18UL),
  (0xffefffffffffffffUL, 0x7fefffffffffffffUL, 0xbfe921fb54442d18UL),
  (0x8000000000000001UL, 0x0000000000000001UL, 0xbfe921fb54442d18UL),
  (0x8000000000000001UL, 0x8000000000000001UL, 0xc002d97c7f3321d2UL),
]

///|
test "the slow paths of asin, acos and atan2 go on past 1040 bits" {
  // Start at 2048 bits, beyond the last precision of sin and cos and the
  // table of pi, as an argument would that none of those decide.
  let tiny = (y : Double, x : Double) => x > 0.0 && y.abs() < x * 0x1.0p-61
  let slow_atan2 = (y : Double, x : Double) => {
    if tiny(y, x) {
      atan2(y, x)
    } else {
      atan2_slow_from(y, x, 2048)
    }
  }
  let slow_asin_acos = (x : Double, cosine : Bool) => {
    if x.abs() == 1.0 {
      if cosine {
        acos(x)
      } else {
        asin(x)
      }
    } else {
      asin_acos_slow_from(x, cosine, 2048)
    }
  }
  inspect(check_binary(atan2_hard_cases, slow_atan2), content="")
  inspect(
    check_unary(asin_hard_cases, x => slow_asin_acos(x, false)),
    content="",
  )
  inspect(
    check_unary(acos_hard_cases, x => slow_asin_acos(x, true)),
    content="",
  )
}

///|
test "big_pi beyond its table" {
  // Machin's formula, within 2 units, against the table's floor(pi 2^1150).
  inspect((big_pi(1500) >> 350) - big_pi(1150), content="0")
  inspect((big_pi(4000) >> 2850) - big_pi(1150), content="0")
}

///|
test "big_isqrt" {
  // The slow paths never take the root of 0 (|x| < 1 for asin and acos),
  // but the guard keeps the iteration from dividing by zero.
  inspect(big_isqrt(big(0)), content="0")
  inspect(big_isqrt(big(1)), content="1")
  inspect(big_isqrt(big(15)), content="3")
  inspect(big_isqrt(big(16)), content="4")
  inspect(
    big_isqrt((big(1) << 200) - big(1)),
    content="1267650600228229401496703205375",
  )
  inspect(big_isqrt(big(1) << 200), content="1267650600228229401496703205376")
}
