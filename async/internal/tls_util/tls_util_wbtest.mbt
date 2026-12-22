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
#cfg(all(target="native", not(platform="windows")))
test "check_load_openssl_status never succeeds on failure" {
  check_load_openssl_status(0, 3, 0, 0)
  for tc in [(1, 0, 0, 0), (2, 0, 0, 0), (3, 1, 0, 2), (4, 0, 0, 0)] {
    let (status, major, minor, fix) = tc
    let raised = try {
      check_load_openssl_status(status, major, minor, fix)
      false
    } catch {
      _ => true
    }
    assert_true(raised)
  }
  setup_tls_library()
  let raised_after_setup = try {
    check_load_openssl_status(1, 0, 0, 0)
    false
  } catch {
    _ => true
  }
  assert_true(raised_after_setup)
}

///|
test "rand_bytes and sha1" {
  let bytes = rand_bytes(16)
  assert_true(bytes.length() == 16)
  let digest = sha1(b"abc")
  assert_true(
    digest ==
    b"\xa9\x99\x3e\x36\x47\x06\x81\x6a\xba\x3e\x25\x71\x78\x50\xc2\x6c\x9c\xd0\xd8\x9d",
  )
}
