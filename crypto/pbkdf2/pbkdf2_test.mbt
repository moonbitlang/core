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
fn repeat_byte(b : Byte, len : Int32) -> Bytes {
  Bytes::make(len, b)
}

///|
test "RFC 6070 PBKDF2-HMAC-SHA1 vectors" {
  // RFC 6070 Section 2, Test Vectors 1, 2, 3, 5, 6
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=b"password", salt=b"salt", iter=1, key_len=20),
    ),
    content="0c60c80f961f0e71f3a9b524af6012062fe037a6",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=b"password", salt=b"salt", iter=2, key_len=20),
    ),
    content="ea6c014dc72d6f8ccd1ed92ace1d41f0d8de8957",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha1,
        password=b"password",
        salt=b"salt",
        iter=4096,
        key_len=20,
      ),
    ),
    content="4b007901b765489abead49d926f721d065a429c1",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha1,
        password=b"passwordPASSWORDpassword",
        salt=b"saltSALTsaltSALTsaltSALTsaltSALTsalt",
        iter=4096,
        key_len=25,
      ),
    ),
    content="3d2eec4fe41c849b80c8d83662c0e44a8b291a964cf2f07038",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha1,
        password=b"pass\x00word",
        salt=b"sa\x00lt",
        iter=4096,
        key_len=16,
      ),
    ),
    content="56fa6aa75548099dcc37d7f03425e0c3",
  )
}

///|
test "PBKDF2-HMAC-SHA256 vectors (RFC 7914 / Go 1.26.5)" {
  // RFC 7914 Section 11 test vectors
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=b"passwd", salt=b"salt", iter=1, key_len=64),
    ),
    content="55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"Password",
        salt=b"NaCl",
        iter=80000,
        key_len=64,
      ),
    ),
    content="4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"password",
        salt=b"salt",
        iter=1,
        key_len=32,
      ),
    ),
    content="120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"password",
        salt=b"salt",
        iter=2,
        key_len=32,
      ),
    ),
    content="ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"password",
        salt=b"salt",
        iter=4096,
        key_len=32,
      ),
    ),
    content="c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"passwordPASSWORDpassword",
        salt=b"saltSALTsaltSALTsaltSALTsaltSALTsalt",
        iter=4096,
        key_len=40,
      ),
    ),
    content="348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1c635518c7dac47e9",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"pass\x00word",
        salt=b"sa\x00lt",
        iter=4096,
        key_len=16,
      ),
    ),
    content="89b69d0516f829893c696226650a8687",
  )
}

///|
test "PBKDF2-HMAC-SHA384 vectors (Go 1.26.5)" {
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha384,
        password=b"password",
        salt=b"salt",
        iter=1,
        key_len=48,
      ),
    ),
    content="c0e14f06e49e32d73f9f52ddf1d0c5c7191609233631dadd76a567db42b78676b38fc800cc53ddb642f5c74442e62be4",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha384,
        password=b"password",
        salt=b"salt",
        iter=2,
        key_len=48,
      ),
    ),
    content="54f775c6d790f21930459162fc535dbf04a939185127016a04176a0730c6f1f4fb48832ad1261baadd2cedd50814b1c8",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha384,
        password=b"password",
        salt=b"salt",
        iter=4096,
        key_len=48,
      ),
    ),
    content="559726be38db125bc85ed7895f6e3cf574c7a01c080c3447db1e8a76764deb3c307b94853fbe424f6488c5f4f1289626",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha384,
        password=b"passwordPASSWORDpassword",
        salt=b"saltSALTsaltSALTsaltSALTsaltSALTsalt",
        iter=10,
        key_len=100,
      ),
    ),
    content="e163c1fe496c06a51d68dd99684b9ea296e8e3d0c92aea8fb6cc576cf162126597bd5be386522a32da46ab774e50dedeccfd9e02802450b5b31f9fb910f902c419b0446e3c34c54f9ce6d55c273cba56f1e6e8d5867904ea7755e128fba17aa67f22fe69",
  )
}

