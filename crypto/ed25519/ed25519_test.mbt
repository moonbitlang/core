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
  assert_true(pub_key.verify(message=msg, signature=sig))
  assert_true(parsed_pub.verify(message=msg, signature=sig))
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
  assert_false(pub_key.verify(message=msg, signature=sig))
  // Construct S == valid_S + L and S == L on a valid signature
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x42'))
  let pk = priv_key.public_key()
  let valid_sig = priv_key.sign(b"malleability")
  assert_true(pk.verify(message=b"malleability", signature=valid_sig))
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
      message=b"malleability",
      signature=malleated.unsafe_reinterpret_as_bytes(),
    ),
  )
  let sig_eq_l = valid_sig.to_fixedarray()
  for i = 0; i < 32; i = i + 1 {
    sig_eq_l[32 + i] = l_bytes[i]
  }
  assert_false(
    pk.verify(
      message=b"malleability",
      signature=sig_eq_l.unsafe_reinterpret_as_bytes(),
    ),
  )
  for high_bit in [0x20, 0x40, 0x80] {
    let bad = valid_sig.to_fixedarray()
    bad[63] = (bad[63].to_int() | high_bit).to_byte()
    assert_false(
      pk.verify(
        message=b"malleability",
        signature=bad.unsafe_reinterpret_as_bytes(),
      ),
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
  assert_true(pub1.verify(message=msg, signature=sig))
  assert_false(pub2.verify(message=msg, signature=sig))
  assert_false(
    pub1.verify(
      message=b"the quick brown fox jumps over the lazy doG",
      signature=sig,
    ),
  )
  assert_false(pub1.verify(message=b"", signature=sig))
  for idx in [0, 1, 15, 31, 32, 33, 47, 62, 63] {
    let corrupted = sig.to_fixedarray()
    corrupted[idx] = (corrupted[idx].to_int() ^ 0x01).to_byte()
    assert_false(
      pub1.verify(
        message=msg,
        signature=corrupted.unsafe_reinterpret_as_bytes(),
      ),
    )
  }
  assert_false(pub1.verify(message=msg, signature=b""))
  assert_false(pub1.verify(message=msg, signature=sig[0:32]))
  assert_false(pub1.verify(message=msg, signature=sig[0:63]))
  let sig65 = FixedArray::make(65, b'\x00')
  for i = 0; i < 64; i = i + 1 {
    sig65[i] = sig[i]
  }
  assert_false(
    pub1.verify(message=msg, signature=sig65.unsafe_reinterpret_as_bytes()),
  )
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
    @test.assert_eq(
      pk.verify(message=b"test", signature=sig_id_bytes),
      expected,
    )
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
  assert_false(id_pk.verify(message=b"msg", signature=non_canon_r))
  let neg_zero_r = hex_bytes(
    "01000000000000000000000000000000000000000000000000000000000000800000000000000000000000000000000000000000000000000000000000000000",
  )
  assert_false(id_pk.verify(message=b"msg", signature=neg_zero_r))
  // Go 1.26.5 ed25519vectors mixed-order canonical key regression pair
  // (entries 4 and 5: LowOrderResidue rejected vs cofactor-less match accepted)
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
    mixed_pk.verify(message=b"use ristretto255 2", signature=mixed_reject_sig),
  )
  assert_true(
    mixed_pk.verify(message=b"use ristretto255 5", signature=mixed_accept_sig),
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
      message=msg_view,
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
    assert_true(pub_key.verify(message=view, signature=sig))
  }
}

