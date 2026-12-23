// Copyright 2026 International Digital Economy Academy
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

///|
const BLOCK_SIZE : Int32 = 512

///|
const NAME_SIZE : Int32 = 100

///|
const PREFIX_SIZE : Int32 = 155

///|
const STAR_PREFIX_SIZE : Int32 = 131

///|
/// Maximum payload size accepted or emitted for a single special metadata file
/// (PAX extended headers and GNU longname/longlink), matching libarchive and Go.
const MAX_SPECIAL_FILE_SIZE : Int32 = 1048576

///|
/// Maximum cumulative metadata payload bytes across an archive read.
const MAX_TOTAL_META_BYTES : Int64 = 16_777_216L

///|
/// Maximum number of consecutive extended metadata headers before a file entry.
const MAX_CONSECUTIVE_META_HEADERS : Int32 = 64

///|
const DEFAULT_MAX_ENTRIES : Int32 = 100_000

///|
const DEFAULT_MAX_TOTAL_BYTES : Int64 = 268_435_456L

///|
const MAX_OCTAL_MODE : Int32 = 0o7777777

///|
/// Upper bound (exclusive) for 11 octal digits in a 12-byte USTAR numeric field
/// (2^33 = 8 GiB).
const USTAR_OCTAL_12_LIMIT : Int64 = 8_589_934_592L

///|
const TYPE_REG : Byte = b'0'

///|
const TYPE_REG_A : Byte = b'\x00'

///|
const TYPE_LINK : Byte = b'1'

///|
const TYPE_SYMLINK : Byte = b'2'

///|
const TYPE_DIR : Byte = b'5'

///|
const TYPE_CONT : Byte = b'7'

///|
const TYPE_X_HEADER : Byte = b'x'

///|
const TYPE_X_GLOBAL_HEADER : Byte = b'g'

///|
const TYPE_GNU_LONG_NAME : Byte = b'L'

///|
const TYPE_GNU_LONG_LINK : Byte = b'K'

///|
priv enum HeaderFormat {
  V7
  Ustar
  Star
  Gnu
}

///|
fn block_padding(size : Int32) -> Int32 {
  (BLOCK_SIZE - (size & (BLOCK_SIZE - 1))) & (BLOCK_SIZE - 1)
}

///|
fn block_padding_i64(size : Int64) -> Int64 {
  (512L - (size & 511L)) & 511L
}

///|
fn is_zero_block(data : BytesView, offset : Int32) -> Bool {
  for i in 0..<BLOCK_SIZE {
    if data.unsafe_get(offset + i) != b'\x00' {
      return false
    }
  }
  true
}

///|
/// Compute both unsigned (POSIX) and signed (legacy Sun tar) 512-byte header
/// checksums, treating the 8-byte checksum field at offsets 148..156 as ASCII
/// spaces.
fn compute_checksums(data : BytesView, offset : Int32) -> (Int32, Int32) {
  let mut unsigned_sum = 256 // 8 * 32 for checksum field bytes 148..156
  let mut signed_sum = 256
  for i in 0..<148 {
    let b = data.unsafe_get(offset + i).to_int()
    unsigned_sum += b
    signed_sum += if b >= 128 { b - 256 } else { b }
  }
  for i in 156..<BLOCK_SIZE {
    let b = data.unsafe_get(offset + i).to_int()
    unsigned_sum += b
    signed_sum += if b >= 128 { b - 256 } else { b }
  }
  (unsigned_sum, signed_sum)
}

///|
fn bytes_match_at(data : BytesView, offset : Int32, expected : Bytes) -> Bool {
  for i in 0..<expected.length() {
    if data.unsafe_get(offset + i) != expected.unsafe_get(i) {
      return false
    }
  }
  true
}

///|
fn detect_header_format(data : BytesView, offset : Int32) -> HeaderFormat {
  if bytes_match_at(data, offset + 257, b"ustar\x00") {
    if bytes_match_at(data, offset + 508, b"tar\x00") {
      Star
    } else {
      Ustar
    }
  } else if bytes_match_at(data, offset + 257, b"ustar ") &&
    bytes_match_at(data, offset + 263, b" \x00") {
    Gnu
  } else {
    V7
  }
}

