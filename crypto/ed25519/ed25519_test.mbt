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
fn hex_bytes(s : String) -> Bytes raise {
  @hex.decode(s)
}

///|
fn check_vector(
  seed_hex : String,
  pub_hex : String,
  msg_hex : String,
  sig_hex : String,
) -> Unit raise {
  let seed = hex_bytes(seed_hex)
  let expected_pub = hex_bytes(pub_hex)
  let msg = hex_bytes(msg_hex)
  let expected_sig = hex_bytes(sig_hex)
  let priv_key = @ed25519.PrivateKey::from_seed(seed)
  @test.assert_eq(priv_key.seed(), seed)
  let pub_key = priv_key.public_key()
  @test.assert_eq(pub_key.to_bytes(), expected_pub)
  let parsed_pub = @ed25519.PublicKey::from_bytes(expected_pub)
  @test.assert_eq(pub_key.to_bytes(), parsed_pub.to_bytes())
  let sig = priv_key.sign(msg)
  @test.assert_eq(sig, expected_sig)
  assert_true(pub_key.verify(msg, signature=sig))
  assert_true(parsed_pub.verify(msg, signature=sig))
}

///|
test "RFC 8032 section 7.1 TEST 1 (empty message)" {
  check_vector(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60", "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a",
    "", "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",
  )
}

///|
test "RFC 8032 section 7.1 TEST 2 (1-byte message)" {
  check_vector(
    "4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb", "3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c",
    "72", "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00",
  )
}

///|
test "RFC 8032 section 7.1 TEST 3 (2-byte message)" {
  check_vector(
    "c5aa8df43f9f837bedb7442f31dcb7b166d38535076f094b85ce3a2e0b4458f7", "fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025",
    "af82", "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a",
  )
}

///|
const RFC8032_TEST1024_MSG_HEX : String = "08b8b2b733424243760fe426a4b54908" +
  "632110a66c2f6591eabd3345e3e4eb98" +
  "fa6e264bf09efe12ee50f8f54e9f77b1" +
  "e355f6c50544e23fb1433ddf73be84d8" +
  "79de7c0046dc4996d9e773f4bc9efe57" +
  "38829adb26c81b37c93a1b270b20329d" +
  "658675fc6ea534e0810a4432826bf58c" +
  "941efb65d57a338bbd2e26640f89ffbc" +
  "1a858efcb8550ee3a5e1998bd177e93a" +
  "7363c344fe6b199ee5d02e82d522c4fe" +
  "ba15452f80288a821a579116ec6dad2b" +
  "3b310da903401aa62100ab5d1a36553e" +
  "06203b33890cc9b832f79ef80560ccb9" +
  "a39ce767967ed628c6ad573cb116dbef" +
  "efd75499da96bd68a8a97b928a8bbc10" +
  "3b6621fcde2beca1231d206be6cd9ec7" +
  "aff6f6c94fcd7204ed3455c68c83f4a4" +
  "1da4af2b74ef5c53f1d8ac70bdcb7ed1" +
  "85ce81bd84359d44254d95629e9855a9" +
  "4a7c1958d1f8ada5d0532ed8a5aa3fb2" +
  "d17ba70eb6248e594e1a2297acbbb39d" +
  "502f1a8c6eb6f1ce22b3de1a1f40cc24" +
  "554119a831a9aad6079cad88425de6bd" +
  "e1a9187ebb6092cf67bf2b13fd65f270" +
  "88d78b7e883c8759d2c4f5c65adb7553" +
  "878ad575f9fad878e80a0c9ba63bcbcc" +
  "2732e69485bbc9c90bfbd62481d9089b" +
  "eccf80cfe2df16a2cf65bd92dd597b07" +
  "07e0917af48bbb75fed413d238f5555a" +
  "7a569d80c3414a8d0859dc65a46128ba" +
  "b27af87a71314f318c782b23ebfe808b" +
  "82b0ce26401d2e22f04d83d1255dc51a" +
  "ddd3b75a2b1ae0784504df543af8969b" +
  "e3ea7082ff7fc9888c144da2af58429e" +
  "c96031dbcad3dad9af0dcbaaaf268cb8" +
  "fcffead94f3c7ca495e056a9b47acdb7" +
  "51fb73e666c6c655ade8297297d07ad1" +
  "ba5e43f1bca32301651339e22904cc8c" +
  "42f58c30c04aafdb038dda0847dd988d" +
  "cda6f3bfd15c4b4c4525004aa06eeff8" +
  "ca61783aacec57fb3d1f92b0fe2fd1a8" +
  "5f6724517b65e614ad6808d6f6ee34df" +
  "f7310fdc82aebfd904b01e1dc54b2927" +
  "094b2db68d6f903b68401adebf5a7e08" +
  "d78ff4ef5d63653a65040cf9bfd4aca7" +
  "984a74d37145986780fc0b16ac451649" +
  "de6188a7dbdf191f64b5fc5e2ab47b57" +
  "f7f7276cd419c17a3ca8e1b939ae49e4" +
  "88acba6b965610b5480109c8b17b80e1" +
  "b7b750dfc7598d5d5011fd2dcc5600a3" +
  "2ef5b52a1ecc820e308aa342721aac09" +
  "43bf6686b64b2579376504ccc493d97e" +
  "6aed3fb0f9cd71a43dd497f01f17c0e2" +
  "cb3797aa2a2f256656168e6c496afc5f" +
  "b93246f6b1116398a346f1a641f3b041" +
  "e989f7914f90cc2c7fff357876e506b5" +
  "0d334ba77c225bc307ba537152f3f161" +
  "0e4eafe595f6d9d90d11faa933a15ef1" +
  "369546868a7f3a45a96768d40fd9d034" +
  "12c091c6315cf4fde7cb68606937380d" +
  "b2eaaa707b4c4185c32eddcdd306705e" +
  "4dc1ffc872eeee475a64dfac86aba41c" +
  "0618983f8741c5ef68d3a101e8a3b8ca" +
  "c60c905c15fc910840b94c00a0b9d0"

