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
fn make_pattern(n : Int32) -> Bytes {
  Bytes::makei(n, i => ((i * 37 + 13) & 0xFF).to_byte())
}

///|
test "FIPS 202 standard vectors" {
  let empty = b""
  let abc = b"abc"
  let msg56 = b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
  let msg112 = b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu"

  // Empty
  inspect(
    @hex.encode(@sha3.sum224(empty)),
    content="6b4e03423667dbb73b6e15454f0eb1abd4597f9a1b078e3f5b5a6bc7",
  )
  inspect(
    @hex.encode(@sha3.sum256(empty)),
    content="a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a",
  )
  inspect(
    @hex.encode(@sha3.sum384(empty)),
    content="0c63a75b845e4f7d01107d852e4c2485c51a50aaaa94fc61995e71bbee983a2ac3713831264adb47fb6bd1e058d5f004",
  )
  inspect(
    @hex.encode(@sha3.sum512(empty)),
    content="a69f73cca23a9ac5c8b567dc185a756e97c982164fe25859e0d1dcc1475c80a615b2123af1f5f94c11e3e9402c3ac558f500199d95b6d3e301758586281dcd26",
  )
  inspect(
    @hex.encode(@sha3.sum_shake128(empty, 32)),
    content="7f9c2ba4e88f827d616045507605853ed73b8093f6efbc88eb1a6eacfa66ef26",
  )
  inspect(
    @hex.encode(@sha3.sum_shake256(empty, 64)),
    content="46b9dd2b0ba88d13233b3feb743eeb243fcd52ea62b81b82b50c27646ed5762fd75dc4ddd8c0f200cb05019d67b592f6fc821c49479ab48640292eacb3b7c4be",
  )

  // "abc"
  inspect(
    @hex.encode(@sha3.sum224(abc)),
    content="e642824c3f8cf24ad09234ee7d3c766fc9a3a5168d0c94ad73b46fdf",
  )
  inspect(
    @hex.encode(@sha3.sum256(abc)),
    content="3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532",
  )
  inspect(
    @hex.encode(@sha3.sum384(abc)),
    content="ec01498288516fc926459f58e2c6ad8df9b473cb0fc08c2596da7cf0e49be4b298d88cea927ac7f539f1edf228376d25",
  )
  inspect(
    @hex.encode(@sha3.sum512(abc)),
    content="b751850b1a57168a5693cd924b6b096e08f621827444f70d884f5d0240d2712e10e116e9192af3c91a7ec57647e3934057340b4cf408d5a56592f8274eec53f0",
  )
  inspect(
    @hex.encode(@sha3.sum_shake128(abc, 32)),
    content="5881092dd818bf5cf8a3ddb793fbcba74097d5c526a6d35f97b83351940f2cc8",
  )
  inspect(
    @hex.encode(@sha3.sum_shake256(abc, 64)),
    content="483366601360a8771c6863080cc4114d8db44530f8f1e1ee4f94ea37e78b5739d5a15bef186a5386c75744c0527e1faa9f8726e462a12a4feb06bd8801e751e4",
  )

  // 56 bytes
  inspect(
    @hex.encode(@sha3.sum224(msg56)),
    content="8a24108b154ada21c9fd5574494479ba5c7e7ab76ef264ead0fcce33",
  )
  inspect(
    @hex.encode(@sha3.sum256(msg56)),
    content="41c0dba2a9d6240849100376a8235e2c82e1b9998a999e21db32dd97496d3376",
  )
  inspect(
    @hex.encode(@sha3.sum384(msg56)),
    content="991c665755eb3a4b6bbdfb75c78a492e8c56a22c5c4d7e429bfdbc32b9d4ad5aa04a1f076e62fea19eef51acd0657c22",
  )
  inspect(
    @hex.encode(@sha3.sum512(msg56)),
    content="04a371e84ecfb5b8b77cb48610fca8182dd457ce6f326a0fd3d7ec2f1e91636dee691fbe0c985302ba1b0d8dc78c086346b533b49c030d99a27daf1139d6e75e",
  )
  inspect(
    @hex.encode(@sha3.sum_shake128(msg56, 32)),
    content="1a96182b50fb8c7e74e0a707788f55e98209b8d91fade8f32f8dd5cff7bf21f5",
  )
  inspect(
    @hex.encode(@sha3.sum_shake256(msg56, 64)),
    content="4d8c2dd2435a0128eefbb8c36f6f87133a7911e18d979ee1ae6be5d4fd2e332940d8688a4e6a59aa8060f1f9bc996c05aca3c696a8b66279dc672c740bb224ec",
  )

  // 112 bytes
  inspect(
    @hex.encode(@sha3.sum224(msg112)),
    content="543e6868e1666c1a643630df77367ae5a62a85070a51c14cbf665cbc",
  )
  inspect(
    @hex.encode(@sha3.sum256(msg112)),
    content="916f6061fe879741ca6469b43971dfdb28b1a32dc36cb3254e812be27aad1d18",
  )
  inspect(
    @hex.encode(@sha3.sum384(msg112)),
    content="79407d3b5916b59c3e30b09822974791c313fb9ecc849e406f23592d04f625dc8c709b98b43b3852b337216179aa7fc7",
  )
  inspect(
    @hex.encode(@sha3.sum512(msg112)),
    content="afebb2ef542e6579c50cad06d2e578f9f8dd6881d7dc824d26360feebf18a4fa73e3261122948efcfd492e74e82e2189ed0fb440d187f382270cb455f21dd185",
  )
  inspect(
    @hex.encode(@sha3.sum_shake128(msg112, 32)),
    content="7b6df6ff181173b6d7898d7ff63fb07b7c237daf471a5ae5602adbccef9ccf4b",
  )
  inspect(
    @hex.encode(@sha3.sum_shake256(msg112, 64)),
    content="98be04516c04cc73593fef3ed0352ea9f6443942d6950e29a372a681c3deaf4535423709b02843948684e029010badcc0acd8303fc85fdad3eabf4f78cae1656",
  )
}

