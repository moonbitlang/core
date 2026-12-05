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
test "NIST FIPS 180-4 and standard SHA-512 vectors" {
  inspect(
    @hex.encode(@sha512.sum512(b"")),
    content="cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e",
  )
  inspect(
    @hex.encode(@sha512.sum512(b"a")),
    content="1f40fc92da241694750979ee6cf582f2d5d7d28e18335de05abc54d0560e0f5302860c652bf08d560252aa5e74210546f369fbbbce8c12cfc7957b2652fe9a75",
  )
  inspect(
    @hex.encode(@sha512.sum512(b"abc")),
    content="ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
  )
  inspect(
    @hex.encode(
      @sha512.sum512(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="204a8fc6dda82f0a0ced7beb8e08a41657c16ef468b228a8279be331a703c33596fd15c13b1b07f9aa1d3bea57789ca031ad85c7a71dd70354ec631238ca3445",
  )
  inspect(
    @hex.encode(
      @sha512.sum512(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="8e959b75dae313da8cf4f72814fc143f8f7779c6eb9f7fa17299aeadb6889018501d289e4900f7e4331b99dec4b5433ac7d329eeb6dd26545e96e55b874be909",
  )
  inspect(
    @hex.encode(@sha512.sum512(b"The quick brown fox jumps over the lazy dog")),
    content="07e547d9586f6a73f73fbac0435ed76951218fb7d0c8d788a309d785436bbb642e93a252a954f23912547d1e8a3b5ed6e1bfd7097821233fa0538f3db854fee6",
  )
  inspect(
    @hex.encode(@sha512.sum512(b"The quick brown fox jumps over the lazy dog.")),
    content="91ea1245f20d46ae9a037a989f54f1f790f0a47607eeb8a14d12890cea77a1bbc6c7ed9cf205e67b7f2b8fd4c7dfd3a7a8617e45f3c463d481c7e586c39ac1ed",
  )
}

///|
test "NIST FIPS 180-4 and standard SHA-384 vectors" {
  inspect(
    @hex.encode(@sha512.sum384(b"")),
    content="38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da274edebfe76f65fbd51ad2f14898b95b",
  )
  inspect(
    @hex.encode(@sha512.sum384(b"a")),
    content="54a59b9f22b0b80880d8427e548b7c23abd873486e1f035dce9cd697e85175033caa88e6d57bc35efae0b5afd3145f31",
  )
  inspect(
    @hex.encode(@sha512.sum384(b"abc")),
    content="cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7",
  )
  inspect(
    @hex.encode(
      @sha512.sum384(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="3391fdddfc8dc7393707a65b1b4709397cf8b1d162af05abfe8f450de5f36bc6b0455a8520bc4e6f5fe95b1fe3c8452b",
  )
  inspect(
    @hex.encode(
      @sha512.sum384(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="09330c33f71147e83d192fc782cd1b4753111b173b3b05d22fa08086e3b0f712fcc7c71a557e2db966c3e9fa91746039",
  )
  inspect(
    @hex.encode(@sha512.sum384(b"The quick brown fox jumps over the lazy dog")),
    content="ca737f1014a48f4c0b6dd43cb177b0afd9e5169367544c494011e3317dbf9a509cb1e5dc1e85a941bbee3d7f2afbc9b1",
  )
  inspect(
    @hex.encode(@sha512.sum384(b"The quick brown fox jumps over the lazy dog.")),
    content="ed892481d8272ca6df370bf706e4d7bc1b5739fa2177aae6c50e946678718fc67a7af2819a021c2fc34e91bdb63409d7",
  )
}

///|
test "NIST FIPS 180-4 and standard SHA-512/256 vectors" {
  inspect(
    @hex.encode(@sha512.sum512_256(b"")),
    content="c672b8d1ef56ed28ab87c3622c5114069bdd3ad7b8f9737498d0c01ecef0967a",
  )
  inspect(
    @hex.encode(@sha512.sum512_256(b"a")),
    content="455e518824bc0601f9fb858ff5c37d417d67c2f8e0df2babe4808858aea830f8",
  )
  inspect(
    @hex.encode(@sha512.sum512_256(b"abc")),
    content="53048e2681941ef99b2e29b76b4c7dabe4c2d0c634fc6d46e0e2f13107e7af23",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_256(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="bde8e1f9f19bb9fd3406c90ec6bc47bd36d8ada9f11880dbc8a22a7078b6a461",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_256(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="3928e184fb8690f840da3988121d31be65cb9d3ef83ee6146feac861e19b563a",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_256(b"The quick brown fox jumps over the lazy dog"),
    ),
    content="dd9d67b371519c339ed8dbd25af90e976a1eeefd4ad3d889005e532fc5bef04d",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_256(b"The quick brown fox jumps over the lazy dog."),
    ),
    content="1546741840f8a492b959d9b8b2344b9b0eb51b004bba35c0aebaac86d45264c3",
  )
}

///|
test "NIST FIPS 180-4 and standard SHA-512/224 vectors" {
  inspect(
    @hex.encode(@sha512.sum512_224(b"")),
    content="6ed0dd02806fa89e25de060c19d3ac86cabb87d6a0ddd05c333b84f4",
  )
  inspect(
    @hex.encode(@sha512.sum512_224(b"a")),
    content="d5cdb9ccc769a5121d4175f2bfdd13d6310e0d3d361ea75d82108327",
  )
  inspect(
    @hex.encode(@sha512.sum512_224(b"abc")),
    content="4634270f707b6a54daae7530460842e20e37ed265ceee9a43e8924aa",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_224(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      ),
    ),
    content="e5302d6d54bb242275d1e7622d68df6eb02dedd13f564c13dbda2174",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_224(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
      ),
    ),
    content="23fec5bb94d60b23308192640b0c453335d664734fe40e7268674af9",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_224(b"The quick brown fox jumps over the lazy dog"),
    ),
    content="944cd2847fb54558d4775db0485a50003111c8e5daa63fe722c6aa37",
  )
  inspect(
    @hex.encode(
      @sha512.sum512_224(b"The quick brown fox jumps over the lazy dog."),
    ),
    content="6d6a9279495ec4061769752e7ff9c68b6b0b3c5a281b7917ce0572de",
  )
}

///|
test "NIST one million 'a' vector" {
  let chunk = Bytes::make(1000, b'a')
  let h512 = @sha512.Sha512()
  let h384 = @sha512.Sha384()
  let h256 = @sha512.Sha512_256()
  let h224 = @sha512.Sha512_224()
  for _ in 0..<1000 {
    h512.update(chunk)
    h384.update(chunk)
    h256.update(chunk)
    h224.update(chunk)
  }
  inspect(
    @hex.encode(h512.finish()),
    content="e718483d0ce769644e2e42c7bc15b4638e1f98b13b2044285632a803afa973ebde0ff244877ea60a4cb0432ce577c31beb009c5c2c49aa2e4eadb217ad8cc09b",
  )
  inspect(
    @hex.encode(h384.finish()),
    content="9d0e1809716474cb086e834e310a4a1ced149e9c00f248527972cec5704c2a5b07b8b3dc38ecc4ebae97ddd87f3d8985",
  )
  inspect(
    @hex.encode(h256.finish()),
    content="9a59a052930187a97038cae692f30708aa6491923ef5194394dc68d56c74fb21",
  )
  inspect(
    @hex.encode(h224.finish()),
    content="37ab331d76f0d36de422bd0edeb22a28accd487b7a8453ae965dd287",
  )
}

///|
test "block and padding boundary lengths match Go crypto/sha512" {
  let vectors : Array[(Int32, String, String, String, String)] = [
    (
      0, "cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e",
      "38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da274edebfe76f65fbd51ad2f14898b95b",
      "c672b8d1ef56ed28ab87c3622c5114069bdd3ad7b8f9737498d0c01ecef0967a", "6ed0dd02806fa89e25de060c19d3ac86cabb87d6a0ddd05c333b84f4",
    ),
    (
      1, "4dab249e3ef1f27d323fea6d443dd6f2ab3655e2b4faf1078c7ad6af83a18f2efbbed88b2a63b1afff3d196f8b9707f28cfa8cc08579db5428d2a5dc1c5c9d63",
      "742778ad96c7c733145a22879994e03573fcda2447a3f806ea0836bddbc77fbbee2591c2888efda42f99369221492c3d",
      "86d86e7b37ee2a6be4110a951861d4b0407c17ba8040d3f8e041df86b4b67a0b", "8be564aaae6d20abf2fa933d2c881019d217741cc503ddba0c7643d9",
    ),
    (
      110, "fde25e30de8715ad91af1254fd3a162cdd6684ad929b5d4f765394e47eb09872888cea64e6ab361f4e0e41086904d0e2fc01966665dd6613f7377e713c7628d7",
      "1b4689d74d9b3f56f9f1f5c8447a1be915bf37688d1c21da9c38b1c65e7ac3caa8729052e45b720f9ffeae1a103dcd3f",
      "48a0ecaada733fd7a992e0c687a45189ce8af7ec82d2a250dfc112dc7ee2c747", "b1c1b91f6fe79a7227b4b63381d380e7a608e0143f6bcfcfb143e0b3",
    ),
    (
      111, "59436bfe4c0e48a719141e820f0259d2d6ecf42906570bbb746448fa94404d2dd853cd1cd06e50979832ef16010b49a5d0f696758274aa6ed7f4f0a81df639de",
      "69d09c0b14b7c4f655d631c2f917765dd36ea6d82b77b496cbb22dc5b32f933faeec6932f2be8826aa022e07b3214441",
      "92a52e258676892a81b03366cc98194234ac7daf56c48505d5acfe3bb75e26b1", "ac13df769b9159b1f6d873cef4c10c5fc45a95dcd177758625fff37d",
    ),
    (
      112, "a727c5d3562e7604eb53c8222d43a68fd4d739b942492ebd9326204e92b527266c25274ccd572b79fe79b6f30aa42824b01b79e3ebf68d8cf1578aac46867127",
      "b6a99cd9c0a84eb0652f03f392411ccce253a9d91ab9e3343af7aeb877073facf761e4aa9aee6bdd3fb9e707632648c6",
      "b2162367f1429f834fa194e6d1d9f4e75082d0cba181d66aad61a4b26c2dc1c8", "6a4613af301304c916371881e968b497d2b3f400933420f4f0926995",
    ),
    (
      113, "824f0a961d8a8291d48b20c8d67c12bce9b631451a6fa133eed63a0998efadad3e93313429a2d2072079d66124092dfe46b97448acd734f81c869ec3b6cf8f16",
      "c103475374d73f9e9496604da0262d54d385eb9380f1320c81587ed00cc0b6ab390f813dadce693d1aba277c9201289e",
      "4cd48ffaf663268d60478c1ed41d9ccb2479742c044fb1e2fdc7d03d82c751ed", "2cb8627b842039a01939ef461df398d007a093472056f3410cb08b9c",
    ),
    (
      127, "71a52126eb2e2ff26eb90dcfac4f3bf0de56670ea342bcf1315d269ec05c333533c9dc269a8ce2d6b61aac4a9543126442a7855c6efe71559720428d1cbd6bf1",
      "0b93049e18e07bf2290ce70e48124a5054e3998db842def0cb63359d0c1491140415d659df246b8f0c1565470063de79",
      "3b48ea991763ed12c4c823116a17808466cac01ab4bb1f63c56ac201993c3c37", "14246b40e5073960f422f81e6bbb76dcf77a43df876bc496ca7df841",
    ),
    (
      128, "4cc1378812c4fbe0a4e2737f1fb59b370923e681f95faf7d958b03ffd11e2bf932d9e39fb39179ceda9c1a8ff50f85c2aa8a26609de8422fbfdd9a8567093afe",
      "7482e09923e6b232c8398385a613898cd7b7cd13b79fd3ae2653f89ce2652e2995e6f4e01c17eeb467a5b19b3c916bce",
      "50066a2edb2bf4f4ad8acca7d5dfbf4641d8391ce66d48411c1f75af32bc67d3", "7b6e215657529bf9dd8df1c58ab7e1be128bf15c83495384efaa62fe",
    ),
    (
      129, "21941b579a66efc687c7c7edd30795c305745bb4f653c66724d43af29d4b9afe222dcb1085b3f740610686c2210289cbc0c9810c1922e1197701ee18257ad45d",
      "8217ada015c0fae46ad5fecc50ab7a907cf871147166b8498f554ccc0510307070732a9f7ec69d1530b426452906b4c6",
      "06ceede04ea17f659c0f3d36d3ae1948e02a74bf40f04a09fe5f25f64931bebc", "f26f75b4686126d6f3612f748f7fc65baffc471eef99a9923fc582b3",
    ),
    (
      239, "a210534f709164ffc1bb0f7a0516678645a65ab74ec5c32fbe3daf0e3e022851598b3dc98d7694a389b91d8e566179030d9a9310d4d95e3d77205f7eb258f92a",
      "003e5953dbae91d30995b0428ece975ff993126cb34d59f51c3ff1e8432b92f78523d622e95866150634b8923cf313a0",
      "ff9d7b918cf196fd4d5ee6b9da396d1bc8230a0efb6d011a785af3a0c7bd670a", "ea4969196c077975fad993291a976b0f8e9ede131737d29964255c0b",
    ),
    (
      240, "aa5b3cfe77ecd5a4c2c4dd3c979dd0aeaf0db73c6baec3ca8286cfb97a5cf6112f361f0eaea9e98ab3530031341ed7e76f2be149360463e5057000add31a3d5b",
      "bbc2cd7ab9807d601bf4216f79e0525a103d00d4c8eaf9fd59f6b2c6518cdfe2ce0b440daa8ed9faa47b17eed8ea2fe8",
      "baadf174bec420b84ffaa9fda42f1f5d1383121909f9bab9b4e37d5b94855739", "579e5b5d86b3d7451baa99b4921e04f0277fc0d253240c52b8e7ac2a",
    ),
    (
      241, "2ca2f7483db1b128f4b9b95e9273706e43c575e676d2ed632908c79b6810f86b01e8da64850cf446e457df8a2c1ff45c1b5dd29a541359e47113b40a251788fd",
      "1434a9b1dcd4fa0f40f223423d2180bc23533c063213e492d922d6f5c9adff27df2a092b1f83d6cad5b42dfeb1480d12",
      "022fc8b5353f66206c28def365e4ba156e978d78429ec2abf5b0da5f67db46b5", "d9c583c02be0e7030b68c428427e7361eeb5a93567694656fe3586e2",
    ),
    (
      255, "0d57f0cc00352d675bde243bb8aaa8fb8515aa323ceda620067e6be3f028b1201ee2e6f584e981ecc840cbc7393f2d1504e2cafb768b4b7c7166dfd7c3250b7b",
      "fe3fc69352ff11e5d3289048ba10d22daf26ca9b22f965c368e44903d757c64a4a701284ed943f1cfb2fd982b77f08ec",
      "66c40325f66bfc68e25dffbca7a39feb4f0edc72361d6cb990876e1ed57a0dda", "855744311f8c2c58832f6304e3794eb900510bb12611e5f64839c21c",
    ),
    (
      256, "6a3f8742e7c9a53ae42007b36b06dec3b426c3b18265ebc6f37fd65eef882e56b0e6986c22c2c92ccfb3bfb56b70ae0675c027a8e64d55a5da0de8d26d82523e",
      "d1681e55200d2210ac57b86e4bc2038a6f942b23efdb2f0340e95b00beda6f420b1273c61f9e81e984fabfe125b3114f",
      "c97b70f30b08f5763b1cd423e39c912033e1abaa732ae224dbdf4485bb95d140", "a609e1474c76fbfb4a92b53b893c1769cb65059d2ca8c7ad18b3db93",
    ),
    (
      257, "eda27f3eebaece18fb4f5678d85630bb1585178fa6e11360abc428e1bc81b0cf9a4b5836f2d361fb9488991105ce5a832e8dc16cc86c6e58ea917e0f944d0978",
      "4edf7d7374885d95a48253f1d2d76e7f06b30e73621d934c11bb9b4d563edb8ff6a30bea023e492e996cade72c8bb184",
      "8bd538690ce88677bf63bb7d9926fb127e659ec43e16ee234c636423f9290574", "2913e1f7138dc08b7444ba653b69c2ce9ac45226793558829448be3f",
    ),
    (
      1024, "87189838a4e63c6f908ddf6900c11c4aec12011461085112ceb2cf2ebd99f0ca0d69580453e358c12662071026de5e66adc7308aae1b8a4d7eae74102c7c86da",
      "aff9d0693af8c01f702d14e674f7a297aefdb897880aeb1a897bbd9e0e8896af105ca44689716ade2b4c98207487299f",
      "c8877019d3609ab989364d0556384ebf92b83eeade3fa45ddd10410fa0ef35b2", "b5d191794888851fd99f5e1fc99d93f931dc425ec042ad1c6c73c27a",
    ),
  ]
  for entry in vectors {
    let (len, exp512, exp384, exp256, exp224) = entry
    let data = pattern_bytes(len)
    let got512 = @sha512.sum512(data)
    let got384 = @sha512.sum384(data)
    let got256 = @sha512.sum512_256(data)
    let got224 = @sha512.sum512_224(data)
    @test.assert_eq(got512.length(), 64)
    @test.assert_eq(got384.length(), 48)
    @test.assert_eq(got256.length(), 32)
    @test.assert_eq(got224.length(), 28)
    @test.assert_eq(@hex.encode(got512), exp512)
    @test.assert_eq(@hex.encode(got384), exp384)
    @test.assert_eq(@hex.encode(got256), exp256)
    @test.assert_eq(@hex.encode(got224), exp224)
  }
}

///|
test "streaming chunk sizes and update_byte match one-shot" {
  let data = pattern_bytes(520)
  let expected512 = @sha512.sum512(data)
  let expected384 = @sha512.sum384(data)
  let expected256 = @sha512.sum512_256(data)
  let expected224 = @sha512.sum512_224(data)
  let steps = [1, 2, 3, 7, 13, 31, 64, 111, 112, 113, 127, 128, 129, 256, 520]
  for step in steps {
    let h512 = @sha512.Sha512()
    let h384 = @sha512.Sha384()
    let h256 = @sha512.Sha512_256()
    let h224 = @sha512.Sha512_224()
    h512.update(b"")
    h384.update(b"")
    h256.update(b"")
    h224.update(b"")
    for pos = 0; pos < data.length(); pos = pos + step {
      let end = (pos + step).min(data.length())
      h512.update(data[pos:end])
      h384.update(data[pos:end])
      h256.update(data[pos:end])
      h224.update(data[pos:end])
    }
    @test.assert_eq(h512.finish(), expected512)
    @test.assert_eq(h384.finish(), expected384)
    @test.assert_eq(h256.finish(), expected256)
    @test.assert_eq(h224.finish(), expected224)
  }
  let b512 = @sha512.Sha512()
  let b384 = @sha512.Sha384()
  let b256 = @sha512.Sha512_256()
  let b224 = @sha512.Sha512_224()
  for b in data {
    b512.update_byte(b)
    b384.update_byte(b)
    b256.update_byte(b)
    b224.update_byte(b)
  }
  @test.assert_eq(b512.finish(), expected512)
  @test.assert_eq(b384.finish(), expected384)
  @test.assert_eq(b256.finish(), expected256)
  @test.assert_eq(b224.finish(), expected224)
}

///|
test "non-zero view offsets match zero-offset hashing" {
  let payload = pattern_bytes(390)
  let expected512 = @sha512.sum512(payload)
  let expected384 = @sha512.sum384(payload)
  let expected256 = @sha512.sum512_256(payload)
  let expected224 = @sha512.sum512_224(payload)
  for prefix in 0..<17 {
    let padded = Bytes::makei(prefix + payload.length() + 11, i => {
      if i < prefix || i >= prefix + payload.length() {
        b'\xaa'
      } else {
        payload[i - prefix]
      }
    })
    let view = padded[prefix:prefix + payload.length()]
    @test.assert_eq(@sha512.sum512(view), expected512)
    @test.assert_eq(@sha512.sum384(view), expected384)
    @test.assert_eq(@sha512.sum512_256(view), expected256)
    @test.assert_eq(@sha512.sum512_224(view), expected224)
    let h512 = @sha512.Sha512()
    let h384 = @sha512.Sha384()
    let h256 = @sha512.Sha512_256()
    let h224 = @sha512.Sha512_224()
    h512.update(view[:19])
    h512.update(view[19:300])
    h512.update(view[300:])
    h384.update(view[:19])
    h384.update(view[19:300])
    h384.update(view[300:])
    h256.update(view[:19])
    h256.update(view[19:300])
    h256.update(view[300:])
    h224.update(view[:19])
    h224.update(view[19:300])
    h224.update(view[300:])
    @test.assert_eq(h512.finish(), expected512)
    @test.assert_eq(h384.finish(), expected384)
    @test.assert_eq(h256.finish(), expected256)
    @test.assert_eq(h224.finish(), expected224)
  }
}

///|
test "finish is non-destructive across all variants" {
  let h512 = @sha512.Sha512()
  @test.assert_eq(h512.finish(), @sha512.sum512(b""))
  h512.update(b"The quick brown fox ")
  let mid1 = h512.finish()
  let mid2 = h512.finish()
  @test.assert_eq(mid1, mid2)
  @test.assert_eq(mid1, @sha512.sum512(b"The quick brown fox "))
  h512.update(b"jumps over the lazy dog")
  @test.assert_eq(
    h512.finish(),
    @sha512.sum512(b"The quick brown fox jumps over the lazy dog"),
  )

  let h384 = @sha512.Sha384()
  @test.assert_eq(h384.finish(), @sha512.sum384(b""))
  h384.update(b"ab")
  @test.assert_eq(h384.finish(), @sha512.sum384(b"ab"))
  h384.update_byte(b'c')
  @test.assert_eq(h384.finish(), @sha512.sum384(b"abc"))

  let h256 = @sha512.Sha512_256()
  @test.assert_eq(h256.finish(), @sha512.sum512_256(b""))
  h256.update(b"ab")
  @test.assert_eq(h256.finish(), @sha512.sum512_256(b"ab"))
  h256.update_byte(b'c')
  @test.assert_eq(h256.finish(), @sha512.sum512_256(b"abc"))

  let h224 = @sha512.Sha512_224()
  @test.assert_eq(h224.finish(), @sha512.sum512_224(b""))
  h224.update(b"ab")
  @test.assert_eq(h224.finish(), @sha512.sum512_224(b"ab"))
  h224.update_byte(b'c')
  @test.assert_eq(h224.finish(), @sha512.sum512_224(b"abc"))
}
