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
fn all_hashes() -> ReadOnlyArray[@crypto.Hash] {
  [Sha1, Sha256, Sha384, Sha512]
}

///|
fn expected_tag_len(hash : @crypto.Hash) -> Int32 {
  match hash {
    Sha1 => 20
    Sha256 => 32
    Sha384 => 48
    Sha512 => 64
    @crypto.Hash::.. => panic()
  }
}

///|
test "RFC 4231 test cases 1-7 for SHA-256, SHA-384, SHA-512" {
  // Test Case 1
  let k1 = Bytes::make(20, b'\x0b')
  let d1 = b"Hi There"
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k1, d1)),
    content="b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k1, d1)),
    content="afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59cfaea9ea9076ede7f4af152e8b2fa9cb6",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k1, d1)),
    content="87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854",
  )

  // Test Case 2
  let k2 = b"Jefe"
  let d2 = b"what do ya want for nothing?"
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k2, d2)),
    content="5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k2, d2)),
    content="af45d2e376484031617f78d2b58a6b1b9c7ef464f5a01b47e42ec3736322445e8e2240ca5e69e2c78b3239ecfab21649",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k2, d2)),
    content="164b7a7bfcf819e2e395fbe73b56e0a387bd64222e831fd610270cd7ea2505549758bf75c05a994a6d034f65f8f0e6fdcaeab1a34d4a6b4b636e070a38bce737",
  )

  // Test Case 3
  let k3 = Bytes::make(20, b'\xaa')
  let d3 = Bytes::make(50, b'\xdd')
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k3, d3)),
    content="773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k3, d3)),
    content="88062608d3e6ad8a0aa2ace014c8a86f0aa635d947ac9febe83ef4e55966144b2a5ab39dc13814b94e3ab6e101a34f27",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k3, d3)),
    content="fa73b0089d56a284efb0f0756c890be9b1b5dbdd8ee81a3655f83e33b2279d39bf3e848279a722c806b485a47e67c807b946a337bee8942674278859e13292fb",
  )

  // Test Case 4
  let k4 = Bytes::makei(25, i => (i + 1).to_byte())
  let d4 = Bytes::make(50, b'\xcd')
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k4, d4)),
    content="82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k4, d4)),
    content="3e8a69b7783c25851933ab6290af6ca77a9981480850009cc5577c6e1f573b4e6801dd23c4a7d679ccf8a386c674cffb",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k4, d4)),
    content="b0ba465637458c6990e5a8c5f61d4af7e576d97ff94b872de76f8050361ee3dba91ca5c11aa25eb4d679275cc5788063a5f19741120c4f2de2adebeb10a298dd",
  )

  // Test Case 5 (full digest; first 16 bytes match RFC 4231 truncation)
  let k5 = Bytes::make(20, b'\x0c')
  let d5 = b"Test With Truncation"
  let t5_256 = @hmac.sum(Sha256, key=k5, d5)
  let t5_384 = @hmac.sum(Sha384, key=k5, d5)
  let t5_512 = @hmac.sum(Sha512, key=k5, d5)
  inspect(
    @hex.encode(t5_256),
    content="a3b6167473100ee06e0c796c2955552bfa6f7c0a6a8aef8b93f860aab0cd20c5",
  )
  inspect(@hex.encode(t5_256[:16]), content="a3b6167473100ee06e0c796c2955552b")
  inspect(
    @hex.encode(t5_384),
    content="3abf34c3503b2a23a46efc619baef897f4c8e42c934ce55ccbae9740fcbc1af4ca62269e2a37cd88ba926341efe4aeea",
  )
  inspect(@hex.encode(t5_384[:16]), content="3abf34c3503b2a23a46efc619baef897")
  inspect(
    @hex.encode(t5_512),
    content="415fad6271580a531d4179bc891d87a650188707922a4fbb36663a1eb16da008711c5b50ddd0fc235084eb9d3364a1454fb2ef67cd1d29fe6773068ea266e96b",
  )
  inspect(@hex.encode(t5_512[:16]), content="415fad6271580a531d4179bc891d87a6")

  // Test Case 6 (key > block size for all SHA-2 sizes)
  let k6 = Bytes::make(131, b'\xaa')
  let d6 = b"Test Using Larger Than Block-Size Key - Hash Key First"
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k6, d6)),
    content="60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k6, d6)),
    content="4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c60c2ef6ab4030fe8296248df163f44952",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k6, d6)),
    content="80b24263c7c1a3ebb71493c1dd7be8b49b46d1f41b4aeec1121b013783f8f3526b56d037e05f2598bd0fd2215d6a1e5295e64f73f63f0aec8b915a985d786598",
  )

  // Test Case 7 (key > block size and data > block size)
  let k7 = Bytes::make(131, b'\xaa')
  let d7 = b"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm."
  inspect(
    @hex.encode(@hmac.sum(Sha256, key=k7, d7)),
    content="9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha384, key=k7, d7)),
    content="6617178e941f020d351e2f254e8fd32c602420feb0b8fb9adccebb82461e99c5a678cc31e799176d3860e6110c46523e",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha512, key=k7, d7)),
    content="e37b6a775dc87dbaa4dfa9f96e5e3ffddebd71f8867289865df5a32d20cdc944b6022cac3c4982b10d5eeb55c3e4de15134676fb6de0446065c97440fa8c6a58",
  )
}