///|
test "FIPS 202 one million 'a' vector" {
  let chunk = Bytes::make(1000, b'a')
  let h224 = @sha3.Sha3::new224()
  let h256 = @sha3.Sha3::new256()
  let h384 = @sha3.Sha3::new384()
  let h512 = @sha3.Sha3::new512()
  let x128 = @sha3.Shake::new128()
  let x256 = @sha3.Shake::new256()
  for _ in 0..<1000 {
    h224.update(chunk)
    h256.update(chunk)
    h384.update(chunk)
    h512.update(chunk)
    x128.update(chunk)
    x256.update(chunk)
  }
  inspect(
    @hex.encode(h224.finish()),
    content="d69335b93325192e516a912e6d19a15cb51c6ed5c15243e7a7fd653c",
  )
  inspect(
    @hex.encode(h256.finish()),
    content="5c8875ae474a3634ba4fd55ec85bffd661f32aca75c6d699d0cdcb6c115891c1",
  )
  inspect(
    @hex.encode(h384.finish()),
    content="eee9e24d78c1855337983451df97c8ad9eedf256c6334f8e948d252d5e0e76847aa0774ddb90a842190d2c558b4b8340",
  )
  inspect(
    @hex.encode(h512.finish()),
    content="3c3a876da14034ab60627c077bb98f7e120a2a5370212dffb3385a18d4f38859ed311d0a9d5141ce9cc5c66ee689b266a8aa18ace8282a0e0db596c90b0a7b87",
  )
  inspect(
    @hex.encode(x128.read(32)),
    content="9d222c79c4ff9d092cf6ca86143aa411e369973808ef97093255826c5572ef58",
  )
  inspect(
    @hex.encode(x256.read(64)),
    content="3578a7a4ca9137569cdf76ed617d31bb994fca9c1bbf8b184013de8234dfd13a3fd124d4df76c0a539ee7dd2f6e1ec346124c815d9410e145eb561bcd97b18ab",
  )
}

