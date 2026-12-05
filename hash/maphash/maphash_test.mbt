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
test "unseeded hashes choose distinct seeds" {
  let seen : Map[UInt64, Unit] = Map([])
  for _ in 0..<1000 {
    let h = @maphash.Hash()
    seen[h.finish()] = ()
  }
  assert_true(seen.length() >= 900)
}

///|
test "seeded hashes are deterministic" {
  let s = @maphash.Seed()
  let seen : Map[UInt64, Unit] = Map([])
  for _ in 0..<1000 {
    let h = @maphash.Hash(seed=s)
    seen[h.finish()] = ()
  }
  @test.assert_eq(seen.length(), 1)
  let s2 = @maphash.Seed()
  assert_true(s == s)
  assert_true(s != s2)
}

///|
test "hash grouping invariance across update, update_byte, and update_string" {
  let sb = StringBuilder()
  for _ in 0..<100 {
    sb.write_string("foo")
  }
  let s = sb.to_string()
  let b = @utf8.encode(s)

  let seed = @maphash.Seed()
  let h0 = @maphash.Hash(seed~)
  let h1 = @maphash.Hash(seed~)
  let h2 = @maphash.Hash(seed~)
  let h3 = @maphash.Hash(seed~)
  let h4 = @maphash.Hash(seed~)
  let h5 = @maphash.Hash(seed~)

  h0.update(b)
  h1.update_string(s)
  for i in 0..<b.length() {
    let x = b[i]
    h2.update_byte(x)
    h3.update(b[i:i + 1])
    if i == 0 {
      h4.update_byte(x)
    } else {
      h4.update(b[i:i + 1])
    }
    h5.update_string(s[i:i + 1])
  }

  let expected = h0.finish()
  @test.assert_eq(h1.finish(), expected)
  @test.assert_eq(h2.finish(), expected)
  @test.assert_eq(h3.finish(), expected)
  @test.assert_eq(h4.finish(), expected)
  @test.assert_eq(h5.finish(), expected)
  @test.assert_eq(@maphash.bytes(seed, b), expected)
  @test.assert_eq(@maphash.string(seed, s), expected)
}

///|
test "unicode strings match UTF-8 bytes across block boundaries" {
  let seed = @maphash.Seed()
  let samples = [
    "", "a", "foo", "café", "你好世界", "🚀🎉𐐷", "mix-ASCII-é-中文-🚀-end",
  ]
  for s in samples {
    let encoded = @utf8.encode(s)
    let expected = @maphash.bytes(seed, encoded)
    @test.assert_eq(@maphash.string(seed, s), expected)
    let h = @maphash.Hash(seed~)
    h.update_string(s)
    @test.assert_eq(h.finish(), expected)
  }

  // Long multi-block Unicode string crossing 128-byte boundaries mid-character.
  let sb = StringBuilder()
  for i in 0..<40 {
    sb.write_string("aé中🚀")
    if i % 3 == 0 {
      sb.write_string("!")
    }
  }
  let long_str = sb.to_string()
  let long_utf8 = @utf8.encode(long_str)
  let expected = @maphash.bytes(seed, long_utf8)
  @test.assert_eq(@maphash.string(seed, long_str), expected)

  // Split at different prefixes so multibyte sequences cross BLOCK_SIZE at every phase.
  for prefix in ["", "x", "xy", "xyz"] {
    let combined = prefix + long_str
    let combined_utf8 = @utf8.encode(combined)
    let exp = @maphash.bytes(seed, combined_utf8)
    @test.assert_eq(@maphash.string(seed, combined), exp)
    let h = @maphash.Hash(seed~)
    h.update_string(prefix)
    h.update_string(long_str)
    @test.assert_eq(h.finish(), exp)
  }
}

