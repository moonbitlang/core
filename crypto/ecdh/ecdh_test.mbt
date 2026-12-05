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
fn from_hex(s : String) -> Bytes {
  try! @hex.decode(s)
}

///|
test "RFC 7748 section 5.2 test vectors" {
  // Vector 1
  let k1 = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4"),
  )
  let u1 = @ecdh.PublicKey::from_bytes(
    X25519,
    from_hex("e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c"),
  )
  inspect(
    @hex.encode(k1.ecdh(u1)),
    content="c3da55379de9c6908e94ea4df28d084f32eccf03491c71f754b4075577a28552",
  )

  // Vector 2
  let k2 = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("4b66e9d4d1b4673c5ad22691957d6af5c11b6421e0ea01d42ca4169e7918ba0d"),
  )
  let u2 = @ecdh.PublicKey::from_bytes(
    X25519,
    from_hex("e5210f12786811d3f4b7959d0538ae2c31dbe7106fc03c3efc4cd549c715a493"),
  )
  inspect(
    @hex.encode(k2.ecdh(u2)),
    content="95cbde9476e8907d7aade45cb4b873f88b595a68799fa152e6f8f7647aac7957",
  )
}

///|
test "RFC 7748 section 6.1 Diffie-Hellman key exchange" {
  let alice_priv = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"),
  )
  let alice_pub = alice_priv.public_key()
  inspect(
    @hex.encode(alice_pub.to_bytes()),
    content="8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a",
  )

  let bob_priv = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27ff88e0eb"),
  )
  let bob_pub = bob_priv.public_key()
  inspect(
    @hex.encode(bob_pub.to_bytes()),
    content="de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f",
  )

  let alice_shared = alice_priv.ecdh(bob_pub)
  let bob_shared = bob_priv.ecdh(alice_pub)
  inspect(
    @hex.encode(alice_shared),
    content="4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742",
  )
  @test.assert_eq(alice_shared, bob_shared)
}

///|
test "Go 1.26.5 cross-check key pairs" {
  let vectors : Array[(String, String, String, String, String)] = [
    (
      "2e633d037725050d2f843b9ad31b5e7573aacaab254c9a9d5b4dc8ede08e7478", "c76f24a4213c4b5539116697542101fcd578095023736176c2357f05dfac556c",
      "f3975423803aa5dd100f2eb29dcb38beb9945d0b9c1ef1657b0f28d1b20991b0", "8fc8bbec5042d7f733413392dc32254349154a0b68125e191f5d8e92146c834f",
      "27ccc4e133fbe6b482978eafac434e4b7cc448d1db2882988c04a42bf4546506",
    ),
    (
      "34e4f70f96c727686b932a42885b9bf73f90b77ef1e1bc168fea86768cb21dd9", "45df4bdf2268f4963163ec6d48bdbe425732c71b34a773bb9881f50129d23667",
      "cf0bfaa73f2da29c1052a4211db28ca4ddd38dceaea7dff39792db2efc871f3e", "7d4a725df195ef9040ef0b09269c57a829bc24c9939a919568eebd6f4eb03d4a",
      "1fd37a537092d87472efd747d3f625bd043e240a98432c508a04d84e7f469b1d",
    ),
    (
      "e2da4006d2ac4186baaaaa419477520cb564a387a4fa117ebcaa89bc36947d60", "bcfe044f171345bd220b338387d89a8ae200b79b03a6c33e528bc98f0ab55149",
      "ce8a9a9020bb5bdb0705af2cd6486c6d82925bfcddc344e40b43cc78219dea50", "91bb7c08cedad0e5baf960f27d935b695e42030aed0a1ce5471e273ddbffc577",
      "1ddd70f2a904c133a85874c16b30adf92cd8d844435fe90e9e8c4b7cadc1c547",
    ),
    (
      "1228c00a732d318e9997615d095fcf325536aff2d955bc62a3faced4e21a7656", "2b9a4d2700a85d7062b36dbe9b24730c367b76473fb9acf7249cb709eb9cd87f",
      "d9a1db7165245891ac377fa845faf38ca98daef2c8fdfabfbcbbd2334d6de491", "4247e7233d2d765d0a6f82582e990426811a33180a60121ff8e2e42e81db5f27",
      "a6328dbcd9590f910ea2543a28974eb99c722aea137e0b7fed0cf3a791f8bd40",
    ),
    (
      "c3830b9759649088436b9bb57a6bb80ec55b99337392cf1dc701d83d918d0b6a", "ac98e2e902f0dd48f4f1951fd7485886829b7054e01122a2dada120b3f1c3706",
      "ec23ba4ce2e82391c909ac42490e650fa88291f88b06de650728afb5cb5ec1a1", "91c6e5b6af1574cc7b2381a90c9101318d1d8478f520210ca40e4b2977d8f42c",
      "74ad2dc46fa2d0815e4e343418885bd68855406a8ddcf66b0d326697762b3b55",
    ),
    (
      "3639dbc966fa1d9d005c0dbcef191658db3be878d16da47efd93e09caf5c3c92", "449f2a4e12dfd8694518fefa2aae0eeb1ccc5a18fec5bf0c5080cefe4a1ea923",
      "6c7a87bd1554b4ed117b469bb1303230b6c6c3c2e437d4d3f28f4b3f18630298", "9062f1a0bb52b8f004a913848e424dad61e07d220feb6ad17c6232225b2bc534",
      "a9110010943ec8e52a188d746e3ed6cc1b087db078dad76fc655b48c7e093841",
    ),
    (
      "f94323f3001bc6e47735b1d9455621ad105db1d31eeba3ff2cb9b31bb7d65fed", "66ed070766f3aa54a4170f8daef079a8aecae9c802ab47ffe095f0ee53ebf150",
      "60e3fe8ee42aeeeb1796bc46ef0c68eb789c63ecc807ec45edf746be873d682c", "8ce642aab48966ce385eb603e97f6716861992ee62956f4265e6d9b64400e532",
      "bd5e024f13a3a1d3c32e8248aea581fe2ecce614ed3430f94b2342db2e22af26",
    ),
    (
      "54dabc16d250e5b35a5f0bfbfb3274b2968f1df02290e728903940ff1b2093b6", "3530fb902278533693ffd081a10986a29c007134bd1ecbc8337e594492fa3338",
      "dd841aa6a22346da00d198ec6cfa7f45b102ff9a77aea39dc7f4748854e550e8", "b8e4515590767c5ca57b1d811ee2988a1b50537aeb965038884a4d837d021123",
      "42dfca92576bff78040d8dbc8124b5004652225b394615f399b3a9e776879465",
    ),
  ]
  for v in vectors {
    let a_priv = @ecdh.PrivateKey::from_bytes(X25519, from_hex(v.0))
    let b_priv = @ecdh.PrivateKey::from_bytes(X25519, from_hex(v.2))
    let a_pub = a_priv.public_key()
    let b_pub = b_priv.public_key()
    @test.assert_eq(@hex.encode(a_pub.to_bytes()), v.1)
    @test.assert_eq(@hex.encode(b_pub.to_bytes()), v.3)
    let s_ab = a_priv.ecdh(b_pub)
    let s_ba = b_priv.ecdh(a_pub)
    @test.assert_eq(@hex.encode(s_ab), v.4)
    @test.assert_eq(s_ab, s_ba)
  }
}

