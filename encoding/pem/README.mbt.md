# PEM

RFC 7468 PEM (Privacy-Enhanced Mail) block encoding and decoding (supporting
standard `-----BEGIN <label>-----` / `-----END <label>-----` blocks with
64-character wrapped Base64 bodies).

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/encoding/pem",
}
```

## Supported format notes

- Line endings: LF (`\n`) and CRLF (`\r\n`) are supported; bare CR-only (`\r`)
  line endings are not recognized.
- UTF-8 BOM: An optional leading UTF-8 BOM (`\xEF\xBB\xBF`) is stripped before
  decoding.
- Labels: Validated on both `decode` and `encode` against RFC 7468 §3
  (printable ASCII except `'-'`, with single spaces or hyphens allowed only
  between label characters).
- Base64 payloads: `decode` requires canonical padded standard Base64 (RFC 4648
  §3.5 zero unused pad bits) and ignores RFC 7468 §3 lax whitespace (`' '`,
  `'\t'`, `'\r'`, `'\n'`, `'\x0B'`, `'\x0C'`).
- Strictness: Explanatory text and comments outside PEM boundaries are ignored
  (returning `[]` when no PEM blocks are present). Malformed or mismatched
  boundaries, invalid labels, nested `BEGIN` markers, legacy RFC 1421
  `Key: Value` headers, and invalid Base64 payloads raise `Malformed`.

## Decoding

Use `decode` to decode all PEM blocks in a byte slice (such as a single key file
or a multi-certificate TLS bundle):

```mbt check
///|
test "decode" {
  let input = b"Preamble\n-----BEGIN MESSAGE-----\naGVsbG8=\n-----END MESSAGE-----\nTrailing"
  let blocks = @pem.decode(input)
  debug_inspect(
    blocks,
    content=(
      #|[{ label: "MESSAGE", bytes: <Bytes: [0x68, 0x65, 0x6c, 0x6c, 0x6f]> }]
    ),
  )
}
```

```mbt check
///|
test "decode_chain" {
  let bundle = b"# CA bundle\n-----BEGIN A-----\nYQ==\n-----END A-----\n-----BEGIN B-----\nYg==\n-----END B-----\n"
  let labels = @pem.decode(bundle).map(b => b.label)
  debug_inspect(
    labels,
    content=(
      #|["A", "B"]
    ),
  )
}
```

## Encoding

Use `encode` to serialize a PEM block with 64-character Base64 line wrapping:

```mbt check
///|
test "encode" {
  let cert = @pem.encode("CERTIFICATE", b"hello")
  inspect(
    cert,
    content="b\"-----BEGIN CERTIFICATE-----\\x0aaGVsbG8=\\x0a-----END CERTIFICATE-----\\x0a\"",
  )
}
```

Use `block.encode()` for one decoded block or `@pem.encode_all` for a bundle.
Both produce canonical PEM with LF line endings and omit surrounding text.

```mbt check
///|
test "re-encode decoded blocks" {
  let a = @pem.encode("A", b"one")
  let b = @pem.encode("B", b"two")
  let blocks = @pem.decode(b"Preamble\n" + a + b)
  inspect(blocks[0].encode() == a, content="true")
  inspect(@pem.encode_all(blocks) == a + b, content="true")
}
```

## Malformed Input

`decode` raises `Malformed` on invalid boundaries, invalid labels, legacy RFC
1421 headers, or invalid Base64 payloads. `Malformed` implements both `Show`
and `Debug`:

```mbt check
///|
test "malformed" {
  try {
    ignore(@pem.decode(b"-----BEGIN T-----\n!!!\n-----END T-----\n"))
    fail("expected Malformed")
  } catch {
    err =>
      debug_inspect(
        err,
        content=(
          #|Malformed("encoding/pem: invalid base64 data")
        ),
      )
  }
}
```
