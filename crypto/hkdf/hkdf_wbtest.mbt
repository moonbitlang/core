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
fn wb_pattern(len : Int32, mul : Int32) -> Bytes {
  Bytes::makei(len, i => ((i * mul + 5) & 0xff).to_byte())
}

///|
fn streaming_hmac(
  hash : @crypto.Hash,
  key : BytesView,
  msg : BytesView,
) -> Bytes {
  let hmac = HmacKey::new(hash, key)
  let inner = match hash {
    Sha1 => {
      let h = @sha1.Sha1()
      h.update(hmac.ipad)
      h.update(msg)
      h.finish()
    }
    Sha256 => {
      let h = @sha256.Sha256()
      h.update(hmac.ipad)
      h.update(msg)
      h.finish()
    }
    Sha384 => {
      let h = @sha512.Sha384()
      h.update(hmac.ipad)
      h.update(msg)
      h.finish()
    }
    Sha512 => {
      let h = @sha512.Sha512()
      h.update(hmac.ipad)
      h.update(msg)
      h.finish()
    }
    @crypto.Hash::.. => panic()
  }
  hmac.outer_hash(inner)
}

///|
test "extract matches streaming HMAC across block and one-shot cutoff boundaries" {
  let msg_lens : ReadOnlyArray[Int32] = [
    0,
    1,
    63,
    64,
    65,
    127,
    128,
    129,
    SMALL_INPUT_LIMIT - 1,
    SMALL_INPUT_LIMIT,
    SMALL_INPUT_LIMIT + 1,
    1023,
    1024,
    1025,
  ]
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for hash in hashes {
    let block_size = block_size(hash)
    let key_lens : ReadOnlyArray[Int32] = [
      0,
      1,
      block_size - 1,
      block_size,
      block_size + 1,
    ]
    for key_len in key_lens {
      let k = wb_pattern(key_len, 17)
      for msg_len in msg_lens {
        let msg = wb_pattern(msg_len, 29)
        @test.assert_eq(
          extract(hash, secret=msg, salt=k),
          streaming_hmac(hash, k, msg),
        )
      }
    }
  }
}

///|
test "mac_expand_block fast and streaming paths agree across SMALL_INPUT_LIMIT" {
  let info_lens : ReadOnlyArray[Int32] = [
    0,
    1,
    SMALL_INPUT_LIMIT - 1,
    SMALL_INPUT_LIMIT,
    SMALL_INPUT_LIMIT + 1,
  ]
  let hashes : ReadOnlyArray[@crypto.Hash] = [Sha1, Sha256, Sha384, Sha512]
  for hash in hashes {
    let prk = wb_pattern(digest_len(hash), 13)
    let prev = wb_pattern(digest_len(hash), 31)
    let hmac = HmacKey::new(hash, prk)
    for info_len in info_lens {
      let info = wb_pattern(info_len, 43)
      let counter = b'\x7f'
      let combined = FixedArray::make(
        prev.length() + info.length() + 1,
        b'\x00',
      )
      combined.blit_from_bytes(0, prev, 0, prev.length())
      combined.blit_from_bytes(prev.length(), info, 0, info.length())
      combined[combined.length() - 1] = counter
      let expected = streaming_hmac(
        hash,
        prk,
        combined.unsafe_reinterpret_as_bytes(),
      )
      @test.assert_eq(hmac.mac_expand_block(prev, info, counter), expected)
    }
  }
}
