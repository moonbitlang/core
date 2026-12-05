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
test "RFC 3174 and FIPS 180-4 standard SHA-1 vectors" {
  inspect(
    @hex.encode(@sha1.sum(b"")),
    content="da39a3ee5e6b4b0d3255bfef95601890afd80709",
  )
  inspect(
    @hex.encode(@sha1.sum(b"a")),
    content="86f7e437faa5a7fce15d1ddcb9eaeaea377667b8",
  )
  inspect(
    @hex.encode(@sha1.sum(b"abc")),
    content="a9993e364706816aba3e25717850c26c9cd0d89d",
  )
  inspect(
    @hex.encode(
      @sha1.sum(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
    ),
    content="84983e441c3bd26ebaae4aa1f95129e5e54670f1",
  )
  inspect(
    @hex.encode(
      @sha1.sum(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="a49b2446a02c645bf419f995b67091253a04a259",
  )
  inspect(
    @hex.encode(@sha1.sum(b"The quick brown fox jumps over the lazy dog")),
    content="2fd4e1c67a2d28fced849ee1bb76e7391b93eb12",
  )
  inspect(
    @hex.encode(@sha1.sum(b"The quick brown fox jumps over the lazy dog.")),
    content="408d94384216f890ff7a0c3528e8bed1e0b01621",
  )
  inspect(
    @hex.encode(@sha1.sum(b"The quick brown fox jumps over the lazy cog")),
    content="de9f2c7fd25e1b3afad3e85a0bd17d9b100db4b3",
  )
}

///|
test "RFC 3174 test 3 (one million 'a') and test 4" {
  let chunk = Bytes::make(1000, b'a')
  let h = @sha1.Sha1()
  for _ in 0..<1000 {
    h.update(chunk)
  }
  inspect(
    @hex.encode(h.finish()),
    content="34aa973cd4c4daa4f61eeb2bdbad27316534016f",
  )

  let block64 = b"0123456701234567012345670123456701234567012345670123456701234567"
  let h4 = @sha1.Sha1()
  for _ in 0..<10 {
    h4.update(block64)
  }
  inspect(
    @hex.encode(h4.finish()),
    content="dea356a2cddd90c7a7ecedc5ebb563934f460452",
  )
}

///|
test "block and padding boundary lengths match Go crypto/sha1" {
  let vectors : ReadOnlyArray[(Int32, String)] = [
    (0, "da39a3ee5e6b4b0d3255bfef95601890afd80709"),
    (1, "a8abd012eb59b862bf9bc1ea443d2f35a1a2e222"),
    (54, "6c5d8ebbce40fc82e4cfdd2196b38666fd959c73"),
    (55, "8d346669398a8c06e72f25a0df889ae9a79aaca2"),
    (56, "c64910f9a1fd928281e7dd04a72f591e38c3248a"),
    (57, "2ba9cfad90ec15e010d27819a849e266ffa51aef"),
    (63, "9418c6e70e4aab0b58265761939281afdef57b08"),
    (64, "2120fefa5c87a2b6e8b9f1e827c2843f7a07642a"),
    (65, "ce4a26aadd62c81964f167e306c892f4032d9cf2"),
    (119, "1880be3ade526e001549b42895fdbed55a5b28eb"),
    (120, "8e2e4e96531c119b3024a2a5404a036fb9f41373"),
    (127, "3511386be756500b9834c30a9ef092f39405900b"),
    (128, "a405d23fd276d5281fcaeef0374ea0e80ce6e052"),
    (129, "84475da169a0f8fe551a679204d51f03ae9e7f93"),
    (255, "34d98dd4a435c8118f99f975894fd9773d7853c2"),
    (256, "08ad39dd8d8e14ba5be0584039ac23746f670014"),
    (1024, "e9563c61ecb730df1567d8140ef03d6775cc4600"),
  ]
  for entry in vectors {
    let (len, expected) = entry
    let data = pattern_bytes(len)
    let got = @sha1.sum(data)
    @test.assert_eq(got.length(), 20)
    @test.assert_eq(@hex.encode(got), expected)
  }
}

///|
test "streaming chunk sizes and update_byte match one-shot" {
  let data = pattern_bytes(300)
  let expected = @sha1.sum(data)
  let steps : ReadOnlyArray[Int32] = [
    1, 2, 3, 7, 13, 31, 55, 56, 63, 64, 65, 128, 300,
  ]
  for step in steps {
    let h = @sha1.Sha1()
    h.update(b"")
    for pos = 0; pos < data.length(); pos = pos + step {
      let end = (pos + step).min(data.length())
      h.update(data[pos:end])
    }
    @test.assert_eq(h.finish(), expected)
  }
  let hb = @sha1.Sha1()
  for b in data {
    hb.update_byte(b)
  }
  @test.assert_eq(hb.finish(), expected)
}

///|
test "non-zero view offsets match zero-offset hashing" {
  let payload = pattern_bytes(195)
  let expected = @sha1.sum(payload)
  for prefix in 0..<17 {
    let padded = Bytes::makei(prefix + payload.length() + 9, i => {
      if i < prefix || i >= prefix + payload.length() {
        b'\xaa'
      } else {
        payload[i - prefix]
      }
    })
    let view = padded[prefix:prefix + payload.length()]
    @test.assert_eq(@sha1.sum(view), expected)
    let h = @sha1.Sha1()
    h.update(view[:11])
    h.update(view[11:150])
    h.update(view[150:])
    @test.assert_eq(h.finish(), expected)
  }
}

///|
test "finish is non-destructive across repeated calls and further updates" {
  let h = @sha1.Sha1()
  let empty = @sha1.sum(b"")
  @test.assert_eq(h.finish(), empty)
  h.update(b"The quick brown fox ")
  let mid1 = h.finish()
  let mid2 = h.finish()
  @test.assert_eq(mid1, mid2)
  @test.assert_eq(mid1, @sha1.sum(b"The quick brown fox "))
  h.update(b"jumps over the lazy dog")
  @test.assert_eq(
    h.finish(),
    @sha1.sum(b"The quick brown fox jumps over the lazy dog"),
  )
  // Also test non-destructive finish when buffered bytes require two-block padding (buf_len >= 56).
  let h2 = @sha1.Sha1()
  let p60 = pattern_bytes(60)
  h2.update(p60)
  @test.assert_eq(h2.finish(), @sha1.sum(p60))
  @test.assert_eq(h2.finish(), @sha1.sum(p60))
  h2.update_byte(b'!')
  let combined = Bytes::makei(61, i => if i < 60 { p60[i] } else { b'!' })
  @test.assert_eq(h2.finish(), @sha1.sum(combined))
}
