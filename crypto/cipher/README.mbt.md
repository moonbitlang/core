# Block Cipher Modes (`crypto/cipher`)

Standard block cipher modes of operation over a minimal `Block` trait:

- `Gcm`: Galois/Counter Mode (NIST SP 800-38D) AEAD with 12-byte nonces and
  16-byte authentication tags, using table-free carryless GHASH and
  non-short-circuiting tag verification (32-bit `UInt32` arithmetic on JS,
  64-bit `UInt64` arithmetic on native and Wasm targets).
- `Ctr`: Counter mode (NIST SP 800-38A) stream cipher with full-width
  big-endian counter increments.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/cipher",
}
```

Implement `@cipher.Block` for a 16-byte block cipher (such as AES) and wrap it
in `@cipher.Gcm` or `@cipher.Ctr`:

```mbt check
///|
priv struct ToyBlock {
  key : Bytes
}

///|
impl @cipher.Block for ToyBlock with fn block_size(_self) {
  16
}

///|
impl @cipher.Block for ToyBlock with fn encrypt_block(self, block) {
  // Toy non-cryptographic block transform for illustration only.
  for i = 0; i < 16; i = i + 1 {
    block[i] = block[i] ^ self.key[i]
  }
}

///|
test "gcm seal and open" {
  let block = ToyBlock::{ key: Bytes::make(16, b'\x5A'), }
  let gcm = @cipher.Gcm(block)
  let nonce = Bytes::make(12, b'\x01')
  let ciphertext = gcm.seal(nonce~, b"hello world", aad=b"header")
  inspect(ciphertext.length(), content="27")
  let opened = gcm.open(nonce~, ciphertext, aad=b"header")
  inspect(opened, content="b\"hello world\"")
}

///|
test "ctr stream encryption" {
  let block = ToyBlock::{ key: Bytes::make(16, b'\x3C'), }
  let iv = Bytes::make(16, b'\x02')
  let buf = b"stream message".to_fixedarray()
  @cipher.Ctr(block, iv~).xor_key_stream(buf.mut_view())
  @cipher.Ctr(block, iv~).xor_key_stream(buf.mut_view())
  inspect(buf.unsafe_reinterpret_as_bytes(), content="b\"stream message\"")
}
```

## Security Notes

- **GCM**: Per NIST SP 800-38D §5.1, use a key dedicated exclusively to GCM and
  never reuse a `(key, nonce)` pair. Per §8.3, when using randomly generated
  96-bit nonces, rotate keys before reaching `2^32` encryptions under the same
  key across all instances. End-to-end timing resistance also depends on the
  underlying `Block` implementation and target runtime.
- **CTR**: Per NIST SP 800-38A Appendix B, every counter block encrypted under a
  given key must be unique across all messages (use disjoint counter ranges, not
  merely distinct IVs). Callers are responsible for choosing an adequate block
  size (typically 16 bytes for AES) and staying within the
  `2^(8 * block_size)`-block counter period. CTR is unauthenticated; prefer
  `Gcm` when authenticity is required.