///|
/// Parse an ASCII octal numeric field, allowing leading spaces/NULs and
/// trailing space/NUL padding while rejecting non-padding trailing junk.
fn parse_octal(
  field : BytesView,
  require_digits~ : Bool = false,
) -> Int64 raise TarError {
  let len = field.length()
  let mut i = 0
  while i < len {
    let b = field.unsafe_get(i)
    if b == b' ' || b == b'\x00' {
      i += 1
    } else {
      break
    }
  }
  let digit_start = i
  let mut acc = 0L
  while i < len {
    let b = field.unsafe_get(i)
    if b == b' ' || b == b'\x00' {
      break
    }
    guard b >= b'0' && b <= b'7' else {
      raise InvalidHeader("invalid octal digit")
    }
    if acc > 0x0fff_ffff_ffff_ffffL {
      raise InvalidHeader("octal integer overflow")
    }
    acc = (acc << 3) | (b - b'0').to_int64()
    i += 1
  }
  if i == digit_start {
    if require_digits {
      raise InvalidHeader("empty octal field")
    }
    return 0L
  }
  while i < len {
    let b = field.unsafe_get(i)
    guard b == b' ' || b == b'\x00' else {
      raise InvalidHeader("trailing garbage in octal field")
    }
    i += 1
  }
  acc
}

///|
/// Parse either a GNU base-256 binary numeric field (when the high bit of the
/// first byte is set) or a standard ASCII octal numeric field.
fn parse_numeric(field : BytesView) -> Int64 raise TarError {
  if field.length() > 0 && (field.unsafe_get(0).to_int() & 0x80) != 0 {
    let is_neg = (field.unsafe_get(0).to_int() & 0x40) != 0
    let inv = if is_neg { 0xff } else { 0x00 }
    let mut x = 0UL
    for i in 0..<field.length() {
      let mut c = field.unsafe_get(i).to_int() ^ inv
      if i == 0 {
        c = c & 0x7f
      }
      if x >> 56 > 0UL {
        raise InvalidHeader("base-256 integer overflow")
      }
      x = (x << 8) | c.to_uint64()
    }
    if x >> 63 > 0UL {
      raise InvalidHeader("base-256 integer overflow")
    }
    if is_neg {
      x.reinterpret_as_int64().lnot()
    } else {
      x.reinterpret_as_int64()
    }
  } else {
    parse_octal(field)
  }
}

///|
fn parse_c_string(field : BytesView) -> BytesView {
  for i in 0..<field.length() {
    if field.unsafe_get(i) == b'\x00' {
      return field[:i]
    }
  }
  field
}

///|
fn has_nul_byte(bytes : BytesView) -> Bool {
  for i in 0..<bytes.length() {
    if bytes.unsafe_get(i) == b'\x00' {
      return true
    }
  }
  false
}

///|
/// Validate that a MoonBit UTF-16 `String` contains neither NUL (`U+0000`) nor
/// unpaired UTF-16 surrogates, so `@utf8.encode` produces identical valid UTF-8
/// across native, Wasm, Wasm-GC, and JavaScript backends.
fn validate_utf16_no_nul(s : String, label : String) -> Unit raise TarError {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0 {
      raise InvalidEntry("\{label} contains NUL byte")
    }
    if cu >= 0xD800 && cu <= 0xDBFF {
      if i + 1 >= len {
        raise InvalidEntry("\{label} contains unpaired UTF-16 surrogate")
      }
      let lo = s.code_unit_at(i + 1).to_int()
      if lo < 0xDC00 || lo > 0xDFFF {
        raise InvalidEntry("\{label} contains unpaired UTF-16 surrogate")
      }
      i += 2
    } else if cu >= 0xDC00 && cu <= 0xDFFF {
      raise InvalidEntry("\{label} contains unpaired UTF-16 surrogate")
    } else {
      i += 1
    }
  }
}

///|
fn is_ascii_bytes(bytes : BytesView) -> Bool {
  for i in 0..<bytes.length() {
    let b = bytes.unsafe_get(i)
    if b == b'\x00' || b >= b'\x80' {
      return false
    }
  }
  true
}

///|
fn fits_in_octal_12(x : Int64) -> Bool {
  x >= 0L && x < USTAR_OCTAL_12_LIMIT
}

///|
fn decode_utf8_bytes(
  bytes : BytesView,
  label : String,
) -> String raise TarError {
  @utf8.decode(bytes) catch {
    _ => raise InvalidUtf8(label)
  }
}

///|
fn validate_utf8_bytes(
  bytes : BytesView,
  label : String,
) -> Unit raise TarError {
  if !is_ascii_bytes(bytes) {
    ignore(decode_utf8_bytes(bytes, label))
  }
}

