# CString

Owned, immutable, NUL-terminated byte sequences for C FFI.

Every `CString` stores an immutable `Bytes` buffer ending in a single trailing
`0x00` byte with no interior `0x00` bytes. Arbitrary non-UTF-8 byte payloads
(such as POSIX paths) are preserved losslessly through `CString::from_bytes`.

## Construction

Use `CString::from_string` to strictly encode UTF-16 strings into UTF-8, or
`CString::from_bytes` to wrap raw non-NUL bytes directly.

```mbt check
///|
test "from_string and from_bytes" {
  let cs = @cstring.CString::from_string("hello")
  inspect(cs.as_bytes_with_nul(), content="b\"hello\\x00\"")
  inspect(cs.as_bytes(), content="b\"hello\"")
  inspect(cs.length(), content="5")

  let raw = @cstring.CString::from_bytes(b"\xff\xfe")
  inspect(raw.as_bytes_with_nul(), content="b\"\\xff\\xfe\\x00\"")
}
```

## Error Handling

Both constructors reject interior NUL bytes with `CStringError::InteriorNul`.
`CString::from_string` also rejects unpaired UTF-16 surrogates with
`CStringError::InvalidUtf16` identically across all targets.

```mbt check
///|
test "reject interior nul" {
  let res = Ok(@cstring.CString::from_bytes(b"ab\x00cd")) catch {
    err => Err(err)
  }
  debug_inspect(res, content="Err(InteriorNul(2))")
}
```
