// Copyright 2027 International Digital Economy Academy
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
test "create buffer from bytes" {
  let bytes = b"1\x002\x003\x00"
  let buf = @buffer.from_bytes(bytes)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"1\x002\x003\x00"
    ),
  )
}

///|
test "create buffer from array" {
  let arr : ReadOnlyArray[Byte] = [b'4', b'\x00', b'5', b'\x00', b'6', b'\x00']
  let buf = @buffer.from_array(arr)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"4\x005\x006\x00"
    ),
  )
}

///|
test "create buffer from iterator" {
  let iter = [|b'5', b'\x00', b'6', b'\x00', b'7', b'\x00'|]
  let buf = @buffer.from_iter(iter)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"5\x006\x007\x00"
    ),
  )
  let iter = [||]
  let buf = @buffer.from_iter(iter)
  inspect(
    buf.to_bytes(),
    content=(
      #|b""
    ),
  )
  let iter = b"0\x00".iter()
  let buf = @buffer.from_iter(iter)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"0\x00"
    ),
  )
}

///|
test "length method" {
  let buf = @buffer.Buffer(capacity=100)
  inspect(buf.length(), content="0")
  buf.write_string_utf16le("Test")
  inspect(buf.length(), content="8")
}

///|
test "is_empty method" {
  let buf = @buffer.Buffer(capacity=100)
  inspect(buf.is_empty(), content="true")
  buf.write_string_utf16le("Test")
  inspect(buf.is_empty(), content="false")
}

///|
test "expect method with matching content" {
  let buf = @buffer.Buffer(capacity=100)
  buf.write_string_utf16le("Test")
  inspect(
    buf.to_bytes(),
    content=(
      #|b"T\x00e\x00s\x00t\x00"
    ),
  )
}

///|
test "buffer grows beyond its initial capacity" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_string_utf16le(
    "This is a test string that is longer than the initial capacity",
  )
  assert_true(buf.to_bytes().length() >= 60)
}

///|
test "write UTF-16LE string view" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_string_utf16le("Hello, World!"[7:12])
  inspect(
    buf.to_bytes(),
    content=(
      #|b"W\x00o\x00r\x00l\x00d\x00"
    ),
  )
}

///|
test "write_byte method" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_byte(b'A')
  buf.write_byte(b'\x00')
  inspect(
    buf.to_bytes(),
    content=(
      #|b"A\x00"
    ),
  )
}

///|
test "write_utf8 method" {
  let buf = @buffer.Buffer()
  buf.write_utf8(42)
  buf.write_utf8('!')
  buf.write_utf8("hi"[:])
  inspect(
    buf.contents(),
    content=(
      #|b"42!hi"
    ),
  )
}

///|
test "to_bytes method" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_string_utf16le("Test")
  let bytes = buf.to_bytes()
  inspect(bytes.length(), content="8") // Each character in "Test" is 2 bytes
}

///|
test "write_bytesview accepts whole bytes" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_bytesview(b"1\x002\x003\x004\x00")
  buf.write_bytesview(b"5\x006\x007\x008\x00")
  inspect(
    buf.to_bytes(),
    content=(
      #|b"1\x002\x003\x004\x005\x006\x007\x008\x00"
    ),
  )
}

///|
test "write_uint64_le method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_uint64_le(0xdeadbeefaabbccdd)
  buf.write_uint64_le(0xfacefeedaabbccdd)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xdd\xcc\xbb\xaa\xef\xbe\xad\xde\xdd\xcc\xbb\xaa\xed\xfe\xce\xfa"
    ),
  )
}

///|
test "write_uint64_be method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_uint64_be(0xdeadbeefaabbccdd)
  buf.write_uint64_be(0xfacefeedaabbccdd)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xde\xad\xbe\xef\xaa\xbb\xcc\xdd\xfa\xce\xfe\xed\xaa\xbb\xcc\xdd"
    ),
  )
}

///|
test "write_int64_le method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_int64_le(-2)
  buf.write_int64_le(0xdeadbeeffacefeed)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xfe\xff\xff\xff\xff\xff\xff\xff\xed\xfe\xce\xfa\xef\xbe\xad\xde"
    ),
  )
}

///|
test "write_int64_be method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_int64_be(-2)
  buf.write_int64_be(0xdeadbeef)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xff\xff\xff\xff\xff\xff\xff\xfe\x00\x00\x00\x00\xde\xad\xbe\xef"
    ),
  )
}

///|
test "write_uint_le method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_uint_le(0xdeadbeef)
  buf.write_uint_le(0xdeadc0de)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xef\xbe\xad\xde\xde\xc0\xad\xde"
    ),
  )
}

///|
test "write_uint_be method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_uint_be(0xdeadbeef)
  buf.write_uint_be(0xdeadc0de)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xde\xad\xbe\xef\xde\xad\xc0\xde"
    ),
  )
}

///|
test "write_int_le method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_int_le(-2)
  buf.write_int_le(0xdeadbeef)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xfe\xff\xff\xff\xef\xbe\xad\xde"
    ),
  )
}

///|
test "write_int_be method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_int_be(-2)
  buf.write_int_be(0xdeadbeef)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xff\xff\xff\xfe\xde\xad\xbe\xef"
    ),
  )
}

///|
test "write_string_utf16be and view" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_string_utf16be("AZ")
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\x00A\x00Z"
    ),
  )
  inspect(buf.view().length(), content="4")
}

