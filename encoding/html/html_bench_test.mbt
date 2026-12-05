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
fn repeat_string(s : String, n : Int32) -> String {
  let buf = StringBuilder(capacity=s.length() * n)
  for _ in 0..<n {
    buf.write_string(s)
  }
  buf.to_string()
}

///|
test "bench encode" (it : @bench.T) {
  let data = repeat_string("AAAAA < BBBBB > CCCCC & DDDDD ' EEEEE \" ", 100)
  it.bench(fn() { it.keep(@html.encode(data)) })
}

///|
test "bench encode none" (it : @bench.T) {
  let data = repeat_string("AAAAA x BBBBB x CCCCC x DDDDD x EEEEE x ", 100)
  it.bench(fn() { it.keep(@html.encode(data)) })
}

///|
test "bench decode" (it : @bench.T) {
  let data = @html.encode(
    repeat_string("AAAAA < BBBBB > CCCCC & DDDDD ' EEEEE \" ", 100),
  )
  it.bench(fn() { it.keep(@html.decode(data)) })
}

///|
test "bench decode none" (it : @bench.T) {
  let data = repeat_string("AAAAA x BBBBB x CCCCC x DDDDD x EEEEE x ", 100)
  it.bench(fn() { it.keep(@html.decode(data)) })
}

///|
test "bench decode sparse" (it : @bench.T) {
  let chunk = repeat_string("AAAAA x BBBBB x CCCCC x DDDDD x EEEEE x ", 10) +
    "&amp;"
  let data = repeat_string(chunk, 10)
  it.bench(fn() { it.keep(@html.decode(data)) })
}

///|
test "bench decode dense" (it : @bench.T) {
  let data = repeat_string("&amp;&lt; &amp; &lt;", 100)
  it.bench(fn() { it.keep(@html.decode(data)) })
}

///|
test "bench decode named_and_numeric" (it : @bench.T) {
  let data = repeat_string(
    "&copy; &aacute; &NotEqualTilde; &#916; &#x1F600; &nbsp; ", 100,
  )
  it.bench(fn() { it.keep(@html.decode(data)) })
}
