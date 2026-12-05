# AES

AES-128, AES-192, and AES-256 block cipher as defined in FIPS 197. It depends
only on MoonBit core.

At the source level, both implementations avoid secret-dependent memory lookups
and secret-dependent branches across key expansion, encryption, and decryption:

- **V128 vector-permute (`wasm`)**: evaluates the S-box in `GF((2^4)^2)` using
  `i8x16_swizzle`. Register-only constant-time execution on `wasm` requires a
  runtime that lowers `i8x16.swizzle` to hardware SIMD rather than a branching
  interpreter.
- **Bitsliced scalar (`native`, `wasm-gc`, `js`)**: evaluates the S-box with
  pure bitwise arithmetic in `GF(((2^2)^2)^2)`. On `native`, this avoids
  depending on optional ISA extensions or C stub flag consistency across
  toolchains. On managed runtimes such as JavaScript engines, runtime-level
  value representation transitions (for example V8 SMI-to-double array
  transitions) and JIT optimizations remain outside this package's control.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/aes",
  "moonbitlang/core/encoding/hex",
}
```

Encrypt and decrypt a 16-byte block in place:

```mbt check
///|
test "aes128 block roundtrip" {
  let key = @hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
  let cipher = @aes.Cipher(key)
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

`Cipher` accepts 16-, 24-, or 32-byte keys and raises `KeySizeError` for any
other length. `Cipher` implements `@cipher.Block`, so it can be passed directly
to `@cipher.Gcm` and `@cipher.Ctr`. `encrypt_block` and `decrypt_block` operate
on a single 16-byte `MutArrayView[Byte]` in place; use an authenticated mode of
operation (such as `@cipher.Gcm` or `@cipher.Ctr` with a MAC) rather than
encrypting multi-block messages directly in ECB mode.
