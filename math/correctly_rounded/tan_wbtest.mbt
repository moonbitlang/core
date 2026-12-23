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
test "tan is correctly rounded on random, hard and boundary arguments" {
  inspect(check_unary(tan_random_cases, tan), content="")
  inspect(check_unary(tan_hard_cases, tan), content="")
  inspect(check_unary(tan_boundary_cases, tan), content="")
}

///|
test "atan is correctly rounded" {
  inspect(check_unary(atan_cases, atan), content="")
}

///|
test "the slow path of tan agrees on random, hard and boundary arguments" {
  // The slow path takes |x| >= 2^-27; tan answers below that directly.
  let slow = (x : Double) => {
    if !x.is_finite() || x.abs() < 0x1.0p-27 {
      tan(x)
    } else {
      tan_slow(x)
    }
  }
  for cases in [tan_random_cases, tan_hard_cases, tan_boundary_cases] {
    inspect(check_unary(cases, slow), content="")
  }
}

///|
test "the fast path of tan defers on hard arguments" {
  let tally = FixedArray::make(2, 0)
  let mut none = 0
  for case in tan_hard_cases {
    let (x, want) = case
    match tan_dd(x.reinterpret_as_double()) {
      Some((t, bound)) => tally_fast_path(tally, t, bound, want)
      None => none += 1
    }
  }
  inspect(tally[1], content="0")
  inspect(tally[0], content="58")
  inspect(none, content="0")
}

///|
test "the fast and slow paths of tan agree on random arguments" {
  let rand = @random.Rand::chacha8(seed=b"correctly rounded tangent seed!!")
  let report = StringBuilder()
  // Compare the fast path itself, not tan, which would fall back to the
  // slow path, and count what it decides.
  let mut decided = 0
  for i in 0..<300 {
    let x = random_double(rand, -27, if i % 3 == 0 { 1023 } else { 8 })
    guard tan_dd(x) is Some((t, bound)) else { continue }
    let fast = t.round_within(bound)
    if fast.is_nan() {
      continue
    }
    decided += 1
    let slow = tan_slow(x)
    if fast.reinterpret_as_uint64() != slow.reinterpret_as_uint64() {
      report.write_string(
        "tan(\{hex_bits(x.reinterpret_as_uint64())}): fast \{hex_bits(fast.reinterpret_as_uint64())}, slow \{hex_bits(slow.reinterpret_as_uint64())}\n",
      )
    }
  }
  inspect(report.to_string(), content="")
  inspect(decided, content="300")
}

///|
test "tan is odd" {
  let rand = @random.Rand::chacha8(seed=b"the tangent is an odd function!!")
  for _ in 0..<200 {
    let x = random_double(rand, -30, 60)
    assert_true(
      tan(-x).reinterpret_as_uint64() == (-tan(x)).reinterpret_as_uint64(),
    )
  }
}

