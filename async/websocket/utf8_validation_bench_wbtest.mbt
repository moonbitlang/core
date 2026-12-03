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
test "bench WebSocket UTF-8 validation" (it : @bench.T) {
  let workloads = [
    ("ASCII 1 B", "a"),
    ("ASCII 8 B", "ws hello"),
    ("ASCII 9 B", "websocket"),
    ("ASCII 16 B", "hello-websocket!"),
    ("mixed 126 B", "chat café 日本🌕".repeat(6)),
    ("ASCII 4096 B", "a".repeat(4096)),
    ("Japanese 4095 B", "日本語".repeat(455)),
    (
      "Chinese 4095 B",
      "中文测试数据用于验证网络消息中的文本编码。".repeat(
        65,
      ),
    ),
  ]
  for (name, text) in workloads {
    let data = @utf8.encode(text)
    // Bench::keep boxes its argument, so keep the result outside the timed loop.
    let mut result = Complete
    it.bench(name~, fn() {
      result = try! verify_utf8(data, state=Complete, at_message_end=true)
    })
    it.keep(result)
  }
}
