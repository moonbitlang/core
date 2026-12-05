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
test "Sha3::reset zeroes all 25 internal Keccak lanes and restores invariants" {
  let h = Sha3::new256()
  h.update(b"secret key material that should not linger in Keccak state")
  @test.assert_eq(h.sponge.pos, 58)
  @test.assert_eq(h.sponge.squeezing, false)
  let mut nonzero = 0
  for i in 0..<STATE_LANES {
    if h.sponge.state[i] != 0UL {
      nonzero += 1
    }
  }
  @test.assert_eq(nonzero > 0, true)
  h.reset()
  @test.assert_eq(h.sponge.pos, 0)
  @test.assert_eq(h.sponge.squeezing, false)
  for i in 0..<STATE_LANES {
    @test.assert_eq(h.sponge.state[i], 0UL)
  }
}

///|
test "Shake::reset zeroes all 25 internal lanes after squeezing" {
  let x = Shake::new256()
  x.update(b"secret input")
  ignore(x.read(200))
  @test.assert_eq(x.sponge.squeezing, true)
  x.reset()
  @test.assert_eq(x.sponge.pos, 0)
  @test.assert_eq(x.sponge.squeezing, false)
  for i in 0..<STATE_LANES {
    @test.assert_eq(x.sponge.state[i], 0UL)
  }
}

///|
test "Sha3::finish does not mutate internal sponge state" {
  let h = Sha3::new512()
  h.update(Bytes::make(71, b'z'))
  let snapshot = h.sponge.state.copy()
  let _ = h.finish()
  @test.assert_eq(h.sponge.pos, 71)
  @test.assert_eq(h.sponge.squeezing, false)
  for i in 0..<STATE_LANES {
    @test.assert_eq(h.sponge.state[i], snapshot[i])
  }
}

///|
test "Shake exact rate-boundary squeezing maintains pos == rate invariant" {
  let x = Shake::new128()
  x.update(b"abc")
  let _ = x.read(RATE_SHAKE128)
  @test.assert_eq(x.sponge.squeezing, true)
  @test.assert_eq(x.sponge.pos, RATE_SHAKE128)
  let _ = x.read(0)
  @test.assert_eq(x.sponge.pos, RATE_SHAKE128)
  let _ = x.read(1)
  @test.assert_eq(x.sponge.pos, 1)
}
