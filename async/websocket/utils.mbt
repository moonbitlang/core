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
/// Apply XOR mask to payload data
fn mask_payload(
  data : FixedArray[Byte],
  mask : BytesView,
  offset~ : Int32,
  len~ : Int32,
  mask_offset~ : Int32 = 0,
) -> Unit {
  for i in 0..<len {
    data[offset + i] = data[offset + i] ^ mask[(mask_offset + i) % 4]
  }
}

///|
const MAGIC = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

///|
/// Generate WebSocket accept key from client key using SHA-1 and base64
#warnings("-unused_error_type")
fn generate_accept_key(client_key : String) -> String raise {
  // WebSocket magic string as defined in RFC 6455
  let combined = client_key + MAGIC
  let combined_bytes = @utf8.encode(combined)

  // Use the crypto library for proper SHA-1 hashing
  let hash = @tls_util.sha1(combined_bytes)

  // Use our base64 encoding function for now
  @base64.encode(hash)
}

///|
/// Offset in the chunk of the invalid byte, or the end offset for incomplete text.
#derive(@debug.Debug)
priv suberror InvalidUtf8 {
  InvalidUtf8(Int32)
}

///|
priv enum Utf8State {
  Complete
  NeedOne
  NeedTwo
  NeedThree
  AfterE0
  AfterED
  AfterF0
  AfterF4
}

///|
/// Validate a chunk starting in the state left by the preceding chunk.
fn verify_utf8(
  data : BytesView,
  state~ : Utf8State,
  at_message_end~ : Bool = false,
) -> Utf8State raise InvalidUtf8 {
  let len = data.length()
  let checkpoint = if len >= 8 {
    let start = if state is Complete { utf8_ascii_prefix(data) } else { 0 }
    if start == len {
      return Complete
    }
    if len - start >= 32 {
      scan_utf8_blocks(data, start, state)
    } else {
      { offset: start, state, }
    }
  } else {
    { offset: 0, state, }
  }
  verify_utf8_scalar(data, checkpoint.offset, checkpoint.state, at_message_end~)
}

///|
#inline
fn verify_utf8_scalar(
  data : BytesView,
  start : Int32,
  state : Utf8State,
  at_message_end~ : Bool,
) -> Utf8State raise InvalidUtf8 {
  for i = start, state = state; i < data.length(); {
    let next = match (state, data.unsafe_get(i)) {
      (Complete, 0x00..<=0x7f) => Complete
      (Complete, 0xc2..<=0xdf) => NeedOne
      (Complete, 0xe0) => AfterE0
      (Complete, 0xe1..<=0xec | 0xee..<=0xef) => NeedTwo
      (Complete, 0xed) => AfterED
      (Complete, 0xf0) => AfterF0
      (Complete, 0xf1..<=0xf3) => NeedThree
      (Complete, 0xf4) => AfterF4
      (NeedOne, 0x80..<=0xbf) => Complete
      (NeedTwo, 0x80..<=0xbf) => NeedOne
      (NeedThree, 0x80..<=0xbf) => NeedTwo
      (AfterE0, 0xa0..<=0xbf) | (AfterED, 0x80..<=0x9f) => NeedOne
      (AfterF0, 0x90..<=0xbf) | (AfterF4, 0x80..<=0x8f) => NeedTwo
      _ => raise InvalidUtf8(i)
    }
    continue i + 1, next
  } nobreak {
    if at_message_end && !(state is Complete) {
      raise InvalidUtf8(i)
    }
    state
  }
}