///|
/// Random arguments of tan and the correctly rounded results.
let tan_random_cases : FixedArray[(UInt64, UInt64)] = [
  (0xc05448b88d06ae39UL, 0x3fe367ff10619d6cUL),
  (0x77bc1d61fe763f18UL, 0xbff8aaacc6417e66UL),
  (0xbfedbc4d257763e2UL, 0xbff56b78f5605b13UL),
  (0x401c87f095c1ea61UL, 0x3ff2328dd8d9e4c5UL),
  (0xe60cb45dd6f68a76UL, 0xc005dcec7b030dcdUL),
  (0xa11543dbc1832ff1UL, 0xa11543dbc1832ff1UL),
  (0x401bd7ada9dbae63UL, 0x3fe9bdea1c06554dUL),
  (0xbfcb578012ec6b93UL, 0xbfcbc3f0324889d2UL),
  (0xc785d0fc0bc4f76cUL, 0x3fdfcf1833048183UL),
  (0x6af895c35071cfceUL, 0x401811aefeddb084UL),
  (0xbfe91198496ac992UL, 0xbfefdf4aa759be9fUL),
  (0x40fa8420ccf6ed71UL, 0xbffec30d08564a47UL),
  (0x58126e079f57af58UL, 0x3fee64cbdf0ed6bfUL),
  (0x07ef1d1b9686badeUL, 0x07ef1d1b9686badeUL),
  (0xc01f2209abfd8314UL, 0xc02c39879d1c7ae4UL),
  (0xbff5316c1d56728aUL, 0xc00fd4a397d69b77UL),
  (0xc017e33320426490UL, 0x3fd497ee8ac22535UL),
  (0xbf62c9dce4e16cd2UL, 0xbf62c9df0d975bd9UL),
  (0xc1b17de6533cab83UL, 0xbffb5269064c4a75UL),
  (0x411e8bd02b4615d2UL, 0xbfce7cd6d627d8b3UL),
  (0xc0115e00b4ceabaaUL, 0xc00496fee00f36ccUL),
  (0x5b2fbd09ea59e4f1UL, 0xc0320eeefd24e5d0UL),
  (0xc0ea69e518184500UL, 0xbfb34f7d8efbc8d7UL),
  (0x4012ccdea8dabd10UL, 0x40544a2eefd16c61UL),
  (0xc0201adf1ad9b343UL, 0x4013e2b5d0fe4f00UL),
  (0x2e0ed391a02acbc0UL, 0x2e0ed391a02acbc0UL),
  (0x9ea0616acc80a245UL, 0x9ea0616acc80a245UL),
  (0xc016059e49d1e9afUL, 0x3fef82d01d1a4e73UL),
  (0xe08b9bc96b49a5eeUL, 0xbfe9424355d8770bUL),
  (0x3e45ae59fce75ab0UL, 0x3e45ae59fce75ab0UL),
  (0x401bfaf8eb81fc37UL, 0x3feb9c6fc95d7ac5UL),
  (0x40058289b4a5a291UL, 0xbfdf241d145a6537UL),
  (0x8000000000000002UL, 0x8000000000000002UL),
  (0xc197f2b155b0c1f2UL, 0xbff30c490ade7fc6UL),
  (0xc0021964b124ad12UL, 0x3ff352a7d3558d29UL),
  (0x08fe613af9eebdfaUL, 0x08fe613af9eebdfaUL),
  (0x3f44b644b43c2a80UL, 0x3f44b644e2830c0cUL),
  (0xd555ba8efec07caaUL, 0xbffaa11190a221bcUL),
  (0xbda62b49d3d1665cUL, 0xbda62b49d3d1665cUL),
  (0xbffe57ee38e40dfdUL, 0x4007b0a3ed58305cUL),
  (0x565092431f0cbe78UL, 0x3ff33e251ba59c93UL),
  (0x44eefc947b194424UL, 0xbfddc973a96db381UL),
  (0x3e92bc33aa21d2b4UL, 0x3e92bc33aa21d33dUL),
  (0xc00a3d8af25fd03eUL, 0xbfc1d63131dd7c15UL),
  (0xf337412ea4bdfacfUL, 0xbfd76a1cf397faa7UL),
  (0x3ffb68dd7365f43aUL, 0xc01beb25d0d9df2eUL),
  (0x41b5169de60690dcUL, 0x40092ce0b9ba62e2UL),
  (0xfe88d3f7dc721310UL, 0x3fd1b5c539d50639UL),
  (0xc017859dc18a94eaUL, 0x3fdb4343013bdfbdUL),
  (0xc0e21b30fd5d5a38UL, 0xc00e52616e5b9c5cUL),
  (0x6c0d6aab5e15a2caUL, 0xbff953d5a1781a3bUL),
  (0x3f42022a4694e5efUL, 0x3f42022a64ffdd84UL),
  (0x3fe151372575d758UL, 0x3fe33b7f8816bc39UL),
  (0xbecfb23452c1adaaUL, 0xbecfb23452c25384UL),
  (0x89ae49a76feddc20UL, 0x89ae49a76feddc20UL),
  (0xcbe26979b7476c4cUL, 0x3fe73dea3dc9789cUL),
  (0x401f418b59351e48UL, 0x403900d4dccd49e5UL),
  (0xcb70fabe296c61aeUL, 0x3fef2ab18b9a6096UL),
  (0x4021b2a9d4e3f4c3UL, 0xbfe4c666f21f7140UL),
  (0x85bd96863420f795UL, 0x85bd96863420f795UL),
  (0xf4825d135f2a2954UL, 0x4010cf1235e057f1UL),
  (0xc0228031bdee9f9fUL, 0x3fc68d56e71a3b72UL),
  (0x40090c2de5262833UL, 0xbf85cda518ff3bedUL),
  (0x3ffef0018c69c6c9UL, 0xc005132104acb920UL),
  (0x406f1682a0ae37eeUL, 0x3fe238a3b9cc45e4UL),
  (0x768c85308a6eeee5UL, 0x3fe6b417338ba024UL),
  (0x203394ace3a5d880UL, 0x203394ace3a5d880UL),
  (0xbf75b7e8b735678cUL, 0xbf75b7f60e054481UL),
  (0x842c326e628a3042UL, 0x842c326e628a3042UL),
  (0x4020968b4a0434e4UL, 0xc000fda90406f44bUL),
  (0x3e751154fde59becUL, 0x3e751154fde59bf8UL),
  (0x4010c19940a840f1UL, 0x3ffbbaebf8a50d7dUL),
  (0x4014c7b832a7020aUL, 0xbffe890b2a0ce5abUL),
  (0x4a174c4cabf7245eUL, 0x3fe3644cee82af16UL),
  (0x419e2238668c4934UL, 0x3ff37405e1782607UL),
  (0xc00cb1adb337410dUL, 0xbfde88e3740bd097UL),
  (0xbfa5f3eb4bdc9bc0UL, 0xbfa5f75d94a2dda2UL),
  (0xc01c6c640178bbe2UL, 0xbff13d426f528521UL),
  (0x623b9f40c991a714UL, 0xbffebcc852bf71c1UL),
  (0x21996e656c1cfd02UL, 0x21996e656c1cfd02UL),
  (0x4017b055eae1f832UL, 0xbfd8295ec15db3b7UL),
  (0xc171770b6396bc16UL, 0x3ff564461442a7d8UL),
  (0x8364d78f187a6bc8UL, 0x8364d78f187a6bc8UL),
  (0xc01c5eb054584c03UL, 0xbff0c880783b5aa7UL),
  (0x3ffe385dd6f2b12bUL, 0xc0084e6b12d43b73UL),
  (0xbe61321215f15ac4UL, 0xbe61321215f15ac6UL),
  (0xc92e50c1ab46ff8dUL, 0xc02b78b21e69ebf8UL),
  (0x4013d0290d504274UL, 0xc010484fe698e733UL),
  (0xbf236e02ed78869aUL, 0xbf236e02efdbc6b8UL),
  (0xe546760ae0fc9c64UL, 0x3fd88194184cb1beUL),
  (0x400b30a6e76315baUL, 0x3fd0d4c453238131UL),
  (0xc01ee395e52557a6UL, 0xc01e3073a10cbb2bUL),
  (0xad7202f08ccb3df8UL, 0xad7202f08ccb3df8UL),
  (0x269f6559082189efUL, 0x269f6559082189efUL),
  (0x401873f6a3d85848UL, 0xbfc5f6d199aeb90eUL),
  (0xbfdd1f71a1e868b4UL, 0xbfdf508d5db1b675UL),
  (0xbffa7327adba0b96UL, 0x40283dc01694800cUL),
  (0xc00b57cc15d8ccd0UL, 0xbfd2255204c4b5aaUL),
  (0x50140627b09e75aaUL, 0x405345498da63a35UL),
  (0xa6ada78592f2ef10UL, 0xa6ada78592f2ef10UL),
  (0xd6ace4c24abfa945UL, 0x3fccdaa879a076f5UL),
  (0x49f08d67fd81d3a4UL, 0x3fe704565f45f765UL),
  (0x9b4443461ed46300UL, 0x9b4443461ed46300UL),
  (0x4b27b5e4977e9386UL, 0xbff3eb80168ce935UL),
  (0x40b1dc4fb85cc698UL, 0x400c2ba4487ef848UL),
  (0x368d1d84e6d1e72eUL, 0x368d1d84e6d1e72eUL),
  (0x4500744c83567102UL, 0xbffeeb4d091f7a66UL),
  (0x40160194099ad775UL, 0xbfefc2b8d37c4b0bUL),
  (0x3f3e581d7b138e2aUL, 0x3f3e581d9f74e75eUL),
  (0x3f8b7708b1650a45UL, 0x3f8b77749abcb4e2UL),
  (0xbf7f0d04d383f156UL, 0xbf7f0d2bcf07a7d5UL),
  (0x46efc85f654b9f14UL, 0xbfe81adfb1f8b5d6UL),
  (0xc00d8f5507097430UL, 0xbfe3c4e3cfe2cb26UL),
  (0x3faa02db1e791de8UL, 0x3faa08972fffc180UL),
  (0x3fa5d9f757074206UL, 0x3fa5dd5d7391d796UL),
  (0x5be4f6221b575628UL, 0x3fa435af0bdccf16UL),
  (0x3f8f6814c67708dbUL, 0x3f8f68b6231d3593UL),
  (0xc19b9464ab48c589UL, 0xc00665c3f48d5429UL),
  (0x01efe8c67393b958UL, 0x01efe8c67393b958UL),
  (0xbe66196832113e22UL, 0xbe66196832113e26UL),
]

