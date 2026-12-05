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
const DECODER_INVALID_CODE : Int32 = -1

///|
/// Decompress an LZW stream encoded with the given bit packing `order` and
/// literal code width `lit_width` (in `[2, 8]`), matching Go's `compress/lzw`
/// (GIF LSB and PDF `/LZWDecode` `/EarlyChange 0` MSB formats).
///
/// Pass `max_output_bytes` to cap the decompressed output size and guard
/// against LZW decompression bombs. Raises `LzwError` if `lit_width` is out of
/// range, `max_output_bytes` is negative, the output exceeds `max_output_bytes`,
/// a code is invalid, or the stream ends before an EOF code.
pub fn decompress(
  input : BytesView,
  order~ : Order,
  lit_width~ : Int32,
  max_output_bytes? : Int32,
) -> Bytes raise LzwError {
  guard lit_width >= MIN_LIT_WIDTH && lit_width <= MAX_LIT_WIDTH else {
    raise LzwError(InvalidLitWidth(lit_width))
  }
  let max_limit = match max_output_bytes {
    Some(limit) => {
      guard limit >= 0 else { raise LzwError(InvalidMaxOutputBytes(limit)) }
      limit.min(MAX_OUTPUT_CAP)
    }
    None => MAX_OUTPUT_CAP
  }
  let src = input.data()
  let start = input.start_offset()
  let end = start + input.length()
  match order {
    Lsb => decompress_lsb(src, start, end, lit_width, max_limit)
    Msb => decompress_msb(src, start, end, lit_width, max_limit)
  }
}

///|
fn initial_decode_cap(input_len : Int32, max_limit : Int32) -> Int32 {
  if max_limit == 0 {
    0
  } else {
    let est = if input_len > 1 << 19 {
      1 << 20
    } else {
      (input_len * 2).max(64)
    }
    est.min(max_limit)
  }
}

///|
fn decompress_lsb(
  src : Bytes,
  start : Int32,
  end : Int32,
  lit_width : Int32,
  max_limit : Int32,
) -> Bytes raise LzwError {
  let clear = 1 << lit_width
  let eof = clear + 1
  let mut width = lit_width + 1
  let mut hi = eof
  let mut overflow = 1 << width
  let mut last = DECODER_INVALID_CODE
  let mut last_first : Byte = b'\x00'
  let mut pos = start
  let mut bits : UInt32 = 0U
  let mut n_bits : Int32 = 0
  let prefix = FixedArray::make(MAX_TABLE_SIZE, 0)
  let suffix = FixedArray::make(MAX_TABLE_SIZE, b'\x00')
  let stack = FixedArray::make(MAX_TABLE_SIZE, b'\x00')
  let out = ByteBuf::new(initial_decode_cap(end - start, max_limit))
  while true {
    while n_bits < width {
      if pos >= end {
        raise LzwError(UnexpectedEof)
      }
      bits = bits | (src.unsafe_get(pos).to_uint() << n_bits)
      pos += 1
      n_bits += 8
    }
    let code = (bits & ((1U << width) - 1U)).reinterpret_as_int()
    bits = bits >> width
    n_bits -= width
    if code < clear {
      let b = code.to_byte()
      let out_len = out.len
      if out_len >= max_limit {
        raise LzwError(OutputLimitExceeded(limit=max_limit))
      }
      if out_len == out.data.length() {
        out.grow_capped(out_len + 1, max_limit)
      }
      out.data.unsafe_set(out_len, b)
      out.len = out_len + 1
      if last != DECODER_INVALID_CODE {
        suffix.unsafe_set(hi, b)
        prefix.unsafe_set(hi, last)
      }
      last_first = b
    } else if code == clear {
      width = lit_width + 1
      hi = eof
      overflow = 1 << width
      last = DECODER_INVALID_CODE
      continue
    } else if code == eof {
      break
    } else if code <= hi {
      let mut c = code
      let mut sp = MAX_TABLE_SIZE
      if code == hi && last != DECODER_INVALID_CODE {
        sp -= 1
        stack.unsafe_set(sp, last_first)
        c = last
      }
      while c >= clear {
        sp -= 1
        stack.unsafe_set(sp, suffix.unsafe_get(c))
        c = prefix.unsafe_get(c)
      }
      let head = c.to_byte()
      sp -= 1
      stack.unsafe_set(sp, head)
      let str_len = MAX_TABLE_SIZE - sp
      let out_len = out.len
      if str_len > max_limit - out_len {
        raise LzwError(OutputLimitExceeded(limit=max_limit))
      }
      let needed = out_len + str_len
      if needed > out.data.length() {
        out.grow_capped(needed, max_limit)
      }
      FixedArray::unsafe_blit(out.data, out_len, stack, sp, str_len)
      out.len = needed
      if last != DECODER_INVALID_CODE {
        suffix.unsafe_set(hi, head)
        prefix.unsafe_set(hi, last)
      }
      last_first = head
    } else {
      raise LzwError(InvalidCode(code))
    }
    last = code
    hi += 1
    if hi >= overflow {
      if width == MAX_WIDTH {
        last = DECODER_INVALID_CODE
        hi = MAX_CODE
      } else {
        width += 1
        overflow = 1 << width
      }
    }
  }
  out.to_bytes()
}

