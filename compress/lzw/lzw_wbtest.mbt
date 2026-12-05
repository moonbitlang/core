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
test "next_buf_capacity geometric growth and saturation without overflow" {
  // Small max_cap below minimum 64 clamps directly to max_cap.
  inspect(next_buf_capacity(0, 10, 32), content="32")
  // Standard geometric doubling.
  inspect(next_buf_capacity(0, 1, 1000), content="64")
  inspect(next_buf_capacity(64, 65, 1000), content="128")
  // Saturation when doubling would exceed max_cap.
  inspect(next_buf_capacity(512, 513, 1000), content="1000")
  // Wasm & Wasm-GC cap (0x3FFF_FF00): growing past 512 MiB saturates safely
  // below both linear-Wasm TLSF (1,073,741,820) and V8 Wasm-GC (1,073,741,799).
  inspect(
    next_buf_capacity(0x2000_0000, 0x2000_0001, 0x3FFF_FF00),
    content="1073741568",
  )
  // Native & JS cap (0x7FFF_FFFF): growing past 1 GiB saturates at Int32::MAX
  // in one step (no overflow or quadratic copy).
  inspect(
    next_buf_capacity(0x4000_0000, 0x4000_0001, 0x7FFF_FFFF),
    content="2147483647",
  )
  inspect(
    next_buf_capacity(0x3FFF_FFFF, 0x4000_0000, 0x7FFF_FFFF),
    content="2147483646",
  )
}

///|
#cfg(any(target="wasm", target="wasm-gc"))
test "active backend MAX_OUTPUT_CAP on wasm and wasm-gc" {
  inspect(MAX_OUTPUT_CAP, content="1073741568")
  inspect(
    next_buf_capacity(0x2000_0000, 0x2000_0001, MAX_OUTPUT_CAP),
    content="1073741568",
  )
}

///|
#cfg(not(any(target="wasm", target="wasm-gc")))
test "active backend MAX_OUTPUT_CAP on native and js" {
  inspect(MAX_OUTPUT_CAP, content="2147483647")
  inspect(
    next_buf_capacity(0x2000_0000, 0x2000_0001, MAX_OUTPUT_CAP),
    content="1073741824",
  )
  inspect(
    next_buf_capacity(0x4000_0000, 0x4000_0001, MAX_OUTPUT_CAP),
    content="2147483647",
  )
}

///|
test "ByteBuf::write_byte guards against output capacity overflow" {
  let buf = ByteBuf::new(0)
  buf.len = MAX_OUTPUT_CAP
  let msg = try {
    buf.write_byte(b'\x00')
    ""
  } catch {
    err => err.to_string()
  }
  inspect(msg, content="lzw: compressed output exceeds maximum Bytes length")
}
