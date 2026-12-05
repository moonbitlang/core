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
test "decode RFC 4648 section 10 standard vectors" {
  inspect(@base32.decode(""), content="b\"\"")
  inspect(@base32.decode("MY======"), content="b\"f\"")
  inspect(@base32.decode("MZXQ===="), content="b\"fo\"")
  inspect(@base32.decode("MZXW6==="), content="b\"foo\"")
  inspect(@base32.decode("MZXW6YQ="), content="b\"foob\"")
  inspect(@base32.decode("MZXW6YTB"), content="b\"fooba\"")
  inspect(@base32.decode("MZXW6YTBOI======"), content="b\"foobar\"")
  // Unpadded
  inspect(@base32.decode("MY"), content="b\"f\"")
  inspect(@base32.decode("MZXQ"), content="b\"fo\"")
  inspect(@base32.decode("MZXW6"), content="b\"foo\"")
  inspect(@base32.decode("MZXW6YQ"), content="b\"foob\"")
  inspect(@base32.decode("MZXW6YTBOI"), content="b\"foobar\"")
}

///|
test "decode RFC 4648 section 10 extended hex vectors" {
  inspect(@base32.decode("", hex=true), content="b\"\"")
  inspect(@base32.decode("CO======", hex=true), content="b\"f\"")
  inspect(@base32.decode("CPNG====", hex=true), content="b\"fo\"")
  inspect(@base32.decode("CPNMU===", hex=true), content="b\"foo\"")
  inspect(@base32.decode("CPNMUOG=", hex=true), content="b\"foob\"")
  inspect(@base32.decode("CPNMUOJ1", hex=true), content="b\"fooba\"")
  inspect(@base32.decode("CPNMUOJ1E8======", hex=true), content="b\"foobar\"")
  // Unpadded
  inspect(@base32.decode("CO", hex=true), content="b\"f\"")
  inspect(@base32.decode("CPNG", hex=true), content="b\"fo\"")
  inspect(@base32.decode("CPNMU", hex=true), content="b\"foo\"")
  inspect(@base32.decode("CPNMUOG", hex=true), content="b\"foob\"")
  inspect(@base32.decode("CPNMUOJ1E8", hex=true), content="b\"foobar\"")
}

///|
test "decode exercises all 32 alphabet symbols" {
  let expected : Bytes = b"\x00\x44\x32\x14\xc7\x42\x54\xb6\x35\xcf\x84\x65\x3a\x56\xd7\xc6\x75\xbe\x77\xdf"
  assert_eq(@base32.decode("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"), expected)
  assert_eq(
    @base32.decode("0123456789ABCDEFGHIJKLMNOPQRSTUV", hex=true),
    expected,
  )
}

///|
test "decode with whitespace" {
  inspect(@base32.decode(" \t\r\n ", ignore_whitespace=true), content="b\"\"")
  inspect(
    @base32.decode(String::make(4096, ' '), ignore_whitespace=true),
    content="b\"\"",
  )
  inspect(
    @base32.decode(" M Z X W 6 \t = \r\n = = ", ignore_whitespace=true),
    content="b\"foo\"",
  )
  inspect(
    @base32.decode("MZXW6YTB\r\nOI======", ignore_whitespace=true),
    content="b\"foobar\"",
  )
  inspect(
    @base32.decode("CPNMU\nOJ1\tE8", ignore_whitespace=true, hex=true),
    content="b\"foobar\"",
  )
}

///|
fn is_malformed(
  text : StringView,
  ignore_whitespace~ : Bool = false,
  hex~ : Bool = false,
) -> Bool {
  try {
    ignore(@base32.decode(text, ignore_whitespace~, hex~))
    false
  } catch {
    _ => true
  }
}

///|
test "decode rejects invalid lengths and padding" {
  // Invalid unpadded lengths (1, 3, 6 mod 8)
  for
    bad in ["M", "MZX", "MZXW6Y", "MZXW6YTBM", "MZXW6YTBMZX", "MZXW6YTBMZXW6Y"] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  // Padding-only strings
  for
    bad in ["=", "==", "===", "====", "=====", "======", "=======", "========"] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  // Padding on invalid data lengths (1, 3, 6)
  for bad in ["M=======", "MZX=====", "MZXW6Y=="] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  // Wrong pad counts on valid data lengths (2, 4, 5, 7)
  for
    bad in [
      "MY=", "MY==", "MY===", "MY====", "MY=====", "MY=======", "MZXQ=", "MZXQ==",
      "MZXQ===", "MZXQ=====", "MZXW6=", "MZXW6==", "MZXW6====", "MZXW6YQ==",
    ] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  // Padding mid-stream / data after padding
  for
    bad in [
      "MY===MY=", "MY======MY======", "MY======A", "MZXQ==A=", "MZXW6===MZXW6YTB",
      "MZXW6YTB========", "MZXW6YTBMY======AAAAAAAA",
    ] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  assert_true(is_malformed("MY====== A", ignore_whitespace=true))
}

