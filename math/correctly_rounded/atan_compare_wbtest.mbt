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

// asin, acos and atan2 against `@math`'s (see `compare_wbtest.mbt`).

///|
test "@math.asin, @math.acos and @math.atan2 are within an ulp of the correctly rounded functions" {
  let report = StringBuilder()
  let counts = FixedArray::make(3, 0)
  for x in bench_inputs(-10.0, 10.0) {
    let u = x / 10.0
    report_far(report, counts, 0, "asin", u.to_string(), asin(u), @math.asin(u))
    report_far(report, counts, 1, "acos", u.to_string(), acos(u), @math.acos(u))
  }
  let (ys, xs) = bench_pairs()
  for i in 0..<ys.length() {
    let y = ys[i]
    let x = xs[i]
    report_far(
      report,
      counts,
      2,
      "atan2",
      "\{y}, \{x}",
      atan2(y, x),
      @math.atan2(y, x),
    )
  }
  inspect(report.to_string(), content="")
}
