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
test "iter_count_with terminates for sub-0.093ns per iteration without Int32 overflow" {
  let calls : Array[Int32] = []
  let summary = iter_count_with(name="sub_ns", () => (), 1U, (_, k) => {
    calls.push(k)
    k.to_double() * 0.00005
  })
  for k in calls {
    assert_true(k > 0)
  }
  inspect(calls.length(), content="32")
  inspect(calls[0], content="1")
  inspect(calls[30], content="1073741824")
  inspect(calls[31], content="100000")
  @debug.debug_inspect(summary.name, content="Some(\"sub_ns\")")
  inspect(summary.runs, content="1")
  inspect(summary.batch_size, content="100000")
  assert_true(summary.mean.is_close(0.00005))
}

///|
test "iter_count_with handles zero elapsed time without infinite loop" {
  let calls : Array[Int32] = []
  let summary = iter_count_with(name="zero_timer", () => (), 2U, (_, k) => {
    calls.push(k)
    0.0
  })
  for k in calls {
    assert_true(k > 0)
  }
  inspect(calls.length(), content="33")
  inspect(calls[30], content="1073741824")
  inspect(calls[31], content="100000")
  inspect(calls[32], content="100000")
  inspect(summary.runs, content="2")
  inspect(summary.batch_size, content="100000")
  inspect(summary.mean, content="0")
  inspect(summary.std_dev_pct, content="0")
  inspect(summary.median_abs_dev_pct, content="0")
}

///|
test "iter_count_with continues past coarse zero readings until clock ticks" {
  let calls : Array[Int32] = []
  let summary = iter_count_with(() => (), 1U, (_, k) => {
    calls.push(k)
    if k < 1024 {
      0.0
    } else {
      k.to_double() * 0.5
    }
  })
  for k in calls {
    assert_true(k > 0)
  }
  // 0.5 us/iter exceeds 100000 us at 262144 (2^18) => 19 trial calls + 1 sample call
  inspect(calls.length(), content="20")
  inspect(calls[18], content="262144")
  inspect(calls[19], content="100000")
  inspect(summary.batch_size, content="100000")
  inspect(summary.mean, content="0.5")
}

///|
test "iter_count_with handles NaN and infinity elapsed safely" {
  let nan_calls : Array[Int32] = []
  let nan_summary = iter_count_with(() => (), 1U, (_, k) => {
    nan_calls.push(k)
    0.0 / 0.0
  })
  @debug.debug_inspect(nan_calls, content="[1, 1]")
  inspect(nan_summary.batch_size, content="1")
  inspect(nan_summary.runs, content="1")
  assert_true(nan_summary.mean.is_nan())

  let pos_inf_calls : Array[Int32] = []
  let pos_inf_summary = iter_count_with(() => (), 1U, (_, k) => {
    pos_inf_calls.push(k)
    1.0 / 0.0
  })
  @debug.debug_inspect(pos_inf_calls, content="[1, 1]")
  inspect(pos_inf_summary.batch_size, content="1")
  inspect(pos_inf_summary.runs, content="1")

  let neg_calls : Array[Int32] = []
  let neg_summary = iter_count_with(() => (), 1U, (_, k) => {
    neg_calls.push(k)
    -1.0
  })
  for k in neg_calls {
    assert_true(k > 0)
  }
  inspect(neg_calls.length(), content="32")
  inspect(neg_calls[30], content="1073741824")
  inspect(neg_calls[31], content="100000")
  inspect(neg_summary.batch_size, content="100000")
  inspect(neg_summary.runs, content="1")

  let neg_inf_calls : Array[Int32] = []
  let neg_inf_summary = iter_count_with(() => (), 1U, (_, k) => {
    neg_inf_calls.push(k)
    -1.0 / 0.0
  })
  for k in neg_inf_calls {
    assert_true(k > 0)
  }
  inspect(neg_inf_calls.length(), content="32")
  inspect(neg_inf_summary.batch_size, content="100000")
  inspect(neg_inf_summary.runs, content="1")
}

///|
test "iter_count_with preserves normal batch sizing for slow and medium tasks" {
  let slow_summary = iter_count_with(() => (), 1U, (_, k) => {
    k.to_double() * 200000.0
  })
  inspect(slow_summary.batch_size, content="1")
  inspect(slow_summary.mean, content="200000")

  let medium_summary = iter_count_with(() => (), 1U, (_, k) => {
    k.to_double() * 10.0
  })
  inspect(medium_summary.batch_size, content="10000")
  inspect(medium_summary.mean, content="10")
}

///|
test "single_bench and Bench::bench noop produce valid Summary" {
  let s = single_bench(() => (), name="wb_noop", count=1)
  @debug.debug_inspect(s.name, content="Some(\"wb_noop\")")
  inspect(s.runs, content="1")
  assert_true(s.batch_size >= 1)
  assert_true(!s.mean.is_nan())
  assert_true(s.mean >= 0.0)
  assert_true(s.sum >= 0.0)
  assert_true(s.min <= s.max)

  let b = Bench()
  b.bench(() => (), name="wb_bench_noop", count=1)
  inspect(b.summaries.length(), content="1")
  let bs = b.summaries[0]
  @debug.debug_inspect(bs.name, content="Some(\"wb_bench_noop\")")
  inspect(bs.runs, content="1")
  assert_true(bs.batch_size >= 1)
  assert_true(!bs.mean.is_nan())
  assert_true(bs.mean >= 0.0)
}
