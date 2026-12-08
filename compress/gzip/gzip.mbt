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

// gzip (RFC 1952): a fixed header with optional fields, raw DEFLATE and an
// 8-byte trailer (CRC-32 and ISIZE, both little-endian).

///|
pub using @flate {
  type Strategy,
  type Status,
  type StepResult,
  type DeflateAction,
}

///|
/// Machine-readable category for a gzip decoding failure. The accompanying
/// `GzipError` message remains intended for diagnostics rather than branching.
/// Output limits, cancellation and invalid limits apply to `decompress` only.
#derive(Eq, @debug.Debug)
#non_exhaustive
pub(all) enum GzipErrorKind {
  /// The input ended before a complete member, header field, body, or trailer.
  Truncated
  /// The fixed header, magic bytes, method, or reserved flags are invalid.
  InvalidHeader
  /// The member's raw DEFLATE payload is malformed.
  InvalidDeflate
  /// The trailer CRC-32 does not match the decompressed payload.
  ChecksumMismatch
  /// The trailer ISIZE does not match the decompressed payload length.
  LengthMismatch
  /// The cumulative output ceiling and observed decoded size when stopped.
  /// The observed size need not be the complete multi-member output size.
  OutputLimitExceeded(limit~ : UInt64, observed~ : UInt64)
  /// The caller's cancellation callback returned true.
  Cancelled
  /// A caller-supplied output ceiling is negative.
  InvalidArgument
}

///|
/// Structured gzip decoding failure: a stable category plus a human-readable
/// diagnostic.
///
/// `Show` prints `<kind>: <message>` on one line, such as
/// `InvalidHeader: gzip: bad magic`.
/// `@debug.Debug` prints the constructor form.
#derive(@debug.Debug)
pub suberror GzipError {
  GzipError(GzipErrorKind, String)
}

///|
pub impl Show for GzipError with fn output(self, logger) {
  let GzipError(kind, message) = self
  // Sized kinds are written by hand so the line never wraps, whatever the
  // width of the numbers; the rest use their debug spelling (the name).
  match kind {
    OutputLimitExceeded(limit~, observed~) =>
      logger <+ "OutputLimitExceeded(limit=\{limit}, observed=\{observed})"
    _ => logger.write_string(@debug.to_string(kind))
  }
  logger <+ ": \{message}"
}

///|
/// Preserve resource failures as well as the diagnostic of malformed DEFLATE.
fn wrap_inflate_error(err : @flate.InflateError) -> GzipError {
  let InflateError(kind, message) = err
  match kind {
    OutputLimitExceeded(limit~, observed~) =>
      GzipError(OutputLimitExceeded(limit~, observed~), message)
    Cancelled => GzipError(Cancelled, message)
    InvalidArgument => GzipError(InvalidArgument, message)
    _ => GzipError(InvalidDeflate, message)
  }
}

///|
fn check_cancelled(cancelled : (() -> Bool)?) -> Unit raise GzipError {
  if cancelled is Some(callback) && callback() {
    raise GzipError(Cancelled, "gzip: cancelled by caller")
  }
}

///|
/// Poll during checksums as well as during DEFLATE decoding.
fn crc32_cancellable(
  input : BytesView,
  cancelled : (() -> Bool)?,
) -> UInt32 raise GzipError {
  guard cancelled is Some(_) else { return @crc32.checksum(input) }
  let crc = @crc32.Crc32()
  let mut start = 0
  while start < input.length() {
    check_cancelled(cancelled)
    let end = start + (input.length() - start).min(4096)
    crc.update(input[start:end])
    start = end
  }
  check_cancelled(cancelled)
  crc.finish()
}

///|
/// Header: magic, CM=8 (deflate), FLG=0, MTIME=0, XFL=0, OS=255 (unknown).
let gzip_header : Bytes = b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x00\xff"

///|
/// The largest input framed in place. Its stored DEFLATE size plus the
/// gzip overhead fits an Int with room to spare.
const IN_PLACE_MAX_INPUT : Int32 = 0x7000_0000

///|
/// Whether `strategy` always emits stored blocks, so `deflate_bound` gives
/// the exact DEFLATE size. `Compressor` clamps levels below 0 to 0.
fn emits_stored(strategy : @flate.Strategy) -> Bool {
  match strategy {
    Standard(level~) | Split(level~) => level <= 0
    Optimal(_) => false
  }
}

///|
/// The length of a frame around `deflated` bytes of DEFLATE output with
/// `overhead` bytes of header and trailer. Aborts if it does not fit an Int.
fn frame_length(deflated : Int32, overhead : Int32) -> Int32 {
  guard deflated <= 0x7FFF_FFFF - overhead else {
    abort("gzip: member exceeds the Int range")
  }
  deflated + overhead
}