///|
test "RFC 2202 test cases 1-7 for SHA-1" {
  inspect(
    @hex.encode(@hmac.sum(Sha1, key=Bytes::make(20, b'\x0b'), b"Hi There")),
    content="b617318655057264e28bc0b6fb378c8ef146be00",
  )
  inspect(
    @hex.encode(@hmac.sum(Sha1, key=b"Jefe", b"what do ya want for nothing?")),
    content="effcdf6ae5eb2fa2d27416d5f184df9c259a7c79",
  )
  inspect(
    @hex.encode(
      @hmac.sum(Sha1, key=Bytes::make(20, b'\xaa'), Bytes::make(50, b'\xdd')),
    ),
    content="125d7342b9ac11cd91a39af48aa17b4f63f175d3",
  )
  inspect(
    @hex.encode(
      @hmac.sum(
        Sha1,
        key=Bytes::makei(25, i => (i + 1).to_byte()),
        Bytes::make(50, b'\xcd'),
      ),
    ),
    content="4c9007f4026250c6bc8414f9bf50c86c2d7235da",
  )
  let t5 = @hmac.sum(
    Sha1,
    key=Bytes::make(20, b'\x0c'),
    b"Test With Truncation",
  )
  inspect(@hex.encode(t5), content="4c1a03424b55e07fe7f27be1d58bb9324a9a5a04")
  inspect(@hex.encode(t5[:12]), content="4c1a03424b55e07fe7f27be1")
  inspect(
    @hex.encode(
      @hmac.sum(
        Sha1,
        key=Bytes::make(80, b'\xaa'),
        b"Test Using Larger Than Block-Size Key - Hash Key First",
      ),
    ),
    content="aa4ae5e15272d00e95705637ce8a3b55ed402112",
  )
  inspect(
    @hex.encode(
      @hmac.sum(
        Sha1,
        key=Bytes::make(80, b'\xaa'),
        b"Test Using Larger Than Block-Size Key and Larger Than One Block-Size Data",
      ),
    ),
    content="e8e99d0f45237d786d6bbaa7965c7808bbff1a91",
  )
}