///|
test "rate boundaries for every variant" {
  // SHA3-224 (rate = 144): rate-2, rate-1 (single-byte pad 0x86), rate, rate+1, 2*rate-1, 2*rate, 2*rate+1
  let v224 : ReadOnlyArray[(Int32, String)] = [
    (142, "5e2c0dc41f79f9f2b81059d85590c3b3c6ffb5a2bfbb83ecdcaea354"),
    (143, "05b2b40be4b9a821148e6e0af41588b3ede87d3e5ea6c0e5a4ea728b"),
    (144, "9830230288b13a4ccac7caf9b95e53212c89d89f792891c53aeb9cb4"),
    (145, "242accf65a521a46ed1444ed7131be92b7abf0f4ad778467cc011eff"),
    (287, "c4dfa9935168bee53044bd9fff3cc196882ebd5eafcd4b1fc4205bb9"),
    (288, "dfb55762276eb38ff91f5962cd4feb3aa85dd7fdb20558292adc99fc"),
    (289, "e9c9e7c82428502ffe3abed1c2cfdae58f09c79e3dcaf3bc9a8c8cbe"),
  ]
  for pair in v224 {
    let (n, expected) = pair
    @test.assert_eq(@hex.encode(@sha3.sum224(make_pattern(n))), expected)
  }

  // SHA3-256 (rate = 136)
  let v256 : ReadOnlyArray[(Int32, String)] = [
    (134, "c4e2420f73677e26f13d6b8562f25ea7748dc70a0f0ad144d7070b0307a0ed66"),
    (135, "8cc8c782a36eff74432c3123dcac66f19ec1c2cae7c2a34263b2cf0fdffbc67b"),
    (136, "b12a2fd9b54e26a8a13a4cad4c75bd1adfe1a8453a5e055dc8209c1301213625"),
    (137, "f13b11b1968f111db207f95303a546a59eb633c13d564bd8eeab6ffe978d0d2f"),
    (271, "b19dfe63e4f05795998d1e24c993264834af1632e129b451fb952ed7126dc512"),
    (272, "00ecc70d470f27f6a0452652636ab998c4431108bded8c246cbcaa1cae4f1724"),
    (273, "b7ce8c0da840fb0a8c197b2142fa7352b36072624d1e99f17bf6b8852702cf80"),
  ]
  for pair in v256 {
    let (n, expected) = pair
    @test.assert_eq(@hex.encode(@sha3.sum256(make_pattern(n))), expected)
  }

  // SHA3-384 (rate = 104)
  let v384 : ReadOnlyArray[(Int32, String)] = [
    (
      102, "2a2d5ff363a782b8f69a800bfa7575158073b575413a1bcfaf7566520f5fde720a7b4367f04a32b0d6c1317012fe2be7",
    ),
    (
      103, "640002d6c5834fa92f0060b2dd208884e0e991dda901b8ab5c87311749e292866eef9c716c0aa069f0caf10c6620a672",
    ),
    (
      104, "b8b4492744b1eabb75351f23ff2114da910f78e252abeeb25e5136c30cdb75011d63243d0b04f321c4c141cd401132c1",
    ),
    (
      105, "2d8de4b2fe82ef35b19ad072a2f3fd6a4a56b9785d28efb09c23b0488ff1f60ff48a05db7dec283a84b7d9fb7706284d",
    ),
    (
      207, "5e8a60daa7f0997559268891e9ec8f1cabb34abfdae3023beaad270d6c5a031312fc03b6b80179e83eade629d2706809",
    ),
    (
      208, "d703ad5722328c7b61c53bb5bf8e04188c159b4f42b550502bb7820463cf7d3850884c9290e8fc6779a162ae6b23bfdc",
    ),
    (
      209, "94ee1b114574bf924d386a726542fe7002b3f25d844f9df9b518a9ba9e00c01dff81d397663976efba5c7aa39015449e",
    ),
  ]
  for pair in v384 {
    let (n, expected) = pair
    @test.assert_eq(@hex.encode(@sha3.sum384(make_pattern(n))), expected)
  }

  // SHA3-512 (rate = 72)
  let v512 : ReadOnlyArray[(Int32, String)] = [
    (
      70, "c0a8e5d237162ba86619391ded3f7efc5a05b30cb5ece2e7c0f8754126e47364428d52b87a2312ef3614acc5c381c445e84bd9b43850f06d319dcdec824bd6e1",
    ),
    (
      71, "cee5e3ec5306fe9eebf716ae8e10bd5b91f1116822f0a87813af422af64c64f4ae492cfdd77ba7e208422391c76147e01356a8b7204fbbb84cab1b2de9aacbf4",
    ),
    (
      72, "6c5a18a2fb7a69098818b4a3db68098ac28191af44c4bf8f38501e8ad249613edef4b5bd3f2b4ac1fbceff32f98f33418c7c86820fc70d6f898f46e1fda9078a",
    ),
    (
      73, "ac0c6c9f1d71d71040db68279f4143bb7e98039249d842e84771978338da7bc5834e41f2f03944399961108f0da82ee3fe5f782b60f1525235962c9e1a338c4e",
    ),
    (
      143, "4152ac621fe9e939a4e4d8f507a9b74af2673bd3967f54dc63c586dc0a78434ce97ef586e0166d51d5fd7ac835bc74308fee949e24d7f017c329612f406f273c",
    ),
    (
      144, "8838da0f4b46915df58168754c31c6053880f5c1065b7ac9a2d15378cb8ef4a49b251995299d4ed940e07e135c5a7ac72d25193b081da120716a3e132da510f0",
    ),
    (
      145, "2a592cc841b7f542f5c2cd5a2ee1e4616e160acb166ade0bb18deaccc9cd63292e7d963af52da5da4c082bf7d2b0ddd7957fb3a9c940eadc88f94dee505e3195",
    ),
  ]
  for pair in v512 {
    let (n, expected) = pair
    @test.assert_eq(@hex.encode(@sha3.sum512(make_pattern(n))), expected)
  }

  // SHAKE128 (rate = 168): includes rate-1 single-byte pad 0x9f
  let v128 : ReadOnlyArray[(Int32, String)] = [
    (166, "53a69507773dfe0c7180f5982f389ea8e02ff6ea1cb3fb5476edf1fc5cb7e5ef"),
    (167, "873678d63cab7ed67cc740ff69ebce3be797d915646498759d48cd5d83e21d0f"),
    (168, "b5a57ea6cee6d0be5f0d9866dd2c83715b45206c047d5718910912c5aa4ee93a"),
    (169, "1354f07917b1e92c9c42d6bcc31b7a9067692d533186d20fded265b3767e609d"),
    (335, "d4ef23efe79995bfeedaff09f51a680429b7fec4b8ef49f023c60ef6bc4133a3"),
    (336, "96b9b9b80000bff4db1e7b1e7029b4ffd3797f9551db431323c66810da1fdbb0"),
    (337, "57820c2e69a2e147a663f53d40a33badba6b854615e13b6a65d15d52e42734a0"),
  ]
  for pair in v128 {
    let (n, expected) = pair
    @test.assert_eq(
      @hex.encode(@sha3.sum_shake128(make_pattern(n), 32)),
      expected,
    )
  }

  // SHAKE256 (rate = 136): includes rate-1 single-byte pad 0x9f
  let vs256 : ReadOnlyArray[(Int32, String)] = [
    (134, "c8b8f14d17bb8cb99408d8372f29d5a3c5e225101151b623518d659fc914f53d"),
    (135, "9c0018924fd5aed769fdbf322c2263cde7b3ab27e1ed28bb78ab185e07864ce7"),
    (136, "442063e76672972238ba4c624d101ea95128bb3634cd5ed58bc8d8ede6d2ab43"),
    (137, "aa664859d5285f0c4e5be1c0167a597a45aebbdb0c5cb1be2a3de281bdaac77e"),
    (271, "9b3a550d9cb15a6fe660bd19dfbbebb10421d8650d1347bc0a5d241827fec0a3"),
    (272, "5bf92ca51b404dca0a917473e5865005431996c72edebbdc14b4a0b49f12d404"),
    (273, "751ab35d0c7c62f66af874190e4959579610c8fba4307597d72462bb71c27f1a"),
  ]
  for pair in vs256 {
    let (n, expected) = pair
    @test.assert_eq(
      @hex.encode(@sha3.sum_shake256(make_pattern(n), 32)),
      expected,
    )
  }
}

