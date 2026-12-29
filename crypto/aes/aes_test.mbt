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
fn encrypt_hex(key_hex : String, pt_hex : String) -> String raise {
  let key = @hex.decode(key_hex)
  let cipher = @aes.Cipher(key~)
  let buf = @hex.decode(pt_hex).to_fixedarray()
  cipher.encrypt_block(buf.mut_view())
  let ct_hex = @hex.encode(Bytes::from_array(buf))
  cipher.decrypt_block(buf.mut_view())
  @test.assert_eq(@hex.encode(Bytes::from_array(buf)), pt_hex)
  ct_hex
}

///|
fn monte_carlo_1000(key_hex : String, pt_hex : String) -> String raise {
  let key = @hex.decode(key_hex)
  let cipher = @aes.Cipher(key~)
  let buf = @hex.decode(pt_hex).to_fixedarray()
  for _ in 0..<1000 {
    cipher.encrypt_block(buf.mut_view())
  }
  let after_enc = @hex.encode(Bytes::from_array(buf))
  for _ in 0..<1000 {
    cipher.decrypt_block(buf.mut_view())
  }
  @test.assert_eq(@hex.encode(Bytes::from_array(buf)), pt_hex)
  after_enc
}

///|
test "FIPS 197 Appendix B and C test vectors" {
  // Appendix B: AES-128 cipher example
  @test.assert_eq(
    encrypt_hex(
      "2b7e151628aed2a6abf7158809cf4f3c", "3243f6a8885a308d313198a2e0370734",
    ),
    "3925841d02dc09fbdc118597196a0b32",
  )
  // Appendix C.1: AES-128
  @test.assert_eq(
    encrypt_hex(
      "000102030405060708090a0b0c0d0e0f", "00112233445566778899aabbccddeeff",
    ),
    "69c4e0d86a7b0430d8cdb78070b4c55a",
  )
  // Appendix C.2: AES-192
  @test.assert_eq(
    encrypt_hex(
      "000102030405060708090a0b0c0d0e0f1011121314151617", "00112233445566778899aabbccddeeff",
    ),
    "dda97ca4864cdfe06eaf70a0ec0d7191",
  )
  // Appendix C.3: AES-256
  @test.assert_eq(
    encrypt_hex(
      "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "00112233445566778899aabbccddeeff",
    ),
    "8ea2b7ca516745bfeafc49904b496089",
  )
}

///|
test "all-zero and all-0xff vectors cross-checked with Go crypto/aes" {
  @test.assert_eq(
    encrypt_hex(
      "00000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "66e94bd4ef8a2c3b884cfa59ca342b2e",
  )
  @test.assert_eq(
    encrypt_hex(
      "000000000000000000000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "aae06992acbf52a3e8f4a96ec9300bd7",
  )
  @test.assert_eq(
    encrypt_hex(
      "0000000000000000000000000000000000000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "dc95c078a2408989ad48a21492842087",
  )
  @test.assert_eq(
    encrypt_hex(
      "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff", "ffffffffffffffffffffffffffffffff",
    ),
    "d5f93d6d3311cb309f23621b02fbd5e2",
  )
}

///|
test "1000-iteration Monte Carlo encrypt and decrypt cross-checked with Go" {
  @test.assert_eq(
    monte_carlo_1000(
      "2b7e151628aed2a6abf7158809cf4f3c", "3243f6a8885a308d313198a2e0370734",
    ),
    "fe95d1ba6ca569ae31737a6459c4c97c",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "000102030405060708090a0b0c0d0e0f", "00112233445566778899aabbccddeeff",
    ),
    "b7449c8da15defeb78dbc57ea81db8ee",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "000102030405060708090a0b0c0d0e0f1011121314151617", "00112233445566778899aabbccddeeff",
    ),
    "d9d92fb5411433bd28973fc2fc543556",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "00112233445566778899aabbccddeeff",
    ),
    "fbe6e70f40a246e81b19eee74949123c",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "00000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "adc883cf76c234032f31b33734aa4b51",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "000000000000000000000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "96bd35dd817a2d381a66d6f2c7bec1a9",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "0000000000000000000000000000000000000000000000000000000000000000", "00000000000000000000000000000000",
    ),
    "709a586288928e038d0fb13c13bceade",
  )
  @test.assert_eq(
    monte_carlo_1000(
      "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff", "ffffffffffffffffffffffffffffffff",
    ),
    "129032e7b0c835a75971e8c1e2025698",
  )
}