///|
test "key lengths around block boundaries verified against Go 1.26.5" {
  let data = pattern_bytes(73)
  let cases : ReadOnlyArray[(Int32, String, String, String, String)] = [
    (
      0, "402ec72d976cbfcb879da46c0b4326f78cbd2760", "1d5aaa0047b1d7dfdd69230206097f303615a0106e01c23d9a61f95a353fea89",
      "9d158fd355db83d9d310600a7d80e83dba3611f9ab890fd72a183ffd81981440d67ef740e67d46e6b5a0b93e3f41ee4f",
      "721a355e8ee170741933eb9f23ca0d74dba7232ed9a0785a6b47105b1caac044faffd8c30afa3f88315e41e4a722f82ced4fbfe14719e88a5ee5642d210ac2ae",
    ),
    (
      1, "8538ecc35e57bfdd2189b3672260d47c27fd051e", "d1318dd827ed5b723da8c0e900b9b277a85e0d06a862309dd6e6aa0e6d883a49",
      "d80ed2873f24825c1bbadcb16c376bdcdeffff231ca4bc331f5e4fe331ef9b22c8b7b537dad991aed7d1d3208ff4125e",
      "49b28882bbfbff4c97f23364d570eb40cc51628c899b95e9e5bcedbc4c3a186c0a087457df016494818429fd24bd5786d25e96ae92f7551c4104f080819ef6a5",
    ),
    (
      63, "44356d931156b5779357892f45e26a753cf76277", "38fbc8f738d1bc99f515d3b6b44245561170c4542105d1e73752fe2e87fb7c0a",
      "5dd3a416fb7a2922f4631a20918dc0e4601ba5d2fff015f61547795ce16ab0124f38e6a7f2658b7732277448c4a90821",
      "10493ac2b4b4bd73fb169468f6caca047498fd226216ce66fd1a566244474e8b3a5b519202c22b69efe36dfac313a2e82e90fed4f2caf50681cddffb9dd9e2e5",
    ),
    (
      64, "a422a251cd2f27ec217a5850833a90ca0e608967", "964ae593acc531a440decdc896a72355e31917e9a3035945fd5779742159f418",
      "b015c9f60a9b7aee559c2b7c083a940e1f63967e7b9c1d4e959f5f64768471cc582d66967b2cbc7783d29df8fbb793e5",
      "6c20d1a7ddfb7de5132f4b02412f1477c6e697d37b2c0c1159c1db944bd9e002fab9e6ed2e4c101e57b57f46038d70b3b2b226752f3d7ffd2487474750f7c015",
    ),
    (
      65, "f7711a3fd3d1bf692570aa5df2effb4592eb3a79", "16f80ca6c905c3d33552a08e0a2c38490fb9ea3efb06e578f84e6dc0ecf3e450",
      "670c7c9ae95c7fa1d10619af65b615408f835533984ee704873eddf07aa83972b2328f0a6cd91725d37b716027aeb730",
      "e4d2a1c8c2bcdab1a400319db01a9830f75dc3daea32d692cd38c2452e9181f045aa3f7de827e217fc9be6dbbc96518926c2aacd2a0d34179ad8f29b11acc39b",
    ),
    (
      127, "57d6c4b10fe22d35a0cc38003ff65e2384077093", "f278a799082f6c3d5fd231e9e13875b21eda523ca2d636037da5a6591de4dd6c",
      "44c73aab81954d27e49af1d1412669a5d5e1be22adeb89183bdac7fe06bc30f1f8df4a0ebb0dd823c92e842aca3f6629",
      "777c6639a6254e627226f2587ee0418441d8324e8c72808d81520bfd08f99a56d857f814c63d697e2898f63b69c0ba884f6ed0b2e7f6fd612b6e0a8f8ec2dd5f",
    ),
    (
      128, "33c04cf8c5900c6e0a2aeb95c8b1a905ed1cd83d", "fbe6d732a828d12501947483b4b8c91b1b158ef52ebbf4fc61e72cbb5950e322",
      "63b00e19c84ab3e4ed826f80b3409ffca7a855fa8a5ef9526ad3ed286ff04e3bb741b0d576cb3958352410e1090c3ffc",
      "88aab3ac11fa5b743ec33f52074a77bd109120d5c227f1895b2dc268413b024a6dde91d6a6e33ad386046a953af60405fafcae2487b70194fc73aa8c9fbd5f89",
    ),
    (
      129, "e2cb917c0b657835cf66f1bfa70bedf3beadfffb", "26437bd2e18820e3f0ac3fd6decc138d94a42ce55e2d8d33dcfe70f0e2694d36",
      "4ea843830c2ff9cbbd7db3ef970cfa5ee8574ec20dbf6c8b350d30e6152f6cec7f7cd981c0a7bed396c5421e86610f5b",
      "fd6692fe034a17baf50b1d18bbb375ca24e9e74e93fad60668538bbf6acab88ce1d3baae978da47ab23273d9dc77d486a669fedc0352a19dd1e4c47c42fec118",
    ),
    (
      256, "0a800950d868957d23035d1200de84bfb5d13eb9", "18b42321823473c6d05478b14b597f0ab3fd8cae61f42a1706dcc489073c4fde",
      "04d149494a52bc8bec5726c6c4cb6cddaf5ac5a3053c7a756a182af09bc8ae2c19aec1893e0d3dc3992d84f2f6374daa",
      "ae64d7fbf6f36c6e93c34acc13aa7d4cc3e5bab1a25a4cc189f3bfa8b6970730c17c60bb909d8da9e62496b6a9ecd46e9a119c39d7f6cb444155a4be84f39303",
    ),
  ]
  for entry in cases {
    let (key_len, exp1, exp256, exp384, exp512) = entry
    let key = pattern_bytes(key_len)
    let checks : ReadOnlyArray[(@crypto.Hash, String)] = [
      (Sha1, exp1),
      (Sha256, exp256),
      (Sha384, exp384),
      (Sha512, exp512),
    ]
    for check in checks {
      let (h, expected) = check
      let oneshot = @hmac.sum(h, key~, data)
      @test.assert_eq(oneshot.length(), expected_tag_len(h))
      @test.assert_eq(@hex.encode(oneshot), expected)
      let mac = @hmac.Hmac(h, key~)
      mac.update(data)
      let streamed = mac.finish()
      @test.assert_eq(@hex.encode(streamed), expected)
      @test.assert_eq(@hmac.equal(oneshot, streamed), true)
    }
  }
}

