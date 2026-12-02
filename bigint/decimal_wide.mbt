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

// Divide-and-conquer decimal conversion for native/wasm BigInts.

///|
/// Kept boxed because `BigInt` is already a value type and stable native
/// backends cannot yet flatten nested value types.
priv struct DecimalDivisor {
  value : BigInt
  digits : Int32
}

///|
/// A leaf contains at most this many base-10^19 chunks.
const DECIMAL_LEAF_CHUNKS = 16

///|
/// Below this many binary limbs, tabulating divisors costs more than it saves.
const DECIMAL_RECURSIVE_THRESHOLD = 32

///|
/// Bit length of a normalized magnitude represented by `limbs` limbs and its
/// most significant limb. This stays wide enough even when the result exceeds
/// `Int::max_value`.
fn decimal_bit_length_from_parts(limbs : Int32, top_limb : UInt64) -> Int64 {
  if limbs == 0 {
    return 0L
  }
  limbs.to_int64() * 64L - nlz(top_limb).to_int64()
}

///|
fn decimal_bit_length(value : BigInt) -> Int64 {
  if value.is_zero() {
    return 0L
  }
  decimal_bit_length_from_parts(
    value.len,
    value.limbs.unsafe_get(value.len - 1),
  )
}

///|
/// A slight upper bound for the decimal digits in a nonzero value with `bits`
/// significant bits. All arithmetic remains wide because a native/wasm BigInt
/// can have more than `Int::max_value` significant bits.
fn decimal_digit_hint(bits : Int64) -> Int64 {
  bits / 4096L * 1234L + bits % 4096L * 1234L / 4096L + 1L
}

///|
/// Ceiling division by two without overflowing.
fn decimal_half_bits(bits : Int64) -> Int64 {
  bits / 2L + bits % 2L
}

///|
fn format_decimal(value : BigInt) -> String {
  if value.is_zero() {
    return "0"
  }
  let magnitude = { ..value, sign: Positive, }
  let digit_hint = decimal_digit_hint(decimal_bit_length(magnitude)) +
    (if value.sign == Negative { 1L } else { 0L })
  let builder = StringBuilder(
    // An oversized result cannot be preallocated through the Int-sized API;
    // let the builder grow instead of truncating the hint to a negative value.
    capacity=if digit_hint <= 2147483647L { digit_hint.to_int() } else { 0 },
  )
  if value.sign == Negative {
    builder.write_char('-')
  }
  if magnitude.len < DECIMAL_RECURSIVE_THRESHOLD {
    write_decimal_leaf(magnitude, 0, builder)
  } else {
    let table = decimal_divisor_table(magnitude)
    write_decimal(magnitude, table, table.length() - 1, 0, builder)
  }
  builder.to_string()
}

///|
/// Successive squares of 10^(19*DECIMAL_LEAF_CHUNKS), through the first power
/// whose bit length reaches half the input's. The last entry is therefore a
/// near-square-root split for the top-level conversion.
fn decimal_divisor_table(value : BigInt) -> Array[DecimalDivisor] {
  let table = []
  let mut divisor = one
  for _ in 0..<DECIMAL_LEAF_CHUNKS {
    divisor = divisor.mul_single_limb(DECIMAL_CHUNK)
  }
  let mut digits = DECIMAL_CHUNK_DIGITS * DECIMAL_LEAF_CHUNKS
  let half_bits = decimal_half_bits(decimal_bit_length(value))
  while true {
    table.push({ value: divisor, digits, })
    if decimal_bit_length(divisor) >= half_bits {
      break
    }
    divisor = divisor * divisor
    digits *= 2
  }
  table
}

///|
/// Write `value`, padding it on the left to `width` digits when nonzero.
fn write_decimal(
  value : BigInt,
  table : Array[DecimalDivisor],
  max_index : Int32,
  width : Int32,
  builder : StringBuilder,
) -> Unit {
  let mut index = max_index
  while index >= 0 && table[index].value.cmp_mag(value) > 0 {
    index -= 1
  }
  if index < 0 {
    write_decimal_leaf(value, width, builder)
    return
  }
  let divisor = table[index]
  let (quotient, remainder) = if value.cmp_mag(divisor.value) == 0 {
    (one, zero)
  } else {
    value.div_mod_mag(divisor.value)
  }
  write_decimal(
    quotient,
    table,
    index,
    maximum_int(0, width - divisor.digits),
    builder,
  )
  write_decimal(remainder, table, index - 1, divisor.digits, builder)
}

///|
/// Writes `end - start` `'0'` characters (nothing when `start >= end`), shared
/// by the three decimal padding sites: the zero leaf's special width, the head
/// padding before the most significant chunk, and each lower chunk's padding.
fn write_zero_padding(
  builder : StringBuilder,
  start : Int32,
  end : Int32,
) -> Unit {
  for _ in start..<end {
    builder.write_char('0')
  }
}

///|
/// Convert a small block iteratively, padding lower recursive blocks exactly.
fn write_decimal_leaf(
  value : BigInt,
  width : Int32,
  builder : StringBuilder,
) -> Unit {
  if value.is_zero() {
    write_zero_padding(builder, 0, if width == 0 { 1 } else { width })
    return
  }
  let work = make(value.len)
  work.unsafe_blit(0, value.limbs, 0, value.len)
  let mut len = value.len
  let chunks = []
  while len > 1 || work.unsafe_get(0) != 0 {
    chunks.push(
      div_w(work, work, len, DECIMAL_CHUNK, decimal_chunk_reciprocal, 0),
    )
    len = normalize_len(work, len)
  }
  let head = chunks[chunks.length() - 1].to_string()
  let digits = head.length() + (chunks.length() - 1) * DECIMAL_CHUNK_DIGITS
  write_zero_padding(builder, digits, width)
  builder.write_string(head)
  for i in (chunks.length() - 1)>..0 {
    let chunk = chunks[i].to_string()
    write_zero_padding(builder, chunk.length(), DECIMAL_CHUNK_DIGITS)
    builder.write_string(chunk)
  }
}
