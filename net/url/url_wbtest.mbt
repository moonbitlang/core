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
test "remove_dot_segments RFC 3986 section 5.2.4" {
  inspect(remove_dot_segments("/a/b/c/./../../g"), content="/a/g")
  inspect(remove_dot_segments("mid/content=5/../6"), content="mid/6")
  inspect(remove_dot_segments(""), content="")
  inspect(remove_dot_segments("/"), content="/")
  inspect(remove_dot_segments("."), content="")
  inspect(remove_dot_segments(".."), content="")
  inspect(remove_dot_segments("./a"), content="a")
  inspect(remove_dot_segments("../a"), content="a")
  inspect(remove_dot_segments("/."), content="/")
  inspect(remove_dot_segments("/.."), content="/")
  inspect(remove_dot_segments("/a/b/.."), content="/a/")
  inspect(remove_dot_segments("//baz"), content="//baz")
  inspect(remove_dot_segments("///a/b/../c"), content="///a/c")
  inspect(remove_dot_segments("a/.."), content="/")
  inspect(remove_dot_segments("../../a"), content="a")
  inspect(remove_dot_segments("a/b/../.."), content="/")
  inspect(remove_dot_segments("/a/b/c"), content="/a/b/c")
}

///|
test "is_valid_ipv4 and is_valid_ipv6_literal edge cases" {
  assert_true(is_valid_ipv4("0.0.0.0"))
  assert_true(is_valid_ipv4("255.255.255.255"))
  assert_true(is_valid_ipv4("192.168.0.1"))
  assert_false(is_valid_ipv4("01.2.3.4"))
  assert_false(is_valid_ipv4("1.02.3.4"))
  assert_false(is_valid_ipv4("256.0.0.1"))
  assert_false(is_valid_ipv4("1.2.3"))
  assert_false(is_valid_ipv4("1.2.3.4.5"))
  assert_false(is_valid_ipv4("1.2.3."))
  assert_false(is_valid_ipv4(".1.2.3"))

  assert_true(is_valid_ipv6_literal("::"))
  assert_true(is_valid_ipv6_literal("::1"))
  assert_true(is_valid_ipv6_literal("1::"))
  assert_true(is_valid_ipv6_literal("1:2:3:4:5:6:7:8"))
  assert_true(is_valid_ipv6_literal("1:2:3:4:5:6:7::"))
  assert_true(is_valid_ipv6_literal("::2:3:4:5:6:7:8"))
  assert_true(is_valid_ipv6_literal("1:2:3:4:5:6:192.0.2.1"))
  assert_true(is_valid_ipv6_literal("::ffff:192.0.2.128"))
  assert_true(is_valid_ipv6_literal("::192.0.2.128"))
  assert_true(is_valid_ipv6_literal("fe80::1%25eth0"))
  assert_true(is_valid_ipv6_literal("fe80::1%25en0-._~%201"))

  assert_false(is_valid_ipv6_literal(""))
  assert_false(is_valid_ipv6_literal(":"))
  assert_false(is_valid_ipv6_literal(":::"))
  assert_false(is_valid_ipv6_literal("1:::2"))
  assert_false(is_valid_ipv6_literal("1:2:3:4:5:6:7:8::"))
  assert_false(is_valid_ipv6_literal("::1:2:3:4:5:6:7:8"))
  assert_false(is_valid_ipv6_literal("1:2:3:4:5:6:7:192.0.2.1"))
  assert_false(is_valid_ipv6_literal("00001::1"))
  assert_false(is_valid_ipv6_literal("192.168.0.1"))
  assert_false(is_valid_ipv6_literal("::a.2.3.4"))
  assert_false(is_valid_ipv6_literal("fe80::1%eth0"))
  assert_false(is_valid_ipv6_literal("fe80::1%25"))
  assert_false(is_valid_ipv6_literal("fe80::1%25%2"))
  assert_false(is_valid_ipv6_literal("fe80::1%25%00"))
}