///|
test "message lengths across block and oneshot thresholds verified against Go 1.26.5" {
  let key = pattern_bytes(32)
  let cases : ReadOnlyArray[(Int32, String, String, String, String)] = [
    (
      0, "17f7a8da88d217da00b176dca2d5223f3de4b449", "f6efc91db174fbc558e14a6550cff630170dfd77021febfec0adbcb6976fbcba",
      "6b7fa4eb3857f88bcb0eea42e057b5f270b19f7b60dd1de5dc241968edfbc0072aab01061b9581dd760b084202c674af",
      "16c841a6a509fde0f57dac5e691afe54f39836dca7589c98e56992ac2f0e4ec848b083fb02abfc7df41d2a2ea0ed9e20f8600493d907242340d1d253f94ff904",
    ),
    (
      1, "202b43357a7400bf2d06a69d6166b69e036d6fa3", "202d4a94011cb6fa43c203a64b726c82ab964afe43cf554f2045c68bdbaab388",
      "57926017c53153d90b6381ef9285f82862f6c79de6beb4686488669f1e6bbd4959ac66af887973c7a54314522cf97d9c",
      "a6466af80760d230e50bd70c5c94d644522f2f8d8deb62381a1a2de12205a7cb00b3e47289d9fa635cb8e0fbc201ab73d1f07e497f73f5945e0871b3275d1fbb",
    ),
    (
      63, "d547696ead30960148b086ddc864e6cf5e7ca5f6", "cf2370a30d77e351ef29ae4c7d73b508c1a595478da3fa20fd48e20298605614",
      "ac26daf8154532a302e2fb244a356392ffefca2d5dc76cd0d0ee27b00b2aeb949ec35b453639ccde8eee2be36259f436",
      "37f536ae9203a4aa52dcd083bcee0e450ffa3a88a8aa08dcc652a57453c2223001c6befdb38f3c0e25e30bc4b8eb2a09e3c6399e7af261e3952397ef6499f3f7",
    ),
    (
      64, "6e46546322edf07a36b37e7a30ab85394e0a2b8e", "201683311cfeb28557b14b83d2d3d73263baf91aa3242fa64894657d470f9f30",
      "9787ba6ca907096e7f1f782cb718c40dad86f6f7898dc9e5387296ff36606586b0b01a4e653c5d292ea5007f0db6b0a3",
      "0ea726831744cd53917a4245cbbde35544ca2ed2c6f24329b98aa7aa6678e8fcdf1d9f8915a934c8f8711469c29d334f10e5ee6b18ef69ce6fe923930420712c",
    ),
    (
      65, "a334012cc8df2b8321673bbb251aff0ba8b59fb9", "ff1b969353cc5b1e555d34fd685500ac60df1cf11bddadad4841449b4a45774d",
      "1761130cb40c7d39de31fce8d74f52198e76f802368b1efe458efd9e105807b0a28be346963f761ffc6633fc63a4e79b",
      "4852548b49b2be2429bfd186ca088cc70cc94f245cf05e60d1eeffb9eb921d45a276502ca0e8458544a8e6c32dfb0a54c15479ffc3d6846844d6015c09cfc14a",
    ),
    (
      127, "acd0cb5701b230ae698a39092d96872bfcf7459a", "90b9a783d5730f6257ecf7564a52c1a70f2357d9c33c1c27ce318c0315391e82",
      "81c743f0f89e7abb0b932781c015550250e073be949947bbba318bccf66d73c043faa32efb8251b88e8f6ada87bec627",
      "7246c83eb72acc7639e99b9f4eb962fb8ce7a705c523c33856f2de92548fd35faec56de50e3bbb79d9aa3f6df23e2800bfe5a2e566747fc22bd353000268c919",
    ),
    (
      128, "9578fa6d8dde841964e48121827571a5a7f97ddb", "59aa0b48b771a7fd10f9958fd8cdf7bf53aa52f9126ee83c445f0b2c9a505be6",
      "1f9de1d0f146a9482f5c82936c56b1b14a0e6a4ad575d0e9f53fa5b383d1e3995f6d1febdcd85b0ae984a4bbecedab30",
      "7ac775a8cfeabb7c885c4ea24a91ce9872e3f07fe7d246d9be8213028c64a8c767317ab7276771bdc2b9c76c7e39984446e8cfd989f64505498d85617c76b668",
    ),
    (
      129, "c7633f370160073f947bae10f2bc554856ade3d1", "e0118d1f76afe7ce5e7f15ff0c5751738350768137a5f10f7ad12a17c797e327",
      "2d275b2c89753db9fb0ca42654616f4a953daddd115a0a92bcd03b7bb8fd7534ab60dcff9e438cbc2d305937babd19ce",
      "00cbc8334f4003d6ce387e8cfeb16112f5badcf1ad53ec5713dd740292d286299821b056af92dc399e9f0b7c8067fbfad86b680d97b7bcf60280e8dd5c59a105",
    ),
    (
      1023, "d9c9feddbe9139dca552eb8e4e0e043edbe51d71", "873c5b139c88ac2130f0103e66192eeb6693c6450fe8e76519c2907bc13d5b0c",
      "82daea837b803333ab3262cb7eab62d728e275007dcdd9f16f16cee73fcdf922e2f3aff6cacaf1622090ba1a64644cae",
      "b09cf9dbf74b3467b4ea479b1d370ba5f971712a7dffdf6db89080914afe08b871cc31d840281c3ff7600098b15db59959760732c28e57d455d352e519322350",
    ),
    (
      1024, "a4df2385e187e85c7f525b6d0f29e2f0923f4d86", "3612202aa7c79a0e1fab4b7e2024137d400d5d71a4f8f5d026e9cacad33cbfd6",
      "c96534a1d8e204e04b5bb12eab5b7fa2eceb7324833f6c740a1b633fb0fa8e946b253c4d95e573d7767052fb6d0a7732",
      "89ea04dbf051d5b4aba437b7e4a7037088a98c12805c1eccc8d4b378c55402de8f49f0eeaf8a6cd6e52cfb2b245b15ea2c19053300e46b3077d323d2c34568eb",
    ),
    (
      1025, "0d8531e0c3adb876f6b4c1596330eba18b6ded5d", "112f020d38cb5924fd6601a8eb4815c5767eb0e8055f7c6d18067ee3cd09250c",
      "063b236e392180f53b221c92082c17f322d0886d58c94310b510d20b8fe6cccf28c13a0013bcf7db826edc0aa4aca19c",
      "8eddc7ff082b862434f6651a113ad5e31186267bde79cd09971b47b345b1981f225c6951271e22f76318cddd0cbd13512be483eee9da231b04a45344c6ce3ddd",
    ),
    (
      2048, "45548459b4b151d8f05964fbbd83001fd13a59cd", "18c8f8523e72eef8188815a3dd99f5b302160aeab611b923c68917ff727ca3f9",
      "7ac361d575b9193f8032ac91822fe4c92e8b87376890a43f8724dfe737c576b30481c102675b3bb3867b2fa419f1d098",
      "8b923a8d7bf75d1a68caba2b4e30da98a632d7174360a8dff45f1280677b4c46d32bfbe02092de042de25dbb424c9d6ef551d7462f4df04f54ff1f091cabada3",
    ),
  ]
  for entry in cases {
    let (msg_len, exp1, exp256, exp384, exp512) = entry
    let msg = pattern_bytes(msg_len)
    let checks : ReadOnlyArray[(@crypto.Hash, String)] = [
      (Sha1, exp1),
      (Sha256, exp256),
      (Sha384, exp384),
      (Sha512, exp512),
    ]
    for check in checks {
      let (h, expected) = check
      let oneshot = @hmac.sum(h, key~, msg)
      @test.assert_eq(@hex.encode(oneshot), expected)
      let mac = @hmac.Hmac(h, key~)
      mac.update(msg)
      @test.assert_eq(@hex.encode(mac.finish()), expected)
    }
  }
}