///|
/// Split an ASCII path > 100 bytes into POSIX USTAR `(prefix, name)` where
/// `prefix.length() <= 155` and `name.length() <= 100`.
fn split_ustar_path(name : BytesView) -> (BytesView, BytesView)? {
  let total_len = name.length()
  if total_len <= NAME_SIZE || !is_ascii_bytes(name) {
    return None
  }
  let limit = if total_len > PREFIX_SIZE + 1 {
    PREFIX_SIZE + 1
  } else if name.unsafe_get(total_len - 1) == b'/' {
    total_len - 1
  } else {
    total_len
  }
  let mut slash = -1
  for i = limit - 1; i >= 0; i = i - 1 {
    if name.unsafe_get(i) == b'/' {
      slash = i
      break
    }
  }
  if slash <= 0 {
    return None
  }
  let nlen = total_len - slash - 1
  if nlen == 0 || nlen > NAME_SIZE || slash > PREFIX_SIZE {
    return None
  }
  Some((name[:slash], name[slash + 1:]))
}

///|
/// Parse a non-negative decimal integer in a PAX `size` record.
fn parse_pax_size(bytes : BytesView) -> Int64 raise TarError {
  if bytes.is_empty() {
    raise InvalidPaxRecord("empty size")
  }
  let mut acc = 0UL
  let max_u64 = 0x7fff_ffff_ffff_ffffUL
  for i in 0..<bytes.length() {
    let b = bytes.unsafe_get(i)
    guard b >= b'0' && b <= b'9' else {
      raise InvalidPaxRecord("invalid size digit")
    }
    let d = (b - b'0').to_uint64()
    if acc > (max_u64 - d) / 10UL {
      raise InvalidPaxRecord("size overflow")
    }
    acc = acc * 10UL + d
  }
  acc.reinterpret_as_int64()
}

///|
/// Parse a POSIX PAX timestamp (`[-]seconds[.fraction]`) into Unix epoch
/// seconds, rounding negative sub-second values toward negative infinity to
/// match Go's `parsePAXTime(...).Unix()`.
fn parse_pax_time(bytes : BytesView) -> Int64 raise TarError {
  let len = bytes.length()
  if len == 0 {
    raise InvalidPaxRecord("empty mtime")
  }
  let mut dot = len
  for i in 0..<len {
    if bytes.unsafe_get(i) == b'.' {
      dot = i
      break
    }
  }
  let mut start = 0
  let mut is_neg = false
  if bytes.unsafe_get(0) == b'-' {
    is_neg = true
    start = 1
  }
  if start >= dot {
    raise InvalidPaxRecord("missing mtime integer seconds")
  }
  let limit = if is_neg {
    0x8000_0000_0000_0000UL
  } else {
    0x7fff_ffff_ffff_ffffUL
  }
  let mut mag = 0UL
  for i in start..<dot {
    let b = bytes.unsafe_get(i)
    guard b >= b'0' && b <= b'9' else {
      raise InvalidPaxRecord("invalid mtime digit")
    }
    let d = (b - b'0').to_uint64()
    if mag > (limit - d) / 10UL {
      raise InvalidPaxRecord("mtime overflow")
    }
    mag = mag * 10UL + d
  }
  let mut any_nonzero_frac = false
  if dot < len {
    for i in (dot + 1)..<len {
      let b = bytes.unsafe_get(i)
      guard b >= b'0' && b <= b'9' else {
        raise InvalidPaxRecord("invalid mtime fractional digit")
      }
      if b != b'0' {
        any_nonzero_frac = true
      }
    }
  }
  if is_neg {
    if any_nonzero_frac {
      if mag == 0x8000_0000_0000_0000UL {
        raise InvalidPaxRecord("mtime underflow")
      }
      if mag == 0UL {
        -1L
      } else {
        (0UL - mag).reinterpret_as_int64() - 1L
      }
    } else {
      (0UL - mag).reinterpret_as_int64()
    }
  } else {
    mag.reinterpret_as_int64()
  }
}

///|
fn decimal_digits(n : Int32) -> Int32 {
  let mut v = n
  let mut digits = 1
  while v >= 10 {
    v = v / 10
    digits += 1
  }
  digits
}

///|
fn pax_record_length(key_len : Int32, val_len : Int32) -> Int32 {
  let base = key_len + val_len + 3 // ' ', '=', '\n'
  let d = decimal_digits(base)
  let total = base + d
  let d2 = decimal_digits(total)
  if d2 != d {
    base + d2
  } else {
    total
  }
}

///|
fn write_decimal_into(
  buf : FixedArray[Byte],
  offset : Int32,
  value : Int32,
) -> Int32 {
  let digits = decimal_digits(value)
  let mut v = value
  for i = digits - 1; i >= 0; i = i - 1 {
    buf[offset + i] = (b'0'.to_int() + v % 10).to_byte()
    v = v / 10
  }
  offset + digits
}

