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
test "oneshot threshold boundary matches incremental Hmac" {
  let key = Bytes::makei(70, i => (i * 13 + 7).to_byte())
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  let lengths : ReadOnlyArray[Int32] = [
    ONESHOT_COPY_THRESHOLD - 1,
    ONESHOT_COPY_THRESHOLD,
    ONESHOT_COPY_THRESHOLD + 1,
  ]
  for h in hashes {
    for len in lengths {
      let msg = Bytes::makei(len, i => ((i * 29 + 3) & 0xff).to_byte())
      let expected = sum(h, key~, msg)
      let mac = Hmac::Hmac(h, key~)
      mac.update(msg)
      @test.assert_eq(mac.finish(), expected)
    }
  }
}

///|
test "finish leaves opad intact across repeated calls" {
  let mac = Hmac::Hmac(Sha256, key=b"secret")
  let opad_before = @hex.encode(mac.opad)
  let t1 = mac.finish()
  let t2 = mac.finish()
  inspect(@hex.encode(mac.opad) == opad_before, content="true")
  inspect(t1 == t2, content="true")
  mac.update(b"payload")
  let t3 = mac.finish()
  inspect(@hex.encode(mac.opad) == opad_before, content="true")
  inspect(
    @hex.encode(t3) == @hex.encode(sum(Sha256, key=b"secret", b"payload")),
    content="true",
  )
}
