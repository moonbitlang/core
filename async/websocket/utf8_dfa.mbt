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
// Adapted to MoonBit from Orson Peters, "A Better UTF-8 Automaton"
// (https://orlp.net/blog/utf8-dfa/). See NOTICE for the original Zlib license.
// Each byte selects a word. Its low five bits after shifting by the current
// state encode the next state. Rejected states stay rejected.
let utf8_dfa_words : ReadOnlyArray[UInt32] = ReadOnlyArray::makei(256, byte => {
  match byte {
    0x00..<=0x7f => 0xcae2bb8aU
    0x80..<=0x8f => 0xaef05f22U
    0x90..<=0x9f => 0xbff05f22U
    0xa0..<=0xbf => 0xbf905f22U
    0xc2..<=0xdf => 0xcb8dc637U
    0xe0 => 0xc6565dd9U
    0xe1..<=0xec | 0xee..<=0xef => 0xc8c7771dU
    0xed => 0xc63318ccU
    0xf0 => 0xcbbaeeebU
    0xf1..<=0xf3 => 0xc8c97725U
    0xf4 => 0xc6546551U
    _ => 0xc6318cbbU
  }
})

///|
const UTF8_DFA_ACCEPT : UInt32 = 2U

///|
const UTF8_DFA_SYNC : UInt32 = 16U

///|
fn Utf8State::dfa_offset(state : Utf8State) -> UInt32 {
  match state {
    Complete => UTF8_DFA_ACCEPT
    NeedOne => 13U
    NeedTwo => 7U
    NeedThree => 9U
    AfterE0 => 22U
    AfterED => 19U
    AfterF0 => 26U
    AfterF4 => 20U
  }
}

///|
// Multiple DFA states can differ in how many bytes have already been consumed
// while requiring exactly the same remaining continuations.
fn utf8_state_from_dfa(state : UInt32) -> Utf8State {
  match state & 31U {
    UTF8_DFA_ACCEPT => Complete
    13U | 30U | 0U => NeedOne
    7U | 15U => NeedTwo
    9U => NeedThree
    22U => AfterE0
    19U => AfterED
    26U => AfterF0
    20U => AfterF4
    _ => abort("invalid UTF-8 DFA handoff")
  }
}

///|
#inline
fn utf8_dfa_step(state : UInt32, byte : Byte) -> UInt32 {
  utf8_dfa_words.unsafe_get(byte.to_int()) >> (state.reinterpret_as_int() & 31)
}

///|
#inline
fn utf8_dfa_ok(state : UInt32) -> Bool {
  ((0x4459a285U >> (state.reinterpret_as_int() & 31)) & 1U) != 0U
}

///|
fn utf8_ascii_prefix(data : BytesView) -> Int32 {
  let len = data.length()
  if len < 16 {
    return match data {
      [u64le(word), ..] if (word & 0x8080808080808080UL) == 0UL => 8
      _ => 0
    }
  }
  for offset = 0; len - offset >= 16; {
    match data.unsafe_view(start=offset, end=len) {
      [v128le(block), ..] if @simd.i8x16_bitmask(block) == 0 =>
        continue offset + 16
      _ => break offset
    }
  } nobreak {
    offset
  }
}

///|
// Pass the offset and continuation state to the scalar scan without allocating.
#valtype
priv struct Utf8Checkpoint {
  offset : Int32
  state : Utf8State
}

///|
// Two independent 18-byte scans cover each 32-byte block. The second scan
// starts four bytes before the first ends. Its SYNC state skips continuation
// bytes until the next character. If the first scan succeeds, the overlap
// contains a character start and the second scan has synchronized by its end.
fn scan_utf8_blocks(
  data : BytesView,
  start : Int32,
  incoming : Utf8State,
) -> Utf8Checkpoint {
  let (tail, state) = for offset = start, state = incoming.dfa_offset(); data.length() -
                         offset >=
                         32; {
    let (left, right) = for i in 0..<18; left = state, right = UTF8_DFA_SYNC {
      continue utf8_dfa_step(left, data.unsafe_get(offset + i)),
        utf8_dfa_step(right, data.unsafe_get(offset + 14 + i))
    } nobreak {
      (left, right)
    }
    if !(utf8_dfa_ok(left) && utf8_dfa_ok(right)) {
      // The scalar scanner reports the first bad byte from this checkpoint.
      break (offset, state)
    }
    continue offset + 32, right
  } nobreak {
    (offset, state)
  }
  { offset: tail, state: utf8_state_from_dfa(state), }
}