///|
test "multi-block SHAKE squeezing and arbitrary chunk sizes" {
  let data = make_pattern(200)
  let s128 = @sha3.sum_shake128(data, 512)
  let s256 = @sha3.sum_shake256(data, 512)
  inspect(s128.length(), content="512")
  inspect(s256.length(), content="512")
  inspect(
    @hex.encode(@sha3.sum256(s128)),
    content="4b403323fbef5cf6a3dadca91985cf4d7e1a637db798b56f87031c5f96aed4e9",
  )
  inspect(
    @hex.encode(s128[0:32]),
    content="9dc798ea16a06786635e63c980a5013ded5843327c78ec0a61bd07d234538111",
  )
  inspect(
    @hex.encode(s128[160:192]),
    content="93323699b8bef728b435fb10c474b2e473ab46e216e80cc05c5d4e24e4ede357",
  )
  inspect(
    @hex.encode(s128[480:512]),
    content="150141c01a8e21566f5fc85501a3a6d906e934053c1c85ae791797daa94f0c79",
  )
  inspect(
    @hex.encode(@sha3.sum256(s256)),
    content="e07241ae98c1c80addbf797369c8c759817b398d39925e344e7b2c415ffb96be",
  )
  inspect(
    @hex.encode(s256[0:32]),
    content="8fdcd1550d5e4cbe0cd216ad88f02e42079476fbc1e4068fd963b26108014e8e",
  )
  inspect(
    @hex.encode(s256[128:160]),
    content="a0f1f102019bc48c60e0b5b853108a5273225d5b175b1f9f44930cc5c5034cbd",
  )
  inspect(
    @hex.encode(s256[480:512]),
    content="deb346228273d4c96d87ab26119e5289793abc801e0165cb6d5ec4b93dac0070",
  )

  // Streaming read across irregular chunk sizes must match one-shot byte-for-byte.
  let chunks : ReadOnlyArray[Int32] = [
    0, 1, 3, 7, 8, 13, 16, 135, 1, 5, 168, 2, 153,
  ]
  let x128 = @sha3.Shake::new128()
  let x256 = @sha3.Shake::new256()
  x128.update(data[0:17])
  x128.update_byte(data[17])
  x128.update(data[18:])
  x256.update(data[0:17])
  x256.update_byte(data[17])
  x256.update(data[18:])

  let mut off = 0
  for c in chunks {
    let part128 = x128.read(c)
    let part256 = x256.read(c)
    @test.assert_eq(part128.length(), c)
    @test.assert_eq(part256.length(), c)
    @test.assert_eq(part128[:], s128[off:off + c])
    @test.assert_eq(part256[:], s256[off:off + c])
    off += c
  }
  @test.assert_eq(off, 512)

  // Zero-length one-shot SHAKE output
  @test.assert_eq(@sha3.sum_shake128(data, 0), b"")
  @test.assert_eq(@sha3.sum_shake256(data, 0), b"")
}

