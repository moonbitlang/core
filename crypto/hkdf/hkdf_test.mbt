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
fn pattern_bytes(len : Int32, mul : Int32, add : Int32) -> Bytes {
  Bytes::makei(len, i => ((i * mul + add) & 0xff).to_byte())
}

///|
fn wrap_view(data : Bytes) -> BytesView {
  let len = data.length()
  let buf = FixedArray::make(len + 6, b'\xa5')
  buf.blit_from_bytes(3, data, 0, len)
  buf.unsafe_reinterpret_as_bytes()[3:3 + len]
}

///|
test "RFC 5869 Appendix A.1-A.3 (SHA-256)" {
  // Test Case 1: Basic test case with SHA-256
  let ikm1 = Bytes::make(22, b'\x0b')
  let salt1 = b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c"
  let info1 = b"\xf0\xf1\xf2\xf3\xf4\xf5\xf6\xf7\xf8\xf9"
  let prk1 = @hkdf.extract(Sha256, secret=ikm1, salt=salt1)
  inspect(
    @hex.encode(prk1),
    content="077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5",
  )
  let okm1 = @hkdf.expand(Sha256, pseudorandom_key=prk1, info=info1, key_len=42)
  inspect(
    @hex.encode(okm1),
    content="3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865",
  )
  inspect(
    @hkdf.key(Sha256, secret=ikm1, salt=salt1, info=info1, key_len=42) == okm1,
    content="true",
  )

  // Test Case 2: Longer inputs/outputs with SHA-256
  let ikm2 = pattern_bytes(80, 1, 0x00)
  let salt2 = pattern_bytes(80, 1, 0x60)
  let info2 = pattern_bytes(80, 1, 0xb0)
  let prk2 = @hkdf.extract(Sha256, secret=ikm2, salt=salt2)
  inspect(
    @hex.encode(prk2),
    content="06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244",
  )
  let okm2 = @hkdf.expand(Sha256, pseudorandom_key=prk2, info=info2, key_len=82)
  inspect(
    @hex.encode(okm2),
    content="b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87",
  )
  inspect(
    @hkdf.key(Sha256, secret=ikm2, salt=salt2, info=info2, key_len=82) == okm2,
    content="true",
  )

  // Test Case 3: Zero-length salt/info with SHA-256
  let prk3 = @hkdf.extract(Sha256, secret=ikm1, salt=b"")
  inspect(
    @hex.encode(prk3),
    content="19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04",
  )
  inspect(@hkdf.extract(Sha256, secret=ikm1) == prk3, content="true")
  let okm3 = @hkdf.expand(Sha256, pseudorandom_key=prk3, info=b"", key_len=42)
  inspect(
    @hex.encode(okm3),
    content="8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8",
  )
  inspect(
    @hkdf.expand(Sha256, pseudorandom_key=prk3, key_len=42) == okm3,
    content="true",
  )
  inspect(@hkdf.key(Sha256, secret=ikm1, key_len=42) == okm3, content="true")
}

