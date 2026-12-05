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
let whitespace_chars : Array[Char] = [' ', '\n', '\r', '\t']

///|
fn wrap_index(value : Int32, modulus : Int32) -> Int32 {
  let r = value % modulus
  if r < 0 {
    r + modulus
  } else {
    r
  }
}

///|
fn splice(
  text : String,
  edits : Array[(Int32, Int32)],
  alphabet : Array[Char],
) -> String {
  let chars = text.to_array()
  for edit in edits {
    let (position, choice) = edit
    chars.insert(
      wrap_index(position, chars.length() + 1),
      alphabet[wrap_index(choice, alphabet.length())],
    )
  }
  String::from_array(chars)
}

///|
test "encode then decode is the identity (standard)" {
  @quickcheck.check((input : (Bytes, Bool)) => {
    let (bytes, padding) = input
    @base32.decode(@base32.encode(bytes, padding~)) == bytes
  })
}

///|
test "encode then decode is the identity (hex)" {
  @quickcheck.check((input : (Bytes, Bool)) => {
    let (bytes, padding) = input
    @base32.decode(@base32.encode(bytes, padding~, hex=true), hex=true) == bytes
  })
}

///|
test "whitespace anywhere survives the round trip" {
  @quickcheck.check((input : (Bytes, Array[(Int32, Int32)], Bool, Bool)) => {
    let (bytes, edits, padding, hex) = input
    let text = splice(
      @base32.encode(bytes, padding~, hex~),
      edits,
      whitespace_chars,
    )
    @base32.decode(text, ignore_whitespace=true, hex~) == bytes
  })
}