///|
test "invalid key sizes raise AesError" {
  let bad_sizes : ReadOnlyArray[Int32] = [0, 1, 15, 17, 23, 25, 31, 33, 64]
  for size in bad_sizes {
    let key = Bytes::make(size, b'\x00')
    let raised = try {
      ignore(@aes.Cipher(key~))
      false
    } catch {
      err => {
        @test.assert_eq(err.to_string(), "crypto/aes: invalid key size \{size}")
        true
      }
    }
    @test.assert_eq(raised, true)
  }
}

///|
test "non-zero view offsets for key and block preserve guard bytes" {
  // Unaligned key slice (start offset 3) inside a larger Bytes buffer.
  let padded_key = @hex.decode("deadbe2b7e151628aed2a6abf7158809cf4f3ccafe")
  let cipher = @aes.Cipher(key=padded_key[3:19])
  // Unaligned block slice (start offset 5) surrounded by 0xA5 guard bytes.
  let buf = FixedArray::make(27, b'\xA5')
  let pt = @hex.decode("3243f6a8885a308d313198a2e0370734")
  buf.blit_from_bytesview(5, pt)
  cipher.encrypt_block(buf.mut_view(start=5, end=21))
  for i in 0..<5 {
    @test.assert_eq(buf[i], b'\xA5')
  }
  for i in 21..<27 {
    @test.assert_eq(buf[i], b'\xA5')
  }
  @test.assert_eq(
    @hex.encode(Bytes::from_array(buf)[5:21]),
    "3925841d02dc09fbdc118597196a0b32",
  )
  cipher.decrypt_block(buf.mut_view(start=5, end=21))
  for i in 0..<5 {
    @test.assert_eq(buf[i], b'\xA5')
  }
  for i in 21..<27 {
    @test.assert_eq(buf[i], b'\xA5')
  }
  @test.assert_eq(
    @hex.encode(Bytes::from_array(buf)[5:21]),
    "3243f6a8885a308d313198a2e0370734",
  )
}

///|
test "Array[Byte] mut_view works at non-zero offset" {
  let key = @hex.decode("000102030405060708090a0b0c0d0e0f")
  let cipher = @aes.Cipher(key~)
  let arr : Array[Byte] = Array::make(20, b'\xEE')
  let pt = @hex.decode("00112233445566778899aabbccddeeff")
  for i in 0..<16 {
    arr[i + 2] = pt[i]
  }
  cipher.encrypt_block(arr.mut_view(start=2, end=18))
  @test.assert_eq(arr[0], b'\xEE')
  @test.assert_eq(arr[1], b'\xEE')
  @test.assert_eq(arr[18], b'\xEE')
  @test.assert_eq(arr[19], b'\xEE')
  let expected = @hex.decode("69c4e0d86a7b0430d8cdb78070b4c55a")
  for i in 0..<16 {
    @test.assert_eq(arr[i + 2], expected[i])
  }
  cipher.decrypt_block(arr.mut_view(start=2, end=18))
  for i in 0..<16 {
    @test.assert_eq(arr[i + 2], pt[i])
  }
}

///|
#panic
test "encrypt_block rejects short block" {
  let cipher = @aes.Cipher(key=Bytes::make(16, b'\x00'))
  let short = FixedArray::make(15, b'\x00')
  cipher.encrypt_block(short.mut_view())
}

///|
#panic
test "encrypt_block rejects oversized block" {
  let cipher = @aes.Cipher(key=Bytes::make(16, b'\x00'))
  let wide = FixedArray::make(17, b'\x00')
  cipher.encrypt_block(wide.mut_view())
}