///|
test "RFC 8032 section 7.1 TEST 1024 (1023-byte message)" {
  check_vector(
    "f5e5767cf153319517630f226876b86c8160cc583bc013744c6bf255f5cc0ee5",
    "278117fc144c72340f67d0f2316e8386ceffbf2b2428c9c51fef7c597f1d426e",
    RFC8032_TEST1024_MSG_HEX,
    "0aab4c900501b3e24d7cdf4663326a3a87df5e4843b2cbdb67cbf6e460fec350aa5371b1508f9f4528ecea23c436d94b5e8fcd4f681e30a6ac00a9704a188a03",
  )
}

///|
test "RFC 8032 section 7.1 TEST SHA(abc)" {
  check_vector(
    "833fe62409237b9d62ec77587520911e9a759cec1d19755b7da901b96dca3d42", "ec172b93ad5e563bf4932c70e1245034c35467ef2efd4d64ebf819683467e2bf",
    "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
    "dc2a4459e7369633a52b1bf277839a00201009a3efbf3ecb69bea2186c26b58909351fc9ac90b3ecfdfbc7c66431e0303dca179c138ac17ad9bef1177331a704",
  )
}

///|
test "Go 1.26.5 crypto/ed25519 cross-check vectors" {
  check_vector(
    "06d339b4878c4766b9db490af4185752be853d280d81a4e105cbb0be5e1a0d15", "3885af49f383174af2977cf063e4f7305cc69f3ea85b2858b7e07cc86ef3a6c1",
    "", "a3900472a647cd558b07761c4780744d3a8564b3c832dadb8f0ad1277878144229f2a7f43af080449736cf6d5b366a49ca5ece99f0d0015f196dfe8e8ceca00f",
  )
  check_vector(
    "1edfcf5c73599ab094d8bf183fdfd3b6402f935d60ceee1ae0465f2c0dd7a8c9", "e5b73178a4ff0814c90cad85cf0acc71ee771f52dff22b4d0b3d18e032c6ae25",
    "2c", "d164bef59f4447fbdb8e81b315c0bc8ff4482408d2960d1569a67e6c0b3f68c25d1b4bc630c1ff63a566e2bde04825e67346ac148366d9ff07f7e32bc2bb9c0c",
  )
  check_vector(
    "ff5c5307ed2a3aafc564469f98f6e283e79e37c0d435fa1eec23052b962ab6bc", "4360cc46dae6b7455be5c7979cffab419dbcd70dcd0747ad7750ea025207228e",
    "515e6b7885929facb9c6d3e0edfa0714212e3b4855626f7c8996a3b0bdcad7", "5cec23ea9b05e0f36a677244959c95193279d01f5806d7b8da5714f12bf58dc559f6974f67fa371016a4935343b42ecc8cd7d338c8d12a97e8944ed4a331ef09",
  )
  check_vector(
    "867d43a12c62573a851d4f3f0ac7b5dbb427d5c19ec905d9c3be53e7804788bd", "ad6b7e578f346446b24258d374bea10f1aa0ca85179d465ad40b231834415b1e",
    "7683909daab7c4d1deebf805121f2c394653606d7a8794a1aebbc8d5e2effc09", "9de422f543288d5fe5d140ea227ca1b0c0c42cec4c1e35d26f6c6c28a91b2a7072a51b87d2b7defb0b45b290406bbc29118faeb7297d3d0baa1b7c4a402ee90d",
  )
  check_vector(
    "644d5fbebe6c550064ddffa276bcdddea851ca3a9d3a4a725a904f6547f2c905", "612103ea72b13fbd4516e4b3384d093d173c12ebbd762aa9542e20ef1d90ac1a",
    "9ba8b5c2cfdce9f603101d2a3744515e6b7885929facb9c6d3e0edfa0714212e3b4855626f7c8996a3b0bdcad7e4f1fe0b1825323f4c596673808d9aa7b4c1ce",
    "667ec68ebd4bd16f62c85af4c63ac1b9c0ed079b91f32523cd00781548df71b68d478ee0d7644d2b2c336993c6dd17f617145d6043294c1d0f65eebfec8b7d0f",
  )
  check_vector(
    "c7e3d4d980afd1deda8eb5d8da691624057e9f47f473c6a71f13c7a059f47050", "bb143c9aaa3aa6e68693b8ae1c09c75ce02e0d78569969404a0ffb6a1e4bc0e7",
    "c0cddae7f4010e1b2835424f5c697683909daab7c4d1deebf805121f2c394653606d7a8794a1aebbc8d5e2effc091623303d4a5764717e8b98a5b2bfccd9e6f3000d1a2734414e5b6875828f9ca9b6c3d0ddeaf704111e2b3845525f6c798693a0adbac7d4e1eefb0815222f3c495663707d8a97a4b1becbd8e5f2ff0c192633404d",
    "da0be4b4652e679493578cc8b4c013cf7208b429674c97a35cb07c772bfc7c6d4d20a53ab285ab7a8dad30e55ec967e58c1cff6decf8fe49e1a509fd0e0cc501",
  )
}

