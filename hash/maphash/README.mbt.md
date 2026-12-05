# MapHash

Fast, non-cryptographic, seeded 64-bit hash functions for byte sequences and
strings, intended for implementing hash tables and other data structures that
need a uniform distribution over `UInt64` with per-instance randomization.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/maphash",
}
```

For one-shot hashing with a shared `Seed`:

```mbt check
///|
test "one-shot maphash" {
  let seed = @maphash.Seed()
  let h1 = @maphash.bytes(seed, b"hello")
  let h2 = @maphash.string(seed, "hello")
  inspect(h1 == h2, content="true")
}
```

For incremental hashing:

```mbt check
///|
test "incremental maphash" {
  let h = @maphash.Hash()
  h.update_string("hel")
  h.update_byte(b'l')
  h.update(b"o")
  inspect(h.finish() == @maphash.bytes(h.seed(), b"hello"), content="true")
}
```

Two `Hash` instances sharing a `Seed` always produce identical hashes for the
same byte sequence, regardless of how input is split across `update`,
`update_byte`, and `update_string`. `finish` is
non-destructive; call `reset` or `set_seed` to reuse an instance.

Randomization relies on `@random` (seeded from platform entropy when available;
targets without host entropy such as `wasm-gc` fall back to a deterministic
default seed across separate runs).