///|
/// Arguments of tan whose results lie close to a midpoint between two doubles
/// (within 2^-24 ulp; those near 2^-27, built for it, within 2^-50), and the
/// correctly rounded results.
let tan_hard_cases : FixedArray[(UInt64, UInt64)] = [
  // The hardest case of Lefevre, Ly and Zimmermann (ARITH 33, table VII),
  // about 2^-63 ulp from a midpoint.
  (0x6a8fe6e530194af6UL, 0x40140495343cd858UL),
  (0x62d23a57b6329c70UL, 0x3fc574855c6b648aUL),
  (0x408ee3f26d8b4fb8UL, 0xc0000bf2e732f608UL),
  (0x3ef9b6fbf7c932d4UL, 0x3ef9b6fbf7df56cbUL),
  (0x3f5f1c03046cb0d0UL, 0x3f5f1c0577aaa8b9UL),
  (0x3f2a832320f417b2UL, 0x3f2a832327050c11UL),
  (0x3fe536bb071c1bd8UL, 0x3fe8fc698ff9503bUL),
  (0x3f54d14ffefb9231UL, 0x3f54d150baefeba5UL),
  (0x6ec9a88af13b6a22UL, 0xbffe924afb7f2514UL),
  (0x421a59b491b078ceUL, 0xbffa8c8254433ea2UL),
  (0x3fdfd3293ddebce4UL, 0x3fe15e3e3087fce9UL),
  (0x7cc27be3d4b13224UL, 0xbf70bf8454625c57UL),
  (0x3fe73121745d4324UL, 0x3fec560924e01521UL),
  (0x3ef0fb30fbe6b923UL, 0x3ef0fb30fbed1961UL),
  (0x54250c9c22b9240cUL, 0x3ff3a1ef4ccb2afaUL),
  (0x6d5fad24cd3a59bcUL, 0xbfadf2e289135208UL),
  (0x3ff5a891756b7a01UL, 0x40122174e7b822d1UL),
  (0x3ffe1d01285aace8UL, 0xc008dd4b278abaadUL),
  (0x58ab8203bb80da06UL, 0x3feb6a30d38752cbUL),
  (0x40878b723fbc1f41UL, 0xbfe3aeee0bc06740UL),
  (0x415da11aa4605498UL, 0xc01f8a6f5f178b3eUL),
  (0x40901d58bca257ceUL, 0x3ff3ed4493b1ec86UL),
  (0x3eacb65112bd1875UL, 0x3eacb65112bd202aUL),
  (0x7d1270a3aa31161cUL, 0x3fe8e8a1db8de61cUL),
  (0x41c976412149c358UL, 0xbfd528bcf501d152UL),
  (0x3ff722637850ee23UL, 0x401fdbd638e38d1bUL),
  (0x3e4d12ed0af1a27eUL, 0x3e4d12ed0af1a27eUL),
  (0xbe4d12ed0af1a27eUL, 0xbe4d12ed0af1a27eUL),
  (0x3e4d12ed0af1a27fUL, 0x3e4d12ed0af1a280UL),
  (0xbe4d12ed0af1a27fUL, 0xbe4d12ed0af1a280UL),
  (0x3e5250bfe1b082f4UL, 0x3e5250bfe1b082f4UL),
  (0xbe5250bfe1b082f4UL, 0xbe5250bfe1b082f4UL),
  (0x3e5250bfe1b082f5UL, 0x3e5250bfe1b082f6UL),
  (0xbe5250bfe1b082f5UL, 0xbe5250bfe1b082f6UL),
  (0x3e5a6a58d55e307bUL, 0x3e5a6a58d55e307cUL),
  (0xbe5a6a58d55e307bUL, 0xbe5a6a58d55e307cUL),
  (0x3e5a6a58d55e307cUL, 0x3e5a6a58d55e307eUL),
  (0xbe5a6a58d55e307cUL, 0xbe5a6a58d55e307eUL),
  (0x3e5f51a62037e954UL, 0x3e5f51a62037e956UL),
  (0xbe5f51a62037e954UL, 0xbe5f51a62037e956UL),
  (0x3e5f51a62037e955UL, 0x3e5f51a62037e958UL),
  (0xbe5f51a62037e955UL, 0xbe5f51a62037e958UL),
  (0x3e60a402fcc79297UL, 0x3e60a402fcc79298UL),
  (0xbe60a402fcc79297UL, 0xbe60a402fcc79298UL),
  (0x3e60a402fcc79298UL, 0x3e60a402fcc7929aUL),
  (0xbe60a402fcc79298UL, 0xbe60a402fcc7929aUL),
  (0x3e63bacd6561ff5cUL, 0x3e63bacd6561ff5eUL),
  (0xbe63bacd6561ff5cUL, 0xbe63bacd6561ff5eUL),
  (0x3e63bacd6561ff5dUL, 0x3e63bacd6561ff60UL),
  (0xbe63bacd6561ff5dUL, 0xbe63bacd6561ff60UL),
  (0x3e661246d6ad9aecUL, 0x3e661246d6ad9aefUL),
  (0xbe661246d6ad9aecUL, 0xbe661246d6ad9aefUL),
  (0x3e67fffffffffffeUL, 0x3e68000000000002UL),
  (0xbe67fffffffffffeUL, 0xbe68000000000002UL),
  (0x3e69a907c24108e5UL, 0x3e69a907c24108ebUL),
  (0xbe69a907c24108e5UL, 0xbe69a907c24108ebUL),
  (0x3e6b2133770c88d3UL, 0x3e6b2133770c88d9UL),
  (0xbe6b2133770c88d3UL, 0xbe6b2133770c88d9UL),
]