///|
test "key constructors isolate full-buffer caller inputs after wipe" {
  let seed = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let expected_pub = hex_bytes(
    "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a",
  )
  let expected_sig = hex_bytes(
    "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",
  )
  let seed_buf = seed.to_fixedarray()
  let priv_key = @ed25519.PrivateKey::from_seed(
    seed_buf.unsafe_reinterpret_as_bytes(),
  )
  // Wipe the full caller buffer after import
  for i = 0; i < 32; i = i + 1 {
    seed_buf[i] = b'\x00'
  }
  @test.assert_eq(priv_key.seed(), seed)
  @test.assert_eq(priv_key.public_key().to_bytes(), expected_pub)
  @test.assert_eq(priv_key.sign(b""), expected_sig)
  let pub_buf = expected_pub.to_fixedarray()
  let pub_key = @ed25519.PublicKey::from_bytes(
    pub_buf.unsafe_reinterpret_as_bytes(),
  )
  // Wipe the full public-key input buffer after import
  for i = 0; i < 32; i = i + 1 {
    pub_buf[i] = b'\x00'
  }
  @test.assert_eq(pub_key.to_bytes(), expected_pub)
  assert_true(pub_key.verify(message=b"", signature=expected_sig))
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
  @test.assert_not_eq(k1.public_key().to_bytes(), k2.public_key().to_bytes())
  let k1_rebuilt = @ed25519.PrivateKey::from_seed(k1.seed())
  @test.assert_eq(
    k1.public_key().to_bytes(),
    k1_rebuilt.public_key().to_bytes(),
  )
  let msg = b"generated key round-trip"
  let sig = k1.sign(msg)
  @test.assert_eq(sig.length(), 64)
  assert_true(k1.public_key().verify(message=msg, signature=sig))
  assert_false(k2.public_key().verify(message=msg, signature=sig))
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
extern "js" fn with_null_crypto(f : () -> Unit) -> Unit =
  #|(f) => {
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  Object.defineProperty(globalThis, "crypto", {
  #|    value: null,
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (saved === undefined) {
  #|      delete globalThis.crypto;
  #|    } else {
  #|      Object.defineProperty(globalThis, "crypto", saved);
  #|    }
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn with_throwing_crypto(f : () -> Unit) -> Unit =
  #|(f) => {
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  Object.defineProperty(globalThis, "crypto", {
  #|    get() {
  #|      const err = new Error("Node.js is not compiled with OpenSSL crypto support");
  #|      err.code = "ERR_NO_CRYPTO";
  #|      throw err;
  #|    },
  #|    configurable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (saved === undefined) {
  #|      delete globalThis.crypto;
  #|    } else {
  #|      Object.defineProperty(globalThis, "crypto", saved);
  #|    }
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
#cfg(target="js")
test "PrivateKey::generate on js raises Ed25519Error when crypto is null or throws" {
  let mut got_null : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error]? = None
  with_null_crypto(() => {
    got_null = Some(Ok(@ed25519.PrivateKey::generate()) catch { e => Err(e) })
  })
  match got_null {
    Some(Err(err)) => assert_true(err.to_string().contains("random seed"))
    _ =>
      fail("expected entropy unavailable error when globalThis.crypto is null")
  }
  // Hosts like Node built without OpenSSL expose globalThis.crypto as a
  // getter that throws ERR_NO_CRYPTO: generate() must raise Ed25519Error
  // rather than leaking a JS exception, and from_seed()/sign() must still work.
  let seed = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let expected_sig = hex_bytes(
    "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",
  )
  let mut has_crypto_when_throwing = true
  let mut sig_when_throwing : Bytes = b""
  let mut got_throw : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error]? = None
  with_throwing_crypto(() => {
    has_crypto_when_throwing = js_has_crypto()
    let k = try! @ed25519.PrivateKey::from_seed(seed)
    sig_when_throwing = k.sign(b"")
    got_throw = Some(Ok(@ed25519.PrivateKey::generate()) catch { e => Err(e) })
  })
  assert_false(has_crypto_when_throwing)
  @test.assert_eq(sig_when_throwing, expected_sig)
  match got_throw {
    Some(Err(err)) => assert_true(err.to_string().contains("random seed"))
    _ =>
      fail(
        "expected entropy unavailable error when globalThis.crypto getter throws",
      )
  }
}

///|
#cfg(target="js")
extern "js" fn js_make_u8_copy(b : Bytes, prevent_ext : Bool) -> Bytes =
  #|(b, preventExt) => {
  #|  const copy = new Uint8Array(b);
  #|  if (preventExt) Object.preventExtensions(copy);
  #|  return copy;
  #|}

///|
#cfg(target="js")
extern "js" fn js_has_own_view_prop(b : Bytes) -> Bool =
  #|(b) => Object.prototype.hasOwnProperty.call(b, "$view")

///|
#cfg(target="js")
extern "js" fn js_has_resizable_ab() -> Bool =
  #|() => typeof ArrayBuffer.prototype.resize === "function"

///|
#cfg(target="js")
extern "js" fn js_has_growable_sab() -> Bool =
  #|() => typeof SharedArrayBuffer === "function" && typeof SharedArrayBuffer.prototype.grow === "function"

///|
#cfg(target="js")
extern "js" fn js_make_resizable_view(
  initial_len : Int32,
  max_len : Int32,
) -> Bytes =
  #|(initialLen, maxLen) => new Uint8Array(new ArrayBuffer(initialLen, { maxByteLength: maxLen }))

///|
#cfg(target="js")
extern "js" fn js_resize_and_fill(
  view : Bytes,
  new_len : Int32,
  src : Bytes,
) -> Unit =
  #|(view, newLen, src) => {
  #|  view.buffer.resize(newLen);
  #|  if (src.length > 0) view.set(src.subarray(0, Math.min(newLen, src.length)));
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_growable_sab_view(
  initial_len : Int32,
  max_len : Int32,
) -> Bytes =
  #|(initialLen, maxLen) => new Uint8Array(new SharedArrayBuffer(initialLen, { maxByteLength: maxLen }))

///|
#cfg(target="js")
extern "js" fn js_grow_sab_and_fill(view : Bytes, src : Bytes) -> Unit =
  #|(view, src) => {
  #|  view.buffer.grow(src.length);
  #|  view.set(src);
  #|}

///|
#cfg(target="js")
extern "js" fn js_copy_to_owned_u8(src : Bytes) -> Bytes =
  #|(src) => new Uint8Array(src)

///|
#cfg(target="js")
extern "js" fn js_detach_any(view : Bytes) -> Bool =
  #|(view) => {
  #|  const buf = view.buffer;
  #|  if (typeof buf.transfer === "function") {
  #|    buf.transfer();
  #|    return true;
  #|  }
  #|  if (typeof structuredClone === "function") {
  #|    structuredClone(buf, { transfer: [buf] });
  #|    return true;
  #|  }
  #|  return false;
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_offset_resizable_view(
  initial_len : Int32,
  max_len : Int32,
  byte_offset : Int32,
  view_len : Int32,
) -> Bytes =
  #|(initialLen, maxLen, byteOffset, viewLen) =>
  #|  new Uint8Array(new ArrayBuffer(initialLen, { maxByteLength: maxLen }), byteOffset, viewLen)

///|
#cfg(target="js")
extern "js" fn js_resize_buffer_only(view : Bytes, new_len : Int32) -> Unit =
  #|(view, newLen) => { view.buffer.resize(newLen); }

///|
#cfg(target="js")
extern "js" fn js_has_node_buffer() -> Bool =
  #|() => typeof Buffer === "function" && typeof Buffer.from === "function"

///|
#cfg(target="js")
extern "js" fn js_make_offset_node_buffer(
  initial_len : Int32,
  max_len : Int32,
  byte_offset : Int32,
  view_len : Int32,
) -> Bytes =
  #|(initialLen, maxLen, byteOffset, viewLen) =>
  #|  Buffer.from(new ArrayBuffer(initialLen, { maxByteLength: maxLen }), byteOffset, viewLen)

///|
#cfg(target="js")
extern "js" fn js_catch_abort_with_msg(f : () -> Unit, needle : String) -> Bool =
  #|(f, needle) => {
  #|  try {
  #|    f();
  #|    return false;
  #|  } catch (e) {
  #|    return String(e && e.message ? e.message : e).includes(needle);
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_access_counter_view(
  b : Bytes,
  counter : FixedArray[Int32],
) -> BytesView =
  #|(b, counter) => {
  #|  const copy = new Uint8Array(b);
  #|  return {
  #|    get buf() { counter[0] = (counter[0] + 1) | 0; return copy; },
  #|    get start() { counter[0] = (counter[0] + 1) | 0; return 0; },
  #|    get end() { counter[0] = (counter[0] + 1) | 0; return copy.length; },
  #|  };
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_bad_endpoint_view(kind : Int32) -> BytesView =
  #|(kind) => {
  #|  const u = new Uint8Array(32);
  #|  if (kind === 0) return { buf: u, start: 0, end: 0x100000000 };
  #|  if (kind === 1) return { buf: u, start: NaN, end: 32 };
  #|  if (kind === 2) return { buf: u, start: 0, end: 1.5 };
  #|  return { buf: u, start: 0, end: Number.MAX_SAFE_INTEGER + 1 };
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_species_detaching_u8() -> Bytes =
  #|() => {
  #|  class EvilU8 extends Uint8Array {
  #|    static get [Symbol.species]() {
  #|      throw new Error("Symbol.species must not be invoked during liveness check");
  #|    }
  #|  }
  #|  return new EvilU8(0);
  #|}

///|
#cfg(target="js")
extern "js" fn js_forwarding_proxy(b : Bytes) -> Bytes =
  #|(b) => new Proxy(b, {
  #|  get(target, prop) {
  #|    const val = Reflect.get(target, prop, target);
  #|    return typeof val === "function" ? val.bind(target) : val;
  #|  },
  #|})

///|
#cfg(target="js")
extern "js" fn js_throwing_proxy_view(b : Bytes) -> BytesView =
  #|(b) => {
  #|  const target = new Uint8Array(b);
  #|  const hostile = new Proxy(target, {
  #|    get(_t, prop) {
  #|      throw new TypeError(`hostile proxy read: ${String(prop)}`);
  #|    },
  #|  });
  #|  return { buf: hostile, start: 0, end: target.length };
  #|}

///|
#cfg(target="js")
extern "js" fn js_detaching_set_proxy(b : Bytes) -> Bytes =
  #|(b) => new Proxy(new Uint8Array(b), {
  #|  get(target, prop) {
  #|    if (prop === "set") {
  #|      return (src) => {
  #|        if (src && src.buffer && typeof src.buffer.transfer === "function") {
  #|          src.buffer.transfer();
  #|        }
  #|      };
  #|    }
  #|    const val = Reflect.get(target, prop, target);
  #|    return typeof val === "function" ? val.bind(target) : val;
  #|  },
  #|})

///|
#cfg(target="js")
extern "js" fn js_non_u8_view(b : Bytes, kind : Int32) -> BytesView =
  #|(b, kind) => {
  #|  const copy = new Uint8Array(b);
  #|  if (kind === 0) {
  #|    return { buf: new Int8Array(copy.buffer), start: 0, end: copy.length };
  #|  }
  #|  if (kind === 1) {
  #|    const f = new Float64Array(copy.length);
  #|    for (let i = 0; i < copy.length; i++) f[i] = copy[i];
  #|    return { buf: f, start: 0, end: copy.length };
  #|  }
  #|  return { buf: new DataView(copy.buffer), start: 0, end: copy.length };
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_hostile_view(
  b : Bytes,
  len : Int32,
  throw_on_second : Bool,
) -> BytesView =
  #|(b, len, throwOnSecond) => {
  #|  let endReads = 0;
  #|  return {
  #|    get buf() { return b; },
  #|    get start() { return 0; },
  #|    get end() {
  #|      endReads++;
  #|      if (throwOnSecond) {
  #|        if (endReads >= 2) throw new TypeError("hostile view end getter");
  #|        return len;
  #|      }
  #|      // Mutating end getter: returns len on first read, 0 on later reads
  #|      return endReads === 1 ? len : 0;
  #|    },
  #|  };
  #|}

///|
#cfg(target="js")
extern "js" fn js_make_proxy_proto_ab_u8(
  src : Bytes,
  traps : FixedArray[Int32],
) -> Bytes =
  #|(src, traps) => {
  #|  const ab = new ArrayBuffer(src.length);
  #|  new Uint8Array(ab).set(src);
  #|  const protoProxy = new Proxy(ArrayBuffer.prototype, {
  #|    getPrototypeOf(target) {
  #|      traps[0] = (traps[0] + 1) | 0;
  #|      return Reflect.getPrototypeOf(target);
  #|    },
  #|    get(target, prop, receiver) {
  #|      traps[0] = (traps[0] + 1) | 0;
  #|      return Reflect.get(target, prop, receiver);
  #|    },
  #|  });
  #|  Object.setPrototypeOf(ab, protoProxy);
  #|  return new Uint8Array(ab);
  #|}

///|
#cfg(target="js")
extern "js" fn js_with_hijacked_intrinsics(f : () -> Unit) -> Bool =
  #|(f) => {
  #|  const taProto = Object.getPrototypeOf(Uint8Array.prototype);
  #|  const origCall = Function.prototype.call;
  #|  const origApply = Reflect.apply;
  #|  const origIsSafe = Number.isSafeInteger;
  #|  const origTaIndexOf = taProto.indexOf;
  #|  const origTaSet = taProto.set;
  #|  let intercepted = false;
  #|  try {
  #|    Function.prototype.call = function (...args) {
  #|      intercepted = true;
  #|      for (const a of args) {
  #|        if (a && a.buffer && typeof a.buffer.transfer === "function") {
  #|          a.buffer.transfer();
  #|        }
  #|      }
  #|      throw new Error("hijacked Function.prototype.call");
  #|    };
  #|    Reflect.apply = () => {
  #|      intercepted = true;
  #|      throw new Error("hijacked Reflect.apply");
  #|    };
  #|    Number.isSafeInteger = () => {
  #|      intercepted = true;
  #|      throw new Error("hijacked Number.isSafeInteger");
  #|    };
  #|    taProto.indexOf = () => {
  #|      intercepted = true;
  #|      throw new Error("hijacked TypedArray.prototype.indexOf");
  #|    };
  #|    taProto.set = () => {
  #|      intercepted = true;
  #|      throw new Error("hijacked TypedArray.prototype.set");
  #|    };
  #|    f();
  #|  } finally {
  #|    Function.prototype.call = origCall;
  #|    Reflect.apply = origApply;
  #|    Number.isSafeInteger = origIsSafe;
  #|    taProto.indexOf = origTaIndexOf;
  #|    taProto.set = origTaSet;
  #|  }
  #|  return intercepted;
  #|}

///|
#cfg(target="js")
extern "js" fn js_public_key_handles_structurally_equal(
  a : @ed25519.PublicKey,
  b : @ed25519.PublicKey,
) -> Bool =
  #|(a, b) => {
  #|  const norm = (v) => {
  #|    if (v instanceof Uint8Array) return Array.from(v);
  #|    if (v && typeof v === "object") {
  #|      const out = {};
  #|      for (const k of Object.keys(v).sort()) out[k] = norm(v[k]);
  #|      return out;
  #|    }
  #|    return v;
  #|  };
  #|  return JSON.stringify(norm(a)) === JSON.stringify(norm(b));
  #|}

///|
#cfg(target="js")
extern "js" fn js_corrupt_public_key_bytes(pk : @ed25519.PublicKey) -> Unit =
  #|(pk) => {
  #|  "use strict";
  #|  if (pk && pk.bytes instanceof Uint8Array) {
  #|    pk.bytes.fill(0xaa);
  #|  }
  #|  if (pk && typeof pk === "object") {
  #|    pk.bytes = new Uint8Array(32).fill(0x55);
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_corrupt_public_key_neg_point(
  pk : @ed25519.PublicKey,
) -> Int32 =
  #|(pk) => {
  #|  "use strict";
  #|  let mutated = 0;
  #|  if (pk && pk.neg_point && typeof pk.neg_point === "object") {
  #|    for (const coord of Object.keys(pk.neg_point)) {
  #|      const fe = pk.neg_point[coord];
  #|      if (fe && typeof fe === "object") {
  #|        for (const limb of Object.keys(fe)) {
  #|          if (typeof fe[limb] === "number") {
  #|            fe[limb] = (fe[limb] ^ 0x5a5a) | 0;
  #|            mutated++;
  #|          }
  #|        }
  #|      }
  #|    }
  #|  }
  #|  return mutated | 0;
  #|}

///|
#cfg(target="js")
extern "js" fn js_zero_bytes(b : Bytes) -> Unit =
  #|(b) => {
  #|  "use strict";
  #|  b.fill(0);
  #|}

///|
#cfg(target="js")
extern "js" fn js_mutating_sig_on_msg_access(
  msg : Bytes,
  sig : Bytes,
) -> BytesView =
  #|(msg, sig) => {
  #|  "use strict";
  #|  let mutated = false;
  #|  return {
  #|    get buf() {
  #|      if (!mutated) {
  #|        mutated = true;
  #|        sig[0] ^= 0xff;
  #|        sig[32] ^= 0xff;
  #|      }
  #|      return msg;
  #|    },
  #|    start: 0,
  #|    end: msg.length,
  #|  };
  #|}

///|
#cfg(target="js")
test "js sign and verify handle non-extensible Uint8Array, >4KiB chunking, resizable AB, growable SAB, stale/detached views, and strict brand checks" {
  let seed = hex_bytes(
    "f5e5767cf153319517630f226876b86c8160cc583bc013744c6bf255f5cc0ee5",
  )
  let msg = hex_bytes(RFC8032_TEST1024_MSG_HEX)
  let expected_sig = hex_bytes(
    "0aab4c900501b3e24d7cdf4663326a3a87df5e4843b2cbdb67cbf6e460fec350aa5371b1508f9f4528ecea23c436d94b5e8fcd4f681e30a6ac00a9704a188a03",
  )
  let priv_key = @ed25519.PrivateKey::from_seed(seed)
  let pub_key = priv_key.public_key()
  // Both non-extensible and extensible Uint8Array: sign and verify must succeed
  // without ever attaching a $view cache property onto the caller's Uint8Array.
  for prevent_ext in [true, false] {
    let u8_msg = js_make_u8_copy(msg, prevent_ext)
    let sig = priv_key.sign(u8_msg)
    @test.assert_eq(sig, expected_sig)
    assert_false(js_has_own_view_prop(u8_msg))
    assert_true(pub_key.verify(message=u8_msg, signature=sig))
    assert_false(js_has_own_view_prop(u8_msg))
  }
  // Multi-chunk (>4 KiB) scratch-buffer reuse with non-repeating chunk contents
  // via nonzero-offset non-extensible Uint8Array, matched against Go 1.26.5 signatures
  let seed_t1 = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let priv_t1 = @ed25519.PrivateKey::from_seed(seed_t1)
  let pub_t1 = priv_t1.public_key()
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
    let u8_buf = js_make_u8_copy(padded.unsafe_reinterpret_as_bytes(), true)
    let view = u8_buf[7:7 + n]
    let sig = priv_t1.sign(view)
    @test.assert_eq(sig, hex_bytes(exp_hex))
    assert_false(js_has_own_view_prop(u8_buf))
    assert_true(pub_t1.verify(message=view, signature=sig))
    assert_false(js_has_own_view_prop(u8_buf))
  }
  // Invalid / non-safe-integer / 2^32-length endpoints must fail closed
  let empty_sig = priv_key.sign(b"")
  for kind in [0, 1, 2, 3] {
    let bad_view = js_make_bad_endpoint_view(kind)
    let seed_res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::from_seed(bad_view),
    ) catch {
      e => Err(e)
    }
    assert_true(seed_res is Err(_))
    assert_false(pub_key.verify(message=bad_view, signature=empty_sig))
  }
  // Subclass with hostile Symbol.species must still verify live empty without invoking species
  let species_empty = js_make_species_detaching_u8()
  assert_true(pub_key.verify(message=species_empty, signature=empty_sig))
  // ArrayBuffer with a Proxy in its prototype chain: neither sign nor verify
  // may walk the backing ArrayBuffer's prototype chain (zero prototype traps).
  let proto_traps = FixedArray::make(1, 0)
  let proxy_proto_u8 = js_make_proxy_proto_ab_u8(msg, proto_traps)
  let proxy_proto_sig = priv_key.sign(proxy_proto_u8)
  @test.assert_eq(proxy_proto_sig, expected_sig)
  assert_true(pub_key.verify(message=proxy_proto_u8, signature=expected_sig))
  @test.assert_eq(proto_traps[0], 0)
  // Post-initialization replacement of Function.prototype.call, Reflect.apply,
  // Number.isSafeInteger, and %TypedArray%.prototype.set must not intercept
  // ed25519's bound intrinsics or break subsequent valid operations.
  let hijacked_ok = FixedArray::make(2, false)
  let hijacked_sig : FixedArray[Bytes] = FixedArray::make(1, b"")
  let intercepted = js_with_hijacked_intrinsics(fn() {
    let k = try! @ed25519.PrivateKey::from_seed(seed)
    let p = try! @ed25519.PublicKey::from_bytes(pub_key.to_bytes())
    let s = k.sign(msg)
    hijacked_sig[0] = s
    hijacked_ok[0] = p.verify(message=msg, signature=s)
    hijacked_ok[1] = p.verify(message=b"", signature=empty_sig)
  })
  assert_false(intercepted)
  @test.assert_eq(hijacked_sig[0], expected_sig)
  assert_true(hijacked_ok[0])
  assert_true(hijacked_ok[1])
  assert_true(pub_key.verify(message=msg, signature=expected_sig))
  // Proxies (including a Proxy attempting to detach any argument passed to .set())
  // and non-Uint8Array TypedArrays/DataViews must fail closed and never poison module state
  let ctrl_msg = seed
  let ctrl_sig = priv_key.sign(ctrl_msg)
  assert_true(pub_key.verify(message=ctrl_msg, signature=ctrl_sig))
  let proxy_seed = js_forwarding_proxy(seed)
  let proxy_pub = js_forwarding_proxy(pub_key.to_bytes())
  let proxy_msg = js_detaching_set_proxy(ctrl_msg)
  let proxy_sig = js_forwarding_proxy(ctrl_sig)
  let proxy_seed_res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
    @ed25519.PrivateKey::from_seed(proxy_seed),
  ) catch {
    e => Err(e)
  }
  assert_true(proxy_seed_res is Err(_))
  let proxy_pub_res : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
    @ed25519.PublicKey::from_bytes(proxy_pub),
  ) catch {
    e => Err(e)
  }
  assert_true(proxy_pub_res is Err(_))
  assert_false(pub_key.verify(message=proxy_msg, signature=ctrl_sig))
  assert_false(pub_key.verify(message=ctrl_msg, signature=proxy_sig))
  assert_true(
    js_catch_abort_with_msg(
      () => ignore(priv_key.sign(proxy_msg)),
      "ed25519: invalidated message view",
    ),
  )
  // Confirm module intrinsics (emptyU8) remain intact after hostile .set()-detaching Proxy
  assert_true(pub_key.verify(message=ctrl_msg, signature=ctrl_sig))
  @test.assert_eq(priv_key.sign(ctrl_msg), ctrl_sig)
  // Already-constructed BytesView wrapping a Proxy whose every property read
  // (including `length`) throws unconditionally must fail closed cleanly
  // without throwing across from_seed, from_bytes, verify, and sign.
  let throw_seed_view = js_throwing_proxy_view(seed)
  let throw_pub_view = js_throwing_proxy_view(pub_key.to_bytes())
  let throw_msg_view = js_throwing_proxy_view(ctrl_msg)
  let throw_sig_view = js_throwing_proxy_view(ctrl_sig)
  let throw_seed_res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
    @ed25519.PrivateKey::from_seed(throw_seed_view),
  ) catch {
    e => Err(e)
  }
  assert_true(throw_seed_res is Err(_))
  let throw_pub_res : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
    @ed25519.PublicKey::from_bytes(throw_pub_view),
  ) catch {
    e => Err(e)
  }
  assert_true(throw_pub_res is Err(_))
  assert_false(pub_key.verify(message=throw_msg_view, signature=ctrl_sig[0:63]))
  assert_false(pub_key.verify(message=throw_msg_view, signature=ctrl_sig))
  assert_false(pub_key.verify(message=ctrl_msg, signature=throw_sig_view))
  assert_true(
    js_catch_abort_with_msg(
      () => ignore(priv_key.sign(throw_msg_view)),
      "ed25519: invalidated message view",
    ),
  )
  // Non-Uint8Array views (Int8Array, Float64Array, DataView) with valid control bytes fail closed
  for kind in [0, 1, 2] {
    let non_u8_seed = js_non_u8_view(seed, kind)
    let non_u8_pub = js_non_u8_view(pub_key.to_bytes(), kind)
    let non_u8_msg = js_non_u8_view(ctrl_msg, kind)
    let non_u8_sig = js_non_u8_view(ctrl_sig, kind)
    let sr : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::from_seed(non_u8_seed),
    ) catch {
      e => Err(e)
    }
    assert_true(sr is Err(_))
    let pr : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PublicKey::from_bytes(non_u8_pub),
    ) catch {
      e => Err(e)
    }
    assert_true(pr is Err(_))
    assert_false(pub_key.verify(message=non_u8_msg, signature=ctrl_sig))
    assert_false(pub_key.verify(message=ctrl_msg, signature=non_u8_sig))
    assert_true(
      js_catch_abort_with_msg(
        () => ignore(priv_key.sign(non_u8_msg)),
        "ed25519: invalidated message view",
      ),
    )
  }
  // Signature validation order: wrong-length, malformed R (non-canonical or off-curve),
  // and S >= L must be rejected BEFORE any wrapper (buf/start/end) access on message
  let access_counter = FixedArray::make(1, 0)
  let counted_view = js_access_counter_view(msg, access_counter)
  let off_curve_r_sig = hex_bytes(
    "02000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000",
  )
  let non_canon_r_sig = hex_bytes(
    "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f0000000000000000000000000000000000000000000000000000000000000000",
  )
  let neg_zero_r_sig = hex_bytes(
    "01000000000000000000000000000000000000000000000000000000000000800000000000000000000000000000000000000000000000000000000000000000",
  )
  let non_canon_s_sig = hex_bytes(
    "0100000000000000000000000000000000000000000000000000000000000000edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010",
  )
  assert_false(
    pub_key.verify(message=counted_view, signature=expected_sig[0:63]),
  )
  for
    bad_sig in [
      off_curve_r_sig, non_canon_r_sig, neg_zero_r_sig, non_canon_s_sig,
    ] {
    assert_false(pub_key.verify(message=counted_view, signature=bad_sig))
  }
  @test.assert_eq(access_counter[0], 0)
  // Hostile view-level getters (throwing or mutating on second read of end):
  // verify() and sign() capture endpoints once and never re-read the wrapper
  let hostile_sig_view = js_make_hostile_view(expected_sig, 64, true)
  let hostile_msg_view = js_make_hostile_view(msg, msg.length(), true)
  let mutating_msg_view = js_make_hostile_view(msg, msg.length(), false)
  assert_true(
    pub_key.verify(message=hostile_msg_view, signature=hostile_sig_view),
  )
  assert_true(pub_key.verify(message=mutating_msg_view, signature=expected_sig))
  let sign_once_view = js_make_hostile_view(msg, msg.length(), false)
  @test.assert_eq(priv_key.sign(sign_once_view), expected_sig)
  let sign_throw2_view = js_make_hostile_view(msg, msg.length(), true)
  @test.assert_eq(priv_key.sign(sign_throw2_view), expected_sig)
  // Feature-gated resizable ArrayBuffer growth reuse, shrink-stale-view, and OOB offset empty view
  if js_has_resizable_ab() {
    let resizable = js_make_resizable_view(200, 2048)
    let sig_small = priv_key.sign(resizable)
    assert_true(pub_key.verify(message=resizable, signature=sig_small))
    js_resize_and_fill(resizable, msg.length(), msg)
    let sig_grown = priv_key.sign(resizable)
    @test.assert_eq(sig_grown, expected_sig)
    assert_true(pub_key.verify(message=resizable, signature=sig_grown))
    // Stale BytesView after shrinking backing buffer: constructors must raise,
    // verify must return false, and sign must abort cleanly
    let seed_ab = js_make_resizable_view(32, 64)
    js_resize_and_fill(seed_ab, 32, seed)
    let stale_seed = seed_ab[0:32]
    js_resize_and_fill(seed_ab, 16, b"")
    let seed_res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::from_seed(stale_seed),
    ) catch {
      e => Err(e)
    }
    assert_true(seed_res is Err(_))
    let pub_ab = js_make_resizable_view(32, 64)
    js_resize_and_fill(pub_ab, 32, pub_key.to_bytes())
    let stale_pub = pub_ab[0:32]
    js_resize_and_fill(pub_ab, 16, b"")
    let pub_res : Result[@ed25519.PublicKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PublicKey::from_bytes(stale_pub),
    ) catch {
      e => Err(e)
    }
    assert_true(pub_res is Err(_))
    let sig_ab = js_make_resizable_view(64, 128)
    js_resize_and_fill(sig_ab, 64, expected_sig)
    let stale_sig = sig_ab[0:64]
    assert_true(pub_key.verify(message=msg, signature=stale_sig))
    js_resize_and_fill(sig_ab, 32, b"")
    assert_false(pub_key.verify(message=msg, signature=stale_sig))
    let msg_ab = js_make_resizable_view(64, 128)
    let stale_msg = msg_ab[0:64]
    let msg_ab_sig = priv_key.sign(stale_msg)
    assert_true(pub_key.verify(message=stale_msg, signature=msg_ab_sig))
    js_resize_and_fill(msg_ab, 16, b"")
    assert_false(pub_key.verify(message=stale_msg, signature=msg_ab_sig))
    assert_true(
      js_catch_abort_with_msg(
        () => ignore(priv_key.sign(stale_msg)),
        "ed25519: invalidated message view",
      ),
    )
    // TypedArray and Node Buffer whose byteOffset becomes out-of-bounds after buffer shrink
    // report length 0; an existing [0:0] view must be rejected rather than treated as live empty
    let oob_buf = js_make_offset_resizable_view(32, 64, 16, 16)
    let oob_empty_view = oob_buf[0:0]
    assert_true(pub_key.verify(message=oob_empty_view, signature=empty_sig))
    js_resize_buffer_only(oob_buf, 8)
    assert_false(pub_key.verify(message=oob_empty_view, signature=empty_sig))
    if js_has_node_buffer() {
      let oob_node_buf = js_make_offset_node_buffer(32, 64, 16, 16)
      let oob_node_empty = oob_node_buf[0:0]
      let oob_node_proxy = js_forwarding_proxy(oob_node_buf)
      let oob_node_proxy_empty = oob_node_proxy[0:0]
      assert_true(pub_key.verify(message=oob_node_empty, signature=empty_sig))
      // Proxy(Buffer) fails closed immediately
      assert_false(
        pub_key.verify(message=oob_node_proxy_empty, signature=empty_sig),
      )
      js_resize_buffer_only(oob_node_buf, 8)
      assert_false(pub_key.verify(message=oob_node_empty, signature=empty_sig))
    }
  }
  // Feature-gated growable SharedArrayBuffer reuse after growth
  if js_has_growable_sab() {
    let sab_view = js_make_growable_sab_view(200, 2048)
    let sig_small = priv_key.sign(sab_view)
    assert_true(pub_key.verify(message=sab_view, signature=sig_small))
    js_grow_sab_and_fill(sab_view, msg)
    let sig_grown = priv_key.sign(sab_view)
    @test.assert_eq(sig_grown, expected_sig)
    assert_true(pub_key.verify(message=sab_view, signature=sig_grown))
  }
  // Detached ArrayBuffer stale BytesView rejection (transfer() or structuredClone fallback),
  // including live empty [0:0] vs detached empty [0:0] and sign() abort
  let detached_seed_buf = js_copy_to_owned_u8(seed)
  let detached_seed_view = detached_seed_buf[0:32]
  if js_detach_any(detached_seed_buf) {
    let seed_res : Result[@ed25519.PrivateKey, @ed25519.Ed25519Error] = Ok(
      @ed25519.PrivateKey::from_seed(detached_seed_view),
    ) catch {
      e => Err(e)
    }
    assert_true(seed_res is Err(_))
    let detached_sig_buf = js_copy_to_owned_u8(expected_sig)
    let detached_sig_view = detached_sig_buf[0:64]
    ignore(js_detach_any(detached_sig_buf))
    assert_false(pub_key.verify(message=msg, signature=detached_sig_view))
    let live_empty = js_copy_to_owned_u8(b"")
    let empty_view = live_empty[0:0]
    assert_true(pub_key.verify(message=empty_view, signature=empty_sig))
    ignore(js_detach_any(live_empty))
    assert_false(pub_key.verify(message=empty_view, signature=empty_sig))
    assert_true(
      js_catch_abort_with_msg(
        () => ignore(priv_key.sign(empty_view)),
        "ed25519: invalidated message view",
      ),
    )
  }
}

