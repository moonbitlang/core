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
test "Rand::pcg matches Go math/rand/v2 reference sequence for seed (1, 2)" {
  let r = @random.Rand::pcg(1UL, 2UL)
  // Exact reference sequence from Go's math/rand/v2 TestPCG.
  let expected : ReadOnlyArray[UInt64] = [
    0xc4f5a58656eef510UL, 0x9dcec3ad077dec6cUL, 0xc8d04605312f8088UL, 0xcbedc0dcb63ac19aUL,
    0x3bf98798cae97950UL, 0x0a8c6d7f8d485abcUL, 0x7ffa3780429cd279UL, 0x730ad2626b1c2f8eUL,
    0x21ff2330f4a0ad99UL, 0x2f0901a1947094b0UL, 0xa9735a3cfbe36cefUL, 0x71ddb0a01a12c84aUL,
    0xf0e53e77a78453bbUL, 0x1f173e9663be1e9dUL, 0x657651da3ac4115eUL, 0xc8987376b65a157bUL,
    0xbb17008f5fca28e7UL, 0x8232bd645f29ed22UL, 0x12be8f07ad14c539UL, 0x54908a48e8e4736eUL,
  ]
  for i, want in expected {
    @test.assert_eq(r.uint64(), want, msg="PCG draw #\{i}")
  }
}

///|
test "Rand::pcg handles zero and max seeds including carry propagation" {
  // Reference values verified against Go 1.23 math/rand/v2.NewPCG.
  let zero = @random.Rand::pcg(0UL, 0UL)
  inspect(zero.uint64(), content="4107282207882862730")
  inspect(zero.uint64(), content="12464933722704884221")
  let max = @random.Rand::pcg(0xffffffffffffffffUL, 0xffffffffffffffffUL)
  inspect(max.uint64(), content="12052289606655298394")
  inspect(max.uint64(), content="17828373617109055061")
}

///|
test "Rand::pcg is reproducible and distinct across seeds" {
  let r1 = @random.Rand::pcg(42UL, 99UL)
  let r2 = @random.Rand::pcg(42UL, 99UL)
  let r3 = @random.Rand::pcg(42UL, 100UL)
  let s1 = [r1.uint64(), r1.int(limit=100).to_uint64(), r1.uint64()]
  let s2 = [r2.uint64(), r2.int(limit=100).to_uint64(), r2.uint64()]
  let s3 = [r3.uint64(), r3.int(limit=100).to_uint64(), r3.uint64()]
  @test.assert_eq(s1, s2)
  @test.assert_not_eq(s1, s3)
}

///|
test "Rand::pcg works with sampling and permutation methods" {
  let r = @random.Rand::pcg(1UL, 2UL)
  inspect(r.int(limit=100) is (0..<100), content="true")
  let d = r.double()
  inspect(d >= 0.0 && d < 1.0, content="true")
  let p = r.permutation(length=5)
  p.sort()
  @debug.debug_inspect(p, content="[0, 1, 2, 3, 4]")
}
