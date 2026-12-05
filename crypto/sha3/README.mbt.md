# SHA-3

Cryptographic SHA-3 hash functions (`SHA3-224`, `SHA3-256`, `SHA3-384`,
`SHA3-512`) and SHAKE extendable-output functions (`SHAKE128`, `SHAKE256`) as
defined in FIPS 202. It depends only on MoonBit core.

Import the package in `moon.pkg` (along with `encoding/hex` if formatting
digests as hexadecimal strings):

```moon.pkg
import {
  "moonbitlang/core/crypto/sha3",
  "moonbitlang/core/encoding/hex",
}
```

For one-shot fixed-output hashes and SHAKE XOF outputs:

```mbt check
///|
test "one-shot sha3 and shake" {
  let d256 = @sha3.sum256(b"abc")
  inspect(d256.length(), content="32")
  inspect(
    @hex.encode(d256),
    content="3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532",
  )
  let x128 = @sha3.sum_shake128(b"abc", 32)
  inspect(
    @hex.encode(x128),
    content="5881092dd818bf5cf8a3ddb793fbcba74097d5c526a6d35f97b83351940f2cc8",
  )
}
```

For incremental SHA-3 hashing (`finish` is non-destructive):

```mbt check
///|
test "incremental sha3" {
  let h = @sha3.Sha3::new256()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(
    @hex.encode(h.finish()),
    content="3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532",
  )
}
```

For incremental SHAKE squeezing (arbitrary output lengths across multiple
`read` calls; the first `read` call — including `read(0)` — finalizes
absorption, and subsequent `update` calls abort until `reset`):

```mbt check
///|
test "incremental shake" {
  let xof = @sha3.Shake::new256()
  xof.update(b"abc")
  let part1 = xof.read(32)
  let part2 = xof.read(32)
  inspect(
    @hex.encode(part1 + part2),
    content="483366601360a8771c6863080cc4114d8db44530f8f1e1ee4f94ea37e78b5739d5a15bef186a5386c75744c0527e1faa9f8726e462a12a4feb06bd8801e751e4",
  )
}
```
