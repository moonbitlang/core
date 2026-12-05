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
const HASH_TABLE_SIZE : Int32 = 4 * MAX_TABLE_SIZE

///|
const HASH_TABLE_MASK : Int32 = HASH_TABLE_SIZE - 1

///|
const HASH_TABLE_MASK_U : UInt32 = 0x3FFFU

///|
const MAX_CODE_U : UInt32 = 0xFFFU

///|
const INVALID_ENTRY : UInt32 = 0U

///|
/// Compress `input` using variable-width LZW (up to 12-bit codes) with the
/// given bit packing `order` and literal code width `lit_width`.
///
/// `lit_width` must be in `[2, 8]`, and when `lit_width < 8` every input byte
/// must be strictly less than `1 << lit_width`. The emitted stream starts with
/// a clear code (`1 << lit_width`) and ends with an EOF code (`clear + 1`),
/// matching Go's `compress/lzw` (GIF LSB and PDF `/LZWDecode` `/EarlyChange 0`
/// MSB formats).
pub fn compress(
  input : BytesView,
  order~ : Order,
  lit_width~ : Int32,
) -> Bytes raise LzwError {
  guard lit_width >= MIN_LIT_WIDTH && lit_width <= MAX_LIT_WIDTH else {
    raise LzwError(InvalidLitWidth(lit_width))
  }
  let src = input.data()
  let start = input.start_offset()
  let len = input.length()
  let end = start + len
  if lit_width < MAX_LIT_WIDTH {
    let max_lit = (1 << lit_width) - 1
    for i = start; i < end; i = i + 1 {
      let b = src.unsafe_get(i)
      if b.to_int() > max_lit {
        raise LzwError(InputByteOutOfRange(byte=b, lit_width~))
      }
    }
  }
  match order {
    Lsb => compress_lsb(src, start, end, lit_width)
    Msb => compress_msb(src, start, end, lit_width)
  }
}

///|
fn compress_lsb(
  src : Bytes,
  start : Int32,
  end : Int32,
  lit_width : Int32,
) -> Bytes raise LzwError {
  let len = end - start
  let clear = 1U << lit_width
  let eof = clear + 1U
  let mut width = lit_width + 1
  let mut bits : UInt32 = 0U
  let mut n_bits : Int32 = 0
  if len == 0 {
    let out = ByteBuf::new(4)
    bits = bits | (clear << n_bits)
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits & 0xFFU).to_byte())
      bits = bits >> 8
      n_bits -= 8
    }
    bits = bits | (eof << n_bits)
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits & 0xFFU).to_byte())
      bits = bits >> 8
      n_bits -= 8
    }
    if n_bits > 0 {
      out.write_byte((bits & 0xFFU).to_byte())
    }
    return out.to_bytes()
  }
  let init_cap = (len / 2 + 16).max(32).min(1 << 20)
  let out = ByteBuf::new(init_cap)
  let table = FixedArray::make(HASH_TABLE_SIZE, INVALID_ENTRY)
  let mut hi = eof
  let mut overflow = clear << 1
  // Emit initial clear code.
  bits = clear
  n_bits = width
  while n_bits >= 8 {
    out.write_byte((bits & 0xFFU).to_byte())
    bits = bits >> 8
    n_bits -= 8
  }
  let mut code = src.unsafe_get(start).to_uint()
  for i = start + 1; i < end; i = i + 1 {
    let literal = src.unsafe_get(i).to_uint()
    let key = (code << 8) | literal
    let mut h = (((key >> 12) ^ key) & HASH_TABLE_MASK_U).reinterpret_as_int()
    let mut found = false
    while true {
      let t = table.unsafe_get(h)
      if t == INVALID_ENTRY {
        break
      }
      if t >> 12 == key {
        code = t & MAX_CODE_U
        found = true
        break
      }
      h = (h + 1) & HASH_TABLE_MASK
    }
    if found {
      continue
    }
    // Emit current code.
    bits = bits | (code << n_bits)
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits & 0xFFU).to_byte())
      bits = bits >> 8
      n_bits -= 8
    }
    code = literal
    hi += 1U
    if hi == overflow {
      width += 1
      overflow = overflow << 1
    }
    if hi == MAX_CODE_U {
      bits = bits | (clear << n_bits)
      n_bits += width
      while n_bits >= 8 {
        out.write_byte((bits & 0xFFU).to_byte())
        bits = bits >> 8
        n_bits -= 8
      }
      width = lit_width + 1
      hi = eof
      overflow = clear << 1
      table.fill(INVALID_ENTRY)
    } else {
      table.unsafe_set(h, (key << 12) | hi)
    }
  }
  // Emit final code, then advance hi/width (and emit clear if table filled)
  // so EOF is written at the exact width expected by the decoder.
  bits = bits | (code << n_bits)
  n_bits += width
  while n_bits >= 8 {
    out.write_byte((bits & 0xFFU).to_byte())
    bits = bits >> 8
    n_bits -= 8
  }
  hi += 1U
  if hi == overflow {
    width += 1
    overflow = overflow << 1
  }
  if hi == MAX_CODE_U {
    bits = bits | (clear << n_bits)
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits & 0xFFU).to_byte())
      bits = bits >> 8
      n_bits -= 8
    }
    width = lit_width + 1
  }
  // Emit EOF code and flush remaining bits.
  bits = bits | (eof << n_bits)
  n_bits += width
  while n_bits >= 8 {
    out.write_byte((bits & 0xFFU).to_byte())
    bits = bits >> 8
    n_bits -= 8
  }
  if n_bits > 0 {
    out.write_byte((bits & 0xFFU).to_byte())
  }
  out.to_bytes()
}