///|
test "PBKDF2-HMAC-SHA512 vectors (Go 1.26.5)" {
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha512,
        password=b"password",
        salt=b"salt",
        iter=1,
        key_len=64,
      ),
    ),
    content="867f70cf1ade02cff3752599a3a53dc4af34c7a669815ae5d513554e1c8cf252c02d470a285a0501bad999bfe943c08f050235d7d68b1da55e63f73b60a57fce",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha512,
        password=b"password",
        salt=b"salt",
        iter=2,
        key_len=64,
      ),
    ),
    content="e1d9c16aa681708a45f5c7c4e215ceb66e011a2e9f0040713f18aefdb866d53cf76cab2868a39b9f7840edce4fef5a82be67335c77a6068e04112754f27ccf4e",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha512,
        password=b"password",
        salt=b"salt",
        iter=4096,
        key_len=64,
      ),
    ),
    content="d197b1b33db0143e018b12f3d1d1479e6cdebdcc97c5c0f87f6902e072f457b5143f30602641b3d55cd335988cb36b84376060ecd532e039b742a239434af2d5",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha512,
        password=b"passwordPASSWORDpassword",
        salt=b"saltSALTsaltSALTsaltSALTsaltSALTsalt",
        iter=10,
        key_len=130,
      ),
    ),
    content="85f8e3ba00a9f21192c310c0e51785a4f8f63dbfeb1b4a61961688be561a19f662ac04c70e45b7f2f035c6a6966485d6d573bfd05adcade79f1040075b7955410883086d0074b59eed3a6196bb71a11ddacd7635221ee21570ff942fba467251804015111e7808d5738b40681b0ad35cbab7cdcc5fc61a40f2a34879720158e2e3ea",
  )
}

///|
test "passwords around HMAC block-size boundaries" {
  let pw63 = repeat_byte(b'a', 63)
  let pw64 = repeat_byte(b'a', 64)
  let pw65 = repeat_byte(b'a', 65)
  let pw127 = repeat_byte(b'b', 127)
  let pw128 = repeat_byte(b'b', 128)
  let pw129 = repeat_byte(b'b', 129)

  // SHA-1 (64-byte block)
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=pw63, salt=b"salt", iter=3, key_len=20),
    ),
    content="d987aeca9522e1e9f7a76beba90fe4a23c532d60",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=pw64, salt=b"salt", iter=3, key_len=20),
    ),
    content="4059241ba7b24202cf96c30b59da690ed99c922f",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=pw65, salt=b"salt", iter=3, key_len=20),
    ),
    content="cfc589029dc949cd575f6f8b0bab91a77dd3dc82",
  )

  // SHA-256 (64-byte block)
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=pw63, salt=b"salt", iter=3, key_len=32),
    ),
    content="04394a5cdf2c28055ddd18dc9163a8ce39037cada933a7ca9855f719378c254e",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=pw64, salt=b"salt", iter=3, key_len=32),
    ),
    content="f8a04d441cbf044fcfcc492ce74e7b1cef6fdeaf4526d687edbc819f0300855f",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=pw65, salt=b"salt", iter=3, key_len=32),
    ),
    content="4afd8eda1227ba57eff25d7df2a645bc0759ef0054192865b075c70a5c7a4a4e",
  )

  // SHA-384 (128-byte block)
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha384, password=pw127, salt=b"salt", iter=3, key_len=48),
    ),
    content="51ed4f7342ecde587810c64492de22aea6b3593670a8b412b9950d741be3dc5296b7b5560f505b2d9d1d4e351947161c",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha384, password=pw128, salt=b"salt", iter=3, key_len=48),
    ),
    content="bc4a50785634501daac94476d4177c156656f91f142b651ff3744262f762d82da991d8232f882d4ce16bb246f7b6eb85",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha384, password=pw129, salt=b"salt", iter=3, key_len=48),
    ),
    content="bb74fd293582c94fa6bf93e3ef128b3221d5f0bef0e617c8a3070b4d6a91cdf862e7350fb0b01e1ed7ae2e386f993990",
  )

  // SHA-512 (128-byte block)
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha512, password=pw127, salt=b"salt", iter=3, key_len=64),
    ),
    content="9e36df883e069e235ae55849fa8f4ee1e2bbb5acae357673bf12b60dbb97d1734e8fa312b98652a9cd947b1bdb35a5fb632a9993719f2acc0c393da5babc2a62",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha512, password=pw128, salt=b"salt", iter=3, key_len=64),
    ),
    content="821a9f6ea01273c31c9e7dd145e292f054628c6e03d113acc4379fcd0751745bbb7eb216c3cbdb0c53706ff41cc8010fb7b4822cfed3d2bb79e4f60ac1eef8f8",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha512, password=pw129, salt=b"salt", iter=3, key_len=64),
    ),
    content="ed96cb43b08e5a84201afef00cdd57a2c1d987a41d3d60108862937c80cb23e765a729c8adde6d54657190005ae4b554d4b4d8d9d796cb5089cbba284070cf19",
  )
}

