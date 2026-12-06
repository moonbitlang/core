# HMAC

Keyed-Hash Message Authentication Code (HMAC) as defined in RFC 2104 and
FIPS 198-1, supporting SHA-1, SHA-256, SHA-384, and SHA-512. It depends only on
MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/crypto/hmac",
  "moonbitlang/core/encoding/hex",
}
```

For a complete message in one shot:

```mbt check
///|
test "one-shot hmac-sha256" {
  let msg = b"The quick brown fox jumps over the lazy dog"
  let tag = @hmac.sum(Sha256, key=b"key", msg)
  inspect(tag.length(), content="32")
  inspect(
    @hex.encode(tag),
    content="f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8",
  )
  inspect(@hmac.verify(Sha256, key=b"key", msg, tag~), content="true")
}
```

For incremental input and tag verification without a content-dependent early
exit on equal-length tags:

```mbt check
///|
test "incremental hmac and tag verification" {
  let key = b"secret-key"
  let mac = @hmac.Hmac(Sha256, key~)
  mac.update(b"hello ")
  mac.update(b"worl")
  mac.update_byte(b'd')
  let tag = mac.finish()
  let expected = @hmac.sum(Sha256, key~, b"hello world")
  inspect(mac.verify(expected), content="true")
  inspect(@hmac.equal(tag, expected), content="true")
}
```

`finish` and `verify` are non-destructive: subsequent `update` calls continue
the same HMAC. Because the inner hash consumes one full key pad block first,
the total message length must stay strictly below `2^61 - 64` bytes for
`Sha1`/`Sha256` and `2^125 - 128` bytes for `Sha384`/`Sha512`. Always use
`@hmac.verify`, `Hmac::verify`, or `@hmac.equal` rather than `==` when
verifying received MAC tags: unequal lengths return `false` immediately, while
equal-length tags scan every byte with XOR/OR accumulation and no
content-dependent early exit (though optimizing compilers and JIT backends are
not formally verified to preserve hardware constant-time execution).