///|
test "unclamped private key bytes preserved and edge scalars match Go" {
  // All-0xff private key: to_bytes must preserve exact unclamped bytes.
  let raw_ff = Bytes::make(32, b'\xff')
  let sk_ff = @ecdh.PrivateKey::from_bytes(X25519, raw_ff)
  @test.assert_eq(sk_ff.to_bytes(), raw_ff)
  inspect(
    @hex.encode(sk_ff.public_key().to_bytes()),
    content="847c0d2c375234f365e660955187a3735a0f7613d1609d3a6a4d8c53aeaa5a22",
  )
  inspect(
    @hex.encode(sk_ff.ecdh(sk_ff.public_key())),
    content="3e5f127fe732458e922c814ca70f36ef847bd8706ad13331692b12e00dafde48",
  )
  // Verify scalar clamping did not mutate stored key bytes.
  @test.assert_eq(sk_ff.to_bytes(), raw_ff)

  // All-0x00 private key: valid for X25519 (clamping sets bit 254).
  let raw_zero = Bytes::make(32, b'\x00')
  let sk_zero = @ecdh.PrivateKey::from_bytes(X25519, raw_zero)
  @test.assert_eq(sk_zero.to_bytes(), raw_zero)
  inspect(
    @hex.encode(sk_zero.public_key().to_bytes()),
    content="2fe57da347cd62431528daac5fbb290730fff684afc4cfc2ed90995f58cb3b74",
  )
  inspect(
    @hex.encode(sk_zero.ecdh(sk_zero.public_key())),
    content="93fea2a7c1aeb62cfd6452ff5badae8bdffcbd7196dc910c89944006d85dbb68",
  )
  @test.assert_eq(sk_zero.to_bytes(), raw_zero)
}

