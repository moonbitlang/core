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
  let cipher = @aes.Cipher(key)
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
  let cipher = @aes.Cipher(key)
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
test "invalid key sizes raise KeySizeError" {
  let bad_sizes : ReadOnlyArray[Int32] = [0, 1, 15, 17, 23, 25, 31, 33, 64]
  for size in bad_sizes {
    let key = Bytes::make(size, b'\x00')
    let raised = try {
      ignore(@aes.Cipher(key))
      false
    } catch {
      KeySizeError(n) as err => {
        @test.assert_eq(n, size)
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
  let cipher = @aes.Cipher(padded_key[3:19])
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
  let cipher = @aes.Cipher(key)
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
test "panic encrypt_block rejects short block" {
  let cipher = @aes.Cipher(Bytes::make(16, b'\x00'))
  let short = FixedArray::make(15, b'\x00')
  cipher.encrypt_block(short.mut_view())
}

///|
test "panic encrypt_block rejects oversized block" {
  let cipher = @aes.Cipher(Bytes::make(16, b'\x00'))
  let wide = FixedArray::make(17, b'\x00')
  cipher.encrypt_block(wide.mut_view())
}

///|
test "panic decrypt_block rejects short block" {
  let cipher = @aes.Cipher(Bytes::make(16, b'\x00'))
  let empty = FixedArray::make(0, b'\x00')
  cipher.decrypt_block(empty.mut_view())
}

///|
test "panic decrypt_block rejects oversized block" {
  let cipher = @aes.Cipher(Bytes::make(16, b'\x00'))
  let two_blocks = FixedArray::make(32, b'\x00')
  cipher.decrypt_block(two_blocks.mut_view())
}