///|
fn compress_msb(
  src : Bytes,
  start : Int32,
  end : Int32,
  lit_width : Int32,
) -> Bytes raise LzwError {
  let len = end - start
  let clear = 1U << lit_width
  let eof = clear + 1U
  let mut width = lit_width + 1
  let mut bits : UInt32 = 0U
  let mut n_bits : Int32 = 0
  if len == 0 {
    let out = ByteBuf::new(4)
    bits = bits | (clear << (32 - width - n_bits))
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits >> 24).to_byte())
      bits = bits << 8
      n_bits -= 8
    }
    bits = bits | (eof << (32 - width - n_bits))
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits >> 24).to_byte())
      bits = bits << 8
      n_bits -= 8
    }
    if n_bits > 0 {
      out.write_byte((bits >> 24).to_byte())
    }
    return out.to_bytes()
  }
  let init_cap = (len / 2 + 16).max(32).min(1 << 20)
  let out = ByteBuf::new(init_cap)
  let table = FixedArray::make(HASH_TABLE_SIZE, INVALID_ENTRY)
  let mut hi = eof
  let mut overflow = clear << 1
  // Emit initial clear code.
  bits = clear << (32 - width)
  n_bits = width
  while n_bits >= 8 {
    out.write_byte((bits >> 24).to_byte())
    bits = bits << 8
    n_bits -= 8
  }
  let mut code = src.unsafe_get(start).to_uint()
  for i = start + 1; i < end; i = i + 1 {
    let literal = src.unsafe_get(i).to_uint()
    let key = (code << 8) | literal
    let mut h = (((key >> 12) ^ key) & HASH_TABLE_MASK_U).reinterpret_as_int()
    let mut found = false
    while true {
      let t = table.unsafe_get(h)
      if t == INVALID_ENTRY {
        break
      }
      if t >> 12 == key {
        code = t & MAX_CODE_U
        found = true
        break
      }
      h = (h + 1) & HASH_TABLE_MASK
    }
    if found {
      continue
    }
    // Emit current code.
    bits = bits | (code << (32 - width - n_bits))
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits >> 24).to_byte())
      bits = bits << 8
      n_bits -= 8
    }
    code = literal
    hi += 1U
    if hi == overflow {
      width += 1
      overflow = overflow << 1
    }
    if hi == MAX_CODE_U {
      bits = bits | (clear << (32 - width - n_bits))
      n_bits += width
      while n_bits >= 8 {
        out.write_byte((bits >> 24).to_byte())
        bits = bits << 8
        n_bits -= 8
      }
      width = lit_width + 1
      hi = eof
      overflow = clear << 1
      table.fill(INVALID_ENTRY)
    } else {
      table.unsafe_set(h, (key << 12) | hi)
    }
  }
  // Emit final code, then advance hi/width (and emit clear if table filled)
  // so EOF is written at the exact width expected by the decoder.
  bits = bits | (code << (32 - width - n_bits))
  n_bits += width
  while n_bits >= 8 {
    out.write_byte((bits >> 24).to_byte())
    bits = bits << 8
    n_bits -= 8
  }
  hi += 1U
  if hi == overflow {
    width += 1
    overflow = overflow << 1
  }
  if hi == MAX_CODE_U {
    bits = bits | (clear << (32 - width - n_bits))
    n_bits += width
    while n_bits >= 8 {
      out.write_byte((bits >> 24).to_byte())
      bits = bits << 8
      n_bits -= 8
    }
    width = lit_width + 1
  }
  // Emit EOF code and flush remaining bits.
  bits = bits | (eof << (32 - width - n_bits))
  n_bits += width
  while n_bits >= 8 {
    out.write_byte((bits >> 24).to_byte())
    bits = bits << 8
    n_bits -= 8
  }
  if n_bits > 0 {
    out.write_byte((bits >> 24).to_byte())
  }
  out.to_bytes()
}
