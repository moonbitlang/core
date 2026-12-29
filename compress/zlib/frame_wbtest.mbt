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
test "only stored strategies are framed in place" {
  inspect(emits_stored(Standard(level=0)), content="true")
  inspect(emits_stored(Standard(level=-1)), content="true")
  inspect(emits_stored(Split(level=0)), content="true")
  inspect(emits_stored(Standard(level=1)), content="false")
  inspect(emits_stored(Split(level=6)), content="false")
  inspect(emits_stored(Optimal(iterations=1)), content="false")
}

///|
test "frame length stops at the Int range" {
  inspect(frame_length(0x7FFF_FFFF - 10, 10), content="2147483647")
  inspect(frame_length(0, 10), content="10")
}

///|
#panic
test "frame length rejects an unrepresentable frame" {
  ignore(frame_length(0x7FFF_FFFF - 9, 10))
}
