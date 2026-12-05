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
fn pattern_bytes(len : Int32) -> Bytes {
  Bytes::makei(len, i => ((i * 31 + 17) & 0xff).to_byte())
}

///|
test "RFC 1321 and standard MD5 vectors" {
  inspect(
    @hex.encode(@md5.sum(b"")),
    content="d41d8cd98f00b204e9800998ecf8427e",
  )
  inspect(
    @hex.encode(@md5.sum(b"a")),
    content="0cc175b9c0f1b6a831c399e269772661",
  )
  inspect(
    @hex.encode(@md5.sum(b"abc")),
    content="900150983cd24fb0d6963f7d28e17f72",
  )
  inspect(
    @hex.encode(@md5.sum(b"message digest")),
    content="f96b697d7cb7938d525a2f31aaf161d0",
  )
  inspect(
    @hex.encode(@md5.sum(b"abcdefghijklmnopqrstuvwxyz")),
    content="c3fcd3d76192e4007dfb496cca67e13b",
  )
  inspect(
    @hex.encode(
      @md5.sum(
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789",
      ),
    ),
    content="d174ab98d277d9f5a5611c2c9f419d9f",
  )
  inspect(
    @hex.encode(
      @md5.sum(
        b"12345678901234567890123456789012345678901234567890123456789012345678901234567890",
      ),
    ),
    content="57edf4a22be3c955ac49da2e2107b67a",
  )
  inspect(
    @hex.encode(@md5.sum(b"The quick brown fox jumps over the lazy dog")),
    content="9e107d9d372bb6826bd81d3542a419d6",
  )
  inspect(
    @hex.encode(@md5.sum(b"The quick brown fox jumps over the lazy dog.")),
    content="e4d909c290d0fb1ca068ffaddf22cbd0",
  )
}

///|
test "one million 'a' vector matches Go crypto/md5" {
  let chunk = Bytes::make(1000, b'a')
  let h = @md5.Md5()
  for _ in 0..<1000 {
    h.update(chunk)
  }
  inspect(@hex.encode(h.finish()), content="7707d6ae4e027c70eea2a935c2296f21")
}

///|
test "block and padding boundary lengths match Go crypto/md5" {
  let vectors : ReadOnlyArray[(Int32, String)] = [
    (0, "d41d8cd98f00b204e9800998ecf8427e"),
    (1, "47ed733b8d10be225eceba344d533586"),
    (54, "9d305e0cc92189cfaf7545fede7bcbe6"),
    (55, "498dc3384769d86b4dcfbda5d57e33ca"),
    (56, "0dc3b2ed3076b96ad044ef34ee10f715"),
    (57, "3ad36e008ebbf50fe614228b28ef73da"),
    (63, "5c1b9c404db168ddccae62dd32aabaea"),
    (64, "aaf023303ae4168ff75194a91ba97419"),
    (65, "4e064449b24c1b3f4060958b660820b6"),
    (119, "696d482cffab4b2bdde77b73e9d7a032"),
    (120, "70815aa5997182f45500b4afbcb869d4"),
    (127, "2a59c2b4f085153d3c96b15a0ef3aaea"),
    (128, "c4fa35df78d2927956decb01fb49f3bc"),
    (129, "e667be117633035f55ab4dc3ecdee8e7"),
    (255, "5954c8ef7978b4f2e5e037dd72755d7d"),
    (256, "3a563e24cc8dba055e963f461b64e540"),
    (1024, "485ba423b30d07582baf20f4f7feea76"),
  ]
  for entry in vectors {
    let (len, expected) = entry
    let data = pattern_bytes(len)
    let got = @md5.sum(data)
    @test.assert_eq(got.length(), 16)
    @test.assert_eq(@hex.encode(got), expected)
  }
}

///|
test "streaming chunk sizes and update_byte match one-shot" {
  let data = pattern_bytes(300)
  let expected = @md5.sum(data)
  let steps : ReadOnlyArray[Int32] = [
    1, 2, 3, 7, 13, 31, 55, 56, 63, 64, 65, 128, 300,
  ]
  for step in steps {
    let h = @md5.Md5()
    h.update(b"")
    for pos = 0; pos < data.length(); pos = pos + step {
      let end = (pos + step).min(data.length())
      h.update(data[pos:end])
    }
    @test.assert_eq(h.finish(), expected)
  }
  let hb = @md5.Md5()
  for b in data {
    hb.update_byte(b)
  }
  @test.assert_eq(hb.finish(), expected)
}

///|
test "non-zero and unaligned view offsets match zero-offset hashing" {
  let payload = pattern_bytes(195)
  let expected = @md5.sum(payload)
  for prefix in 0..<17 {
    let padded = Bytes::makei(prefix + payload.length() + 9, i => {
      if i < prefix || i >= prefix + payload.length() {
        b'\xaa'
      } else {
        payload[i - prefix]
      }
    })
    let view = padded[prefix:prefix + payload.length()]
    @test.assert_eq(@md5.sum(view), expected)
    let h = @md5.Md5()
    h.update(view[:11])
    h.update(view[11:150])
    h.update(view[150:])
    @test.assert_eq(h.finish(), expected)
  }
}

///|
test "finish is non-destructive across multiple updates and padding boundaries" {
  let h = @md5.Md5()
  let empty = @md5.sum(b"")
  @test.assert_eq(h.finish(), empty)
  h.update(b"The quick brown fox ")
  let mid1 = h.finish()
  let mid2 = h.finish()
  @test.assert_eq(mid1, mid2)
  @test.assert_eq(mid1, @md5.sum(b"The quick brown fox "))
  h.update(b"jumps over the lazy dog")
  @test.assert_eq(
    h.finish(),
    @md5.sum(b"The quick brown fox jumps over the lazy dog"),
  )
  let h2 = @md5.Md5()
  let prefix = pattern_bytes(60)
  h2.update(prefix)
  @test.assert_eq(h2.finish(), @md5.sum(prefix))
  h2.update_byte(b'\x42')
  let combined = Bytes::makei(61, i => if i < 60 { prefix[i] } else { b'\x42' })
  @test.assert_eq(h2.finish(), @md5.sum(combined))
}
