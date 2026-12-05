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
/// Minimal textbook AES-128 / AES-256 forward block cipher for blackbox testing
/// against NIST SP 800-38D (GCM) and SP 800-38A (CTR) vectors.
priv struct TestAes {
  nr : Int32
  rk : FixedArray[UInt32]
}

///|
let aes_sbox : ReadOnlyArray[Byte] = [
  0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7,
  0xab, 0x76, 0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf,
  0x9c, 0xa4, 0x72, 0xc0, 0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5,
  0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15, 0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a,
  0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75, 0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e,
  0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84, 0x53, 0xd1, 0x00, 0xed,
  0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf, 0xd0, 0xef,
  0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
  0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff,
  0xf3, 0xd2, 0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d,
  0x64, 0x5d, 0x19, 0x73, 0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee,
  0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb, 0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c,
  0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79, 0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5,
  0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08, 0xba, 0x78, 0x25, 0x2e,
  0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a, 0x70, 0x3e,
  0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
  0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55,
  0x28, 0xdf, 0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f,
  0xb0, 0x54, 0xbb, 0x16,
]

///|
let aes_rcon : ReadOnlyArray[UInt32] = [
  0x01000000U, 0x02000000U, 0x04000000U, 0x08000000U, 0x10000000U, 0x20000000U, 0x40000000U,
  0x80000000U, 0x1b000000U, 0x36000000U,
]

///|
fn aes_sub_word(w : UInt32) -> UInt32 {
  (aes_sbox[((w >> 24) & 0xFFU).reinterpret_as_int()].to_uint() << 24) |
  (aes_sbox[((w >> 16) & 0xFFU).reinterpret_as_int()].to_uint() << 16) |
  (aes_sbox[((w >> 8) & 0xFFU).reinterpret_as_int()].to_uint() << 8) |
  aes_sbox[(w & 0xFFU).reinterpret_as_int()].to_uint()
}

///|
fn aes_rot_word(w : UInt32) -> UInt32 {
  (w << 8) | (w >> 24)
}

///|
fn aes_xtime(a : Byte) -> Byte {
  let x = a.to_int()
  let shifted = (x << 1) & 0xFF
  if (x & 0x80) != 0 {
    (shifted ^ 0x1b).to_byte()
  } else {
    shifted.to_byte()
  }
}

///|
fn TestAes::new(key : Bytes) -> TestAes {
  let nk = key.length() / 4
  let nr = nk + 6
  let words = 4 * (nr + 1)
  let rk = FixedArray::make(words, 0U)
  for i = 0; i < nk; i = i + 1 {
    let off = i * 4
    rk[i] = (key[off].to_uint() << 24) |
      (key[off + 1].to_uint() << 16) |
      (key[off + 2].to_uint() << 8) |
      key[off + 3].to_uint()
  }
  for i = nk; i < words; i = i + 1 {
    let mut temp = rk[i - 1]
    if i % nk == 0 {
      temp = aes_sub_word(aes_rot_word(temp)) ^ aes_rcon[i / nk - 1]
    } else if nk > 6 && i % nk == 4 {
      temp = aes_sub_word(temp)
    }
    rk[i] = rk[i - nk] ^ temp
  }
  { nr, rk, }
}

///|
fn aes_add_round_key(
  s : FixedArray[Byte],
  rk : FixedArray[UInt32],
  round : Int32,
) -> Unit {
  let base = round * 4
  for c = 0; c < 4; c = c + 1 {
    let w = rk[base + c]
    let off = c * 4
    s[off] = s[off] ^ (w >> 24).to_byte()
    s[off + 1] = s[off + 1] ^ (w >> 16).to_byte()
    s[off + 2] = s[off + 2] ^ (w >> 8).to_byte()
    s[off + 3] = s[off + 3] ^ w.to_byte()
  }
}

///|
impl @cipher.Block for TestAes with fn block_size(_self) {
  16
}