///|
test "RFC 5869 Appendix A.4-A.7 (SHA-1)" {
  // Test Case 4: Basic test case with SHA-1
  let ikm4 = Bytes::make(11, b'\x0b')
  let salt4 = b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c"
  let info4 = b"\xf0\xf1\xf2\xf3\xf4\xf5\xf6\xf7\xf8\xf9"
  let prk4 = @hkdf.extract(Sha1, secret=ikm4, salt=salt4)
  inspect(@hex.encode(prk4), content="9b6c18c432a7bf8f0e71c8eb88f4b30baa2ba243")
  let okm4 = @hkdf.expand(Sha1, pseudorandom_key=prk4, info=info4, key_len=42)
  inspect(
    @hex.encode(okm4),
    content="085a01ea1b10f36933068b56efa5ad81a4f14b822f5b091568a9cdd4f155fda2c22e422478d305f3f896",
  )
  inspect(
    @hkdf.key(Sha1, secret=ikm4, salt=salt4, info=info4, key_len=42) == okm4,
    content="true",
  )

  // Test Case 5: Longer inputs/outputs with SHA-1
  let ikm5 = pattern_bytes(80, 1, 0x00)
  let salt5 = pattern_bytes(80, 1, 0x60)
  let info5 = pattern_bytes(80, 1, 0xb0)
  let prk5 = @hkdf.extract(Sha1, secret=ikm5, salt=salt5)
  inspect(@hex.encode(prk5), content="8adae09a2a307059478d309b26c4115a224cfaf6")
  let okm5 = @hkdf.expand(Sha1, pseudorandom_key=prk5, info=info5, key_len=82)
  inspect(
    @hex.encode(okm5),
    content="0bd770a74d1160f7c9f12cd5912a06ebff6adcae899d92191fe4305673ba2ffe8fa3f1a4e5ad79f3f334b3b202b2173c486ea37ce3d397ed034c7f9dfeb15c5e927336d0441f4c4300e2cff0d0900b52d3b4",
  )
  inspect(
    @hkdf.key(Sha1, secret=ikm5, salt=salt5, info=info5, key_len=82) == okm5,
    content="true",
  )

  // Test Case 6: Zero-length salt/info with SHA-1
  let ikm6 = Bytes::make(22, b'\x0b')
  let prk6 = @hkdf.extract(Sha1, secret=ikm6, salt=b"")
  inspect(@hex.encode(prk6), content="da8c8a73c7fa77288ec6f5e7c297786aa0d32d01")
  let okm6 = @hkdf.expand(Sha1, pseudorandom_key=prk6, info=b"", key_len=42)
  inspect(
    @hex.encode(okm6),
    content="0ac1af7002b3d761d1e55298da9d0506b9ae52057220a306e07b6b87e8df21d0ea00033de03984d34918",
  )
  inspect(@hkdf.key(Sha1, secret=ikm6, key_len=42) == okm6, content="true")

  // Test Case 7: Omitted salt/info with SHA-1
  let ikm7 = Bytes::make(22, b'\x0c')
  let prk7 = @hkdf.extract(Sha1, secret=ikm7)
  inspect(@hex.encode(prk7), content="2adccada18779e7c2077ad2eb19d3f3e731385dd")
  let okm7 = @hkdf.expand(Sha1, pseudorandom_key=prk7, key_len=42)
  inspect(
    @hex.encode(okm7),
    content="2c91117204d745f3500d636a62f64f0ab3bae548aa53d423b0d1f27ebba6f5e5673a081d70cce7acfc48",
  )
  inspect(@hkdf.key(Sha1, secret=ikm7, key_len=42) == okm7, content="true")
}

