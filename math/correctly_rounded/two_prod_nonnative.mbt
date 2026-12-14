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
/// The exact product of two doubles (Dekker), for operands far from overflow
/// and underflow. These backends have no fused multiply-add instruction, and
/// Dekker's split is cheaper than the software `Double::fma`.
fn two_prod(a : Double, b : Double) -> DD {
  let p = a * b
  let ta = 134217729.0 * a
  let ah = ta - (ta - a)
  let al = a - ah
  let tb = 134217729.0 * b
  let bh = tb - (tb - b)
  let bl = b - bh
  { hi: p, lo: ah * bh - p + ah * bl + al * bh + al * bl, }
}
