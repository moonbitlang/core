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
/// Bit packing order for an LZW code stream.
#derive(Eq, @debug.Debug)
pub(all) enum Order {
  /// Least Significant Bits first, as used in the GIF file format.
  Lsb
  /// Most Significant Bits first, as used by Go's `compress/lzw` MSB mode and
  /// PDF `/LZWDecode` with `/EarlyChange 0` (`lit_width=8`). Default PDF
  /// (`/EarlyChange 1`) and TIFF use an incompatible early-change width
  /// increment rule.
  Msb
}

///|
/// Internal classification of an LZW compression or decompression failure.
#derive(@debug.Debug)
priv enum ErrorKind {
  InvalidLitWidth(Int32)
  InputByteOutOfRange(byte~ : Byte, lit_width~ : Int32)
  InvalidMaxOutputBytes(Int32)
  UnexpectedEof
  InvalidCode(Int32)
  OutputLimitExceeded(limit~ : Int32)
  CompressedOutputOverflow
}

///|
/// Error raised when LZW arguments are invalid or a compressed stream is malformed.
#derive(@debug.Debug)
suberror LzwError {
  LzwError(ErrorKind)
}

///|
pub impl Show for LzwError with fn output(self, logger) {
  let LzwError(kind) = self
  match kind {
    InvalidLitWidth(w) =>
      logger.write_string("lzw: lit_width \{w} out of range [2, 8]")
    InputByteOutOfRange(byte~, lit_width~) =>
      logger.write_string(
        "lzw: input byte \{byte.to_int()} out of range for lit_width \{lit_width}",
      )
    InvalidMaxOutputBytes(limit) =>
      logger.write_string("lzw: max_output_bytes \{limit} must be non-negative")
    UnexpectedEof => logger.write_string("lzw: unexpected EOF")
    InvalidCode(code) => logger.write_string("lzw: invalid code \{code}")
    OutputLimitExceeded(limit~) =>
      logger.write_string(
        "lzw: decompressed output exceeds limit of \{limit} bytes",
      )
    CompressedOutputOverflow =>
      logger.write_string("lzw: compressed output exceeds maximum Bytes length")
  }
}

///|
const MIN_LIT_WIDTH : Int32 = 2

///|
const MAX_LIT_WIDTH : Int32 = 8

///|
const MAX_WIDTH : Int32 = 12

///|
const MAX_TABLE_SIZE : Int32 = 1 << 12

///|
const MAX_CODE : Int32 = MAX_TABLE_SIZE - 1

///|
/// Maximum single-buffer byte capacity safe on Wasm targets: comfortably below
/// both linear-memory Wasm TLSF's 1,073,741,820-byte request limit (including
/// header overhead) and V8 Wasm-GC's 1,073,741,799-byte `array.new` limit.
#cfg(any(target="wasm", target="wasm-gc"))
const MAX_OUTPUT_CAP : Int32 = 0x3FFF_FF00

///|
/// Maximum single-buffer byte capacity on native and JS targets.
#cfg(not(any(target="wasm", target="wasm-gc")))
const MAX_OUTPUT_CAP : Int32 = 0x7FFF_FFFF

///|
/// Internal growable byte buffer with zero dependencies beyond `builtin`.
priv struct ByteBuf {
  mut data : FixedArray[Byte]
  mut len : Int32
}

///|
fn ByteBuf::new(capacity : Int32) -> ByteBuf {
  { data: FixedArray::make(capacity, b'\x00'), len: 0, }
}

///|
fn next_buf_capacity(
  current : Int32,
  required : Int32,
  max_cap : Int32,
) -> Int32 {
  let half_max = max_cap / 2
  let mut cap = current.max(64).min(max_cap)
  while cap < required {
    if cap > half_max {
      cap = max_cap
      break
    }
    cap = cap * 2
  }
  cap
}

///|
#inline(never)
fn ByteBuf::grow_capped(
  self : ByteBuf,
  required : Int32,
  max_cap : Int32,
) -> Unit {
  let cap = next_buf_capacity(self.data.length(), required, max_cap)
  self.data = FixedArray::make_and_blit(
    self.data,
    allocate_len=cap,
    init=b'\x00',
    len=self.len,
  )
}

///|
fn ByteBuf::write_byte(self : ByteBuf, b : Byte) -> Unit raise LzwError {
  let pos = self.len
  if pos >= MAX_OUTPUT_CAP {
    raise LzwError(CompressedOutputOverflow)
  }
  if pos == self.data.length() {
    self.grow_capped(pos + 1, MAX_OUTPUT_CAP)
  }
  self.data.unsafe_set(pos, b)
  self.len = pos + 1
}

///|
fn ByteBuf::to_bytes(self : ByteBuf) -> Bytes {
  if self.len == 0 {
    b""
  } else {
    Bytes::from_array(self.data[0:self.len])
  }
}