///|
test "Go 1.26.5 cross-check: SHA-1, SHA-256, SHA-384, SHA-512 boundaries and max length" {
  let ikm = pattern_bytes(40, 31, 17)
  let salt = pattern_bytes(24, 19, 7)
  let info = pattern_bytes(29, 13, 3)

  // SHA-1 (hash_len=20, max_len=5100)
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.expand(Sha1, pseudorandom_key=ikm, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=1)),
    content="bc",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=19)),
    content="bc87f62777d49b690490a401a79e39bdc82cfd",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=20)),
    content="bc87f62777d49b690490a401a79e39bdc82cfd8a",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=21)),
    content="bc87f62777d49b690490a401a79e39bdc82cfd8a8a",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=41)),
    content="bc87f62777d49b690490a401a79e39bdc82cfd8a8a872b7137c5317e77ca6e4fd523e7ca38a3daad71",
  )
  let max1 = @hkdf.key(Sha1, secret=ikm, salt~, info~, key_len=5100)
  inspect(max1.length(), content="5100")
  inspect(
    @hex.encode(@sha256.sum256(max1)),
    content="87fad5627fbbde3784db6d967322ec506883e5a89154cfb2f3cd110d0b5cc34e",
  )
  inspect(@hex.encode(max1[5084:]), content="ae047ade9d0ed9637fa0321876494a83")

  // SHA-256 (hash_len=32, max_len=8160)
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.expand(Sha256, pseudorandom_key=ikm, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=1)),
    content="56",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=31)),
    content="56531487117f0b8abdefae72b9ca7bfe1bcbab020b65a2904d88bc6057ba53",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=32)),
    content="56531487117f0b8abdefae72b9ca7bfe1bcbab020b65a2904d88bc6057ba531f",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=33)),
    content="56531487117f0b8abdefae72b9ca7bfe1bcbab020b65a2904d88bc6057ba531f3b",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=65)),
    content="56531487117f0b8abdefae72b9ca7bfe1bcbab020b65a2904d88bc6057ba531f3be189204f53e625318f37032141130b458f0ca66097c7341d3dd1b7b5d12fc7e2",
  )
  let max256 = @hkdf.key(Sha256, secret=ikm, salt~, info~, key_len=8160)
  inspect(max256.length(), content="8160")
  inspect(
    @hex.encode(@sha256.sum256(max256)),
    content="e7400d36fa779f3c59efb8e7261e25deb9974ff83a3c4426675f783f077f8321",
  )
  inspect(
    @hex.encode(max256[8144:]),
    content="02d299900981f11e75fe6498ee06cbb1",
  )

  // SHA-384 (hash_len=48, max_len=12240)
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.expand(Sha384, pseudorandom_key=ikm, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=1)),
    content="f4",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=47)),
    content="f497157c400fcf12b3a790ddc3c7e3c01fd1a4e4530101716c840311e887ec8e17f73a383edc243beff80efd9de6ca",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=48)),
    content="f497157c400fcf12b3a790ddc3c7e3c01fd1a4e4530101716c840311e887ec8e17f73a383edc243beff80efd9de6ca74",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=49)),
    content="f497157c400fcf12b3a790ddc3c7e3c01fd1a4e4530101716c840311e887ec8e17f73a383edc243beff80efd9de6ca7442",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=97)),
    content="f497157c400fcf12b3a790ddc3c7e3c01fd1a4e4530101716c840311e887ec8e17f73a383edc243beff80efd9de6ca74427450cb8b8e19c400b8761d213835dba03767ea9a03eefe5c16bd06f22bd35a6b77c0635636f861922d2549450c1b53eb",
  )
  let max384 = @hkdf.key(Sha384, secret=ikm, salt~, info~, key_len=12240)
  inspect(max384.length(), content="12240")
  inspect(
    @hex.encode(@sha256.sum256(max384)),
    content="38e1cb1122549feb04627edf13faf96a1e258b70495e716d5d69f9a39d2adb6d",
  )
  inspect(
    @hex.encode(max384[12224:]),
    content="c284a51b61030566616c8f4570f3c6bb",
  )

  // SHA-512 (hash_len=64, max_len=16320)
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.expand(Sha512, pseudorandom_key=ikm, info~, key_len=0)),
    content="",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=1)),
    content="89",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=63)),
    content="8957061e1dd6fadf9f34149a17b7965f5d648103724924ecf0c6c8eea727a851f2c8533747aee04b4046008688c80907cb72e220935fb910fee9b7f880fd08",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=64)),
    content="8957061e1dd6fadf9f34149a17b7965f5d648103724924ecf0c6c8eea727a851f2c8533747aee04b4046008688c80907cb72e220935fb910fee9b7f880fd083b",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=65)),
    content="8957061e1dd6fadf9f34149a17b7965f5d648103724924ecf0c6c8eea727a851f2c8533747aee04b4046008688c80907cb72e220935fb910fee9b7f880fd083b73",
  )
  inspect(
    @hex.encode(@hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=129)),
    content="8957061e1dd6fadf9f34149a17b7965f5d648103724924ecf0c6c8eea727a851f2c8533747aee04b4046008688c80907cb72e220935fb910fee9b7f880fd083b738acec759b2ac368fe8f718eb3bd3af3de9dab428d14e5e80c714b024d9296e65db40239a6e30fa8b241d577802119c7c79304b42bc2495ee9b1ea211f6882524",
  )
  let max512 = @hkdf.key(Sha512, secret=ikm, salt~, info~, key_len=16320)
  inspect(max512.length(), content="16320")
  inspect(
    @hex.encode(@sha256.sum256(max512)),
    content="e3d7f8948d069e7d254dde75fe513e904e121c2ae7d510a6d07583ec7f50d980",
  )
  inspect(
    @hex.encode(max512[16304:]),
    content="66ee6bf202a36e287316d572d2d0e294",
  )
}