///|
impl @cipher.Block for TestAes with fn encrypt_block(self, block) {
  let s = FixedArray::make(16, b'\x00')
  for i = 0; i < 16; i = i + 1 {
    s[i] = block[i]
  }
  aes_add_round_key(s, self.rk, 0)
  for round = 1; round <= self.nr; round = round + 1 {
    // SubBytes
    for i = 0; i < 16; i = i + 1 {
      s[i] = aes_sbox[s[i].to_int()]
    }
    // ShiftRows (column-major layout)
    let t1 = s[1]
    s[1] = s[5]
    s[5] = s[9]
    s[9] = s[13]
    s[13] = t1
    let t2 = s[2]
    let t6 = s[6]
    s[2] = s[10]
    s[6] = s[14]
    s[10] = t2
    s[14] = t6
    let t15 = s[15]
    s[15] = s[11]
    s[11] = s[7]
    s[7] = s[3]
    s[3] = t15
    // MixColumns (all rounds except final)
    if round < self.nr {
      for c = 0; c < 4; c = c + 1 {
        let off = c * 4
        let a0 = s[off]
        let a1 = s[off + 1]
        let a2 = s[off + 2]
        let a3 = s[off + 3]
        let t = a0 ^ a1 ^ a2 ^ a3
        s[off] = a0 ^ t ^ aes_xtime(a0 ^ a1)
        s[off + 1] = a1 ^ t ^ aes_xtime(a1 ^ a2)
        s[off + 2] = a2 ^ t ^ aes_xtime(a2 ^ a3)
        s[off + 3] = a3 ^ t ^ aes_xtime(a3 ^ a0)
      }
    }
    aes_add_round_key(s, self.rk, round)
  }
  for i = 0; i < 16; i = i + 1 {
    block[i] = s[i]
  }
}

///|
priv struct DummyBlock {
  size : Int32
}

///|
impl @cipher.Block for DummyBlock with fn block_size(self) {
  self.size
}

///|
impl @cipher.Block for DummyBlock with fn encrypt_block(self, block) {
  for i = 0; i < self.size; i = i + 1 {
    block[i] = block[i] ^ (0xA5 ^ i).to_byte()
  }
}

///|
fn from_hex(s : String) -> Bytes raise {
  @hex.decode(s)
}

///|
fn flip_bit(data : Bytes, byte_idx : Int32, mask : Byte) -> Bytes {
  let out = FixedArray::make(data.length(), b'\x00')
  out.blit_from_bytes(0, data, 0, data.length())
  out[byte_idx] = out[byte_idx] ^ mask
  out.unsafe_reinterpret_as_bytes()
}

///|
fn[T] expect_cipher_error(
  f : () -> T raise @cipher.CipherError,
) -> String raise {
  let msg = try {
    let _ = f()
    None
  } catch {
    err => Some(err.to_string())
  }
  match msg {
    Some(s) => s
    None => fail("expected CipherError")
  }
}