///|
test "non-canonical u >= p and bit-255-set public keys match Go" {
  let sk = @ecdh.PrivateKey::from_bytes(X25519, Bytes::make(32, b'\xff'))
  let pub_bytes = sk.public_key().to_bytes()

  // Set bit 255 on public key: PublicKey::to_bytes preserves it, ECDH masks it.
  let pub_bit255 = FixedArray::make(32, b'\x00')
  pub_bit255.blit_from_bytes(0, pub_bytes, 0, 32)
  pub_bit255[31] = pub_bit255[31] | b'\x80'
  let pub_bit255_bytes = pub_bit255.unsafe_reinterpret_as_bytes()
  let pk_bit255 = @ecdh.PublicKey::from_bytes(X25519, pub_bit255_bytes)
  @test.assert_eq(pk_bit255.to_bytes(), pub_bit255_bytes)
  @test.assert_eq(sk.ecdh(pk_bit255), sk.ecdh(sk.public_key()))

  // Non-canonical u = p + 9 = 2^255 - 10 must produce the same result as u = 9.
  let u_p_plus_9 = from_hex(
    "f6ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  )
  let pk_p_plus_9 = @ecdh.PublicKey::from_bytes(X25519, u_p_plus_9)
  @test.assert_eq(pk_p_plus_9.to_bytes(), u_p_plus_9)
  @test.assert_eq(sk.ecdh(pk_p_plus_9), sk.public_key().to_bytes())
}

///|
test "all low-order X25519 public keys are rejected by ecdh" {
  let sk = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"),
  )
  let low_order_points : Array[String] = [
    // 0
    "0000000000000000000000000000000000000000000000000000000000000000",
    // 1
     "0100000000000000000000000000000000000000000000000000000000000000",
    // Order-8 point 1
     "e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800",
    // Order-8 point 2
     "5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f1157",
    // p - 1
     "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    // p (= 0 mod p)
     "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    // p + 1 (= 1 mod p)
     "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
    // 0 with bit 255 set
     "0000000000000000000000000000000000000000000000000000000000000080",
    // 1 with bit 255 set
     "0100000000000000000000000000000000000000000000000000000000000080",
    // Order-8 point 1 with bit 255 set
     "e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b880",
    // Order-8 point 2 with bit 255 set
     "5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f11d7",
    // p - 1 with bit 255 set
     "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
    // p with bit 255 set
     "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
    // p + 1 with bit 255 set
     "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
  ]
  for pt in low_order_points {
    let pk = @ecdh.PublicKey::from_bytes(X25519, from_hex(pt))
    let res = Ok(sk.ecdh(pk)) catch { e => Err(e) }
    guard res is Err(err) else {
      fail("expected low-order point \{pt} to be rejected")
    }
    @test.assert_eq(
      err.to_string(),
      "ecdh: bad X25519 remote ECDH input: low order point",
    )
  }
}

///|
test "invalid key lengths raise EcdhError" {
  for len in [0, 1, 31, 33, 64] {
    let raw = Bytes::make(len, b'\x42')
    let priv_res = Ok(@ecdh.PrivateKey::from_bytes(X25519, raw)) catch {
      e => Err(e)
    }
    guard priv_res is Err(err) else {
      fail("expected invalid private key length \{len} to fail")
    }
    @test.assert_eq(
      err.to_string(),
      "ecdh: invalid X25519 private key length: expected 32 bytes, got \{len}",
    )
    let pub_res = Ok(@ecdh.PublicKey::from_bytes(X25519, raw)) catch {
      e => Err(e)
    }
    guard pub_res is Err(err) else {
      fail("expected invalid public key length \{len} to fail")
    }
    @test.assert_eq(
      err.to_string(),
      "ecdh: invalid X25519 public key length: expected 32 bytes, got \{len}",
    )
  }
}

///|
test "non-zero BytesView offsets work for PrivateKey and PublicKey" {
  let alice_bytes = from_hex(
    "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
  )
  let bob_pub_bytes = from_hex(
    "de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f",
  )
  // Embed at odd unaligned offsets (3 and 37, congruent to 3 and 5 mod 8) inside a larger buffer.
  let buf = FixedArray::make(80, b'\xaa')
  buf.blit_from_bytes(3, alice_bytes, 0, 32)
  buf.blit_from_bytes(37, bob_pub_bytes, 0, 32)
  let backing = buf.unsafe_reinterpret_as_bytes()

  let alice_priv = @ecdh.PrivateKey::from_bytes(X25519, backing[3:35])
  let bob_pub = @ecdh.PublicKey::from_bytes(X25519, backing[37:69])
  @test.assert_eq(alice_priv.to_bytes(), alice_bytes)
  @test.assert_eq(bob_pub.to_bytes(), bob_pub_bytes)
  inspect(
    @hex.encode(alice_priv.ecdh(bob_pub)),
    content="4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742",
  )
}