///|
#panic
test "decrypt_block rejects short block" {
  let cipher = @aes.Cipher(key=Bytes::make(16, b'\x00'))
  let empty = FixedArray::make(0, b'\x00')
  cipher.decrypt_block(empty.mut_view())
}

///|
#panic
test "decrypt_block rejects oversized block" {
  let cipher = @aes.Cipher(key=Bytes::make(16, b'\x00'))
  let two_blocks = FixedArray::make(32, b'\x00')
  cipher.decrypt_block(two_blocks.mut_view())
}

///|
fn flip_bit(data : Bytes, byte_idx : Int32, mask : Byte) -> Bytes {
  let out = FixedArray::make(data.length(), b'\x00')
  out.blit_from_bytes(0, data, 0, data.length())
  out[byte_idx] = out[byte_idx] ^ mask
  Bytes::from_array(out)
}

///|
fn[T] expect_aes_error(f : () -> T raise @aes.AesError) -> String raise {
  let msg = try {
    let _ = f()
    None
  } catch {
    err => Some(err.to_string())
  }
  match msg {
    Some(s) => s
    None => fail("expected AesError")
  }
}

///|
test "NIST SP 800-38D AES-128-GCM official vectors" {
  // Test Case 1: empty plaintext, empty AAD
  let gcm1 = @aes.Gcm(key=@hex.decode("00000000000000000000000000000000"))
  let nonce1 = @hex.decode("000000000000000000000000")
  let ct1 = gcm1.seal(nonce=nonce1, b"")
  inspect(@hex.encode(ct1), content="58e2fccefa7e3061367f1d57a4e7455a")
  inspect(gcm1.open(nonce=nonce1, ct1), content="b\"\"")

  // Test Case 2: 16-byte zero plaintext, empty AAD
  let pt2 = @hex.decode("00000000000000000000000000000000")
  let ct2 = gcm1.seal(nonce=nonce1, pt2)
  inspect(
    @hex.encode(ct2),
    content="0388dace60b6a392f328c2b971b2fe78ab6e47d42cec13bdf53a67b21257bddf",
  )
  @test.assert_eq(gcm1.open(nonce=nonce1, ct2), pt2)

  // Test Case 3: 64-byte plaintext, empty AAD
  let gcm3 = @aes.Gcm(key=@hex.decode("feffe9928665731c6d6a8f9467308308"))
  let nonce3 = @hex.decode("cafebabefacedbaddecaf888")
  let pt3 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255",
  )
  let ct3 = gcm3.seal(nonce=nonce3, pt3)
  inspect(
    @hex.encode(ct3),
    content="42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091473f59854d5c2af327cd64a62cf35abd2ba6fab4",
  )
  @test.assert_eq(gcm3.open(nonce=nonce3, ct3), pt3)

  // Test Case 4: 60-byte plaintext, 20-byte AAD
  let pt4 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad4 = @hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2")
  let ct4 = gcm3.seal(nonce=nonce3, pt4, aad=aad4)
  inspect(
    @hex.encode(ct4),
    content="42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e0915bc94fbc3221a5db94fae95ae7121a47",
  )
  @test.assert_eq(gcm3.open(nonce=nonce3, ct4, aad=aad4), pt4)

  // GMAC: empty plaintext + non-empty AAD
  let gmac = gcm3.seal(nonce=nonce3, b"", aad=aad4)
  inspect(@hex.encode(gmac), content="346434fd51d5cd0c5887ec63e39b907a")
  inspect(gcm3.open(nonce=nonce3, gmac, aad=aad4), content="b\"\"")
}