///|
/// Arguments of tan at the edges of its branches: beside the poles and zeros,
/// at the shortcut and reduction thresholds, and extremes.
let tan_boundary_cases : FixedArray[(UInt64, UInt64)] = [
  (0x3ff921fb54442d17UL, 0x4329153d9443ed0bUL),
  (0x3ff921fb54442d18UL, 0x434d02967c31cdb5UL),
  (0x3ff921fb54442d19UL, 0xc33617a15494767aUL),
  (0x400921fb54442d17UL, 0xbcc469898cc51702UL),
  (0x400921fb54442d18UL, 0xbca1a62633145c07UL),
  (0x400921fb54442d19UL, 0x3cb72cece675d1fdUL),
  (0x4012d97c7f3321d1UL, 0x430a8410087262e4UL),
  (0x4012d97c7f3321d2UL, 0x4333570efd768923UL),
  (0x4012d97c7f3321d3UL, 0xc3142c0d64d5de51UL),
  (0x401921fb54442d17UL, 0xbcd469898cc51702UL),
  (0x401921fb54442d18UL, 0xbcb1a62633145c07UL),
  (0x401921fb54442d19UL, 0x3cc72cece675d1fdUL),
  (0x401f6a7a2955385dUL, 0x4307cc080f895856UL),
  (0x401f6a7a2955385eUL, 0x432735453027d7c4UL),
  (0x401f6a7a2955385fUL, 0xc3186aa4a3a127a4UL),
  (0x4022d97c7f3321d1UL, 0xbce34f272993d141UL),
  (0x4022d97c7f3321d2UL, 0xbcba79394c9e8a0aUL),
  (0x4022d97c7f3321d3UL, 0x3cd961b1acd85d7dUL),
  (0x4025fdbbe9bba774UL, 0x42f9c78eea78baa7UL),
  (0x4025fdbbe9bba775UL, 0x432093c3b4aebeb1UL),
  (0x4025fdbbe9bba776UL, 0xc30516ac96142185UL),
  (0x402921fb54442d17UL, 0xbce469898cc51702UL),
  (0x402921fb54442d18UL, 0xbcc1a62633145c07UL),
  (0x402921fb54442d19UL, 0x3cd72cece675d1fdUL),
  (0x3fe921fb54442d18UL, 0x3fefffffffffffffUL),
  (0x4002d97c7f3321d2UL, 0xbff0000000000001UL),
  (0x400f6a7a2955385eUL, 0x3feffffffffffffdUL),
  (0x4015fdbbe9bba775UL, 0xbff0000000000002UL),
  (0x3e3fffffffffffffUL, 0x3e3fffffffffffffUL),
  (0x3e40000000000000UL, 0x3e40000000000000UL),
  (0x3e40000000000001UL, 0x3e40000000000001UL),
  (0x416fffffffffffffUL, 0xbff3ea282860e7fcUL),
  (0x4170000000000000UL, 0xbff3ea28271a9beaUL),
  (0x4170000000000001UL, 0xbff3ea28248e03c7UL),
  (0x3e4fffffffffffffUL, 0x3e50000000000000UL),
  (0x3e50000000000000UL, 0x3e50000000000000UL),
  (0x3e50000000000001UL, 0x3e50000000000001UL),
  (0x7506ac5b262ca1feUL, 0xbfe8bd10d78f5f84UL),
  (0x7506ac5b262ca1ffUL, 0xc3bd9ba9a7975636UL),
  (0x7506ac5b262ca200UL, 0x3fe8bd10d78f5f84UL),
  (0x0000000000000000UL, 0x0000000000000000UL),
  (0x8000000000000000UL, 0x8000000000000000UL),
  (0x0000000000000001UL, 0x0000000000000001UL),
  (0x8000000000000001UL, 0x8000000000000001UL),
  (0x0010000000000000UL, 0x0010000000000000UL),
  (0x7fefffffffffffffUL, 0xbf74530cfe729484UL),
  (0xffefffffffffffffUL, 0x3f74530cfe729484UL),
  (0x4480f0cf064dd592UL, 0xbffa0f79c1b6b257UL),
  (0xc480f0cf064dd592UL, 0x3ffa0f79c1b6b257UL),
  (0x7e37e43c8800759cUL, 0x3ff6be411f37ac77UL),
  (0x7fe0000000000000UL, 0xbfe5ce6b4c0d02a3UL),
  // The double nearest a zero of tan, other than 0.
  (0x7516ac5b262ca1ffUL, 0x3c314ae72e6ba22fUL),
  (0xc00921fb54442d18UL, 0x3ca1a62633145c07UL),
]