///|
test "unpaired surrogates and split surrogate pairs match documented UTF-8/WTF-8 bytes" {
  let seed = @maphash.Seed()
  // Whole surrogate pair "🚀" (U+1F680) encodes as 4-byte UTF-8: F0 9F 9A 80.
  let rocket = "🚀"
  @test.assert_eq(
    @maphash.string(seed, rocket),
    @maphash.bytes(seed, b"\xF0\x9F\x9A\x80"),
  )
  // Splitting the UTF-16 surrogate pair (0xD83D, 0xDE80) across two calls
  // encodes each unpaired surrogate independently as 3-byte WTF-8:
  // 0xD83D -> ED A0 BD, 0xDE80 -> ED BA 80.
  let high_surrogate = {
    let bytes = FixedArray::make(2, b'\x00')
    bytes.unsafe_write_uint16_le(0, 0xD83D)
    Bytes::from_array(bytes).to_unchecked_string()
  }
  let low_surrogate = {
    let bytes = FixedArray::make(2, b'\x00')
    bytes.unsafe_write_uint16_le(0, 0xDE80)
    Bytes::from_array(bytes).to_unchecked_string()
  }
  let h_split = @maphash.Hash(seed~)
  h_split.update_string(high_surrogate)
  h_split.update_string(low_surrogate)
  @test.assert_eq(
    h_split.finish(),
    @maphash.bytes(seed, b"\xED\xA0\xBD\xED\xBA\x80"),
  )

  // Construct strings with unpaired leading (0xD800 -> ED A0 80) and trailing
  // (0xDC00 -> ED B0 80) surrogates.
  let s1 = {
    let arr : FixedArray[UInt16] = [0x0041, 0xD800, 0x0042]
    let bytes = FixedArray::make(arr.length() * 2, b'\x00')
    for i in 0..<arr.length() {
      bytes.unsafe_write_uint16_le(i * 2, arr[i])
    }
    Bytes::from_array(bytes).to_unchecked_string()
  }
  let s2 = {
    let arr : FixedArray[UInt16] = [0x0041, 0xDC00, 0x0042]
    let bytes = FixedArray::make(arr.length() * 2, b'\x00')
    for i in 0..<arr.length() {
      bytes.unsafe_write_uint16_le(i * 2, arr[i])
    }
    Bytes::from_array(bytes).to_unchecked_string()
  }
  let h1 = @maphash.Hash(seed~)
  h1.update_string(s1)
  @test.assert_eq(h1.finish(), @maphash.bytes(seed, b"A\xED\xA0\x80B"))
  @test.assert_eq(
    @maphash.string(seed, s1),
    @maphash.bytes(seed, b"A\xED\xA0\x80B"),
  )
  let h2 = @maphash.Hash(seed~)
  h2.update_string(s2)
  @test.assert_eq(h2.finish(), @maphash.bytes(seed, b"A\xED\xB0\x80B"))
  @test.assert_eq(
    @maphash.string(seed, s2),
    @maphash.bytes(seed, b"A\xED\xB0\x80B"),
  )
  assert_true(@maphash.string(seed, s1) != @maphash.string(seed, s2))
}

///|
test "wyhash boundary lengths, unaligned views, and chunk splits" {
  let data = Bytes::makei(600, i => ((i * 131 + 37) & 255).to_byte())
  let seed = @maphash.Seed()
  for offset in 0..<8 {
    for
      size in [
        0, 1, 2, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 47, 48, 49, 64, 127, 128,
        129, 255, 256, 257, 512,
      ] {
      let view = data[offset:offset + size]
      let expected = @maphash.bytes(seed, view)
      let h = @maphash.Hash(seed~)
      h.update(view)
      @test.assert_eq(h.finish(), expected)

      // Split into two pieces across varying boundaries.
      let split = size / 3
      let hs = @maphash.Hash(seed~)
      hs.update(view[:split])
      // Non-destructive finish mid-stream must not perturb subsequent updates.
      @test.assert_eq(hs.finish(), @maphash.bytes(seed, view[:split]))
      hs.update(b"")
      hs.update(view[split:])
      @test.assert_eq(hs.finish(), expected)
    }
  }
}

///|
test "reset, set_seed, and high bits distribution" {
  // Feed 129 bytes (> 128-byte block) so at least one block flushes before
  // verifying that reset() and set_seed() clear both accumulated state and
  // the residual buffered byte.
  let payload = Bytes::makei(129, i => (i * 29 + 7).to_byte())

  let h1 = @maphash.Hash()
  h1.update(payload)
  let sum1 = h1.finish()

  h1.reset()
  @test.assert_eq(h1.finish(), @maphash.bytes(h1.seed(), b""))
  h1.update(payload)
  @test.assert_eq(h1.finish(), sum1)

  let h2 = @maphash.Hash()
  h2.update(payload)
  h2.set_seed(h1.seed())
  assert_true(h2.seed() == h1.seed())
  @test.assert_eq(h2.finish(), @maphash.bytes(h1.seed(), b""))
  h2.update(payload)
  @test.assert_eq(h2.finish(), sum1)

  let high_bits : Map[UInt64, Unit] = Map([])
  for _ in 0..<20 {
    let h = @maphash.Hash()
    h.update_string("foo")
    high_bits[h.finish() >> 32] = ()
  }
  assert_true(high_bits.length() >= 10)
}