///|
test "NIST SP 800-38D AES-128-GCM official vectors" {
  // Test Case 1: empty plaintext, empty AAD
  let gcm1 = @cipher.Gcm(
    TestAes::new(from_hex("00000000000000000000000000000000")),
  )
  let nonce1 = from_hex("000000000000000000000000")
  let ct1 = gcm1.seal(nonce=nonce1, b"")
  inspect(@hex.encode(ct1), content="58e2fccefa7e3061367f1d57a4e7455a")
  inspect(gcm1.open(nonce=nonce1, ct1), content="b\"\"")

  // Test Case 2: 16-byte zero plaintext, empty AAD
  let pt2 = from_hex("00000000000000000000000000000000")
  let ct2 = gcm1.seal(nonce=nonce1, pt2)
  inspect(
    @hex.encode(ct2),
    content="0388dace60b6a392f328c2b971b2fe78ab6e47d42cec13bdf53a67b21257bddf",
  )
  @test.assert_eq(gcm1.open(nonce=nonce1, ct2), pt2)

  // Test Case 3: 64-byte plaintext, empty AAD
  let gcm3 = @cipher.Gcm(
    TestAes::new(from_hex("feffe9928665731c6d6a8f9467308308")),
  )
  let nonce3 = from_hex("cafebabefacedbaddecaf888")
  let pt3 = from_hex(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255",
  )
  let ct3 = gcm3.seal(nonce=nonce3, pt3)
  inspect(
    @hex.encode(ct3),
    content="42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091473f59854d5c2af327cd64a62cf35abd2ba6fab4",
  )
  @test.assert_eq(gcm3.open(nonce=nonce3, ct3), pt3)

  // Test Case 4: 60-byte plaintext, 20-byte AAD
  let pt4 = from_hex(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad4 = from_hex("feedfacedeadbeeffeedfacedeadbeefabaddad2")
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
test "NIST SP 800-38D AES-256-GCM official vectors" {
  // Test Case 13: empty plaintext, empty AAD
  let gcm13 = @cipher.Gcm(
    TestAes::new(
      from_hex(
        "0000000000000000000000000000000000000000000000000000000000000000",
      ),
    ),
  )
  let nonce13 = from_hex("000000000000000000000000")
  let ct13 = gcm13.seal(nonce=nonce13, b"")
  inspect(@hex.encode(ct13), content="530f8afbc74536b9a963b4f1c4cb738b")
  inspect(gcm13.open(nonce=nonce13, ct13), content="b\"\"")

  // Test Case 14: 16-byte zero plaintext, empty AAD
  let pt14 = from_hex("00000000000000000000000000000000")
  let ct14 = gcm13.seal(nonce=nonce13, pt14)
  inspect(
    @hex.encode(ct14),
    content="cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919",
  )
  @test.assert_eq(gcm13.open(nonce=nonce13, ct14), pt14)

  // Test Case 15: 64-byte plaintext, empty AAD
  let gcm15 = @cipher.Gcm(
    TestAes::new(
      from_hex(
        "feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308",
      ),
    ),
  )
  let nonce15 = from_hex("cafebabefacedbaddecaf888")
  let pt15 = from_hex(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255",
  )
  let ct15 = gcm15.seal(nonce=nonce15, pt15)
  inspect(
    @hex.encode(ct15),
    content="522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015adb094dac5d93471bdec1a502270e3cc6c",
  )
  @test.assert_eq(gcm15.open(nonce=nonce15, ct15), pt15)

  // Test Case 16: 60-byte plaintext, 20-byte AAD
  let pt16 = from_hex(
    "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39",
  )
  let aad16 = from_hex("feedfacedeadbeeffeedfacedeadbeefabaddad2")
  let ct16 = gcm15.seal(nonce=nonce15, pt16, aad=aad16)
  inspect(
    @hex.encode(ct16),
    content="522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f66276fc6ece0f4e1768cddf8853bb2d551b",
  )
  @test.assert_eq(gcm15.open(nonce=nonce15, ct16, aad=aad16), pt16)
}

///|
test "AES-128-GCM unaligned lengths match Go 1.26.5" {
  let gcm = @cipher.Gcm(
    TestAes::new(from_hex("000102030405060708090a0b0c0d0e0f")),
  )
  let nonce = from_hex("a0a1a2a3a4a5a6a7a8a9aaab")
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
}

///|
test "GCM tampering detection" {
  let gcm = @cipher.Gcm(
    TestAes::new(from_hex("feffe9928665731c6d6a8f9467308308")),
  )
  let nonce = from_hex("cafebabefacedbaddecaf888")
  let pt = b"authenticated encryption protects integrity"
  let aad = b"header-metadata-v1"
  let ct = gcm.seal(nonce~, pt, aad~)

  // Flip bit in first, middle, and last ciphertext bytes
  for idx in [0, pt.length() / 2, pt.length() - 1] {
    let bad = flip_bit(ct, idx, b'\x01')
    let _ = expect_cipher_error(() => gcm.open(nonce~, bad, aad~))
  }

  // Flip bit in first and last tag bytes
  for idx in [pt.length(), ct.length() - 1] {
    let bad = flip_bit(ct, idx, b'\x80')
    let _ = expect_cipher_error(() => gcm.open(nonce~, bad, aad~))
  }

  // Flip bit in AAD
  let bad_aad = flip_bit(aad, 3, b'\x04')
  let _ = expect_cipher_error(() => gcm.open(nonce~, ct, aad=bad_aad))

  // Missing AAD when sealed with AAD
  let _ = expect_cipher_error(() => gcm.open(nonce~, ct))

  // Flip bit in nonce
  let bad_nonce = flip_bit(nonce, 11, b'\x01')
  let _ = expect_cipher_error(() => gcm.open(nonce=bad_nonce, ct, aad~))
}

///|
test "GCM non-zero BytesView offsets" {
  let gcm = @cipher.Gcm(
    TestAes::new(from_hex("feffe9928665731c6d6a8f9467308308")),
  )
  let nonce_buf = from_hex("deadbeefcafebabefacedbaddecaf88899")
  let pt_buf = from_hex("112233") +
    b"hello non-zero slice view offsets in GCM!" +
    from_hex("4455")
  let aad_buf = from_hex("aa") + b"associated-data-slice" + from_hex("bbcc")

  let nonce = nonce_buf[4:16]
  let pt = pt_buf[3:pt_buf.length() - 2]
  let aad = aad_buf[1:aad_buf.length() - 2]

  let ciphertext = gcm.seal(nonce~, pt, aad~)
  let wrapped_ct = from_hex("0102030405") + ciphertext + from_hex("0607")
  let opened = gcm.open(nonce~, wrapped_ct[5:wrapped_ct.length() - 2], aad~)
  @test.assert_eq(opened, pt.to_owned())
}

///|
test "GCM error validation and CipherError formatting" {
  // Invalid block sizes
  for bad_size in [-1, 0, 8, 32] {
    let msg = expect_cipher_error(() => {
      @cipher.Gcm(DummyBlock::{ size: bad_size, })
    })
    @test.assert_eq(msg, "crypto/cipher: GCM requires a 128-bit block cipher")
  }

  let gcm = @cipher.Gcm(
    TestAes::new(from_hex("00000000000000000000000000000000")),
  )
  // Invalid nonce lengths
  for bad_len in [0, 11, 13, 16] {
    let bad_nonce = Bytes::make(bad_len, b'\x00')
    let _ = expect_cipher_error(() => gcm.seal(nonce=bad_nonce, b"hi"))
    let _ = expect_cipher_error(() => {
      gcm.open(nonce=bad_nonce, Bytes::make(16, b'\x00'))
    })
  }

  // Truncated ciphertext
  let nonce = Bytes::make(12, b'\x00')
  for bad_ct_len in [0, 1, 15] {
    let _ = expect_cipher_error(() => {
      gcm.open(nonce~, Bytes::make(bad_ct_len, b'\x00'))
    })
  }

  // Verify Show / to_string output
  let err_str = expect_cipher_error(() => {
    gcm.open(nonce~, Bytes::make(16, b'\x00'))
  })
  inspect(err_str, content="crypto/cipher: message authentication failed")
}

///|
test "NIST SP 800-38A AES-128-CTR and AES-256-CTR official vectors" {
  let iv = from_hex("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
  let pt = from_hex(
    "6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710",
  )

  // F.5.1 AES-128-CTR
  let aes128 = TestAes::new(from_hex("2b7e151628aed2a6abf7158809cf4f3c"))
  let buf128 = pt.to_fixedarray()
  let ctr128 = @cipher.Ctr(aes128, iv~)
  ctr128.xor_key_stream(buf128.mut_view())
  inspect(
    @hex.encode(buf128.unsafe_reinterpret_as_bytes()),
    content="874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee",
  )

  // Decrypting with a fresh Ctr recovers plaintext
  let dec128 = @cipher.Ctr(aes128, iv~)
  dec128.xor_key_stream(buf128.mut_view())
  @test.assert_eq(buf128.unsafe_reinterpret_as_bytes(), pt)

  // F.5.5 AES-256-CTR
  let aes256 = TestAes::new(
    from_hex("603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4"),
  )
  let buf256 = pt.to_fixedarray()
  let ctr256 = @cipher.Ctr(aes256, iv~)
  ctr256.xor_key_stream(buf256.mut_view())
  inspect(
    @hex.encode(buf256.unsafe_reinterpret_as_bytes()),
    content="601ec313775789a5b7a7f504bbf3d228f443e3ca4d62b59aca84e990cacaf5c52b0930daa23de94ce87017ba2d84988ddfc9c58db67aada613c2dd08457941a6",
  )
}

///|
test "CTR streaming chunk boundaries and non-zero MutArrayView offsets" {
  let aes128 = TestAes::new(from_hex("2b7e151628aed2a6abf7158809cf4f3c"))
  let iv = from_hex("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
  let pt = from_hex(
    "6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710",
  )

  // Place plaintext inside a larger buffer with sentinel padding
  let padded = FixedArray::make(pt.length() + 10, b'\xEE')
  padded.blit_from_bytes(5, pt, 0, pt.length())

  // Stream in uneven chunks: 0, 1, 2, 15, 16, 17, 13 (sum = 64)
  let ctr = @cipher.Ctr(aes128, iv~)
  let chunks : ReadOnlyArray[Int32] = [0, 1, 2, 15, 16, 17, 13]
  let mut pos = 5
  for sz in chunks {
    ctr.xor_key_stream(padded.mut_view(start=pos, end=pos + sz))
    pos += sz
  }

  // Sentinels untouched
  for i = 0; i < 5; i = i + 1 {
    @test.assert_eq(padded[i], b'\xEE')
    @test.assert_eq(padded[5 + pt.length() + i], b'\xEE')
  }

  let out = Bytes::makei(pt.length(), i => padded[5 + i])
  inspect(
    @hex.encode(out),
    content="874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee",
  )
}

///|
test "CTR full 128-bit counter wraparound matches Go 1.26.5" {
  let aes128 = TestAes::new(from_hex("2b7e151628aed2a6abf7158809cf4f3c"))
  let iv = from_hex("ffffffffffffffffffffffffffffffff")
  let buf = FixedArray::makei(48, i => i.to_byte())
  let ctr = @cipher.Ctr(aes128, iv~)
  ctr.xor_key_stream(buf.mut_view())
  inspect(
    @hex.encode(buf.unsafe_reinterpret_as_bytes()),
    content="8af3840246f280f3013976113373a4a36de6791f0ead8fa4265bea5ca5064a7077335f631094989886dd4c92eb5f41e9",
  )
}

///|
test "CTR non-16-byte block size and error validation" {
  // 8-byte block cipher works in CTR mode
  let blk8 = DummyBlock::{ size: 8, }
  let iv8 = from_hex("01020304050607ff")
  let msg = b"19-byte CTR message"
  let buf = msg.to_fixedarray()
  let enc = @cipher.Ctr(blk8, iv=iv8)
  enc.xor_key_stream(buf.mut_view())
  // Encrypting twice with same key/iv restores original message
  let dec = @cipher.Ctr(blk8, iv=iv8)
  dec.xor_key_stream(buf.mut_view(start=0, end=7))
  dec.xor_key_stream(buf.mut_view(start=7, end=buf.length()))
  @test.assert_eq(buf.unsafe_reinterpret_as_bytes(), msg)

  // Invalid block size <= 0
  let _ = expect_cipher_error(() => {
    @cipher.Ctr(DummyBlock::{ size: 0, }, iv=b"")
  })
  let _ = expect_cipher_error(() => {
    @cipher.Ctr(DummyBlock::{ size: -4, }, iv=b"")
  })

  // Mismatched IV length
  let short_iv = from_hex("01020304050607")
  let long_iv = from_hex("010203040506070809")
  let _ = expect_cipher_error(() => @cipher.Ctr(blk8, iv=short_iv))
  let _ = expect_cipher_error(() => @cipher.Ctr(blk8, iv=long_iv))
}

///|
priv struct CountingBlock {
  inner : TestAes
  mut calls : Int32
}

///|
impl @cipher.Block for CountingBlock with fn block_size(self) {
  @cipher.Block::block_size(self.inner)
}

///|
impl @cipher.Block for CountingBlock with fn encrypt_block(self, block) {
  self.calls += 1
  @cipher.Block::encrypt_block(self.inner, block)
}

///|
test "GCM counter byte carry 0xff to 0x100 matches Go 1.26.5" {
  let gcm = @cipher.Gcm(
    TestAes::new(from_hex("000102030405060708090a0b0c0d0e0f")),
  )
  let nonce = from_hex("a0a1a2a3a4a5a6a7a8a9aaab")
  let aad = b"cross-0xff-to-0x100"
  // 4112 bytes = 257 blocks: ctr_word runs 0x00000002 .. 0x00000102
  let pt = Bytes::makei(4112, i => ((i * 31 + 11) & 0xFF).to_byte())
  let ct = gcm.seal(nonce~, pt, aad~)
  inspect(
    @hex.encode(ct[4048:4064]),
    content="cd5dfa3378d7fe3a07d5d0c26d5623e2",
  )
  inspect(
    @hex.encode(ct[4064:4080]),
    content="25878ad1631bef6bd8b75ef70be8a291",
  )
  inspect(
    @hex.encode(ct[4096:4112]),
    content="fa14b5cd7c9f3e982386813b7873ef8d",
  )
  inspect(
    @hex.encode(ct[4112:4128]),
    content="04ce2cadaa19cfcc86557589fecd9bee",
  )
  @test.assert_eq(gcm.open(nonce~, ct, aad~), pt)
}

///|
test "GCM rejected tag never invokes payload GCTR" {
  let counter = CountingBlock::{
    inner: TestAes::new(from_hex("feffe9928665731c6d6a8f9467308308")),
    calls: 0,
  }
  let gcm = @cipher.Gcm(counter)
  // Gcm::Gcm invokes encrypt_block once to derive H = E_K(0^128)
  inspect(counter.calls, content="1")

  let nonce = from_hex("cafebabefacedbaddecaf888")
  let pt = Bytes::make(64, b'\x42')
  let ct = gcm.seal(nonce~, pt, aad=b"meta")
  // seal invokes encrypt_block once for J0 + 4 times for 64-byte payload = 5
  inspect(counter.calls, content="6")

  let bad = flip_bit(ct, ct.length() - 1, b'\x01')
  counter.calls = 0
  let _ = expect_cipher_error(() => gcm.open(nonce~, bad, aad=b"meta"))
  // open with bad tag invokes encrypt_block ONLY once for J0 (0 payload blocks)
  inspect(counter.calls, content="1")

  // Valid open invokes encrypt_block once for J0 + 4 times for payload = 5
  counter.calls = 0
  @test.assert_eq(gcm.open(nonce~, ct, aad=b"meta"), pt)
  inspect(counter.calls, content="5")
}