///|
/// Compress `input` into a complete gzip member. Stored output has a known
/// size, so it is written in place after the header and the frame is
/// returned without a copy. Any other strategy compresses into its own
/// result, copied once into the frame: reserving `deflate_bound` there would
/// cost as much memory as the input, however well it compresses.
fn gzip_frame(
  input : BytesView,
  strategy : @flate.Strategy,
  fast_store : Bool,
) -> Bytes {
  let header_size = gzip_header.length()
  let length = input.length()
  if emits_stored(strategy) && length <= IN_PLACE_MAX_INPUT {
    let stored = @flate.deflate_bound(length, strategy=Standard(level=0))
    let out = FixedArray::make(header_size + stored + 8, b'\x00')
    let body = out.mut_view(start=header_size, end=header_size + stored)
    let compressor = @flate.Compressor(strategy~, fast_store~)
    if compressor.compress_into(input, body) is Some(deflated) &&
      deflated == stored {
      out.blit_from_bytes(0, gzip_header, 0, header_size)
      put_trailer(out, header_size + stored, input)
      return out.unsafe_reinterpret_as_bytes()
    }
  }
  let deflated = @flate.deflate_all(input, strategy~, fast_store~)
  let out = FixedArray::make(
    frame_length(deflated.length(), header_size + 8),
    b'\x00',
  )
  out.blit_from_bytes(0, gzip_header, 0, header_size)
  out.blit_from_bytes(header_size, deflated, 0, deflated.length())
  put_trailer(out, header_size + deflated.length(), input)
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Write the CRC-32 and ISIZE of `input`, both little-endian, at `offset`.
fn put_trailer(
  out : FixedArray[Byte],
  offset : Int32,
  input : BytesView,
) -> Unit {
  let crc = @crc32.checksum(input)
  let isize = input.length().reinterpret_as_uint()
  for i in 0..<4 {
    out[offset + i] = (crc >> (8 * i)).to_byte()
    out[offset + 4 + i] = (isize >> (8 * i)).to_byte()
  }
}

///|
/// Compress a complete gzip stream with the selected DEFLATE strategy.
/// `fast_store` may bypass the strategy for sampled inputs, trading ratio for speed.
pub fn compress(
  input : BytesView,
  strategy~ : @flate.Strategy = Standard(level=6),
  fast_store~ : Bool = false,
) -> Bytes {
  gzip_frame(input, strategy, fast_store)
}

///|
/// Inflate the raw DEFLATE member starting at `body_input` with the in-memory
/// decoder, which ignores what follows the member's final block; afterwards
/// the consumed count locates the 8-byte trailer. The caller reuses one
/// decoder across members.
fn inflate_member(
  body_input : BytesView,
  decoder : @flate.Decompressor,
  max_output_bytes : Int32,
  cancelled : (() -> Bool)?,
) -> @flate.Decompressed raise GzipError {
  decoder.decompress(body_input, mode=Prefix, max_output_bytes~, cancelled?) catch {
    // All remaining input was handed over, yet the stream did not end.
    InflateError(Truncated, _) => raise GzipError(Truncated, "gzip: truncated")
    err => raise wrap_inflate_error(err)
  }
}

///|
/// Skip a NUL-terminated header field, returning the slice past the NUL.
fn gunzip_skip_nul_terminated(
  input : BytesView,
  cancelled : (() -> Bool)?,
) -> BytesView raise GzipError {
  let chunk = if cancelled is Some(_) { 4096 } else { input.length() }
  let mut start = 0
  while start < input.length() {
    check_cancelled(cancelled)
    let end = start + (input.length() - start).min(chunk)
    if input[start:end].find(b"\x00") is Some(nul) {
      return input[start + nul + 1:]
    }
    start = end
  }
  raise GzipError(Truncated, "gzip: truncated")
}

///|
/// Skip the optional header fields (FEXTRA, FNAME, FCOMMENT, FHCRC) gated by
/// the FLG bits and return the remaining slice starting at the DEFLATE body.
fn gunzip_skip_optional_fields(
  input : BytesView,
  rest : BytesView,
  flg : Int32,
  cancelled : (() -> Bool)?,
) -> BytesView raise GzipError {
  let mut rest = rest
  if (flg & 4) != 0 { // FEXTRA
    guard rest is [u16le(xlen), .. after_xlen] &&
      after_xlen.length() >= xlen.reinterpret_as_int() else {
      raise GzipError(Truncated, "gzip: truncated")
    }
    rest = after_xlen[xlen.reinterpret_as_int():]
  }
  if (flg & 8) != 0 { // FNAME (NUL-terminated)
    rest = gunzip_skip_nul_terminated(rest, cancelled)
  }
  if (flg & 16) != 0 { // FCOMMENT (NUL-terminated)
    rest = gunzip_skip_nul_terminated(rest, cancelled)
  }
  if (flg & 2) != 0 { // FHCRC
    guard rest is [u16le(expected), .. after_hcrc] else {
      raise GzipError(Truncated, "gzip: truncated header CRC")
    }
    let header_len = input.length() - rest.length()
    guard (crc32_cancellable(input[:header_len], cancelled) & 0xffff) ==
      expected else {
      raise GzipError(ChecksumMismatch, "gzip: header CRC-16 mismatch")
    }
    rest = after_hcrc
  }
  rest
}

///|
/// Decode one member: fixed header, optional fields, DEFLATE payload,
/// and trailer verification. Returns the payload and the remaining bytes
/// immediately past the trailer.
fn gunzip_decode_member(
  input : BytesView,
  decoder : @flate.Decompressor,
  max_output_bytes : Int32,
  cancelled : (() -> Bool)?,
) -> (Bytes, BytesView) raise GzipError {
  guard input.length() >= 18 else {
    raise GzipError(Truncated, "gzip: truncated")
  }
  guard! input is [0x1F, 0x8B, method_byte, flg, _, _, _, _, _, _, .. rest]
  guard method_byte == 0x08 else {
    raise GzipError(InvalidHeader, "gzip: unsupported compression method")
  }
  let flg = flg.to_int()
  guard (flg & 0xE0) == 0 else {
    raise GzipError(InvalidHeader, "gzip: reserved flags are set")
  }
  let body_input = gunzip_skip_optional_fields(input, rest, flg, cancelled)
  guard body_input.length() >= 8 else {
    raise GzipError(Truncated, "gzip: truncated")
  }
  let result = inflate_member(body_input, decoder, max_output_bytes, cancelled)
  let payload = result.data
  guard body_input[result.consumed:]
    is [u32le(expected_crc), u32le(expected_isize), .. next] else {
    raise GzipError(Truncated, "gzip: truncated")
  }
  guard crc32_cancellable(payload, cancelled) == expected_crc else {
    raise GzipError(ChecksumMismatch, "gzip: CRC-32 mismatch")
  }
  guard payload.length().reinterpret_as_uint() == expected_isize else {
    raise GzipError(LengthMismatch, "gzip: length mismatch")
  }
  (payload, next)
}

///|
/// Decode and join gzip members, verifying each CRC-32 and length trailer.
/// Trailing bytes that do not begin another member are ignored. `max_output_bytes`
/// caps cumulative output (default: `Bytes` capacity); exceeding it raises
/// `OutputLimitExceeded(limit~, observed~)`, a negative value `InvalidArgument`.
/// `cancelled` is polled at entry, between members and in 4 KiB intervals during
/// name/comment scanning, decoding, checksumming and joining; true raises `Cancelled`.
#label_migration(max_output_bytes, alias=max_output, msg="Use max_output_bytes= instead")
pub fn decompress(
  input : BytesView,
  max_output_bytes? : Int32,
  cancelled? : () -> Bool,
) -> Bytes raise GzipError {
  let limit = max_output_bytes.unwrap_or(0x7fff_ffff)
  guard limit >= 0 else {
    raise GzipError(InvalidArgument, "max_output_bytes must be non-negative")
  }
  check_cancelled(cancelled)
  guard input.length() >= 18 else {
    raise GzipError(Truncated, "gzip: input too short")
  }
  let out = @buffer.Buffer()
  let decoder = @flate.Decompressor()
  let mut rest = input
  let mut first_member = true
  let mut total = 0
  for ;; {
    // Stop once no further member begins: clean end or trailing garbage. A
    // complete magic prefix (or lone 0x1F at EOF) begins another member,
    // however, so it must be decoded or reported as truncated rather than
    // silently discarded.
    match rest {
      [] => break
      [0x1F, 0x8B, ..] | [0x1F] => ()
      _ => {
        guard first_member else { break }
        raise GzipError(InvalidHeader, "gzip: bad magic")
      }
    }
    check_cancelled(cancelled)
    let (payload, next) = gunzip_decode_member(
      rest,
      decoder,
      limit - total,
      cancelled,
    ) catch {
      GzipError(OutputLimitExceeded(limit=_, observed~), message) =>
        raise GzipError(
          OutputLimitExceeded(
            limit=limit.to_uint64(),
            observed=total.to_uint64() + observed,
          ),
          message,
        )
      error => raise error
    }
    total += payload.length()
    // The usual file is one member and nothing else: its payload is the
    // result, with no joining buffer to copy it through.
    if first_member && next.is_empty() {
      return payload
    }
    if cancelled is Some(_) {
      let mut start = 0
      while start < payload.length() {
        check_cancelled(cancelled)
        let end = start + (payload.length() - start).min(4096)
        out.write_bytesview(payload[start:end])
        start = end
      }
    } else {
      out.write_bytesview(payload)
    }
    rest = next
    first_member = false
  }
  check_cancelled(cancelled)
  out.to_bytes()
}