///|
test "omitted, empty, and zero-filled salt equivalence across all hashes" {
  let ikm = pattern_bytes(40, 31, 17)
  let cases : ReadOnlyArray[(@crypto.Hash, Int32, String)] = [
    (Sha1, 20, "870a5f8d35b815be6c337e23323412deb4034ccf"),
    (
      Sha256,
      32,
      "63644e490a19bbd678ad0d60165a58749eeffedfac412c2c6c2ebec37ec22621",
    ),
    (
      Sha384,
      48,
      "3cba0e97f45162f57419a6035d4c67bb1434fd9b3b3f4e3dbddbf50d95f98772b7328907aff8d65841561ef7428d95db",
    ),
    (
      Sha512,
      64,
      "20301e2977e7c41a9fb12781e7c49469329ab2eef5f4b0a15eff321696e1885f5ad76c82371bd8f191061e866a13f5e1f69b2884bc2f5edcdbc7874a23903610",
    ),
  ]
  for entry in cases {
    let (hash, digest_len, expected) = entry
    let prk_omitted = @hkdf.extract(hash, secret=ikm)
    let prk_empty = @hkdf.extract(hash, secret=ikm, salt=b"")
    let prk_zeros = @hkdf.extract(
      hash,
      secret=ikm,
      salt=Bytes::make(digest_len, b'\x00'),
    )
    @test.assert_eq(@hex.encode(prk_omitted), expected)
    @test.assert_eq(prk_empty, prk_omitted)
    @test.assert_eq(prk_zeros, prk_omitted)
  }
}

///|
test "long salt, long secret, long info, empty PRK, and overlong PRK match Go 1.26.5" {
  let long_secret = pattern_bytes(300, 37, 11)
  let long_info = pattern_bytes(310, 41, 13)
  let cases : ReadOnlyArray[
    (@crypto.Hash, Int32, Int32, String, String, String, String),
  ] = [
    (
      Sha1,
      20,
      64,
      "4f40c1f0a1a476ddd30b14e9e4ed2a1b9bbec3a3",
      "e8398af89cc967987b6e5f2e3db72a70ec651f5484a3b6a44aca9f2eb118651fb801fa",
      "81dce7cf81d08c121ebaaedfb2f93310",
      "6bf4524820e5ad46aa83eb02f5dcc346",
    ),
    (
      Sha256,
      32,
      64,
      "3a6a805e66200c8790cde2ea17814ab23e04243c120c95b8b13defcf17ea5f09",
      "a076bccdbccb710168ffbc93e56874979827a96047e6db3b8cd57323930987d2e0209648e3898faa5dfbcdcab47522",
      "508527bf2cbf28570282c0d6d548c9a1",
      "d16c7fe4ed93b9a85b1945fb406c223f",
    ),
    (
      Sha384,
      48,
      128,
      "a25b05046d6de028204eb073f4ad82f9cc8282a2c69ca8cb60baf7591c1135c622fdc972eb9d03ca6678611045d1b318",
      "ac57f9653a5e0cd4b563a22c8935c38ef09d27275b96cfdbb049f5f485ae6e3deda53d1c1fbc33a1ddfdba2d40df61992197a45c1d2f31c3dc8029d3ab184d",
      "082af3e7eec4bcdceb9017c3fe0782c9",
      "ab74d7145c0d3a6dafaec70bbfbabd77",
    ),
    (
      Sha512,
      64,
      128,
      "d0dd5697ffe4e189df8e43d510db587da40a2082a7b291d81cf43e914bb286c4929a424853eb247f9ef22e849b5a1ac97e6cd84f6e93699d0a257f640647a4be",
      "8297377aeb278c992a380529612936ad4cd5f1d786254b0b05a98fba44d2ee3f5b17d39842707e184d9e930c5fb0a8db1430147f7ac83e321cfe61d0ba12560093656731b101291ae01a00db46a0f1",
      "e5a499a55bc1ab5f8eeaaa86afa2e4d8",
      "63f6831b23dccb6c4056671e196c324b",
    ),
  ]
  for entry in cases {
    let (
      hash,
      digest_len,
      block_size,
      expected_long_prk,
      expected_long_okm,
      expected_empty_prk_okm,
      expected_overlong_prk_okm,
    ) = entry
    let long_salt = pattern_bytes(block_size + 17, 23, 5)
    let prk = @hkdf.extract(hash, secret=long_secret, salt=long_salt)
    @test.assert_eq(@hex.encode(prk), expected_long_prk)
    let okm = @hkdf.expand(
      hash,
      pseudorandom_key=prk,
      info=long_info,
      key_len=digest_len + 15,
    )
    @test.assert_eq(@hex.encode(okm), expected_long_okm)
    @test.assert_eq(
      @hkdf.key(
        hash,
        secret=long_secret,
        salt=long_salt,
        info=long_info,
        key_len=digest_len + 15,
      ),
      okm,
    )
    let empty_prk_okm = @hkdf.expand(
      hash,
      pseudorandom_key=b"",
      info=b"ctx",
      key_len=16,
    )
    @test.assert_eq(@hex.encode(empty_prk_okm), expected_empty_prk_okm)
    let overlong_prk_okm = @hkdf.expand(
      hash,
      pseudorandom_key=pattern_bytes(block_size + 25, 11, 2),
      info=b"ctx",
      key_len=16,
    )
    @test.assert_eq(@hex.encode(overlong_prk_okm), expected_overlong_prk_okm)
  }
}

