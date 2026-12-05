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
test "NIST FIPS 180-4 and standard SHA-256 vectors" {
  inspect(
    @hex.encode(@sha256.sum256(b"")),
    content="e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  inspect(
    @hex.encode(@sha256.sum256(b"a")),
    content="ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb",
  )
  inspect(
    @hex.encode(@sha256.sum256(b"abc")),
    content="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  inspect(
    @hex.encode(
      @sha256.sum256(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
  )
  inspect(
    @hex.encode(
      @sha256.sum256(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1",
  )
  inspect(
    @hex.encode(@sha256.sum256(b"The quick brown fox jumps over the lazy dog")),
    content="d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592",
  )
  inspect(
    @hex.encode(@sha256.sum256(b"The quick brown fox jumps over the lazy dog.")),
    content="ef537f25c895bfa782526529a9b63d97aa631564d5d789c2b765448c8635fb6c",
  )
}

///|
test "NIST FIPS 180-4 and standard SHA-224 vectors" {
  inspect(
    @hex.encode(@sha256.sum224(b"")),
    content="d14a028c2a3a2bc9476102bb288234c415a2b01f828ea62ac5b3e42f",
  )
  inspect(
    @hex.encode(@sha256.sum224(b"a")),
    content="abd37534c7d9a2efb9465de931cd7055ffdb8879563ae98078d6d6d5",
  )
  inspect(
    @hex.encode(@sha256.sum224(b"abc")),
    content="23097d223405d8228642a477bda255b32aadbce4bda0b3f7e36c9da7",
  )
  inspect(
    @hex.encode(
      @sha256.sum224(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="75388b16512776cc5dba5da1fd890150b0c6455cb4f58b1952522525",
  )
  inspect(
    @hex.encode(
      @sha256.sum224(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="c97ca9a559850ce97a04a96def6d99a9e0e0e2ab14e6b8df265fc0b3",
  )
  inspect(
    @hex.encode(@sha256.sum224(b"The quick brown fox jumps over the lazy dog")),
    content="730e109bd7a8a32b1cb9d9a09aa2325d2430587ddbc0c38bad911525",
  )
  inspect(
    @hex.encode(@sha256.sum224(b"The quick brown fox jumps over the lazy dog.")),
    content="619cba8e8e05826e9b8c519c0a5c68f4fb653e8a3d8aa04bb2c8cd4c",
  )
}

///|
test "NIST one million 'a' vector" {
  let chunk = Bytes::make(1000, b'a')
  let h256 = @sha256.Sha256()
  let h224 = @sha256.Sha224()
  for _ in 0..<1000 {
    h256.update(chunk)
    h224.update(chunk)
  }
  inspect(
    @hex.encode(h256.finish()),
    content="cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0",
  )
  inspect(
    @hex.encode(h224.finish()),
    content="20794655980c91d8bbb4c1ea97618a4bf03f42581948b2ee4ee7ad67",
  )
}

///|
test "block and padding boundary lengths match Go crypto/sha256" {
  let vectors : Array[(Int32, String, String)] = [
    (
      0, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", "d14a028c2a3a2bc9476102bb288234c415a2b01f828ea62ac5b3e42f",
    ),
    (
      1, "4a64a107f0cb32536e5bce6c98c393db21cca7f4ea187ba8c4dca8b51d4ea80a", "702d7f34be15f11ba1c10200ab00a923cad94072fac3bd882c15905f",
    ),
    (
      54, "e2d7e6a1c0a19f621887a54996cb9f2c30da5aa935499b3f519cbe0d8ecf65e6", "6c60105afe86788217a94fa320a7d2af1bc2c33c0a47a62c5d11597d",
    ),
    (
      55, "c096925d8ee622ec75c396b1712bcb599952e05c2cd1f3e33032514893edbc83", "b357a721c8b12800e17d1e2e095b835646cd29f9e0edcbed9a5f82e6",
    ),
    (
      56, "4e3bd718369bf855312b6fae0e874c697a5c910c0270ebab390f15872a7878a5", "d72c00484173b30d1597a2656b8bcfbcf47e420cca1fa6ce24531dfc",
    ),
    (
      57, "a95f9745ff3e28365a048b4659b6e5fff8532d9afaa811ddb9af0abba41b8363", "b667e89971ee4f79eee805bb78cb20cc2821b54fbe4f29e1627effd2",
    ),
    (
      63, "e5e8e5e7481532428a3d324d4163fe92fea5f52e85fbe33abfa5aa9235c5addf", "35587763af21d39676f1b22d5863d302333c86db14f65a2bb0cfbc08",
    ),
    (
      64, "f616afd08efb65e91c7fa856fff5e2b991980c5b3fbdffb81f1e4d9dbdb509d7", "2d625434473690ed80b1db93244b2f044e0d436e3bc45f1f9ad3b40e",
    ),
    (
      65, "8ce44bf6e55d58f6f5fa326e9fa574cf8fd80adcaf299d4b2f93e9b7414a9821", "f07e46f6cc4ffeeacf27a9bdf3112f9e2f689925c91d61994e39017c",
    ),
    (
      119, "c00e1cc2347e04aa6a068b6b5c23009fa561f4ef726da233b8b5f32794ae0332", "049cf6c217983e003bccf0bacca98e108efc974b02d371e35b726fc2",
    ),
    (
      120, "d6fe8be9a4f9a257e2f833c02739fffb8dfe6ea0d5ff008a0782d3b00d246274", "38647f2755090af69e4b4e2a9f66873a0d938fe487d367910a49a117",
    ),
    (
      127, "45cfe66b76289d753ceee6558f70d82af6b8c590265cacb2d4aa11f3b0396fb0", "643edd53aab7646a5a9cee8db16b54837749cb8c90ad681829c7b92d",
    ),
    (
      128, "fdb50d75cc2ca56537d86f78e871f423691c3822ad1ac9653e84ab9781328f9f", "c20830e3ba2e8076644ec9feca40d2d0558b292d6a736ff6abd9a493",
    ),
    (
      129, "7b69204869f4800e543ca75165bbe5b2d5dab3379c9b5f6caacfd36888958834", "ef2681eba530fb3d85223cb15ef7bdb308fbeb36e66cdaf8d39a834b",
    ),
    (
      255, "93e05340843443403b42b7b9fed9f5981469e9b484839a6b39c02b0782451846", "dbcd81a9d702ce38db3cf975cd5cbe625b22a3258a44a37d55e03c4f",
    ),
    (
      256, "e99ccdfa408797be9cac8f15bfe799081a862318cf8946f4993aebac746be804", "12736b883491e8900feb7fcc21e191be372893586d3ae1d972640974",
    ),
    (
      1024, "56e147db975bb990f6551ba56b4a631a692419d75cc2c12c83c65203bdd9240c", "c09d53ca51f2daff6ab8f18129582a425f1cdcca92ef690a72da1ac2",
    ),
  ]
  for entry in vectors {
    let (len, expected256, expected224) = entry
    let data = pattern_bytes(len)
    let got256 = @sha256.sum256(data)
    let got224 = @sha256.sum224(data)
    @test.assert_eq(got256.length(), 32)
    @test.assert_eq(got224.length(), 28)
    @test.assert_eq(@hex.encode(got256), expected256)
    @test.assert_eq(@hex.encode(got224), expected224)
  }
}

///|
test "streaming chunk sizes and update_byte match one-shot" {
  let data = pattern_bytes(300)
  let expected256 = @sha256.sum256(data)
  let expected224 = @sha256.sum224(data)
  let steps = [1, 2, 3, 7, 13, 31, 55, 56, 63, 64, 65, 128, 300]
  for step in steps {
    let h256 = @sha256.Sha256()
    let h224 = @sha256.Sha224()
    h256.update(b"")
    h224.update(b"")
    for pos = 0; pos < data.length(); pos = pos + step {
      let end = (pos + step).min(data.length())
      h256.update(data[pos:end])
      h224.update(data[pos:end])
    }
    @test.assert_eq(h256.finish(), expected256)
    @test.assert_eq(h224.finish(), expected224)
  }
  let b256 = @sha256.Sha256()
  let b224 = @sha256.Sha224()
  for b in data {
    b256.update_byte(b)
    b224.update_byte(b)
  }
  @test.assert_eq(b256.finish(), expected256)
  @test.assert_eq(b224.finish(), expected224)
}

///|
test "non-zero view offsets match zero-offset hashing" {
  let payload = pattern_bytes(195)
  let expected256 = @sha256.sum256(payload)
  let expected224 = @sha256.sum224(payload)
  for prefix in 0..<17 {
    let padded = Bytes::makei(prefix + payload.length() + 9, i => {
      if i < prefix || i >= prefix + payload.length() {
        b'\xaa'
      } else {
        payload[i - prefix]
      }
    })
    let view = padded[prefix:prefix + payload.length()]
    @test.assert_eq(@sha256.sum256(view), expected256)
    @test.assert_eq(@sha256.sum224(view), expected224)
    let h256 = @sha256.Sha256()
    let h224 = @sha256.Sha224()
    h256.update(view[:11])
    h256.update(view[11:150])
    h256.update(view[150:])
    h224.update(view[:11])
    h224.update(view[11:150])
    h224.update(view[150:])
    @test.assert_eq(h256.finish(), expected256)
    @test.assert_eq(h224.finish(), expected224)
  }
}

///|
test "finish is non-destructive" {
  let h256 = @sha256.Sha256()
  let empty256 = @sha256.sum256(b"")
  @test.assert_eq(h256.finish(), empty256)
  h256.update(b"The quick brown fox ")
  let mid1 = h256.finish()
  let mid2 = h256.finish()
  @test.assert_eq(mid1, mid2)
  @test.assert_eq(mid1, @sha256.sum256(b"The quick brown fox "))
  h256.update(b"jumps over the lazy dog")
  @test.assert_eq(
    h256.finish(),
    @sha256.sum256(b"The quick brown fox jumps over the lazy dog"),
  )

  let h224 = @sha256.Sha224()
  let empty224 = @sha256.sum224(b"")
  @test.assert_eq(h224.finish(), empty224)
  h224.update(b"ab")
  @test.assert_eq(h224.finish(), @sha256.sum224(b"ab"))
  h224.update_byte(b'c')
  @test.assert_eq(h224.finish(), @sha256.sum224(b"abc"))
}
