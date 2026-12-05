# Base32

Base32 encoding and decoding following RFC 4648 (both Standard and Extended Hex alphabets).

## Encoding

Use `encode` to convert bytes to a Base32 string. Padding with `=` to a multiple of 8 characters is enabled by default.

```mbt check
///|
test "encode" {
  inspect(@base32.encode(b"foobar"), content="MZXW6YTBOI======")
}
```

Disable padding by setting `padding=false`:

```mbt check
///|
test "encode_no_padding" {
  inspect(@base32.encode(b"foobar", padding=false), content="MZXW6YTBOI")
}
```

Set `hex=true` to use the Extended Hex alphabet (RFC 4648 §7, `0-9A-V`):

```mbt check
///|
test "encode_hex" {
  inspect(@base32.encode(b"foobar", hex=true), content="CPNMUOJ1E8======")
  inspect(
    @base32.encode(b"foobar", hex=true, padding=false),
    content="CPNMUOJ1E8",
  )
}
```

## Decoding

Use `decode` to convert a Base32 string back to bytes. Both padded and unpadded input are accepted. Malformed input — including invalid characters, malformed padding, or non-zero unused trailing bits — raises `Malformed`.

```mbt check
///|
test "decode" {
  inspect(@base32.decode("MZXW6YTBOI======"), content="b\"foobar\"")
  inspect(@base32.decode("MZXW6YTBOI"), content="b\"foobar\"")
}
```

Set `ignore_whitespace=true` to skip ASCII spaces, tabs, CR, and LF:

```mbt check
///|
test "decode_ignore_whitespace" {
  let bytes = @base32.decode("MZXW 6YTB\r\nOI======", ignore_whitespace=true)
  inspect(bytes, content="b\"foobar\"")
}
```

Set `hex=true` to decode the Extended Hex alphabet (`0-9A-V`):

```mbt check
///|
test "decode_hex" {
  inspect(@base32.decode("CPNMUOJ1E8======", hex=true), content="b\"foobar\"")
}
```