///|
test "empty inputs, long salt, and multi-block key lengths" {
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=b"", salt=b"salt", iter=5, key_len=32),
    ),
    content="ab1d7cb38e07467cb81c86dfe16d7a657f01f3430e8b25e7d8c1798d51bb6459",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha256, password=b"password", salt=b"", iter=5, key_len=32),
    ),
    content="d2af665eed2ef38057da23b5677fa5ef7c30087892dc48c31cf7e224290fc60a",
  )
  inspect(
    @hex.encode(@pbkdf2.key(Sha256, password=b"", salt=b"", iter=5, key_len=32)),
    content="175e955e8313459d689f8d811366083e3bc0563d38799aa49f4cac7e4a6eb262",
  )

  let long_salt = repeat_byte(b's', 200)
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha256,
        password=b"password",
        salt=long_salt,
        iter=5,
        key_len=33,
      ),
    ),
    content="29115e4f49208f33f6c8533421af82d20ee48d8b461bb15d1f92a645ee70b87fac",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(
        Sha512,
        password=b"password",
        salt=long_salt,
        iter=5,
        key_len=65,
      ),
    ),
    content="46f11baaa7dfa4a00eedc36f6e81ec85c1fa495c7e32a78a9c66c887db3d8f02cd984e06e4201dde142df5aad4cbbe959a76c120927e2a1ee924597cbf33b88126",
  )

  // Key length boundary cases: 1, hash_len - 1, hash_len + 1, 3 * hash_len
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=b"password", salt=b"salt", iter=5, key_len=1),
    ),
    content="1a",
  )
  inspect(
    @hex.encode(
      @pbkdf2.key(Sha1, password=b"password", salt=b"salt", iter=5, key_len=60),
    ),
    content="1a6192e53a6f18673cf3c0e707d330e77985e7a40faa6e2f021726cdd5a026e2cab70ee4fddd8a31834cc0ccb1dc41ca2a3f193a794d7acc82cdd61f",
  )
  let dk1 = @pbkdf2.key(
    Sha256,
    password=b"password",
    salt=b"salt",
    iter=5,
    key_len=1,
  )
  let dk31 = @pbkdf2.key(
    Sha256,
    password=b"password",
    salt=b"salt",
    iter=5,
    key_len=31,
  )
  let dk33 = @pbkdf2.key(
    Sha256,
    password=b"password",
    salt=b"salt",
    iter=5,
    key_len=33,
  )
  let dk96 = @pbkdf2.key(
    Sha256,
    password=b"password",
    salt=b"salt",
    iter=5,
    key_len=96,
  )
  inspect(@hex.encode(dk1), content="65")
  inspect(
    @hex.encode(dk31),
    content="65cc4b332e89aa90252ddca8fd3641d5b830f2216a6ab2669c15f30e652f54",
  )
  inspect(
    @hex.encode(dk33),
    content="65cc4b332e89aa90252ddca8fd3641d5b830f2216a6ab2669c15f30e652f542c1d",
  )
  inspect(
    @hex.encode(dk96),
    content="65cc4b332e89aa90252ddca8fd3641d5b830f2216a6ab2669c15f30e652f542c1d55596e5443a6b5cd644c445bb9577fdfe74eab5c3c594b96956c228363c7e97297fbaffc410875ca61438ff49ce9a0ff383061f49adfd3987465e1eaf89598",
  )
  // Prefix consistency across derived key lengths
  @test.assert_eq(dk1[:], dk96[:1])
  @test.assert_eq(dk31[:], dk96[:31])
  @test.assert_eq(dk33[:], dk96[:33])

  // Multi-byte big-endian block counter (> 255 blocks: blocks 256 and 257)
  let dk5121 = @pbkdf2.key(
    Sha1,
    password=b"password",
    salt=b"salt",
    iter=1,
    key_len=5121,
  )
  inspect(dk5121.length(), content="5121")
  inspect(
    @hex.encode(dk5121[:20]),
    content="0c60c80f961f0e71f3a9b524af6012062fe037a6",
  )
  inspect(
    @hex.encode(dk5121[5100:]),
    content="89b0537aa21739e7b940a64b6420bfde6ece34ed35",
  )
}