///|
fn write_pax_record(
  buf : FixedArray[Byte],
  offset : Int32,
  key : Bytes,
  val : BytesView,
) -> Int32 {
  let rec_len = pax_record_length(key.length(), val.length())
  let mut pos = write_decimal_into(buf, offset, rec_len)
  buf[pos] = b' '
  pos += 1
  buf.blit_from_bytesview(pos, key)
  pos += key.length()
  buf[pos] = b'='
  pos += 1
  buf.blit_from_bytesview(pos, val)
  pos += val.length()
  buf[pos] = b'\n'
  pos + 1
}

///|
/// Write `width - 1` zero-padded octal digits into `buf[offset..offset+width-1]`
/// (leaving `buf[offset+width-1]` as NUL).
fn write_octal_field(
  buf : FixedArray[Byte],
  offset : Int32,
  width : Int32,
  value : Int64,
) -> Unit {
  let mut v = value
  for i = width - 2; i >= 0; i = i - 1 {
    buf[offset + i] = (b'0'.to_int() + (v & 7L).to_int()).to_byte()
    v = v >> 3
  }
  buf[offset + width - 1] = b'\x00'
}

///|
/// Return true if `buf[offset .. offset + len]` contains any `/`-delimited
/// path component equal to `..`.
fn has_dotdot_component(
  buf : FixedArray[Byte],
  offset : Int32,
  len : Int32,
) -> Bool {
  let mut comp_start = 0
  let mut i = 0
  while i <= len {
    if i == len || buf[offset + i] == b'/' {
      if i - comp_start == 2 &&
        buf[offset + comp_start] == b'.' &&
        buf[offset + comp_start + 1] == b'.' {
        return true
      }
      comp_start = i + 1
    }
    i += 1
  }
  false
}

///|
/// Copy up to `max_len` ASCII bytes (dropping non-ASCII/NUL bytes) into `buf`.
/// Relative inputs never gain a leading `/` when filtering drops non-ASCII
/// leading path components, and any fallback containing a `..` path component
/// is replaced with `default_if_empty` so filtering cannot introduce parent
/// directory traversal in legacy USTAR fallback headers. When
/// `strip_trailing_slash` is true, any trailing `/` in the filtered ASCII
/// result is removed so legacy readers do not misclassify a regular file as a
/// directory. If the result is empty and `default_if_empty` is non-empty,
/// `default_if_empty` is written instead.
fn write_ascii_fallback(
  buf : FixedArray[Byte],
  offset : Int32,
  max_len : Int32,
  src : BytesView,
  strip_trailing_slash~ : Bool = false,
  default_if_empty~ : Bytes = b"",
) -> Unit {
  let was_absolute = !src.is_empty() && src.unsafe_get(0) == b'/'
  let mut written = 0
  for i in 0..<src.length() {
    let b = src.unsafe_get(i)
    if b > b'\x00' && b < b'\x80' {
      if !was_absolute && written == 0 && b == b'/' {
        continue
      }
      if written < max_len {
        buf[offset + written] = b
        written += 1
      } else {
        break
      }
    }
  }
  if strip_trailing_slash {
    while written > 0 && buf[offset + written - 1] == b'/' {
      written -= 1
      buf[offset + written] = b'\x00'
    }
  }
  if written > 0 && has_dotdot_component(buf, offset, written) {
    for i in 0..<written {
      buf[offset + i] = b'\x00'
    }
    written = 0
  }
  if written == 0 && !default_if_empty.is_empty() {
    let n = default_if_empty.length().min(max_len)
    buf.blit_from_bytesview(offset, default_if_empty[:n])
  }
}

///|
/// Write the USTAR magic/version and finalize the 8-byte checksum field of a
/// 512-byte header block at `offset`.
fn finalize_ustar_header(buf : FixedArray[Byte], offset : Int32) -> Unit {
  buf.blit_from_bytesview(offset + 257, b"ustar\x0000")
  let mut sum = 256 // 8 spaces for checksum field 148..156
  for i in 0..<148 {
    sum += buf[offset + i].to_int()
  }
  for i in 156..<BLOCK_SIZE {
    sum += buf[offset + i].to_int()
  }
  // 6 octal digits + NUL + space (matches POSIX and Go archive/tar)
  write_octal_field(buf, offset + 148, 7, sum.to_int64())
  buf[offset + 155] = b' '
}