///|
test "non-zero BytesView offsets for secret, salt, info, and pseudorandom_key" {
  let secret = pattern_bytes(40, 31, 17)
  let salt = pattern_bytes(24, 19, 7)
  let info = pattern_bytes(29, 13, 3)
  let long_secret = pattern_bytes(300, 37, 11)
  let long_info = pattern_bytes(310, 41, 13)
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for hash in hashes {
    let prk_plain = @hkdf.extract(hash, secret~, salt~)
    let prk_sliced = @hkdf.extract(
      hash,
      secret=wrap_view(secret),
      salt=wrap_view(salt),
    )
    @test.assert_eq(prk_sliced, prk_plain)

    let okm_plain = @hkdf.expand(
      hash,
      pseudorandom_key=prk_plain,
      info~,
      key_len=77,
    )
    let okm_sliced = @hkdf.expand(
      hash,
      pseudorandom_key=wrap_view(prk_plain),
      info=wrap_view(info),
      key_len=77,
    )
    @test.assert_eq(okm_sliced, okm_plain)

    let key_plain = @hkdf.key(hash, secret~, salt~, info~, key_len=77)
    let key_sliced = @hkdf.key(
      hash,
      secret=wrap_view(secret),
      salt=wrap_view(salt),
      info=wrap_view(info),
      key_len=77,
    )
    @test.assert_eq(key_sliced, key_plain)

    // Streaming path (> 256B secret and info) with non-zero view offsets
    let long_plain = @hkdf.key(
      hash,
      secret=long_secret,
      salt~,
      info=long_info,
      key_len=77,
    )
    let long_sliced = @hkdf.key(
      hash,
      secret=wrap_view(long_secret),
      salt=wrap_view(salt),
      info=wrap_view(long_info),
      key_len=77,
    )
    @test.assert_eq(long_sliced, long_plain)
  }
}

///|
test "invalid key_len errors and HkdfError Show/Debug" {
  let prk = Bytes::make(32, b'\x42')
  let limits : ReadOnlyArray[(@crypto.Hash, Int32)] = [
    (Sha1, 5100),
    (Sha256, 8160),
    (Sha384, 12240),
    (Sha512, 16320),
  ]
  for entry in limits {
    let (hash, max_len) = entry
    let invalid_lens : ReadOnlyArray[Int32] = [
      -1,
      -2147483648,
      max_len + 1,
      2147483647,
    ]
    for bad_len in invalid_lens {
      let expand_res = Some(
        @hkdf.expand(hash, pseudorandom_key=prk, key_len=bad_len),
      ) catch {
        _ => None
      }
      @test.assert_eq(expand_res is None, true)
      let key_res = Some(@hkdf.key(hash, secret=b"secret", key_len=bad_len)) catch {
        _ => None
      }
      @test.assert_eq(key_res is None, true)
    }
  }

  let neg_res = Ok(@hkdf.expand(Sha256, pseudorandom_key=prk, key_len=-1)) catch {
    e => Err(e)
  }
  let err_neg = match neg_res {
    Err(e) => e
    Ok(_) => fail("expected HkdfError for negative key_len")
  }
  inspect(
    err_neg.to_string(),
    content="hkdf: key length must be non-negative: -1",
  )
  inspect(
    @debug.to_string(err_neg),
    content="HkdfError(\"hkdf: key length must be non-negative: -1\")",
  )

  let big_res = Ok(@hkdf.key(Sha256, secret=b"s", key_len=8161)) catch {
    e => Err(e)
  }
  let err_big = match big_res {
    Err(e) => e
    Ok(_) => fail("expected HkdfError for oversized key_len")
  }
  inspect(
    err_big.to_string(),
    content="hkdf: requested key length 8161 exceeds maximum 8160",
  )
}