///|
test "non-zero BytesView offsets for password and salt" {
  let pw_buf = b"___password___"
  let salt_buf = b"***salt***"
  let pw_view = pw_buf[3:11]
  let salt_view = salt_buf[3:7]
  let hashes : ReadOnlyArray[@pbkdf2.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for hash in hashes {
    let expected = @pbkdf2.key(
      hash,
      password=b"password",
      salt=b"salt",
      iter=7,
      key_len=40,
    )
    let actual = @pbkdf2.key(
      hash,
      password=pw_view,
      salt=salt_view,
      iter=7,
      key_len=40,
    )
    @test.assert_eq(actual, expected)
  }

  // Sliced passwords and salts starting at large unaligned offsets (65 and 129)
  // and with lengths exceeding the 64- and 128-byte HMAC block sizes.
  let long_pw65_buf = repeat_byte(b'X', 65) + repeat_byte(b'a', 65) + b"YYYY"
  let long_pw129_buf = repeat_byte(b'X', 129) + repeat_byte(b'b', 129) + b"YYYY"
  let long_salt65_buf = repeat_byte(b'Z', 65) + repeat_byte(b's', 200) + b"WWWW"
  let long_salt129_buf = repeat_byte(b'Z', 129) +
    repeat_byte(b's', 200) +
    b"WWWW"
  let long_salt65_view = long_salt65_buf[65:265]
  let long_salt129_view = long_salt129_buf[129:329]

  let expected_sha1 = @pbkdf2.key(
    Sha1,
    password=repeat_byte(b'a', 65),
    salt=repeat_byte(b's', 200),
    iter=3,
    key_len=25,
  )
  let actual_sha1 = @pbkdf2.key(
    Sha1,
    password=long_pw65_buf[65:130],
    salt=long_salt65_view,
    iter=3,
    key_len=25,
  )
  @test.assert_eq(actual_sha1, expected_sha1)

  let expected_sha256 = @pbkdf2.key(
    Sha256,
    password=repeat_byte(b'a', 65),
    salt=repeat_byte(b's', 200),
    iter=3,
    key_len=32,
  )
  let actual_sha256 = @pbkdf2.key(
    Sha256,
    password=long_pw65_buf[65:130],
    salt=long_salt65_view,
    iter=3,
    key_len=32,
  )
  @test.assert_eq(actual_sha256, expected_sha256)

  let expected_sha384 = @pbkdf2.key(
    Sha384,
    password=repeat_byte(b'b', 129),
    salt=repeat_byte(b's', 200),
    iter=3,
    key_len=48,
  )
  let actual_sha384 = @pbkdf2.key(
    Sha384,
    password=long_pw129_buf[129:258],
    salt=long_salt129_view,
    iter=3,
    key_len=48,
  )
  @test.assert_eq(actual_sha384, expected_sha384)

  let expected_sha512 = @pbkdf2.key(
    Sha512,
    password=repeat_byte(b'b', 129),
    salt=repeat_byte(b's', 200),
    iter=3,
    key_len=64,
  )
  let actual_sha512 = @pbkdf2.key(
    Sha512,
    password=long_pw129_buf[129:258],
    salt=long_salt129_view,
    iter=3,
    key_len=64,
  )
  @test.assert_eq(actual_sha512, expected_sha512)
}

///|
test "invalid parameters raise Pbkdf2Error" {
  let err_iter_zero = Ok(
    @pbkdf2.key(Sha256, password=b"password", salt=b"salt", iter=0, key_len=32),
  ) catch {
    e => Err(e)
  }
  match err_iter_zero {
    Err(e) => {
      inspect(
        e.to_string(),
        content="pbkdf2: iteration count must be positive, got 0",
      )
      inspect(@debug.to_string(e), content="InvalidIterationCount(0)")
    }
    Ok(_) => fail("expected error for iter=0")
  }

  let err_iter_neg = Ok(
    @pbkdf2.key(Sha256, password=b"password", salt=b"salt", iter=-5, key_len=32),
  ) catch {
    e => Err(e)
  }
  match err_iter_neg {
    Err(e) =>
      inspect(
        e.to_string(),
        content="pbkdf2: iteration count must be positive, got -5",
      )
    Ok(_) => fail("expected error for iter=-5")
  }

  let err_iter_min = Ok(
    @pbkdf2.key(
      Sha1,
      password=b"password",
      salt=b"salt",
      iter=-2147483648,
      key_len=20,
    ),
  ) catch {
    e => Err(e)
  }
  match err_iter_min {
    Err(e) =>
      inspect(
        e.to_string(),
        content="pbkdf2: iteration count must be positive, got -2147483648",
      )
    Ok(_) => fail("expected error for iter=-2147483648")
  }

  let err_len_zero = Ok(
    @pbkdf2.key(Sha256, password=b"password", salt=b"salt", iter=1, key_len=0),
  ) catch {
    e => Err(e)
  }
  match err_len_zero {
    Err(e) => {
      inspect(
        e.to_string(),
        content="pbkdf2: key length must be positive, got 0",
      )
      inspect(@debug.to_string(e), content="InvalidKeyLength(0)")
    }
    Ok(_) => fail("expected error for key_len=0")
  }

  let err_len_neg = Ok(
    @pbkdf2.key(Sha512, password=b"password", salt=b"salt", iter=1, key_len=-1),
  ) catch {
    e => Err(e)
  }
  match err_len_neg {
    Err(e) =>
      inspect(
        e.to_string(),
        content="pbkdf2: key length must be positive, got -1",
      )
    Ok(_) => fail("expected error for key_len=-1")
  }

  let err_len_min = Ok(
    @pbkdf2.key(
      Sha384,
      password=b"password",
      salt=b"salt",
      iter=1,
      key_len=-2147483648,
    ),
  ) catch {
    e => Err(e)
  }
  match err_len_min {
    Err(e) =>
      inspect(
        e.to_string(),
        content="pbkdf2: key length must be positive, got -2147483648",
      )
    Ok(_) => fail("expected error for key_len=-2147483648")
  }
}

///|
test "Hash equality and debug representation" {
  let h : @pbkdf2.Hash = Sha256
  inspect(h.equal(Sha256), content="true")
  inspect(h.equal(Sha512), content="false")
  @test.assert_eq(h, Sha256)
  @test.assert_not_eq(@pbkdf2.Hash::Sha1, Sha384)
  inspect(@debug.to_string(@pbkdf2.Hash::Sha1), content="Sha1")
  inspect(@debug.to_string(@pbkdf2.Hash::Sha256), content="Sha256")
  inspect(@debug.to_string(@pbkdf2.Hash::Sha384), content="Sha384")
  inspect(@debug.to_string(@pbkdf2.Hash::Sha512), content="Sha512")
}
