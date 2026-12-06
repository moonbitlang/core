# FNV

Non-cryptographic 32- and 64-bit FNV-1a hash functions created by Glenn Fowler,
Landon Curt Noll, and Phong Vo. It depends only on MoonBit core.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/hash/fnv",
}
```

For a complete byte sequence or a view into one:

```mbt check
///|
test "one-shot fnv" {
  inspect(@fnv.sum32a(b"abc"), content="440920331")
  inspect(@fnv.sum64a(b"abc"), content="16654208175385433931")
}
```

For incremental input:

```mbt check
///|
test "incremental fnv64a" {
  let h = @fnv.Fnv64a()
  h.update(b"ab")
  h.update_byte(b'c')
  inspect(h.finish(), content="16654208175385433931")
}
```

`finish` is non-destructive: subsequent updates continue the same hash.