///|
test "NIST SP 800-38D AES-192-GCM official vectors" {
  // Test Case 7: empty plaintext, empty AAD
  let gcm7 = @aes.Gcm(
    key=@hex.decode("000000000000000000000000000000000000000000000000"),
  )
  let nonce7 = @hex.decode("000000000000000000000000")
  let ct7 = gcm7.seal(nonce=nonce7, b"")
  inspect(@hex.encode(ct7), content="cd33b28ac773f74ba00ed1f312572435")
  inspect(gcm7.open(nonce=nonce7, ct7), content="b\"\"")

  // Test Case 8: 16-byte zero plaintext, empty AAD
  let pt8 = @hex.decode("00000000000000000000000000000000")
  let ct8 = gcm7.seal(nonce=nonce7, pt8)
  inspect(
    @hex.encode(ct8),
    content="98e7247c07f0fe411c267e4384b0f6002ff58d80033927ab8ef4d4587514f0fb",
  )
  @test.assert_eq(gcm7.open(nonce=nonce7, ct8), pt8)

  // Test Case 9: 64-byte plaintext, empty AAD
  let gcm9 = @aes.Gcm(
    key=@hex.decode("feffe9928665731c6d6a8f9467308308feffe9928665731c"),
  )
  let nonce9 = @hex.decode("cafebabefacedbaddecaf888")
  let pt9 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255",
  )
  let ct9 = gcm9.seal(nonce=nonce9, pt9)
  inspect(
    @hex.encode(ct9),
    content="3980ca0b3c00e841eb06fac4872a2757859e1ceaa6efd984628593b40ca1e19c7d773d00c144c525ac619d18c84a3f4718e2448b2fe324d9ccda2710acade2569924a7c8587336bfb118024db8674a14",
  )
  @test.assert_eq(gcm9.open(nonce=nonce9, ct9), pt9)

  // Test Case 10: 60-byte plaintext, 20-byte AAD
  let pt10 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad10 = @hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2")
  let ct10 = gcm9.seal(nonce=nonce9, pt10, aad=aad10)
  inspect(
    @hex.encode(ct10),
    content="3980ca0b3c00e841eb06fac4872a2757859e1ceaa6efd984628593b40ca1e19c7d773d00c144c525ac619d18c84a3f4718e2448b2fe324d9ccda27102519498e80f1478f37ba55bd6d27618c",
  )
  @test.assert_eq(gcm9.open(nonce=nonce9, ct10, aad=aad10), pt10)
}

///|
test "NIST SP 800-38D AES-256-GCM official vectors" {
  // Test Case 13: empty plaintext, empty AAD
  let gcm13 = @aes.Gcm(
    key=@hex.decode(
      "0000000000000000000000000000000000000000000000000000000000000000",
    ),
  )
  let nonce13 = @hex.decode("000000000000000000000000")
  let ct13 = gcm13.seal(nonce=nonce13, b"")
  inspect(@hex.encode(ct13), content="530f8afbc74536b9a963b4f1c4cb738b")
  inspect(gcm13.open(nonce=nonce13, ct13), content="b\"\"")

  // Test Case 14: 16-byte zero plaintext, empty AAD
  let pt14 = @hex.decode("00000000000000000000000000000000")
  let ct14 = gcm13.seal(nonce=nonce13, pt14)
  inspect(
    @hex.encode(ct14),
    content="cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919",
  )
  @test.assert_eq(gcm13.open(nonce=nonce13, ct14), pt14)

  // Test Case 15: 64-byte plaintext, empty AAD
  let gcm15 = @aes.Gcm(
    key=@hex.decode(
      "feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308",
    ),
  )
  let nonce15 = @hex.decode("cafebabefacedbaddecaf888")
  let pt15 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255",
  )
  let ct15 = gcm15.seal(nonce=nonce15, pt15)
  inspect(
    @hex.encode(ct15),
    content="522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015adb094dac5d93471bdec1a502270e3cc6c",
  )
  @test.assert_eq(gcm15.open(nonce=nonce15, ct15), pt15)

  // Test Case 16: 60-byte plaintext, 20-byte AAD
  let pt16 = @hex.decode(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad16 = @hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2")
  let ct16 = gcm15.seal(nonce=nonce15, pt16, aad=aad16)
  inspect(
    @hex.encode(ct16),
    content="522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f66276fc6ece0f4e1768cddf8853bb2d551b",
  )
  @test.assert_eq(gcm15.open(nonce=nonce15, ct16, aad=aad16), pt16)
}

