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
const PCG_MUL_HI : UInt64 = 2549297995355413924UL

///|
const PCG_MUL_LO : UInt64 = 4865540595714422341UL

///|
const PCG_INC_HI : UInt64 = 6364136223846793005UL

///|
const PCG_INC_LO : UInt64 = 1442695040888963407UL

///|
const PCG_CHEAP_MUL : UInt64 = 0xda942042e4dd58b5UL

///|
/// Internal 128-bit PCG-DXSM pseudo-random number generator matching Go's
/// `math/rand/v2.PCG`.
priv struct PCG {
  mut hi : UInt64
  mut lo : UInt64
}

///|
impl Source for PCG with fn next(self : PCG) -> UInt64 {
  // state = state * mul + inc (modulo 2^128)
  let prod = umul128(self.lo, PCG_MUL_LO)
  let mut hi = prod.hi + self.hi * PCG_MUL_LO + self.lo * PCG_MUL_HI
  let lo = prod.lo + PCG_INC_LO
  if lo < prod.lo {
    hi += 1UL
  }
  hi += PCG_INC_HI
  self.lo = lo
  self.hi = hi
  // DXSM ("double xorshift multiply") output permutation
  let mut x = hi
  x = x ^ (x >> 32)
  x = x * PCG_CHEAP_MUL
  x = x ^ (x >> 48)
  x = x * (lo | 1UL)
  x
}

///|
/// Creates a new `Rand` generator backed by a 128-bit PCG-DXSM source seeded
/// with `seed1` and `seed2`, matching Go's `math/rand/v2.NewPCG`.
///
/// `PCG` has compact state (16 bytes) and is well suited for simulations,
/// games, and reproducible testing. It is not suitable for security-sensitive
/// randomness; use `@env.rand` and handle `None` explicitly when cryptographic
/// unpredictability is required.
///
/// # Example
/// ```mbt check
/// test {
///   let r = @random.Rand::pcg(1UL, 2UL)
///   inspect(r.uint64(), content="14192431797130687760")
/// }
/// ```
pub fn Rand::pcg(seed1 : UInt64, seed2 : UInt64) -> Rand {
  let pcg : PCG = { hi: seed1, lo: seed2, }
  { source: pcg as &Source, }
}