///|
#panic
test "Buffer::write_char_utf8 out of range" {
  let buf = @buffer.Buffer()
  buf.write_char_utf8((0x110000).unsafe_to_char())
}

///|
#panic
test "Buffer::write_char_utf16le out of range" {
  let buf = @buffer.Buffer()
  buf.write_char_utf16le((0x110000).unsafe_to_char())
}

///|
#panic
test "Buffer::write_char_utf16be out of range" {
  let buf = @buffer.Buffer()
  buf.write_char_utf16be((0x110000).unsafe_to_char())
}

///|
test "write_double_le method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_double_le(-2)
  buf.write_double_le(3.14)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\x00\x00\x00\x00\x00\x00\x00\xc0\x1f\x85\xebQ\xb8\x1e\x09@"
    ),
  )
}

///|
test "write_double_be method" {
  let buf = @buffer.Buffer(capacity=16)
  buf.write_double_be(-2)
  buf.write_double_be(3.14)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xc0\x00\x00\x00\x00\x00\x00\x00@\x09\x1e\xb8Q\xeb\x85\x1f"
    ),
  )
}

///|
test "write_float_le method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_float_le(-2)
  buf.write_float_le(3.14)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\x00\x00\x00\xc0\xc3\xf5H@"
    ),
  )
}

///|
test "write_float_be method" {
  let buf = @buffer.Buffer(capacity=8)
  buf.write_float_be(-2)
  buf.write_float_be(3.14)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xc0\x00\x00\x00@H\xf5\xc3"
    ),
  )
}

///|
test "write_iter" {
  let bytes = b"hello"
  let buf = @buffer.Buffer()
  buf.write_iter(bytes.iter())
  inspect(
    buf.contents(),
    content=(
      #|b"hello"
    ),
  )
  let bytes_view = bytes[1:3]
  buf.write_iter(bytes_view.iter())
  inspect(
    buf.contents(),
    content=(
      #|b"helloel"
    ),
  )
}

///|
test "write_bytesview accepts a slice" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_bytesview(b"Test"[1:3])
  inspect(
    buf.contents(),
    content=(
      #|b"es"
    ),
  )
}

///|
test "write_stringview" {
  let buf = @buffer.Buffer()
  buf.write_string_utf16le("hello"[1:3])
  inspect(
    buf.contents(),
    content=(
      #|b"e\x00l\x00"
    ),
  )
}

///|
test "write_char_utf8" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_char_utf8('A')
  buf.write_char_utf8('α')
  buf.write_char_utf8('啊')
  buf.write_char_utf8('😦')
  inspect(
    buf.to_bytes(),
    content=(
      #|b"A\xce\xb1\xe5\x95\x8a\xf0\x9f\x98\xa6"
    ),
  )
}

///|
test "write_char_utf16le" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_char_utf16le('A')
  buf.write_char_utf16le('α')
  buf.write_char_utf16le('啊')
  buf.write_char_utf16le('😦')
  inspect(
    buf.to_bytes(),
    content=(
      #|b"A\x00\xb1\x03JU=\xd8&\xde"
    ),
  )
}

///|
test "write_char_utf16be" {
  let buf = @buffer.Buffer(capacity=10)
  buf.write_char_utf16be('A')
  buf.write_char_utf16be('α')
  buf.write_char_utf16be('啊')
  buf.write_char_utf16be('😦')
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\x00A\x03\xb1UJ\xd8=\xde&"
    ),
  )
}

///|
const BOM : Char = '\u{FEFF}'

///|
test "write_bom_utf8" {
  let buf = @buffer.Buffer()
  buf.write_char_utf8(BOM)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xef\xbb\xbf"
    ),
  )
}

///|
test "write_bom_utf16le" {
  let buf = @buffer.Buffer()
  buf.write_char_utf16le(BOM)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xff\xfe"
    ),
  )
}

///|
test "write_bom_utf16be" {
  let buf = @buffer.Buffer()
  buf.write_char_utf16be(BOM)
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xfe\xff"
    ),
  )
}

///|
test "write_uint16_le method" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_uint16_le(Int32::to_uint16(0x1234))
  buf.write_uint16_le(Int32::to_uint16(0xabcd))
  inspect(
    buf.to_bytes(),
    content=(
      #|b"4\x12\xcd\xab"
    ),
  )
}

///|
test "write_uint16_be method" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_uint16_be(Int32::to_uint16(0x1234))
  buf.write_uint16_be(Int32::to_uint16(0xabcd))
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\x124\xab\xcd"
    ),
  )
}

///|
test "write_int16_le method" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_int16_le(Int16(-2))
  buf.write_int16_le(Int16(0x1234))
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xfe\xff4\x12"
    ),
  )
}

///|
test "write_int16_be method" {
  let buf = @buffer.Buffer(capacity=4)
  buf.write_int16_be(Int16(-2))
  buf.write_int16_be(Int16(0x1234))
  inspect(
    buf.to_bytes(),
    content=(
      #|b"\xff\xfe\x124"
    ),
  )
}

///|
test "Buffer capacity zero grows" {
  let buf = @buffer.Buffer(capacity=0)
  inspect(buf.is_empty(), content="true")
  buf.write_string_utf16le("hi")
  inspect(buf.length(), content="4")
}

///|
#panic
test "Buffer constructor negative capacity" {
  ignore(@buffer.Buffer(capacity=-1))
}
