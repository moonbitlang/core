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
// Golden vectors from Go's hash/fnv test suite.
test "fnv32a matches golden vectors" {
  let golden32a : Array[(Bytes, UInt32)] = [
    (b"", 0x811c9dc5U),
    (b"a", 0xe40c292cU),
    (b"ab", 0x4d2505caU),
    (b"abc", 0x1a47e90bU),
  ]
  for item in golden32a {
    let (input, expected) = item
    @test.assert_eq(@fnv.sum32a(input), expected)
    let h = @fnv.Fnv32a()
    h.update(input)
    @test.assert_eq(h.finish(), expected)
    @test.assert_eq(h.finish(), expected)
  }
}

///|
test "fnv64a matches golden vectors" {
  let golden64a : Array[(Bytes, UInt64)] = [
    (b"", 0xcbf29ce484222325UL),
    (b"a", 0xaf63dc4c8601ec8cUL),
    (b"ab", 0x089c4407b545986aUL),
    (b"abc", 0xe71fa2190541574bUL),
  ]
  for item in golden64a {
    let (input, expected) = item
    @test.assert_eq(@fnv.sum64a(input), expected)
    let h = @fnv.Fnv64a()
    h.update(input)
    @test.assert_eq(h.finish(), expected)
    @test.assert_eq(h.finish(), expected)
  }
}

///|
test "fnv incremental updates and update_byte match one-shot" {
  let full = Bytes::makei(300, i => ((i * 73 + 17) & 255).to_byte())
  let slice = full[5:260]

  let h32a = @fnv.Fnv32a()
  h32a.update(slice[:30])
  h32a.update(b"")
  @test.assert_eq(h32a.finish(), @fnv.sum32a(slice[:30]))
  h32a.update(slice[30:70])
  h32a.update_byte(slice[70])
  h32a.update(slice[71:])
  @test.assert_eq(h32a.finish(), @fnv.sum32a(slice))

  let h64a = @fnv.Fnv64a()
  h64a.update(slice[:30])
  h64a.update(b"")
  @test.assert_eq(h64a.finish(), @fnv.sum64a(slice[:30]))
  h64a.update(slice[30:70])
  h64a.update_byte(slice[70])
  h64a.update(slice[71:])
  @test.assert_eq(h64a.finish(), @fnv.sum64a(slice))
}
