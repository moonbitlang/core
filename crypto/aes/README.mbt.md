# AES

AES-128, AES-192, and AES-256 (FIPS 197) with authenticated encryption
(`Gcm`, NIST SP 800-38D), stream encryption (`Ctr`, NIST SP 800-38A), and
low-level 16-byte block encryption (`Cipher`). It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/aes",
  "moonbitlang/core/encoding/hex",
}
```

## AES-GCM (Authenticated Encryption)

Prefer `Gcm` for general encryption — it provides both confidentiality and
integrity using a 12-byte nonce and 16-byte authentication tag:

```mbt check
///|
test "aes128-gcm seal and open" {
  let key = @hex.decode("feffe9928665731c6d6a8f9467308308")
  let nonce = @hex.decode("cafebabefacedbaddecaf888")
  let gcm = @aes.Gcm(key~)
  let ct = gcm.seal(nonce~, b"hello moonbit", aad=b"header")
  let pt = gcm.open(nonce~, ct, aad=b"header")
  inspect(pt, content="b\"hello moonbit\"")
}
```

## AES-CTR (Stream Mode)

`Ctr` encrypts or decrypts arbitrary-length data in place across one or more
streaming calls:

```mbt check
///|
test "aes128-ctr stream roundtrip" {
  let key = @hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
  let iv = @hex.decode("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
  let buf = b"streaming counter mode".to_fixedarray()
  let enc = @aes.Ctr(key~, iv~)
  enc.xor_key_stream(buf.mut_view(start=0, end=10))
  enc.xor_key_stream(buf.mut_view(start=10, end=buf.length()))
  @aes.Ctr(key~, iv~).xor_key_stream(buf.mut_view())
  inspect(Bytes::from_array(buf), content="b\"streaming counter mode\"")
}
```

## Low-Level Block Cipher

```mbt check
///|
test "aes128 block roundtrip" {
  let key = @hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
  let cipher = @aes.Cipher(key~)
  let block = @hex.decode("3243f6a8885a308d313198a2e0370734").to_fixedarray()
  cipher.encrypt_block(block.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(block)),
    content="3925841d02dc09fbdc118597196a0b32",
  )
  cipher.decrypt_block(block.mut_view())
  inspect(
    @hex.encode(Bytes::from_array(block)),
    content="3243f6a8885a308d313198a2e0370734",
  )
}
```

## Security & Platform Notes

- **Key, nonce, and IV sizes:** `Cipher`, `Gcm`, and `Ctr` accept 16-, 24-, or
  32-byte keys and raise `AesError` otherwise. `Gcm` requires 12-byte nonces
  and `Ctr` requires 16-byte IVs (raising `AesError` otherwise).
  `Cipher::encrypt_block` and `Cipher::decrypt_block` abort if `block.length() != 16`.
- **Nonce / IV hygiene:** Never reuse a `(key, nonce)` pair in `Gcm`, stay
  below NIST SP 800-38D §8.3's `2^32` encryption limit for random 96-bit
  nonces under a single key, never reuse a key across modes (`Gcm`, `Ctr`,
  `Cipher`), and ensure every CTR counter block under a given key is unique.
  `Ctr` is unauthenticated; use `Gcm` when integrity is required.
- **Timing posture:** On `native`, `wasm`, and `wasm-gc`, AES (`V128`
  vector-permute on `wasm`, bitsliced scalar on `native`/`wasm-gc`), table-free
  carryless GHASH, and tag verification (`@subtle.constant_time_compare`) avoid
  secret-dependent memory lookups and secret-dependent branches. The `js`
  target is best-effort and not strictly constant-time (`UInt64` lowers to JS
  `BigInt`, and JS engine JIT/representation behavior is outside this package's
  control).