///|
test "decode rejects non-zero trailing unused bits" {
  // Standard alphabet: 2, 4, 5, 7 data chars (both padded and unpadded)
  for
    bad in [
      "MZ======", "M2======", "M3======", "MZ", "M2", "M3", "MZXR====", "MZX7====",
      "MZXR", "MZXW7===", "MZXW7", "MZXW6YR=", "MZXW6YX=", "MZXW6YR",
      // Long enough to enter the SIMD path on native/wasm
       "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZ======", "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZXR====",
      "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZXW7===", "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZXW6YR=",
      "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZ",
    ] {
    assert_true(is_malformed(bad))
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
  // Extended Hex alphabet
  for bad in ["CP======", "CP", "CPNH====", "CPNH", "CPNMV===", "CPNMUOH="] {
    assert_true(is_malformed(bad, hex=true))
    assert_true(is_malformed(bad, ignore_whitespace=true, hex=true))
  }
}

///|
test "decode enforces strict alphabets and whitespace rules" {
  // Standard rejects 0, 1, 8, 9 and lowercase
  for
    bad in [
      "00000000", "11111111", "88888888", "99999999", "mzxw6ytb", "MZXW6YTb",
    ] {
    assert_true(is_malformed(bad))
  }
  // Hex rejects W, X, Y, Z and lowercase
  for
    bad in [
      "WWWWWWWW", "XXXXXXXX", "YYYYYYYY", "ZZZZZZZZ", "cpnmuoj1", "CPNMUOj1",
    ] {
    assert_true(is_malformed(bad, hex=true))
  }
  // Whitespace rejected by default
  for
    bad in [
      " MZXW6YTB", "MZXW 6YTB", "MZXW6YTB\n", "MZXW6YTB\r\n", "MZXW6YTB\t",
    ] {
    assert_true(is_malformed(bad))
  }
  // Non-ASCII / other control whitespace rejected even when ignore_whitespace=true
  for bad in ["MZXW6YTB\u{000b}", "MZXW6YTB\u{000c}", "MZXW6YTB\u{00a0}"] {
    assert_true(is_malformed(bad, ignore_whitespace=true))
  }
}

///|
test "decode rejects non-ASCII UTF-16 code units" {
  let non_ascii_units : Array[String] = [
    "\u{0080}",
    "\u{00ff}",
    "\u{0141}",
    "\u{4e2d}",
    "\u{8041}",
    "\u{ff41}",
    "\u{ffff}",
    // Unpaired UTF-16 surrogate 0xD800
    b"\x00\xd8".to_unchecked_string(),
  ]
  for bad_char in non_ascii_units {
    // Short input (scalar path)
    assert_true(is_malformed("MZXW6YT" + bad_char))
    assert_true(is_malformed("CPNMUOJ" + bad_char, hex=true))
    // Long input (40 chars): place the non-ASCII unit in the low half of a
    // SIMD block (index 3), high half (index 11), and scalar tail (index 32).
    for
      std_bad in [
        "ABC" + bad_char + "EFGHIJKLMNOPQRSTUVWXYZ234567AAAAAAAA",
        "ABCDEFGHIJK" + bad_char + "MNOPQRSTUVWXYZ234567AAAAAAAA",
        "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567" + bad_char + "AAAAAAA",
      ] {
      assert_true(is_malformed(std_bad))
    }
    for
      hex_bad in [
        "012" + bad_char + "456789ABCDEFGHIJKLMNOPQRSTUV00000000",
        "0123456789A" + bad_char + "CDEFGHIJKLMNOPQRSTUV00000000",
        "0123456789ABCDEFGHIJKLMNOPQRSTUV" + bad_char + "0000000",
      ] {
      assert_true(is_malformed(hex_bad, hex=true))
    }
  }
}

///|
test "decode non-zero StringView offsets" {
  let encoded = "###ABCDEFGHIJKLMNOPQRSTUVWXYZ234567MZXW6YTBOI======###"
  let view = encoded[3:encoded.length() - 3]
  let decoded = @base32.decode(view)
  assert_eq(decoded, @base32.decode(view.to_owned()))
  let hex_encoded = "!!!0123456789ABCDEFGHIJKLMNOPQRSTUVCPNMUOJ1E8======!!!"
  let hex_view = hex_encoded[3:hex_encoded.length() - 3]
  assert_eq(
    @base32.decode(hex_view, hex=true),
    @base32.decode(hex_view.to_owned(), hex=true),
  )
  let ws_encoded = ">>> MZXW 6YTB\r\nOI====== <<<"
  let ws_view = ws_encoded[3:ws_encoded.length() - 3]
  inspect(
    @base32.decode(ws_view, ignore_whitespace=true),
    content="b\"foobar\"",
  )
}

///|
test "Malformed Show and Debug" {
  try {
    ignore(@base32.decode("MZ======"))
    panic()
  } catch {
    err => {
      inspect(
        err.to_string(),
        content="encoding/base32: non-zero trailing bits",
      )
      @debug.debug_inspect(
        err,
        content=(
          #|Malformed("encoding/base32: non-zero trailing bits")
        ),
      )
    }
  }
  try {
    ignore(@base32.decode("MZXW6YT$"))
    panic()
  } catch {
    err =>
      inspect(err.to_string(), content="encoding/base32: invalid character")
  }
  try {
    ignore(@base32.decode("MZX"))
    panic()
  } catch {
    err => inspect(err.to_string(), content="encoding/base32: invalid length")
  }
  try {
    ignore(@base32.decode("MY==="))
    panic()
  } catch {
    err => inspect(err.to_string(), content="encoding/base32: invalid padding")
  }
  try {
    ignore(@base32.decode("MY=A===="))
    panic()
  } catch {
    err => inspect(err.to_string(), content="encoding/base32: invalid padding")
  }
}