///|
test "malleability rejection (S >= L)" {
  // Go crypto/ed25519 TestMalleability vector (RFC 8032 §5.1.7 S >= L)
  let msg = b"\x54\x65\x73\x74"
  let sig = hex_bytes(
    "7c38e026f29e14aabd059a0f2db8b0cd783040609a8be684db12f82a27774ab067654bce3832c2d76f8f6f5dafc08d9339d4eef676573336a5c51eb6f946b31d",
  )
  let pub_bytes = hex_bytes(
    "7d4d0e7f6153a69b6242b522abbee685fda4420f8834b108c3bdae369ef549fa",
  )
  let pub_key = @ed25519.PublicKey::from_bytes(pub_bytes)
  assert_false(pub_key.verify(msg, signature=sig))
  // Construct S == valid_S + L and S == L on a valid signature
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x42'))
  let pk = priv_key.public_key()
  let valid_sig = priv_key.sign(b"malleability")
  assert_true(pk.verify(b"malleability", signature=valid_sig))
  let l_bytes = hex_bytes(
    "edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  let malleated = valid_sig.to_fixedarray()
  let mut carry = 0
  for i = 0; i < 32; i = i + 1 {
    let sum = malleated[32 + i].to_int() + l_bytes[i].to_int() + carry
    malleated[32 + i] = (sum & 0xFF).to_byte()
    carry = sum >> 8
  }
  assert_false(
    pk.verify(
      b"malleability",
      signature=malleated.unsafe_reinterpret_as_bytes(),
    ),
  )
  let sig_eq_l = valid_sig.to_fixedarray()
  for i = 0; i < 32; i = i + 1 {
    sig_eq_l[32 + i] = l_bytes[i]
  }
  assert_false(
    pk.verify(b"malleability", signature=sig_eq_l.unsafe_reinterpret_as_bytes()),
  )
  for high_bit in [0x20, 0x40, 0x80] {
    let bad = valid_sig.to_fixedarray()
    bad[63] = (bad[63].to_int() | high_bit).to_byte()
    assert_false(
      pk.verify(b"malleability", signature=bad.unsafe_reinterpret_as_bytes()),
    )
  }
}

///|
test "bit flips, wrong key, and bad signature lengths" {
  let priv1 = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x11'))
  let priv2 = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x22'))
  let pub1 = priv1.public_key()
  let pub2 = priv2.public_key()
  @test.assert_not_eq(pub1.to_bytes(), pub2.to_bytes())
  let msg = b"the quick brown fox jumps over the lazy dog"
  let sig = priv1.sign(msg)
  assert_true(pub1.verify(msg, signature=sig))
  assert_false(pub2.verify(msg, signature=sig))
  assert_false(
    pub1.verify(b"the quick brown fox jumps over the lazy doG", signature=sig),
  )
  assert_false(pub1.verify(b"", signature=sig))
  for idx in [0, 1, 15, 31, 32, 33, 47, 62, 63] {
    let corrupted = sig.to_fixedarray()
    corrupted[idx] = (corrupted[idx].to_int() ^ 0x01).to_byte()
    assert_false(
      pub1.verify(msg, signature=corrupted.unsafe_reinterpret_as_bytes()),
    )
  }
  assert_false(pub1.verify(msg, signature=b""))
  assert_false(pub1.verify(msg, signature=sig[0:32]))
  assert_false(pub1.verify(msg, signature=sig[0:63]))
  let sig65 = FixedArray::make(65, b'\x00')
  for i = 0; i < 64; i = i + 1 {
    sig65[i] = sig[i]
  }
  assert_false(pub1.verify(msg, signature=sig65.unsafe_reinterpret_as_bytes()))
}

///|
test "small-order public keys and non-canonical R match Go 1.26.5" {
  // All 8 canonical low-order points on Edwards25519 and Go 1.26.5's exact
  // verify(A, "test", R=identity || S=0) outcomes:
  let cases : ReadOnlyArray[(String, Bool)] = [
    ("0100000000000000000000000000000000000000000000000000000000000000", true),
    ("ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", false),
    ("0000000000000000000000000000000000000000000000000000000000000000", false),
    ("0000000000000000000000000000000000000000000000000000000000000080", false),
    ("26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc05", false),
    ("26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc85", false),
    ("c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a", true),
    ("c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac03fa", false),
  ]
  let sig_id = FixedArray::make(64, b'\x00')
  sig_id[0] = b'\x01' // R = identity (0, 1), S = 0
  let sig_id_bytes = sig_id.unsafe_reinterpret_as_bytes()
  for i = 0; i < cases.length(); i = i + 1 {
    let (pk_hex, expected) = cases[i]
    let pk = @ed25519.PublicKey::from_bytes(hex_bytes(pk_hex))
    @test.assert_eq(pk.verify(b"test", signature=sig_id_bytes), expected)
  }
  // Non-canonical R (y = p + 1 and x == 0 && sign == 1) must be rejected
  let id_pk = @ed25519.PublicKey::from_bytes(
    hex_bytes(
      "0100000000000000000000000000000000000000000000000000000000000000",
    ),
  )
  let non_canon_r = hex_bytes(
    "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f0000000000000000000000000000000000000000000000000000000000000000",
  )
  assert_false(id_pk.verify(b"msg", signature=non_canon_r))
  let neg_zero_r = hex_bytes(
    "01000000000000000000000000000000000000000000000000000000000000800000000000000000000000000000000000000000000000000000000000000000",
  )
  assert_false(id_pk.verify(b"msg", signature=neg_zero_r))
  // C2SP/CCTV ed25519vectors mixed-order canonical key regression pair
  // (LowOrderResidue rejected vs cofactor-less match accepted)
  let mixed_pk = @ed25519.PublicKey::from_bytes(
    hex_bytes(
      "10eb7c3acfb2bed3e0d6ab89bf5a3d6afddd1176ce4812e38d9fd485058fdb1f",
    ),
  )
  let mixed_reject_sig = hex_bytes(
    "000000000000000000000000000000000000000000000000000000000000000037277d9335d380291ae2006fd4a07ba4ad582cb8d15e1f6ba48989cff3cca805",
  )
  let mixed_accept_sig = hex_bytes(
    "0000000000000000000000000000000000000000000000000000000000000000bf189c9ab4c04e8cc8d1460102a9aa7d8c4fcd20a8acd085289774c218f93103",
  )
  assert_false(
    mixed_pk.verify(b"use ristretto255 2", signature=mixed_reject_sig),
  )
  assert_true(
    mixed_pk.verify(b"use ristretto255 5", signature=mixed_accept_sig),
  )
}

///|
test "PublicKey::from_bytes and PrivateKey::from_seed error handling" {
  // Invalid seed lengths
  for bad_len in [0, 1, 31, 33, 64] {
    let res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::from_seed(Bytes::make(bad_len, b'\x00')),
    ) catch {
      e => Err(e)
    }
    match res {
      Err(err) => assert_true(err.to_string().contains("seed length"))
      Ok(_) => fail("expected seed length error")
    }
  }
  // Invalid public key lengths
  for bad_len in [0, 1, 31, 33, 64] {
    let res : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PublicKey::from_bytes(Bytes::make(bad_len, b'\x00')),
    ) catch {
      e => Err(e)
    }
    match res {
      Err(err) => assert_true(err.to_string().contains("public key length"))
      Ok(_) => fail("expected public key length error")
    }
  }
  // Non-canonical y >= p, x == 0 && sign == 1, and off-curve encoding
  let non_canon_pks : ReadOnlyArray[String] = [
    "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", // y = p
     "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", // y = p + 1
     "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f", // y = 2^255 - 1
     "0100000000000000000000000000000000000000000000000000000000000080", // x = 0, y = 1, sign = 1
     "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff", // x = 0, y = -1, sign = 1
     "0200000000000000000000000000000000000000000000000000000000000000", // off-curve y = 2
  ]
  for i = 0; i < non_canon_pks.length(); i = i + 1 {
    let bytes = hex_bytes(non_canon_pks[i])
    let res : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PublicKey::from_bytes(bytes),
    ) catch {
      e => Err(e)
    }
    match res {
      Err(err) => assert_true(err.to_string().contains("public key encoding"))
      Ok(_) => fail("expected invalid public key encoding error")
    }
  }
}