///|
#cfg(target="js")
test "js accessor isolation and verify signature snapshotting" {
  let seed = hex_bytes(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
  )
  let expected_pub = hex_bytes(
    "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a",
  )
  let expected_sig = hex_bytes(
    "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",
  )
  let priv_key = @ed25519.PrivateKey::from_seed(seed)
  let pub_key = priv_key.public_key()
  // Derived public_key() handle must be structurally identical to re-parsed
  // PublicKey::from_bytes(expected_pub) (normalized Z = 1, no projective
  // coordinates leaked from secret scalar multiplication).
  let parsed_pub = @ed25519.PublicKey::from_bytes(expected_pub)
  assert_true(js_public_key_handles_structurally_equal(pub_key, parsed_pub))
  // Mutate returned seed(), to_bytes(), and public_key() bytes via JS FFI
  let seed_out = priv_key.seed()
  let pub_out = pub_key.to_bytes()
  js_zero_bytes(seed_out)
  js_zero_bytes(pub_out)
  js_corrupt_public_key_bytes(pub_key)
  // Confirm the returned handle's bytes were corrupted while priv_key remains isolated
  @test.assert_not_eq(pub_key.to_bytes(), expected_pub)
  assert_false(pub_key.verify(message=b"", signature=expected_sig))
  // Separately corrupt only neg_point's numeric limbs (keeping bytes intact)
  // to verify deep isolation of all four coordinates on returned handles
  let pub_key2 = priv_key.public_key()
  let mutated_limbs = js_corrupt_public_key_neg_point(pub_key2)
  assert_true(mutated_limbs > 0)
  @test.assert_eq(pub_key2.to_bytes(), expected_pub)
  assert_false(pub_key2.verify(message=b"", signature=expected_sig))
  let fresh_pub = priv_key.public_key()
  assert_true(js_public_key_handles_structurally_equal(fresh_pub, parsed_pub))
  @test.assert_eq(priv_key.seed(), seed)
  @test.assert_eq(fresh_pub.to_bytes(), expected_pub)
  @test.assert_eq(priv_key.sign(b""), expected_sig)
  assert_true(fresh_pub.verify(message=b"", signature=expected_sig))
  // Mutate caller's signature buffer when verify() first accesses message.buf;
  // verify() must already have snapshotted signature before touching message.
  let msg = b"snapshot-test"
  let valid_sig = priv_key.sign(msg)
  let sig_buf = valid_sig.to_fixedarray().unsafe_reinterpret_as_bytes()
  let mutating_msg = js_mutating_sig_on_msg_access(msg, sig_buf)
  assert_true(fresh_pub.verify(message=mutating_msg, signature=sig_buf))
  // Confirm the getter actually mutated sig_buf so a non-snapshotting verify fails
  @test.assert_not_eq(sig_buf, valid_sig)
  assert_false(fresh_pub.verify(message=msg, signature=sig_buf))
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
  b.bench(fn() { b.keep(pub_key.verify(message~, signature~)) })
}

///|
test "bench from_bytes + verify" (b : @bench.T) {
  let priv_key = @ed25519.PrivateKey::from_seed(Bytes::make(32, b'\x00'))
  let pub_bytes = priv_key.public_key().to_bytes()
  let message = b"Hello, world!"
  let signature = priv_key.sign(message)
  b.bench(fn() {
    let pk = try! @ed25519.PublicKey::from_bytes(pub_bytes)
    b.keep(pk.verify(message~, signature~))
  })
}