///|
test "AES-128-GCM unaligned lengths and counter carry 0xff to 0x100 match Go 1.26.5" {
  let gcm = @aes.Gcm(key=@hex.decode("000102030405060708090a0b0c0d0e0f"))
  let nonce = @hex.decode("a0a1a2a3a4a5a6a7a8a9aaab")
  let aad = Bytes::makei(37, i => ((i * 3 + 7) & 0xFF).to_byte())
  let mk = fn(n : Int32) -> Bytes {
    Bytes::makei(n, i => ((i * 17 + 5) & 0xFF).to_byte())
  }
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(0), aad~)),
    content="3a134e023ce484c4cfd3d47b73ba9b29",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(1), aad~)),
    content="af2a5e3a6b07cad1c56b1718123e9fa1b6",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(15), aad~)),
    content="af901f8337d3587607e61ac097f0430bbbd9e233433ff785f61502943d512c",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(16), aad~)),
    content="af901f8337d3587607e61ac097f0436418c3ce979023979d7a939ee7725fb95f",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(17), aad~)),
    content="af901f8337d3587607e61ac097f0436446a138c9141e827722f744609eac72582d",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(31), aad~)),
    content="af901f8337d3587607e61ac097f0436446c81440da7d4623b8bece4ba37f8c4db14ab3da113d046450b505e229c9ec",
  )
  inspect(
    @hex.encode(gcm.seal(nonce~, mk(32), aad~)),
    content="af901f8337d3587607e61ac097f0436446c81440da7d4623b8bece4ba37f8cbcfa394e394e1ab8c0851179f0fba9d865",
  )
  let ct64 = gcm.seal(nonce~, mk(64), aad~)
  inspect(@hex.encode(ct64[0:16]), content="af901f8337d3587607e61ac097f04364")
  inspect(@hex.encode(ct64[64:80]), content="0b60c97839faf5e511938f8f65759705")
  @test.assert_eq(gcm.open(nonce~, ct64, aad~), mk(64))

  let ct1000 = gcm.seal(nonce~, mk(1000), aad~)
  inspect(@hex.encode(ct1000[0:16]), content="af901f8337d3587607e61ac097f04364")
  inspect(
    @hex.encode(ct1000[1000:1016]),
    content="c0ed5be56963ccddc3ee0419880a2224",
  )
  @test.assert_eq(gcm.open(nonce~, ct1000, aad~), mk(1000))

  // 4112 bytes = 257 blocks: ctr_word crosses 0xff -> 0x100
  let pt4112 = Bytes::makei(4112, i => ((i * 31 + 11) & 0xFF).to_byte())
  let ct4112 = gcm.seal(nonce~, pt4112, aad=b"cross-0xff-to-0x100")
  inspect(
    @hex.encode(ct4112[4048:4064]),
    content="cd5dfa3378d7fe3a07d5d0c26d5623e2",
  )
  inspect(
    @hex.encode(ct4112[4064:4080]),
    content="25878ad1631bef6bd8b75ef70be8a291",
  )
  inspect(
    @hex.encode(ct4112[4096:4112]),
    content="fa14b5cd7c9f3e982386813b7873ef8d",
  )
  inspect(
    @hex.encode(ct4112[4112:4128]),
    content="04ce2cadaa19cfcc86557589fecd9bee",
  )
  @test.assert_eq(gcm.open(nonce~, ct4112, aad=b"cross-0xff-to-0x100"), pt4112)
}