///|
test "SHAKE exact rate-boundary reads (pos == rate between calls)" {
  let data = make_pattern(200)

  // SHAKE128 (rate = 168): read(168), read(0), read(1), read(168)
  let expected128 = @sha3.sum_shake128(data, 168 + 1 + 168)
  let x128 = @sha3.Shake::new128()
  x128.update(data)
  let a128 = x128.read(168)
  let z128 = x128.read(0)
  let b128 = x128.read(1)
  let c128 = x128.read(168)
  @test.assert_eq(z128, b"")
  @test.assert_eq(a128 + b128 + c128, expected128)

  // SHAKE256 (rate = 136): read(136), read(0), read(1), read(136)
  let expected256 = @sha3.sum_shake256(data, 136 + 1 + 136)
  let x256 = @sha3.Shake::new256()
  x256.update(data)
  let a256 = x256.read(136)
  let z256 = x256.read(0)
  let b256 = x256.read(1)
  let c256 = x256.read(136)
  @test.assert_eq(z256, b"")
  @test.assert_eq(a256 + b256 + c256, expected256)
}

///|
test "non-zero view offsets (aligned and unaligned)" {
  let raw = make_pattern(600)
  for offset in ([1, 2, 3, 5, 7, 8, 9, 15, 16, 17] : ReadOnlyArray[Int32]) {
    let view = raw[offset:offset + 400]
    let owned = Bytes::makei(400, i => raw[offset + i])
    @test.assert_eq(@sha3.sum224(view), @sha3.sum224(owned))
    @test.assert_eq(@sha3.sum256(view), @sha3.sum256(owned))
    @test.assert_eq(@sha3.sum384(view), @sha3.sum384(owned))
    @test.assert_eq(@sha3.sum512(view), @sha3.sum512(owned))
    @test.assert_eq(
      @sha3.sum_shake128(view, 200),
      @sha3.sum_shake128(owned, 200),
    )
    @test.assert_eq(
      @sha3.sum_shake256(view, 200),
      @sha3.sum_shake256(owned, 200),
    )

    // Also test partial-block streaming starting at unaligned sponge positions.
    let h = @sha3.Sha3::new256()
    h.update(view[0:3])
    h.update(view[3:19])
    h.update(view[19:150])
    h.update(view[150:])
    @test.assert_eq(h.finish(), @sha3.sum256(owned))
  }
}