///|
test "non-zero BytesView offsets against RFC 8032 TEST 1024 (1023B SHA-512 direct block path)" {
  // 1,023-byte message at offset 9 ensures both nonce hash (32B prefix) and
  // challenge hash (64B R||A) enter SHA-512's direct multi-block loop.
  let seed = hex_bytes(
    "f5e5767cf153319517630f226876b86c8160cc583bc013744c6bf255f5cc0ee5",
  )
  let expected_pub = hex_bytes(
    "278117fc144c72340f67d0f2316e8386ceffbf2b2428c9c51fef7c597f1d426e",
  )
  let msg = hex_bytes(RFC8032_TEST1024_MSG_HEX)
  let expected_sig = hex_bytes(
    "0aab4c900501b3e24d7cdf4663326a3a87df5e4843b2cbdb67cbf6e460fec350aa5371b1508f9f4528ecea23c436d94b5e8fcd4f681e30a6ac00a9704a188a03",
  )
  let padded_seed = FixedArray::make(40, b'\xAA')
  for i = 0; i < 32; i = i + 1 {
    padded_seed[5 + i] = seed[i]
  }
  let priv_key = @ed25519.PrivateKey::from_seed(
    padded_seed.unsafe_reinterpret_as_bytes()[5:37],
  )
  @test.assert_eq(priv_key.public_key().to_bytes(), expected_pub)
  let padded_pub = FixedArray::make(40, b'\xBB')
  for i = 0; i < 32; i = i + 1 {
    padded_pub[3 + i] = expected_pub[i]
  }
  let pub_key = @ed25519.PublicKey::from_bytes(
    padded_pub.unsafe_reinterpret_as_bytes()[3:35],
  )
  @test.assert_eq(pub_key.to_bytes(), expected_pub)
  let padded_msg = FixedArray::make(msg.length() + 19, b'\xDD')
  for i = 0; i < msg.length(); i = i + 1 {
    padded_msg[9 + i] = msg[i]
  }
  let msg_view = padded_msg.unsafe_reinterpret_as_bytes()[9:9 + msg.length()]
  let sig = priv_key.sign(msg_view)
  @test.assert_eq(sig, expected_sig)
  let padded_sig = FixedArray::make(75, b'\xCC')
  for i = 0; i < 64; i = i + 1 {
    padded_sig[7 + i] = expected_sig[i]
  }
  assert_true(
    pub_key.verify(
      msg_view,
      signature=padded_sig.unsafe_reinterpret_as_bytes()[7:71],
    ),
  )
}

