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

///|
/// Returns `self * factor + addend` computed with a single rounding: the
/// fused multiply-add of IEEE 754.
///
/// The product is not rounded before the addition, so the result is the
/// exact value of `self * factor + addend` rounded to the nearest double
/// (ties to even). Computing `self * factor + addend` with the ordinary
/// operators rounds twice and can differ in the last bit, or lose the whole
/// result when the sum cancels. Infinities, NaN and signed zeros follow
/// IEEE 754: for example `0.0.fma(@double.infinity, 1.0)` is NaN.
///
/// The native backends call the C library's `fma`, which uses the processor's
/// instruction where there is one. The other backends, which have no such
/// instruction, compute it exactly in integer arithmetic, so they are slower
/// than a multiplication and an addition but give the same result.
///
/// Example:
///
/// ```mbt check
/// test {
///   inspect(2.0.fma(3.0, 1.0), content="7")
///   // The rounding error of a product, which `a * a - a * a` loses.
///   let a = 1.0 + 0x1.0p-30
///   inspect(a * a - a * a, content="0")
///   inspect(a.fma(a, -(a * a)), content="8.673617379884035e-19")
///   // One rounding instead of two.
///   let x = 1.0 + 0x1.0p-52
///   let y = 1.0 - 0x1.0p-53
///   inspect(x * y - 1.0, content="0")
///   inspect(x.fma(y, -1.0), content="1.1102230246251563e-16")
/// }
/// ```
pub fn Double::fma(self : Double, factor : Double, addend : Double) -> Double {
  fused_multiply_add(self, factor, addend)
}