///|
test "exact block-size salt, empty secret, and short nonempty PRK match Go 1.26.5" {
  // Independent Go 1.26.5 vectors pinning exact block-size HMAC keys (must NOT
  // be pre-hashed) vs block_size + 1 keys (MUST be pre-hashed), empty secrets,
  // and nonempty PRKs shorter than HashLen.
  let cases : ReadOnlyArray[(@crypto.Hash, Int32, String, String, String)] = [
    (
      Sha1,
      64,
      "171528687c1ed1a16af983c08fcc01c50f698241",
      "d573e0ab7b188c1bad24df3d7440fc2a2c3cb448",
      "ded879463710892b07cfb25d1f2b04be",
    ),
    (
      Sha256,
      64,
      "e85cffc652260de36a1ddbb0cac32dc4cf975b7cdbc0468fc61847947ba83b25",
      "d8dcfa9ddfed8fd078bb0531ba6f4ac3d4fee7417a621c4bc380f0b6e83894eb",
      "40d4d0532db0f816d39864555de5ce92",
    ),
    (
      Sha384,
      128,
      "971ee3b70445c515e3915f87b52f5db01ec30d1d6f45730e4d3fa20a1853d3b286b41ba709e342fcccb1bfbd10584578",
      "c57bb1239963d6b83392e5bc0298f7418137dda1c2f13373ad194e7983cd773e8d18eb87233e21eee0ec5b0940b616cd",
      "07876931f54db5b458acbc0f46eb72f2",
    ),
    (
      Sha512,
      128,
      "35b9710b0679e1272509fb071e5d8af3a11520b06929ae560c46e27eebc5a36332144ce1e8cf8041ba33e1dd7c882f7227a89713fe00ad2aa533c0514aedb32e",
      "bbf7300113dd6a633f6005b7a7ae700a168e0f85d58ec14240e0fa2db5b5d5ecee72425c94e128ca10acff40f86194648c0f1f97d44c1655b322bdd349c858dc",
      "b21b7115523ba7182f098089c278c35b",
    ),
  ]
  for entry in cases {
    let (hash, block_size, expected_exact, expected_plus1, expected_short_prk) = entry
    let salt_exact = pattern_bytes(block_size, 7, 1)
    let salt_plus1 = pattern_bytes(block_size + 1, 7, 1)
    @test.assert_eq(
      @hex.encode(@hkdf.extract(hash, secret=b"", salt=salt_exact)),
      expected_exact,
    )
    @test.assert_eq(
      @hex.encode(@hkdf.extract(hash, secret=b"", salt=salt_plus1)),
      expected_plus1,
    )
    @test.assert_eq(
      @hex.encode(
        @hkdf.expand(hash, pseudorandom_key=b"\x01", info=b"ctx", key_len=16),
      ),
      expected_short_prk,
    )
  }
}

///|
test "Hash Eq and Debug" {
  let sha256 : @crypto.Hash = Sha256
  let sha512 : @crypto.Hash = Sha512
  let sha1 : @crypto.Hash = Sha1
  let sha384 : @crypto.Hash = Sha384
  inspect(sha256 == Sha256, content="true")
  inspect(sha256.equal(Sha256), content="true")
  inspect(sha256 == sha512, content="false")
  inspect(sha1 != sha384, content="true")
  inspect(@debug.to_string(sha1), content="Sha1")
  inspect(@debug.to_string(sha256), content="Sha256")
  inspect(@debug.to_string(sha384), content="Sha384")
  inspect(@debug.to_string(sha512), content="Sha512")
}