///|
test "Curve, PublicKey, and EcdhError traits" {
  let c : @ecdh.Curve = X25519
  inspect(c == X25519, content="true")
  inspect(c.equal(X25519), content="true")
  @test.assert_eq(c.hash(), @ecdh.Curve::X25519.hash())
  inspect(@debug.to_string(c), content="X25519")

  let sk = @ecdh.PrivateKey::from_bytes(
    X25519,
    from_hex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a"),
  )
  @test.assert_eq(sk.curve(), X25519)
  let pk1 = sk.public_key()
  let pk2 = sk.public_key()
  let pk3 = @ecdh.PublicKey::from_bytes(X25519, pk1.to_bytes())
  let other = @ecdh.PublicKey::from_bytes(X25519, Bytes::make(32, b'\x09'))
  @test.assert_eq(pk1.curve(), X25519)
  @test.assert_eq(pk1, pk2)
  @test.assert_eq(pk1, pk3)
  assert_true(pk1.equal(pk3))
  @test.assert_not_eq(pk1, other)
  @test.assert_eq(pk1.hash(), pk3.hash())
  let map : Map[@ecdh.PublicKey, String] = Map([(pk1, "alice"), (other, "base")])
  @test.assert_eq(map.get(pk3), Some("alice"))
  @test.assert_eq(map.get(other), Some("base"))
  inspect(@debug.to_string(pk1).has_prefix("<PublicKey:"), content="true")

  // Bit-clamping equivalence: flipping bits 0, 1, 2, 255 and toggling bit 254
  // changes to_bytes() but produces identical public_key() and ecdh().
  let raw_k = from_hex(
    "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
  )
  let raw_flipped = FixedArray::make(32, b'\x00')
  raw_flipped.blit_from_bytes(0, raw_k, 0, 32)
  raw_flipped[0] = raw_flipped[0] ^ b'\x07'
  raw_flipped[31] = raw_flipped[31] ^ b'\xc0'
  let sk_flipped = @ecdh.PrivateKey::from_bytes(
    X25519,
    raw_flipped.unsafe_reinterpret_as_bytes(),
  )
  @test.assert_not_eq(sk_flipped.to_bytes(), sk.to_bytes())
  @test.assert_eq(sk_flipped.public_key(), pk1)
  @test.assert_eq(sk_flipped.ecdh(other), sk.ecdh(other))

  let err_res = Ok(@ecdh.PrivateKey::from_bytes(X25519, b"short")) catch {
    e => Err(e)
  }
  guard err_res is Err(err) else { fail("expected error") }
  inspect(
    err.to_string(),
    content="ecdh: invalid X25519 private key length: expected 32 bytes, got 5",
  )
  inspect(
    Show::to_string(err),
    content="ecdh: invalid X25519 private key length: expected 32 bytes, got 5",
  )
  inspect(
    @debug.to_string(err),
    content="EcdhError(\"ecdh: invalid X25519 private key length: expected 32 bytes, got 5\")",
  )
}

///|
#cfg(any(target="native", target="wasm", target="js"))
fn check_generated_exchange(
  alice : @ecdh.PrivateKey,
  bob : @ecdh.PrivateKey,
) -> Unit raise {
  @test.assert_eq(alice.to_bytes().length(), 32)
  @test.assert_eq(bob.to_bytes().length(), 32)
  @test.assert_not_eq(alice.to_bytes(), bob.to_bytes())

  let alice_pub = alice.public_key()
  let bob_pub = bob.public_key()
  @test.assert_eq(alice_pub.to_bytes().length(), 32)
  @test.assert_eq(bob_pub.to_bytes().length(), 32)

  let s1 = alice.ecdh(bob_pub)
  let s2 = bob.ecdh(alice_pub)
  @test.assert_eq(s1.length(), 32)
  @test.assert_eq(s1, s2)

  // Re-importing raw bytes produces the exact same public key and shared secret.
  let alice2 = @ecdh.PrivateKey::from_bytes(X25519, alice.to_bytes())
  @test.assert_eq(alice2.public_key(), alice_pub)
  @test.assert_eq(alice2.ecdh(bob_pub), s1)
}

///|
#cfg(any(target="native", target="wasm"))
test "PrivateKey::generate round-trip" {
  check_generated_exchange(
    @ecdh.PrivateKey::generate(X25519),
    @ecdh.PrivateKey::generate(X25519),
  )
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
    check_generated_exchange(
      @ecdh.PrivateKey::generate(X25519),
      @ecdh.PrivateKey::generate(X25519),
    )
  } else {
    let res = Ok(@ecdh.PrivateKey::generate(X25519)) catch { e => Err(e) }
    guard res is Err(err) else {
      fail("expected generate to fail when JS crypto is unavailable")
    }
    @test.assert_eq(err.to_string(), "ecdh: platform random source unavailable")
  }
}

///|
#cfg(target="wasm-gc")
test "PrivateKey::generate raises EcdhError when platform entropy is unavailable" {
  let res = Ok(@ecdh.PrivateKey::generate(X25519)) catch { e => Err(e) }
  guard res is Err(err) else {
    fail("expected generate to fail on wasm-gc without entropy")
  }
  inspect(err.to_string(), content="ecdh: platform random source unavailable")
}