///|
test "multi-chunk (>4 KiB) non-zero BytesView offsets match Go 1.26.5 across all targets" {
  let seed = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let priv_key = @ed25519.PrivateKey::from_seed(seed)
  let pub_key = priv_key.public_key()
  let large_cases : ReadOnlyArray[(Int32, String)] = [
    (
      4095, "6713c858b7fa3b792d052bb0b44f06da821143d82f75eeb2a167780198bfbb613886093c32ea74cd44acc4d6e1637e577d7bbb7cb9cb37a4621f3948b260b404",
    ),
    (
      4096, "f89c10010cee9f1a04ca0c4cc22fed3ec47423b50e578382468bce23a5724ec30474ce3aed49368a7d786f4d4bc867d23e00658d24a51ab807da8515f101270f",
    ),
    (
      4097, "ab8d0e25d8a131680e9137c1ac7bba13cebaf225b6a857eab115024b6aa0896eeb6cfa66c47ace4e8bcec503ec378205a4ffca0923a9fac9f0bcf6d7c7da1d01",
    ),
    (
      8193, "7974ec124961463bb60d41eb735b476b3a8358969883a624cd4b9e2e9f9191e3e8f5fa8fa998828b4e951febcc0ca3117a9ee89147772b62e1373400c705f802",
    ),
  ]
  for i = 0; i < large_cases.length(); i = i + 1 {
    let (n, exp_hex) = large_cases[i]
    let padded = FixedArray::make(n + 11, b'\xEE')
    for j = 0; j < n; j = j + 1 {
      padded[7 + j] = ((j * 31 + (j >> 8) * 17 + (j >> 12) * 53 + 13) & 0xFF).to_byte()
    }
    let view = padded.unsafe_reinterpret_as_bytes()[7:7 + n]
    let sig = priv_key.sign(view)
    @test.assert_eq(sig, hex_bytes(exp_hex))
    assert_true(pub_key.verify(view, signature=sig))
  }
}

