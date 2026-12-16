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
test "bench single_bench minimal" {
  let summary = @bench.single_bench(
    () => {
      let mut x = 0
      x += 1
      ignore(x)
    },
    name="noop",
    count=1,
  )
  let json = ToJson::to_json(summary).stringify()
  inspect(json.contains("\"runs\""), content="true")
}

///|
test "bench single_bench noop" {
  let summary = @bench.single_bench(() => (), name="empty_noop", count=1)
  match Json(summary) {
    Object(obj) => {
      @debug.debug_inspect(
        obj.get("name"),
        content="Some(String(\"empty_noop\"))",
      )
      @debug.debug_inspect(obj.get("runs"), content="Some(Number(1))")
      guard obj.get("batch_size") is Some(Number(batch_size, ..)) else {
        fail("expected numeric batch_size")
      }
      assert_true(batch_size >= 1.0)
      guard obj.get("mean") is Some(Number(mean, ..)) else {
        fail("expected numeric mean")
      }
      assert_true(mean >= 0.0)
    }
    _ => fail("expected JSON object for Summary")
  }
}

///|
test "bench Bench::bench noop" {
  let b = @bench.Bench()
  b.bench(() => (), name="empty_bench_noop", count=1)
  let parsed = @json.parse(b.dump_summaries())
  match parsed {
    Array([Object(obj)]) => {
      @debug.debug_inspect(
        obj.get("name"),
        content="Some(String(\"empty_bench_noop\"))",
      )
      @debug.debug_inspect(obj.get("runs"), content="Some(Number(1))")
      guard obj.get("batch_size") is Some(Number(batch_size, ..)) else {
        fail("expected numeric batch_size")
      }
      assert_true(batch_size >= 1.0)
      guard obj.get("mean") is Some(Number(mean, ..)) else {
        fail("expected numeric mean")
      }
      assert_true(mean >= 0.0)
    }
    _ => fail("expected single-element JSON array for dump_summaries")
  }
}

///|
test "bench buffer writes with multiple samples" {
  let bench = @bench.Bench()
  bench.bench(() => ignore(1 + 1), name="first", count=1)
  bench.bench(() => ignore(2 + 2), name="second", count=1)
  inspect(bench.dump_summaries().contains(","), content="true")
}

///|
test "Debug for Bench and Timestamp" {
  let bench = @bench.Bench()
  @debug.debug_inspect(bench, content="<Bench: []>")
  let ts = @bench.monotonic_clock_start()
  @debug.debug_inspect(ts, content="<Timestamp: ...>")
}

///|
test "monotonic_clock_end reads one timestamp many times" {
  let origin = @bench.monotonic_clock_start()
  let mut last = 0.0
  for _ in 0..<1000 {
    let now = @bench.monotonic_clock_end(origin)
    assert_true(now >= last)
    last = now
  }
}
