# PEM

PEM (Privacy-Enhanced Mail) block encoding and decoding modeled on Go's
`encoding/pem` (supporting standard `-----BEGIN <TYPE>-----` /
`-----END <TYPE>-----` blocks with optional single-line `Key: Value` headers
and 64-character wrapped Base64 bodies).

## Supported format notes

- Line endings: LF (`\n`) and CRLF (`\r\n`) are supported; bare CR-only (`\r`)
  line endings are not recognized.
- Base64 payloads: `decode` requires canonical padded standard Base64 (RFC 4648
  §3.5 zero unused pad bits via `encoding/base64`) and ignores spaces, tabs, CR,
  and LF inside the payload.
- Headers: Single-line `Key: Value` headers are stored in a `Map[String, String]`
  with ASCII whitespace trimmed around keys and values. RFC 1421 multi-line
  folded headers are unsupported (a continuation line without `:` terminates
  header parsing and is treated as part of the Base64 payload), and duplicate
  header keys are not preserved separately (the last duplicate key wins).
- Metadata encoding: Labels and headers must be valid UTF-8 (`decode` skips
  blocks with ill-formed UTF-8 metadata, and `encode` rejects unpaired UTF-16
  surrogates as well as newlines, `"-----"` in `block_type`, leading/trailing
  ASCII whitespace in header keys or values, and `':'` or `"-----BEGIN "` /
  `"-----END "` prefixes in header keys). Note for Go `encoding/pem`
  interoperability: Go trims Unicode whitespace (such as U+00A0) around header
  keys/values and skips blocks whose header values contain a mid-line
  `"-----BEGIN "`, whereas this package trims ASCII whitespace only and skips
  mid-line `"-----BEGIN "` substrings when locating line-aligned opening
  delimiters.

## Decoding

Use `decode` to find and decode the next PEM block in a byte slice. Leading
preamble text is skipped, and the remaining slice after the block's `END` line
is returned alongside the decoded `Block`:

```mbt check
///|
test "decode" {
  let input = b"Preamble\n-----BEGIN MESSAGE-----\naGVsbG8=\n-----END MESSAGE-----\nTrailing"
  guard! @pem.decode(input) is Some((block, rest))
  inspect(block.block_type, content="MESSAGE")
  inspect(block.bytes, content="b\"hello\"")
  inspect(rest, content="b\"Trailing\"")
}
```

Loop on the returned remainder to decode multi-block bundles such as TLS
certificate chains:

```mbt check
///|
test "decode_chain" {
  let bundle = b"-----BEGIN A-----\nYQ==\n-----END A-----\n-----BEGIN B-----\nYg==\n-----END B-----\n"
  let types = []
  for rest = bundle[:] {
    match @pem.decode(rest) {
      Some((block, next)) => {
        types.push(block.block_type)
        continue next
      }
      None => break
    }
  }
  inspect(types.join(","), content="A,B")
}
```

## Encoding

Use `encode` to serialize a `Block` with 64-character Base64 line wrapping and
sorted headers (`Proc-Type` first per RFC 1421 §4.6.1.1, remaining keys in
UTF-8 lexicographical order):

```mbt check
///|
test "encode" {
  let encoded = @pem.encode({
    block_type: "MESSAGE",
    headers: { "DEK-Info": "AES-128-CBC", "Proc-Type": "4,ENCRYPTED" },
    bytes: b"hello",
  })
  inspect(
    encoded,
    content="b\"-----BEGIN MESSAGE-----\\x0aProc-Type: 4,ENCRYPTED\\x0aDEK-Info: AES-128-CBC\\x0a\\x0aaGVsbG8=\\x0a-----END MESSAGE-----\\x0a\"",
  )
}
```

Invalid block types (containing newlines, `"-----"`, or unpaired surrogates)
and invalid headers (keys containing `':'`, newlines, or unpaired surrogates;
values containing newlines or unpaired surrogates) raise `PemError`:

```mbt check
///|
test "encode_error" {
  let err_msg = try {
    ignore(
      @pem.encode({
        block_type: "MESSAGE",
        headers: { "Bad:Key": "val" },
        bytes: b"",
      }),
    )
    ""
  } catch {
    err => err.to_string()
  }
  inspect(err_msg, content="encoding/pem: header key cannot contain ':'")
}
```