///|
test "chunked streaming and update_byte match one-shot sum" {
  let key = pattern_bytes(140)
  let msg = pattern_bytes(317)
  let chunk_sizes : ReadOnlyArray[Int32] = [1, 2, 3, 7, 16, 63, 64, 65, 128]
  for h in all_hashes() {
    let expected = @hmac.sum(h, key~, msg)
    // Byte-by-byte via update_byte
    let byte_mac = @hmac.Hmac(h, key~)
    for i in 0..<msg.length() {
      byte_mac.update_byte(msg[i])
    }
    @test.assert_eq(byte_mac.finish(), expected)
    // Chunked streaming with interspersed empty updates
    for chunk in chunk_sizes {
      let mac = @hmac.Hmac(h, key~)
      mac.update(b"")
      let mut off = 0
      while off < msg.length() {
        let end = if off + chunk < msg.length() {
          off + chunk
        } else {
          msg.length()
        }
        mac.update(msg[off:end])
        mac.update(b"")
        off = end
      }
      @test.assert_eq(mac.finish(), expected)
    }
  }
}

///|
test "non-zero BytesView offsets for key and message" {
  let key_buf = pattern_bytes(220)
  let msg_buf = pattern_bytes(1500)
  let key_slices : ReadOnlyArray[(Int32, Int32)] = [
    (5, 5), // empty slice at non-zero offset
    (7, 39), // short key (32 bytes)
    (11, 75), // exact SHA-256 block size (64 bytes)
    (13, 141), // exact SHA-512 block size (128 bytes)
    (17, 200), // longer than all block sizes (183 bytes)
  ]
  let msg_slices : ReadOnlyArray[(Int32, Int32)] = [
    (9, 9), // empty slice
    (13, 90), // short message (77 bytes)
    (29, 1329), // > ONESHOT_COPY_THRESHOLD (1300 bytes)
  ]
  for h in all_hashes() {
    for ks in key_slices {
      let (k_start, k_end) = ks
      let key_view = key_buf[k_start:k_end]
      let key_copy = key_view.to_owned()
      for ms in msg_slices {
        let (m_start, m_end) = ms
        let msg_view = msg_buf[m_start:m_end]
        let msg_copy = msg_view.to_owned()
        let expected = @hmac.sum(h, key=key_copy, msg_copy)
        @test.assert_eq(@hmac.sum(h, key=key_view, msg_view), expected)
        let mac = @hmac.Hmac(h, key=key_view)
        mac.update(msg_view)
        @test.assert_eq(mac.finish(), expected)
      }
    }
  }
}