///|
test "streaming chunking matches one-shot for all variants" {
  let data = make_pattern(350)
  let e224 = @sha3.sum224(data)
  let e256 = @sha3.sum256(data)
  let e384 = @sha3.sum384(data)
  let e512 = @sha3.sum512(data)
  let es128 = @sha3.sum_shake128(data, 96)
  let es256 = @sha3.sum_shake256(data, 96)

  for step in ([1, 3, 7, 8, 17, 71, 72, 73, 136] : ReadOnlyArray[Int32]) {
    let h224 = @sha3.Sha3::new224()
    let h256 = @sha3.Sha3::new256()
    let h384 = @sha3.Sha3::new384()
    let h512 = @sha3.Sha3::new512()
    let x128 = @sha3.Shake::new128()
    let x256 = @sha3.Shake::new256()
    let mut i = 0
    while i < data.length() {
      let end = if i + step < data.length() { i + step } else { data.length() }
      if step == 1 {
        let b = data[i]
        h224.update_byte(b)
        h256.update_byte(b)
        h384.update_byte(b)
        h512.update_byte(b)
        x128.update_byte(b)
        x256.update_byte(b)
      } else {
        let slice = data[i:end]
        h224.update(slice)
        h256.update(slice)
        h384.update(slice)
        h512.update(slice)
        x128.update(slice)
        x256.update(slice)
      }
      i = end
    }
    @test.assert_eq(h224.finish(), e224)
    @test.assert_eq(h256.finish(), e256)
    @test.assert_eq(h384.finish(), e384)
    @test.assert_eq(h512.finish(), e512)
    @test.assert_eq(x128.read(96), es128)
    @test.assert_eq(x256.read(96), es256)
  }
}

///|
test "Sha3::finish is non-destructive and reset restores initial state" {
  let h = @sha3.Sha3::new256()
  @test.assert_eq(h.finish(), @sha3.sum256(b""))
  h.update(b"")
  h.update(b"a")
  h.update(b"")
  @test.assert_eq(h.finish(), @sha3.sum256(b"a"))
  h.update_byte(b'b')
  @test.assert_eq(h.finish(), @sha3.sum256(b"ab"))
  h.update(b"c")
  let d1 = h.finish()
  let d2 = h.finish()
  @test.assert_eq(d1, @sha3.sum256(b"abc"))
  @test.assert_eq(d2, d1)

  h.reset()
  @test.assert_eq(h.finish(), @sha3.sum256(b""))
  h.update(b"abc")
  @test.assert_eq(h.finish(), d1)
}

///|
test "Shake::reset allows absorbing again after squeezing" {
  let x = @sha3.Shake::new128()
  x.update(b"first message")
  let out1 = x.read(40)
  @test.assert_eq(out1, @sha3.sum_shake128(b"first message", 40))
  x.reset()
  x.update(b"abc")
  let out2 = x.read(32)
  @test.assert_eq(out2, @sha3.sum_shake128(b"abc", 32))
}

///|
test "panic sum_shake128 negative length" {
  ignore(@sha3.sum_shake128(b"abc", -1))
}

///|
test "panic sum_shake256 negative length" {
  ignore(@sha3.sum_shake256(b"abc", -1))
}

///|
test "panic Shake::read negative length" {
  let x = @sha3.Shake::new128()
  x.update(b"abc")
  ignore(x.read(-1))
}

///|
test "panic Shake::update after read" {
  let x = @sha3.Shake::new128()
  x.update(b"abc")
  ignore(x.read(16))
  x.update(b"more")
}

///|
test "panic Shake::update_byte after read" {
  let x = @sha3.Shake::new256()
  x.update(b"abc")
  ignore(x.read(16))
  x.update_byte(b'x')
}

///|
test "panic Shake::update after zero-length read" {
  let x = @sha3.Shake::new128()
  x.update(b"abc")
  ignore(x.read(0))
  x.update(b"more")
}

///|
test "panic Shake::update empty after read" {
  let x = @sha3.Shake::new256()
  x.update(b"abc")
  ignore(x.read(16))
  x.update(b"")
}