///|
test "GCM tampering detection, non-zero views, and error validation" {
  let gcm = @aes.Gcm(key=@hex.decode("feffe9928665731c6d6a8f9467308308"))
  let nonce = @hex.decode("cafebabefacedbaddecaf888")
  let pt = b"authenticated encryption protects integrity"
  let aad = b"header-metadata-v1"
  let ct = gcm.seal(nonce~, pt, aad~)

  for idx in [0, pt.length() / 2, pt.length() - 1] {
    let bad = flip_bit(ct, idx, b'\x01')
    let _ = expect_aes_error(() => gcm.open(nonce~, bad, aad~))
  }
  for idx in [pt.length(), ct.length() - 1] {
    let bad = flip_bit(ct, idx, b'\x80')
    let _ = expect_aes_error(() => gcm.open(nonce~, bad, aad~))
  }
  let _ = expect_aes_error(() => {
    gcm.open(nonce~, ct, aad=flip_bit(aad, 3, b'\x04'))
  })
  let _ = expect_aes_error(() => gcm.open(nonce~, ct))
  let _ = expect_aes_error(() => {
    gcm.open(nonce=flip_bit(nonce, 11, b'\x01'), ct, aad~)
  })

  // Non-zero BytesView offsets for key, nonce, plaintext, AAD, and ciphertext
  let key_buf = @hex.decode("aabbccfeffe9928665731c6d6a8f9467308308dd")
  let gcm_sliced_key = @aes.Gcm(key=key_buf[3:19])
  let nonce_buf = @hex.decode("deadbeefcafebabefacedbaddecaf88899")
  let pt_buf = @hex.decode("112233") +
    b"hello non-zero slice view offsets in GCM!" +
    @hex.decode("4455")
  let aad_buf = @hex.decode("aa") +
    b"associated-data-slice" +
    @hex.decode("bbcc")
  let pt_owned = pt_buf[3:pt_buf.length() - 2].to_owned()
  let aad_owned = aad_buf[1:aad_buf.length() - 2].to_owned()
  let ct_expected = gcm.seal(nonce~, pt_owned, aad=aad_owned)
  let ct_slice = gcm_sliced_key.seal(
    nonce=nonce_buf[4:16],
    pt_buf[3:pt_buf.length() - 2],
    aad=aad_buf[1:aad_buf.length() - 2],
  )
  @test.assert_eq(ct_slice, ct_expected)
  let wrapped_ct = @hex.decode("0102030405") + ct_slice + @hex.decode("0607")
  @test.assert_eq(
    gcm_sliced_key.open(
      nonce=nonce_buf[4:16],
      wrapped_ct[5:wrapped_ct.length() - 2],
      aad=aad_buf[1:aad_buf.length() - 2],
    ),
    pt_owned,
  )
  // Tag-only (empty plaintext) non-zero BytesView open
  let empty_ct = gcm.seal(nonce~, b"", aad=aad_owned)
  let wrapped_empty = @hex.decode("aa") + empty_ct + @hex.decode("bb")
  @test.assert_eq(
    gcm.open(
      nonce=nonce_buf[4:16],
      wrapped_empty[1:17],
      aad=aad_buf[1:aad_buf.length() - 2],
    ),
    b"",
  )

  // Invalid key sizes, nonce lengths, truncated ciphertext, and exact error messages
  for bad_key_len in [0, 1, 15, 17, 23, 25, 31, 33] {
    @test.assert_eq(
      expect_aes_error(() => @aes.Gcm(key=Bytes::make(bad_key_len, b'\x00'))),
      "crypto/aes: invalid key size \{bad_key_len}",
    )
  }
  for bad_len in [0, 11, 13, 16] {
    let bad_nonce = Bytes::make(bad_len, b'\x00')
    @test.assert_eq(
      expect_aes_error(() => gcm.seal(nonce=bad_nonce, b"hi")),
      "crypto/aes: GCM requires a 12-byte nonce",
    )
    @test.assert_eq(
      expect_aes_error(() => gcm.open(nonce=bad_nonce, Bytes::make(16, b'\x00'))),
      "crypto/aes: GCM requires a 12-byte nonce",
    )
  }
  let zero_nonce = Bytes::make(12, b'\x00')
  for bad_ct_len in [0, 1, 15] {
    @test.assert_eq(
      expect_aes_error(() => {
        gcm.open(nonce=zero_nonce, Bytes::make(bad_ct_len, b'\x00'))
      }),
      "crypto/aes: ciphertext too short",
    )
  }
  let err_str = expect_aes_error(() => {
    gcm.open(nonce=zero_nonce, Bytes::make(16, b'\x00'))
  })
  inspect(err_str, content="crypto/aes: message authentication failed")
}