///|
test "PublicKey Eq, Hash, and Debug" {
  let seed1 = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let seed2 = hex_bytes(
    "4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb",
  )
  let pk1 = @ed25519.PrivateKey::from_seed(seed1).public_key()
  let pk1_parsed = @ed25519.PublicKey::from_bytes(pk1.to_bytes())
  let pk2 = @ed25519.PrivateKey::from_seed(seed2).public_key()
  inspect(pk1 == pk1_parsed, content="true")
  inspect(pk1.equal(pk1_parsed), content="true")
  inspect(pk1.hash() == pk1_parsed.hash(), content="true")
  inspect(pk1 == pk2, content="false")
  // Usable as a Map key
  let names : Map[@ed25519.PublicKey, String] = Map([])
  names[pk1] = "alice"
  names[pk2] = "bob"
  debug_inspect(names.get(pk1_parsed), content="Some(\"alice\")")
  debug_inspect(names.get(pk2), content="Some(\"bob\")")
  inspect(@debug.to_string(pk1).has_prefix("<PublicKey:"), content="true")
}

///|
#cfg(not(target="wasm-gc"))
fn check_generated_pair(
  k1 : @ed25519.PrivateKey,
  k2 : @ed25519.PrivateKey,
) -> Unit raise {
  @test.assert_eq(k1.seed().length(), 32)
  @test.assert_eq(k1.public_key().to_bytes().length(), 32)
  @test.assert_not_eq(k1.seed(), k2.seed())
  @test.assert_not_eq(k1.public_key(), k2.public_key())
  let k1_rebuilt = @ed25519.PrivateKey::from_seed(k1.seed())
  @test.assert_eq(k1.public_key(), k1_rebuilt.public_key())
  let msg = b"generated key round-trip"
  let sig = k1.sign(msg)
  @test.assert_eq(sig.length(), 64)
  assert_true(k1.public_key().verify(msg, signature=sig))
  assert_false(k2.public_key().verify(msg, signature=sig))
}