///|
test "non-destructive finish allows repeated calls and continued updates" {
  let key = b"non-destructive-test-key"
  let part1 = b"first chunk of data "
  let part2 = b"second chunk of data!"
  let full = b"first chunk of data second chunk of data!"
  for h in all_hashes() {
    let mac = @hmac.Hmac(h, key~)
    // Repeated finish on empty input
    let empty1 = mac.finish()
    let empty2 = mac.finish()
    @test.assert_eq(empty1, @hmac.sum(h, key~, b""))
    @test.assert_eq(empty2, empty1)
    // Update part1, call finish twice
    mac.update(part1)
    let mid1 = mac.finish()
    let mid2 = mac.finish()
    @test.assert_eq(mid1, @hmac.sum(h, key~, part1))
    @test.assert_eq(mid2, mid1)
    // Continue with update + update_byte
    mac.update(part2[:part2.length() - 1])
    mac.update_byte(part2[part2.length() - 1])
    let final1 = mac.finish()
    let final2 = mac.finish()
    @test.assert_eq(final1, @hmac.sum(h, key~, full))
    @test.assert_eq(final2, final1)
  }
}

///|
test "equal MAC tag comparison" {
  // Empty slices
  inspect(@hmac.equal(b"", b""), content="true")
  inspect(@hmac.equal(b"", b"\x00"), content="false")
  inspect(@hmac.equal(b"\x00", b""), content="false")

  // Identical differences at two byte positions must not cancel (OR vs XOR)
  inspect(@hmac.equal(b"\x00\x00", b"\x01\x01"), content="false")
  inspect(@hmac.equal(b"\x01\x01", b"\x00\x00"), content="false")

  // Equal tags of all digest lengths (20, 32, 48, 64)
  for h in all_hashes() {
    let tag1 = @hmac.sum(h, key=b"k", b"msg")
    let tag2 = @hmac.sum(h, key=b"k", b"msg")
    @test.assert_eq(@hmac.equal(tag1, tag2), true)
    // Prefix / different length
    @test.assert_eq(@hmac.equal(tag1, tag1[:tag1.length() - 1]), false)
    @test.assert_eq(@hmac.equal(tag1[:tag1.length() - 1], tag1), false)
  }

  // 1-bit difference at first, middle, and last byte across all 8 bit positions
  let base = @hmac.sum(Sha256, key=b"key", b"message")
  let positions : ReadOnlyArray[Int32] = [0, 15, 16, 31]
  for pos in positions {
    for bit in 0..<8 {
      let mask = (1 << bit).to_byte()
      let mutated = Bytes::makei(base.length(), i => {
        if i == pos {
          base[i] ^ mask
        } else {
          base[i]
        }
      })
      @test.assert_eq(@hmac.equal(base, mutated), false)
      @test.assert_eq(@hmac.equal(mutated, base), false)
    }
  }

  // Non-zero BytesView offsets
  let buf1 = b"AAAA" + base + b"ZZZZ"
  let buf2 = b"BBBBBB" + base + b"YY"
  inspect(@hmac.equal(buf1[4:36], buf2[6:38]), content="true")
  inspect(@hmac.equal(buf1[3:35], buf2[6:38]), content="false")
  inspect(@hmac.equal(buf1[4:35], buf2[6:38]), content="false")
}

