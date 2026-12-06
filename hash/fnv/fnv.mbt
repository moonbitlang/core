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
const OFFSET32 : UInt32 = 2166136261U

///|
const PRIME32 : UInt32 = 16777619U

///|
const OFFSET64 : UInt64 = 14695981039346656037UL

///|
const PRIME64 : UInt64 = 1099511628211UL

///|
/// Incremental 32-bit FNV-1a hash accumulator.
struct Fnv32a {
  mut state : UInt32
}

///|
/// Create a fresh 32-bit FNV-1a accumulator.
pub fn Fnv32a::Fnv32a() -> Fnv32a {
  { state: OFFSET32, }
}

///|
fn fnv32a_update_bytes(initial : UInt32, data : BytesView) -> UInt32 {
  let bytes = data.data()
  let start = data.start_offset()
  let end = start + data.length()
  let mut h = initial
  for i in start..<end {
    // SAFETY: `i` lies in `start..<start + data.length()`, inside `bytes`.
    h = (h ^ bytes.unsafe_get(i).to_uint()) * PRIME32
  }
  h
}

///|
/// Fold `data` into the running 32-bit FNV-1a hash.
pub fn Fnv32a::update(self : Fnv32a, data : BytesView) -> Unit {
  self.state = fnv32a_update_bytes(self.state, data)
}

///|
/// Fold a single byte into the running 32-bit FNV-1a hash.
pub fn Fnv32a::update_byte(self : Fnv32a, byte : Byte) -> Unit {
  self.state = (self.state ^ byte.to_uint()) * PRIME32
}

///|
/// Return the 32-bit FNV-1a hash of everything fed so far. Non-destructive.
pub fn Fnv32a::finish(self : Fnv32a) -> UInt32 {
  self.state
}

///|
/// Compute the 32-bit FNV-1a hash of `data` in one shot.
pub fn sum32a(data : BytesView) -> UInt32 {
  fnv32a_update_bytes(OFFSET32, data)
}

///|
/// Incremental 64-bit FNV-1a hash accumulator.
struct Fnv64a {
  mut state : UInt64
}

///|
/// Create a fresh 64-bit FNV-1a accumulator.
pub fn Fnv64a::Fnv64a() -> Fnv64a {
  { state: OFFSET64, }
}

///|
fn fnv64a_update_bytes(initial : UInt64, data : BytesView) -> UInt64 {
  let bytes = data.data()
  let start = data.start_offset()
  let end = start + data.length()
  let mut h = initial
  for i in start..<end {
    // SAFETY: `i` lies in `start..<start + data.length()`, inside `bytes`.
    h = (h ^ bytes.unsafe_get(i).to_uint64()) * PRIME64
  }
  h
}

///|
/// Fold `data` into the running 64-bit FNV-1a hash.
pub fn Fnv64a::update(self : Fnv64a, data : BytesView) -> Unit {
  self.state = fnv64a_update_bytes(self.state, data)
}

///|
/// Fold a single byte into the running 64-bit FNV-1a hash.
pub fn Fnv64a::update_byte(self : Fnv64a, byte : Byte) -> Unit {
  self.state = (self.state ^ byte.to_uint64()) * PRIME64
}

///|
/// Return the 64-bit FNV-1a hash of everything fed so far. Non-destructive.
pub fn Fnv64a::finish(self : Fnv64a) -> UInt64 {
  self.state
}

///|
/// Compute the 64-bit FNV-1a hash of `data` in one shot.
pub fn sum64a(data : BytesView) -> UInt64 {
  fnv64a_update_bytes(OFFSET64, data)
}