///|
#cfg(any(target="native", target="wasm"))
test "PrivateKey::generate round-trip on native and wasm" {
  let k1 = @ed25519.PrivateKey::generate()
  let k2 = @ed25519.PrivateKey::generate()
  check_generated_pair(k1, k2)
}

///|
#cfg(target="js")
extern "js" fn js_has_crypto() -> Bool =
  #|() => {
  #|  try {
  #|    return typeof globalThis.crypto?.getRandomValues === "function";
  #|  } catch {
  #|    return false;
  #|  }
  #|}

///|
#cfg(target="js")
test "PrivateKey::generate on js succeeds when Web Crypto is available" {
  if js_has_crypto() {
    let k1 = @ed25519.PrivateKey::generate()
    let k2 = @ed25519.PrivateKey::generate()
    check_generated_pair(k1, k2)
  } else {
    let res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::generate(),
    ) catch {
      e => Err(e)
    }
    match res {
      Err(err) => assert_true(err.to_string().contains("random seed"))
      Ok(_) => fail("expected entropy unavailable error without Web Crypto")
    }
  }
}

///|
#cfg(target="wasm-gc")
test "PrivateKey::generate raises Ed25519Error when entropy unavailable" {
  let res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
    @ed25519.PrivateKey::generate(),
  ) catch {
    e => Err(e)
  }
  match res {
    Err(err) => assert_true(err.to_string().contains("random seed"))
    Ok(_) => fail("expected entropy unavailable error on wasm-gc")
  }
}

///|
test "bench from_seed" (b : @bench.T) {
  let seed = Bytes::make(32, b'\x00')
  b.bench(fn() { b.keep(try! @ed25519.PrivateKey::from_seed(seed)) })
}

///|
test "bench sign" (b : @bench.T) {
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x00'))
  let message = b"Hello, world!"
  b.bench(fn() { b.keep(priv_key.sign(message)) })
}

///|
test "bench verify" (b : @bench.T) {
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x00'))
  let pub_key = priv_key.public_key()
  let message = b"Hello, world!"
  let signature = priv_key.sign(message)
  b.bench(fn() { b.keep(pub_key.verify(message, signature~)) })
}

///|
test "bench from_bytes + verify" (b : @bench.T) {
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x00'))
  let pub_bytes = priv_key.public_key().to_bytes()
  let message = b"Hello, world!"
  let signature = priv_key.sign(message)
  b.bench(fn() {
    let pk = try! @ed25519.PublicKey::from_bytes(pub_bytes)
    b.keep(pk.verify(message, signature~))
  })
}