///|
test "NIST SP 800-38A AES-128/192/256-CTR official vectors, streaming, and wraparound" {
  let iv = @hex.decode("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
  let pt = @hex.decode(
    "6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710",
  )

  // F.5.1 AES-128-CTR
  let key128 = @hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
  let buf128 = pt.to_fixedarray()
  @aes.Ctr(key=key128, iv~).xor_key_stream(buf128.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(buf128)),
    content="874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee",
  )
  @aes.Ctr(key=key128, iv~).xor_key_stream(buf128.mut_view())
  @test.assert_eq(Bytes::from_array(buf128), pt)

  // F.5.3 AES-192-CTR
  let key192 = @hex.decode("8e73b0f7da0e6452c810f32b809079e562f8ead2522c6b7b")
  let buf192 = pt.to_fixedarray()
  @aes.Ctr(key=key192, iv~).xor_key_stream(buf192.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(buf192)),
    content="1abc932417521ca24f2b0459fe7e6e0b090339ec0aa6faefd5ccc2c6f4ce8e941e36b26bd1ebc670d1bd1d665620abf74f78a7f6d29809585a97daec58c6b050",
  )

  // F.5.5 AES-256-CTR
  let key256 = @hex.decode(
    "603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4",
  )
  let buf256 = pt.to_fixedarray()
  @aes.Ctr(key=key256, iv~).xor_key_stream(buf256.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(buf256)),
    content="601ec313775789a5b7a7f504bbf3d228f443e3ca4d62b59aca84e990cacaf5c52b0930daa23de94ce87017ba2d84988ddfc9c58db67aada613c2dd08457941a6",
  )

  // Streaming across uneven chunks with non-zero key/IV views and Array[Byte]::mut_view
  let key_pad = @hex.decode("aa") + key128 + @hex.decode("bb")
  let iv_pad = @hex.decode("ccdd") + iv + @hex.decode("ee")
  let arr : Array[Byte] = Array::make(pt.length() + 10, b'\xEE')
  for i in 0..<pt.length() {
    arr[5 + i] = pt[i]
  }
  let ctr = @aes.Ctr(key=key_pad[1:17], iv=iv_pad[2:18])
  let chunks : ReadOnlyArray[Int32] = [0, 1, 2, 15, 16, 17, 13]
  let mut pos = 5
  for sz in chunks {
    ctr.xor_key_stream(arr.mut_view(start=pos, end=pos + sz))
    pos += sz
  }
  for i = 0; i < 5; i = i + 1 {
    @test.assert_eq(arr[i], b'\xEE')
    @test.assert_eq(arr[5 + pt.length() + i], b'\xEE')
  }
  inspect(
    @hex.encode(Bytes::makei(pt.length(), i => arr[5 + i])),
    content="874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee",
  )

  // Full 128-bit counter wraparound matches Go 1.26.5
  let max_iv = @hex.decode("ffffffffffffffffffffffffffffffff")
  let wrap_buf = FixedArray::makei(48, i => i.to_byte())
  @aes.Ctr(key=key128, iv=max_iv).xor_key_stream(wrap_buf.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(wrap_buf)),
    content="8af3840246f280f3013976113373a4a36de6791f0ead8fa4265bea5ca5064a7077335f631094989886dd4c92eb5f41e9",
  )

  // Error validation: bad key sizes and bad IV lengths
  for bad_key_len in [0, 15, 17, 33] {
    @test.assert_eq(
      expect_aes_error(() => {
        @aes.Ctr(key=Bytes::make(bad_key_len, b'\x00'), iv~)
      }),
      "crypto/aes: invalid key size \{bad_key_len}",
    )
  }
  for bad_iv_len in [0, 12, 15, 17] {
    @test.assert_eq(
      expect_aes_error(() => {
        @aes.Ctr(key=key128, iv=Bytes::make(bad_iv_len, b'\x00'))
      }),
      "crypto/aes: CTR requires a 16-byte IV",
    )
  }
}