///|
fn decompress_msb(
  src : Bytes,
  start : Int32,
  end : Int32,
  lit_width : Int32,
  max_limit : Int32,
) -> Bytes raise LzwError {
  let clear = 1 << lit_width
  let eof = clear + 1
  let mut width = lit_width + 1
  let mut hi = eof
  let mut overflow = 1 << width
  let mut last = DECODER_INVALID_CODE
  let mut last_first : Byte = b'\x00'
  let mut pos = start
  let mut bits : UInt32 = 0U
  let mut n_bits : Int32 = 0
  let prefix = FixedArray::make(MAX_TABLE_SIZE, 0)
  let suffix = FixedArray::make(MAX_TABLE_SIZE, b'\x00')
  let stack = FixedArray::make(MAX_TABLE_SIZE, b'\x00')
  let out = ByteBuf::new(initial_decode_cap(end - start, max_limit))
  while true {
    while n_bits < width {
      if pos >= end {
        raise LzwError(UnexpectedEof)
      }
      bits = bits | (src.unsafe_get(pos).to_uint() << (24 - n_bits))
      pos += 1
      n_bits += 8
    }
    let code = (bits >> (32 - width)).reinterpret_as_int()
    bits = bits << width
    n_bits -= width
    if code < clear {
      let b = code.to_byte()
      let out_len = out.len
      if out_len >= max_limit {
        raise LzwError(OutputLimitExceeded(limit=max_limit))
      }
      if out_len == out.data.length() {
        out.grow_capped(out_len + 1, max_limit)
      }
      out.data.unsafe_set(out_len, b)
      out.len = out_len + 1
      if last != DECODER_INVALID_CODE {
        suffix.unsafe_set(hi, b)
        prefix.unsafe_set(hi, last)
      }
      last_first = b
    } else if code == clear {
      width = lit_width + 1
      hi = eof
      overflow = 1 << width
      last = DECODER_INVALID_CODE
      continue
    } else if code == eof {
      break
    } else if code <= hi {
      let mut c = code
      let mut sp = MAX_TABLE_SIZE
      if code == hi && last != DECODER_INVALID_CODE {
        sp -= 1
        stack.unsafe_set(sp, last_first)
        c = last
      }
      while c >= clear {
        sp -= 1
        stack.unsafe_set(sp, suffix.unsafe_get(c))
        c = prefix.unsafe_get(c)
      }
      let head = c.to_byte()
      sp -= 1
      stack.unsafe_set(sp, head)
      let str_len = MAX_TABLE_SIZE - sp
      let out_len = out.len
      if str_len > max_limit - out_len {
        raise LzwError(OutputLimitExceeded(limit=max_limit))
      }
      let needed = out_len + str_len
      if needed > out.data.length() {
        out.grow_capped(needed, max_limit)
      }
      FixedArray::unsafe_blit(out.data, out_len, stack, sp, str_len)
      out.len = needed
      if last != DECODER_INVALID_CODE {
        suffix.unsafe_set(hi, head)
        prefix.unsafe_set(hi, last)
      }
      last_first = head
    } else {
      raise LzwError(InvalidCode(code))
    }
    last = code
    hi += 1
    if hi >= overflow {
      if width == MAX_WIDTH {
        last = DECODER_INVALID_CODE
        hi = MAX_CODE
      } else {
        width += 1
        overflow = 1 << width
      }
    }
  }
  out.to_bytes()
}