///|
test "Hmac::verify and one-shot verify" {
  let key = b"verify-test-key"
  let msg = b"authenticated message payload"
  for h in all_hashes() {
    let valid_tag = @hmac.sum(h, key~, msg)

    // Matching tag: one-shot and incremental
    @test.assert_eq(@hmac.verify(h, key~, msg, tag=valid_tag), true)
    let mac = @hmac.Hmac(h, key~)
    mac.update(msg[:10])
    mac.update(msg[10:])
    @test.assert_eq(mac.verify(valid_tag), true)

    // Non-zero BytesView offsets for key, data, and tag
    let key_buf = b"XX" + key + b"YY"
    let msg_buf = b"AAA" + msg + b"BBB"
    let tag_buf = b"1234" + valid_tag + b"5678"
    let tag_view = tag_buf[4:4 + valid_tag.length()]
    @test.assert_eq(
      @hmac.verify(
        h,
        key=key_buf[2:2 + key.length()],
        msg_buf[3:3 + msg.length()],
        tag=tag_view,
      ),
      true,
    )
    @test.assert_eq(mac.verify(tag_view), true)

    // Mismatched tag: single-bit flip at first, middle, and last byte
    let positions : ReadOnlyArray[Int32] = [
      0,
      valid_tag.length() / 2,
      valid_tag.length() - 1,
    ]
    for pos in positions {
      for bit in 0..<8 {
        let mask = (1 << bit).to_byte()
        let bad_tag = Bytes::makei(valid_tag.length(), i => {
          if i == pos {
            valid_tag[i] ^ mask
          } else {
            valid_tag[i]
          }
        })
        @test.assert_eq(@hmac.verify(h, key~, msg, tag=bad_tag), false)
        @test.assert_eq(mac.verify(bad_tag), false)
      }
    }

    // Wrong key / wrong message
    @test.assert_eq(
      @hmac.verify(h, key=b"wrong-key", msg, tag=valid_tag),
      false,
    )
    @test.assert_eq(
      @hmac.verify(h, key~, b"different message", tag=valid_tag),
      false,
    )

    // Wrong tag lengths: empty, truncated, and extended
    @test.assert_eq(@hmac.verify(h, key~, msg, tag=b""), false)
    @test.assert_eq(mac.verify(b""), false)
    let truncated = valid_tag[:valid_tag.length() - 1]
    @test.assert_eq(@hmac.verify(h, key~, msg, tag=truncated), false)
    @test.assert_eq(mac.verify(truncated), false)
    let extended = valid_tag + b"\x00"
    @test.assert_eq(@hmac.verify(h, key~, msg, tag=extended), false)
    @test.assert_eq(mac.verify(extended), false)
  }

  // Empty key / empty message and long key (> block size)
  let long_key = pattern_bytes(140)
  for h in all_hashes() {
    let empty_tag = @hmac.sum(h, key=b"", b"")
    @test.assert_eq(@hmac.verify(h, key=b"", b"", tag=empty_tag), true)
    @test.assert_eq(@hmac.Hmac(h, key=b"").verify(empty_tag), true)

    let long_tag = @hmac.sum(h, key=long_key, msg)
    @test.assert_eq(@hmac.verify(h, key=long_key, msg, tag=long_tag), true)
    let mac = @hmac.Hmac(h, key=long_key)
    mac.update(msg)
    @test.assert_eq(mac.verify(long_tag), true)
  }

  // Hmac::verify is non-destructive: streaming can continue after verify
  for h in all_hashes() {
    let mac = @hmac.Hmac(h, key~)
    mac.update(b"part1")
    let mid_tag = @hmac.sum(h, key~, b"part1")
    @test.assert_eq(mac.verify(mid_tag), true)
    @test.assert_eq(mac.verify(mid_tag), true)
    mac.update(b"-part2")
    let full_tag = @hmac.sum(h, key~, b"part1-part2")
    @test.assert_eq(mac.verify(mid_tag), false)
    @test.assert_eq(mac.verify(full_tag), true)
  }
}

///|
test "Hash Eq and Debug" {
  let sha1 : @crypto.Hash = Sha1
  let sha256 : @crypto.Hash = Sha256
  let sha384 : @crypto.Hash = Sha384
  let sha512 : @crypto.Hash = Sha512
  inspect(sha1 == Sha1, content="true")
  inspect(sha256.equal(Sha256), content="true")
  inspect(sha256 == sha384, content="false")
  inspect(sha384 == sha512, content="false")
  inspect(@debug.to_string(sha1), content="Sha1")
  inspect(@debug.to_string(sha256), content="Sha256")
  inspect(@debug.to_string(sha384), content="Sha384")
  inspect(@debug.to_string(sha512), content="Sha512")
}