///|
/// Random and boundary arguments of atan and the correctly rounded results.
let atan_cases : FixedArray[(UInt64, UInt64)] = [
  (0xcefddc4584c89726UL, 0xbff921fb54442d18UL),
  (0xbfacc39716cb0528UL, 0xbfacbbdba17ccf28UL),
  (0xc010baf24f498a88UL, 0xbff560b92e0055edUL),
  (0xbfe6a7cb29d6072eUL, 0xbfe3b6ca81547d62UL),
  (0x401f18e4b0345804UL, 0x3ff715fed77f4eabUL),
  (0xd6f378c7c4272f36UL, 0xbff921fb54442d18UL),
  (0x401f9f620469c5e0UL, 0x3ff71e9bb16f3d63UL),
  (0xef8352f8dd9b8eeeUL, 0xbff921fb54442d18UL),
  (0x4021efb0c2c5a4c0UL, 0x3ff75b220da389e2UL),
  (0x3f5560b5623ea5dcUL, 0x3f5560b496b4ef48UL),
  (0x7798055949e01a46UL, 0x3ff921fb54442d18UL),
  (0xbfc5fc003a5b6160UL, 0xbfc5c59eb38a6381UL),
  (0xfa3c381795ace6d4UL, 0xbff921fb54442d18UL),
  (0xc00f900dab5a2c22UL, 0xbff52935190a2598UL),
  (0x5a3fdda3192cad1cUL, 0x3ff921fb54442d18UL),
  (0xbff5e67d366f2cf6UL, 0xbfee1329400e89deUL),
  (0xc07edd825f07a389UL, 0xbff919b00a1bbe42UL),
  (0x41a0fa56c56e8336UL, 0x3ff921fb5261aa89UL),
  (0x3e66206880dd6314UL, 0x3e66206880dd6310UL),
  (0xc01c33e0954c0d74UL, 0xbff6e0e472752c06UL),
  (0x42493641b33f5d35UL, 0x3ff921fb5443dbddUL),
  (0xc10e996ac71c1290UL, 0xbff921f725644253UL),
  (0xbe6da99a7e1094e4UL, 0xbe6da99a7e1094dcUL),
  (0x078bdb54f9594426UL, 0x078bdb54f9594426UL),
  (0xb59d2558d725e562UL, 0xb59d2558d725e562UL),
  (0xbf8921a6a6aa7822UL, 0xbf892153fce405daUL),
  (0xc02211410a842a6fUL, 0xbff75e682a65b5adUL),
  (0xbfb8af4f994009d6UL, 0xbfb89bd592a7d449UL),
  (0xbe810f2f6ad0f07fUL, 0xbe810f2f6ad0f065UL),
  (0x414f848c37db3ac6UL, 0x3ff921fb13497e6eUL),
  (0xd724fc1205ac8064UL, 0xbff921fb54442d18UL),
  (0x4d0840769e2d383aUL, 0x3ff921fb54442d18UL),
  (0x41461485f220d5c7UL, 0x3ff921faf7836e21UL),
  (0xd205918b3a4dc066UL, 0xbff921fb54442d18UL),
  (0xe9b78ab33877317aUL, 0xbff921fb54442d18UL),
  (0xc083e158bbbbeedeUL, 0xbff91b8b0ff6c149UL),
  (0xbff4511a4684612cUL, 0xbfeceb2db61c244dUL),
  (0x9d9dabd23898c92eUL, 0x9d9dabd23898c92eUL),
  (0x3eaa68edd0416750UL, 0x3eaa68edd0416151UL),
  (0x118db323f77047b5UL, 0x118db323f77047b5UL),
  (0x5ab5ed9ba92fca1cUL, 0x3ff921fb54442d18UL),
  (0xc0105487c2af169aUL, 0xbff54a0f3d4f21b9UL),
  (0x40169e862096afcdUL, 0x3ff6550df6274891UL),
  (0xd30397ce09540912UL, 0xbff921fb54442d18UL),
  (0x3ef62048a8b21b56UL, 0x3ef62048a8a4009eUL),
  (0xdb27c85322057ad4UL, 0xbff921fb54442d18UL),
  (0x0cd92df8074440c2UL, 0x0cd92df8074440c2UL),
  (0x7de342f3d26d5f23UL, 0x3ff921fb54442d18UL),
  (0x6b05f6f1460cf2f9UL, 0x3ff921fb54442d18UL),
  (0x3314a635bb27924fUL, 0x3314a635bb27924fUL),
  (0xac80b23a81562f5aUL, 0xac80b23a81562f5aUL),
  (0x40e3437e58a77e1bUL, 0x3ff921e0c027a0b9UL),
  (0x61186b456aae1acaUL, 0x3ff921fb54442d18UL),
  (0x40199c012d326ce0UL, 0x3ff6a7582070c9dfUL),
  (0x3fe8fb5686213bc6UL, 0x3fe536102678518dUL),
  (0xc00779df4cf2d59dUL, 0xbff3e0ba8d9cd001UL),
  (0x8a2cf027ee92615eUL, 0x8a2cf027ee92615eUL),
  (0xc0072c13618ce6b4UL, 0xbff3d059b0d34378UL),
  (0xc01f4a1003851dd1UL, 0xbff7192d61a19e67UL),
  (0xbfd24820746b7aa8UL, 0xbfd1ceb8e2412f4dUL),
  (0x4006b1eff93d6f60UL, 0x3ff3b5d920f87829UL),
  (0x3fcc462cd0172f28UL, 0x3fcbd3c81005ebd1UL),
  (0xbef0731b18499fb8UL, 0xbef0731b1843d404UL),
  (0xc00354df93c7e99bUL, 0xbff2dad26fea8ae9UL),
  (0xb7bb59279fda2383UL, 0xb7bb59279fda2383UL),
  (0xd86b8b544fa0ebc2UL, 0xbff921fb54442d18UL),
  (0xbfa0b6324ef48fc0UL, 0xbfa0b4ad9e458217UL),
  (0x4167c4e555a2ce81UL, 0x3ff921fb3eb9cba5UL),
  (0xc1cecc38553f9f50UL, 0xbff921fb5401ad81UL),
  (0x4016ae4d31ab2592UL, 0x3ff656f6990df0b9UL),
  (0xc001634eebd6e8bcUL, 0xbff23bbc2d7c290fUL),
  (0xbe908fde1febad98UL, 0xbe908fde1febad39UL),
  (0x8cc0da8d69893438UL, 0x8cc0da8d69893438UL),
  (0x77a7b19565bde95eUL, 0x3ff921fb54442d18UL),
  (0x45142e257cfbe3b2UL, 0x3ff921fb54442d18UL),
  (0x9d1e909cfd7c4c03UL, 0x9d1e909cfd7c4c03UL),
  (0xf0a0fe72c75da7e5UL, 0xbff921fb54442d18UL),
  (0x4a0c8b6a8275b518UL, 0x3ff921fb54442d18UL),
  (0x70ae2fafefdbec46UL, 0x3ff921fb54442d18UL),
  (0xc151ffb546b9a5bfUL, 0xbff921fb1b5fb2b2UL),
  (0x3ff0000000000000UL, 0x3fe921fb54442d18UL),
  (0xbff0000000000000UL, 0xbfe921fb54442d18UL),
  (0x3c20000000000000UL, 0x3c20000000000000UL),
  (0x3c1fffffffffffffUL, 0x3c1fffffffffffffUL),
  (0x43c0000000000000UL, 0x3ff921fb54442d18UL),
  (0x7fe0000000000000UL, 0x3ff921fb54442d18UL),
  (0x0000000000000001UL, 0x0000000000000001UL),
  (0x8000000000000000UL, 0x8000000000000000UL),
  (0x3fe0000000000000UL, 0x3fddac670561bb4fUL),
  (0x4000000000000000UL, 0x3ff1b6e192ebbe44UL),
  (0x3ff0000000000001UL, 0x3fe921fb54442d19UL),
  (0x3fefffffffffffffUL, 0x3fe921fb54442d18UL),
]
