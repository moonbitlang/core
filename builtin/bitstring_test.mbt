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
test "extract bit" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  for i in 0..<=(bs1.length() * 8 - 1) {
    @test.assert_eq(bs1.unsafe_extract_bit(i, 1), bs2.unsafe_extract_bit(i, 1))
  }
}

///|
test "BytesView::unsafe_extract_bit_signed" {
  let view = b"\x80"[:]
  inspect(view.unsafe_extract_bit_signed(0, 1), content="-1")
}

///|
#panic
test "ArrayView::unsafe_extract_uint_le invalid len" {
  let arr : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let view = arr[:]
  view.unsafe_extract_uint_le(0, 40) |> ignore
}

///|
#panic
test "ArrayView::unsafe_extract_uint_be invalid len" {
  let arr : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let view = arr[:]
  view.unsafe_extract_uint_be(0, 40) |> ignore
}

///|
#panic
test "ArrayView::unsafe_extract_uint64_le invalid len" {
  let arr : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let view = arr[:]
  view.unsafe_extract_uint64_le(0, 80) |> ignore
}

///|
#panic
test "ArrayView::unsafe_extract_uint64_be invalid len" {
  let arr : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let view = arr[:]
  view.unsafe_extract_uint64_be(0, 80) |> ignore
}

///|
#panic
test "BytesView::unsafe_extract_uint_le invalid len" {
  let view = b"\x01\x02\x03\x04"[:]
  view.unsafe_extract_uint_le(0, 40) |> ignore
}

///|
#panic
test "BytesView::unsafe_extract_uint_be invalid len" {
  let view = b"\x01\x02\x03\x04"[:]
  view.unsafe_extract_uint_be(0, 40) |> ignore
}

///|
#panic
test "BytesView::unsafe_extract_uint64_le invalid len" {
  let view = b"\x01\x02\x03\x04"[:]
  view.unsafe_extract_uint64_le(0, 80) |> ignore
}

///|
#panic
test "BytesView::unsafe_extract_uint64_be invalid len" {
  let view = b"\x01\x02\x03\x04"[:]
  view.unsafe_extract_uint64_be(0, 80) |> ignore
}

///|
test "extract byte" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  for i in 0..<=(bs1.length() * 8 - 8) {
    @test.assert_eq(
      bs1.unsafe_extract_byte(i, 2),
      bs2.unsafe_extract_byte(i, 2),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte(i, 3),
      bs2.unsafe_extract_byte(i, 3),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte(i, 4),
      bs2.unsafe_extract_byte(i, 4),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte(i, 5),
      bs2.unsafe_extract_byte(i, 5),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte(i, 8),
      bs2.unsafe_extract_byte(i, 8),
    )
  }
}

///|
test "extract int32" {
  let bs1 = b"\x89\xab\xcd\xef\x01\x23\x45\x67"
  let bs2 : Array[Byte] = bs1.to_array()
  for i in 0..<=(bs1.length() * 8 - 32) {
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 9),
      bs2.unsafe_extract_uint_be(i, 9),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 12),
      bs2.unsafe_extract_uint_be(i, 12),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 16),
      bs2.unsafe_extract_uint_be(i, 16),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 23),
      bs2.unsafe_extract_uint_be(i, 23),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 24),
      bs2.unsafe_extract_uint_be(i, 24),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_be(i, 32),
      bs2.unsafe_extract_uint_be(i, 32),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 9),
      bs2.unsafe_extract_uint_le(i, 9),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 12),
      bs2.unsafe_extract_uint_le(i, 12),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 16),
      bs2.unsafe_extract_uint_le(i, 16),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 23),
      bs2.unsafe_extract_uint_le(i, 23),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 24),
      bs2.unsafe_extract_uint_le(i, 24),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint_le(i, 32),
      bs2.unsafe_extract_uint_le(i, 32),
    )
  }
}

///|
test "extract int64" {
  let bs1 = b"\x89\xab\xcd\xef\x01\x23\x45\x67\x01\x23\x45\x67\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  for i in 0..<=(bs1.length() * 8 - 64) {
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 33),
      bs2.unsafe_extract_uint64_be(i, 33),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 40),
      bs2.unsafe_extract_uint64_be(i, 40),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 45),
      bs2.unsafe_extract_uint64_be(i, 45),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 48),
      bs2.unsafe_extract_uint64_be(i, 48),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 56),
      bs2.unsafe_extract_uint64_be(i, 56),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_be(i, 64),
      bs2.unsafe_extract_uint64_be(i, 64),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 33),
      bs2.unsafe_extract_uint64_le(i, 33),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 40),
      bs2.unsafe_extract_uint64_le(i, 40),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 45),
      bs2.unsafe_extract_uint64_le(i, 45),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 48),
      bs2.unsafe_extract_uint64_le(i, 48),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 56),
      bs2.unsafe_extract_uint64_le(i, 56),
    )
    @test.assert_eq(
      bs1.unsafe_extract_uint64_le(i, 64),
      bs2.unsafe_extract_uint64_le(i, 64),
    )
  }
}

///|
test "extract view" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  let nested = b"\x00\x89\xab\xcd\xef\x00"[1:5]
  fn equal(a : BytesView, b : ArrayView[Byte]) raise {
    @test.assert_eq(a.length(), b.length())
    for i in 0..<a.length() {
      @test.assert_eq(a[i], b[i])
    }
  }

  for i in 0..<=bs1.length() {
    for j in 0..<=(bs1.length() - i) {
      equal(
        bs1.unsafe_extract_bytesview(i * 8, j * 8),
        bs2.unsafe_extract_bytesview(i * 8, j * 8),
      )
      let extracted = nested.unsafe_extract_bytesview(i * 8, j * 8)
      equal(extracted, bs2.unsafe_extract_bytesview(i * 8, j * 8))
      @test.assert_eq(extracted.start_offset(), 1 + i)
    }
  }
}

///|
test "FixedArray extract bit" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  let bs3 : FixedArray[Byte] = FixedArray::from_array(bs2)
  for i in 0..<=(bs1.length() * 8 - 1) {
    @test.assert_eq(bs3.unsafe_extract_bit(i, 1), bs2.unsafe_extract_bit(i, 1))
    @test.assert_eq(bs3.unsafe_extract_bit(i, 1), bs1.unsafe_extract_bit(i, 1))
  }
}

///|
test "FixedArray extract byte" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  let bs3 : FixedArray[Byte] = FixedArray::from_array(bs2)
  for i in 0..<=(bs1.length() * 8 - 8) {
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 2),
      bs2.unsafe_extract_byte(i, 2),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 3),
      bs2.unsafe_extract_byte(i, 3),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 4),
      bs2.unsafe_extract_byte(i, 4),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 5),
      bs2.unsafe_extract_byte(i, 5),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 8),
      bs2.unsafe_extract_byte(i, 8),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 2),
      bs1.unsafe_extract_byte(i, 2),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 3),
      bs1.unsafe_extract_byte(i, 3),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 4),
      bs1.unsafe_extract_byte(i, 4),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 5),
      bs1.unsafe_extract_byte(i, 5),
    )
    @test.assert_eq(
      bs3.unsafe_extract_byte(i, 8),
      bs1.unsafe_extract_byte(i, 8),
    )
  }
}

///|
test "FixedArray extract int32" {
  let bs1 = b"\x89\xab\xcd\xef\x01\x23\x45\x67"
  let bs2 : Array[Byte] = bs1.to_array()
  let bs3 : FixedArray[Byte] = FixedArray::from_array(bs2)
  for i in 0..<=(bs1.length() * 8 - 32) {
    // Test big-endian extraction
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 9),
      bs2.unsafe_extract_uint_be(i, 9),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 12),
      bs2.unsafe_extract_uint_be(i, 12),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 16),
      bs2.unsafe_extract_uint_be(i, 16),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 23),
      bs2.unsafe_extract_uint_be(i, 23),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 24),
      bs2.unsafe_extract_uint_be(i, 24),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 32),
      bs2.unsafe_extract_uint_be(i, 32),
    )

    // Test little-endian extraction
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 9),
      bs2.unsafe_extract_uint_le(i, 9),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 12),
      bs2.unsafe_extract_uint_le(i, 12),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 16),
      bs2.unsafe_extract_uint_le(i, 16),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 23),
      bs2.unsafe_extract_uint_le(i, 23),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 24),
      bs2.unsafe_extract_uint_le(i, 24),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 32),
      bs2.unsafe_extract_uint_le(i, 32),
    )

    // Also test against BytesView
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 9),
      bs1.unsafe_extract_uint_be(i, 9),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 12),
      bs1.unsafe_extract_uint_be(i, 12),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 16),
      bs1.unsafe_extract_uint_be(i, 16),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 23),
      bs1.unsafe_extract_uint_be(i, 23),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 24),
      bs1.unsafe_extract_uint_be(i, 24),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_be(i, 32),
      bs1.unsafe_extract_uint_be(i, 32),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 9),
      bs1.unsafe_extract_uint_le(i, 9),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 12),
      bs1.unsafe_extract_uint_le(i, 12),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 16),
      bs1.unsafe_extract_uint_le(i, 16),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 23),
      bs1.unsafe_extract_uint_le(i, 23),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 24),
      bs1.unsafe_extract_uint_le(i, 24),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint_le(i, 32),
      bs1.unsafe_extract_uint_le(i, 32),
    )
  }
}

///|
test "FixedArray extract int64" {
  let bs1 = b"\x89\xab\xcd\xef\x01\x23\x45\x67\x01\x23\x45\x67\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  let bs3 : FixedArray[Byte] = FixedArray::from_array(bs2)
  for i in 0..<=(bs1.length() * 8 - 64) {
    // Test big-endian extraction
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 33),
      bs2.unsafe_extract_uint64_be(i, 33),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 40),
      bs2.unsafe_extract_uint64_be(i, 40),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 45),
      bs2.unsafe_extract_uint64_be(i, 45),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 48),
      bs2.unsafe_extract_uint64_be(i, 48),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 56),
      bs2.unsafe_extract_uint64_be(i, 56),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 64),
      bs2.unsafe_extract_uint64_be(i, 64),
    )

    // Test little-endian extraction
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 33),
      bs2.unsafe_extract_uint64_le(i, 33),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 40),
      bs2.unsafe_extract_uint64_le(i, 40),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 45),
      bs2.unsafe_extract_uint64_le(i, 45),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 48),
      bs2.unsafe_extract_uint64_le(i, 48),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 56),
      bs2.unsafe_extract_uint64_le(i, 56),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 64),
      bs2.unsafe_extract_uint64_le(i, 64),
    )

    // Also test against BytesView
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 33),
      bs1.unsafe_extract_uint64_be(i, 33),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 40),
      bs1.unsafe_extract_uint64_be(i, 40),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 45),
      bs1.unsafe_extract_uint64_be(i, 45),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 48),
      bs1.unsafe_extract_uint64_be(i, 48),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 56),
      bs1.unsafe_extract_uint64_be(i, 56),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_be(i, 64),
      bs1.unsafe_extract_uint64_be(i, 64),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 33),
      bs1.unsafe_extract_uint64_le(i, 33),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 40),
      bs1.unsafe_extract_uint64_le(i, 40),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 45),
      bs1.unsafe_extract_uint64_le(i, 45),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 48),
      bs1.unsafe_extract_uint64_le(i, 48),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 56),
      bs1.unsafe_extract_uint64_le(i, 56),
    )
    @test.assert_eq(
      bs3.unsafe_extract_uint64_le(i, 64),
      bs1.unsafe_extract_uint64_le(i, 64),
    )
  }
}

///|
test "FixedArray extract view" {
  let bs1 = b"\x89\xab\xcd\xef"
  let bs2 : Array[Byte] = bs1.to_array()
  let bs3 : FixedArray[Byte] = FixedArray::from_array(bs2)
  fn equal(a : ArrayView[Byte], b : ArrayView[Byte]) raise {
    @test.assert_eq(a.length(), b.length())
    for i in 0..<a.length() {
      @test.assert_eq(a[i], b[i])
    }
  }

  fn equal_with_bytes(a : ArrayView[Byte], b : BytesView) raise {
    @test.assert_eq(a.length(), b.length())
    for i in 0..<a.length() {
      @test.assert_eq(a[i], b[i])
    }
  }

  for i in 0..<=bs1.length() {
    for j in 0..<=(bs1.length() - i) {
      // Test FixedArray vs Array
      equal(
        bs3.unsafe_extract_bytesview(i * 8, j * 8),
        bs2.unsafe_extract_bytesview(i * 8, j * 8),
      )

      // Test FixedArray vs BytesView
      equal_with_bytes(
        bs3.unsafe_extract_bytesview(i * 8, j * 8),
        bs1.unsafe_extract_bytesview(i * 8, j * 8),
      )
    }
  }
}

///|
test "extract bit signed" {
  let bytes : ArrayView[Byte] = [0xAA]
  let view = bytes[:]
  inspect(view.unsafe_extract_bit_signed(0, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(1, 1), content="0")
  inspect(view.unsafe_extract_bit_signed(2, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(3, 1), content="0")
  inspect(view.unsafe_extract_bit_signed(4, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(5, 1), content="0")
  inspect(view.unsafe_extract_bit_signed(6, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(7, 1), content="0")
}

///|
test "extract bit signed extremes" {
  let bytes : ArrayView[Byte] = [0x80, 0xFF, 0x00]
  let view = bytes[:]
  inspect(view.unsafe_extract_bit_signed(0, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(7, 1), content="0")
  inspect(view.unsafe_extract_bit_signed(8, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(15, 1), content="-1")
  inspect(view.unsafe_extract_bit_signed(16, 1), content="0")
}

///|
test "extract byte signed" {
  let bs1 : BytesView = b"\x7F\xFF\x80\x00\xAA\x55"
  let bs2 : ArrayView[Byte] = [0x7F, 0xFF, 0x80, 0x00, 0xAA, 0x55]
  for i in 0..<=(bs1.length() * 8 - 8) {
    @test.assert_eq(
      bs1.unsafe_extract_byte_signed(i, 2),
      bs2.unsafe_extract_byte_signed(i, 2),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte_signed(i, 3),
      bs2.unsafe_extract_byte_signed(i, 3),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte_signed(i, 4),
      bs2.unsafe_extract_byte_signed(i, 4),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte_signed(i, 5),
      bs2.unsafe_extract_byte_signed(i, 5),
    )
    @test.assert_eq(
      bs1.unsafe_extract_byte_signed(i, 8),
      bs2.unsafe_extract_byte_signed(i, 8),
    )
  }
}

///|
test "extract int signed" {
  let bs1 : BytesView = b"\xFF\xFF\xFF\xFF\x00\x00\x00\x80\x01\x00\x00\x00"
  let bs2 : ArrayView[Byte] = [
    0xFF, 0xFF, 0xFF, 0xFF, 0x00, 0x00, 0x00, 0x80, 0x01, 0x00, 0x00, 0x00,
  ]
  for i in 0..<=(bs1.length() * 8 - 32) {
    // Test big-endian signed extraction
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 9),
      bs2.unsafe_extract_int_be(i, 9),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 12),
      bs2.unsafe_extract_int_be(i, 12),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 16),
      bs2.unsafe_extract_int_be(i, 16),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 23),
      bs2.unsafe_extract_int_be(i, 23),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 24),
      bs2.unsafe_extract_int_be(i, 24),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_be(i, 32),
      bs2.unsafe_extract_int_be(i, 32),
    )

    // Test little-endian signed extraction
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 9),
      bs2.unsafe_extract_int_le(i, 9),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 12),
      bs2.unsafe_extract_int_le(i, 12),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 16),
      bs2.unsafe_extract_int_le(i, 16),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 23),
      bs2.unsafe_extract_int_le(i, 23),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 24),
      bs2.unsafe_extract_int_le(i, 24),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int_le(i, 32),
      bs2.unsafe_extract_int_le(i, 32),
    )
  }
}

///|
test "extract int64 signed" {
  let bs1 : BytesView = b"\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\x00\x00\x00\x00\x00\x00\x00\x80\x01\x00\x00\x00\x00\x00\x00\x00"
  let bs2 : ArrayView[Byte] = [
    0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x80, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  ]
  for i in 0..<=(bs1.length() * 8 - 64) {
    // Test big-endian signed extraction
    @test.assert_eq(
      bs1.unsafe_extract_int64_be(i, 33),
      bs2.unsafe_extract_int64_be(i, 33),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_be(i, 40),
      bs2.unsafe_extract_int64_be(i, 40),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_be(i, 48),
      bs2.unsafe_extract_int64_be(i, 48),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_be(i, 56),
      bs2.unsafe_extract_int64_be(i, 56),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_be(i, 64),
      bs2.unsafe_extract_int64_be(i, 64),
    )

    // Test little-endian signed extraction
    @test.assert_eq(
      bs1.unsafe_extract_int64_le(i, 33),
      bs2.unsafe_extract_int64_le(i, 33),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_le(i, 40),
      bs2.unsafe_extract_int64_le(i, 40),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_le(i, 48),
      bs2.unsafe_extract_int64_le(i, 48),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_le(i, 56),
      bs2.unsafe_extract_int64_le(i, 56),
    )
    @test.assert_eq(
      bs1.unsafe_extract_int64_le(i, 64),
      bs2.unsafe_extract_int64_le(i, 64),
    )
  }
}

///|
/// Aligned fastpath cross-checks: call each fastpath at byte offset b and
/// compare against the generic extract_* invoked at bit offset b*8. Run for
/// ArrayView[Byte] and BytesView using the same underlying data.
test "aligned fastpath cross-check" {
  let bytes = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let arr : Array[Byte] = bytes.to_array()
  let bview = bytes[:]
  let aview = arr[:]
  // byte (8 bits)
  for b in 0..<bytes.length() {
    @test.assert_eq(
      aview.unsafe_extract_byte_aligned(b),
      aview.unsafe_extract_byte(b * 8, 8),
    )
    @test.assert_eq(
      bview.unsafe_extract_byte_aligned(b),
      bview.unsafe_extract_byte(b * 8, 8),
    )
    @test.assert_eq(
      aview.unsafe_extract_byte_signed_aligned(b),
      aview.unsafe_extract_byte_signed(b * 8, 8),
    )
    @test.assert_eq(
      bview.unsafe_extract_byte_signed_aligned(b),
      bview.unsafe_extract_byte_signed(b * 8, 8),
    )
  }
  // uint16 (2 bytes)
  for b in 0..<=(bytes.length() - 2) {
    @test.assert_eq(
      aview.unsafe_extract_uint16_le_aligned(b),
      aview.unsafe_extract_uint_le(b * 8, 16),
    )
    @test.assert_eq(
      aview.unsafe_extract_uint16_be_aligned(b),
      aview.unsafe_extract_uint_be(b * 8, 16),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint16_le_aligned(b),
      bview.unsafe_extract_uint_le(b * 8, 16),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint16_be_aligned(b),
      bview.unsafe_extract_uint_be(b * 8, 16),
    )
    @test.assert_eq(
      aview.unsafe_extract_int16_le_aligned(b),
      aview.unsafe_extract_int_le(b * 8, 16),
    )
    @test.assert_eq(
      aview.unsafe_extract_int16_be_aligned(b),
      aview.unsafe_extract_int_be(b * 8, 16),
    )
    @test.assert_eq(
      bview.unsafe_extract_int16_le_aligned(b),
      bview.unsafe_extract_int_le(b * 8, 16),
    )
    @test.assert_eq(
      bview.unsafe_extract_int16_be_aligned(b),
      bview.unsafe_extract_int_be(b * 8, 16),
    )
  }
  // uint32 (4 bytes)
  for b in 0..<=(bytes.length() - 4) {
    @test.assert_eq(
      aview.unsafe_extract_uint_le_aligned(b),
      aview.unsafe_extract_uint_le(b * 8, 32),
    )
    @test.assert_eq(
      aview.unsafe_extract_uint_be_aligned(b),
      aview.unsafe_extract_uint_be(b * 8, 32),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint_le_aligned(b),
      bview.unsafe_extract_uint_le(b * 8, 32),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint_be_aligned(b),
      bview.unsafe_extract_uint_be(b * 8, 32),
    )
    @test.assert_eq(
      aview.unsafe_extract_int_le_aligned(b),
      aview.unsafe_extract_int_le(b * 8, 32),
    )
    @test.assert_eq(
      aview.unsafe_extract_int_be_aligned(b),
      aview.unsafe_extract_int_be(b * 8, 32),
    )
    @test.assert_eq(
      bview.unsafe_extract_int_le_aligned(b),
      bview.unsafe_extract_int_le(b * 8, 32),
    )
    @test.assert_eq(
      bview.unsafe_extract_int_be_aligned(b),
      bview.unsafe_extract_int_be(b * 8, 32),
    )
  }
  // uint64 (8 bytes)
  for b in 0..<=(bytes.length() - 8) {
    @test.assert_eq(
      aview.unsafe_extract_uint64_le_aligned(b),
      aview.unsafe_extract_uint64_le(b * 8, 64),
    )
    @test.assert_eq(
      aview.unsafe_extract_uint64_be_aligned(b),
      aview.unsafe_extract_uint64_be(b * 8, 64),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint64_le_aligned(b),
      bview.unsafe_extract_uint64_le(b * 8, 64),
    )
    @test.assert_eq(
      bview.unsafe_extract_uint64_be_aligned(b),
      bview.unsafe_extract_uint64_be(b * 8, 64),
    )
    @test.assert_eq(
      aview.unsafe_extract_int64_le_aligned(b),
      aview.unsafe_extract_int64_le(b * 8, 64),
    )
    @test.assert_eq(
      aview.unsafe_extract_int64_be_aligned(b),
      aview.unsafe_extract_int64_be(b * 8, 64),
    )
    @test.assert_eq(
      bview.unsafe_extract_int64_le_aligned(b),
      bview.unsafe_extract_int64_le(b * 8, 64),
    )
    @test.assert_eq(
      bview.unsafe_extract_int64_be_aligned(b),
      bview.unsafe_extract_int64_be(b * 8, 64),
    )
  }
}

///|
/// Spot-check a handful of fastpaths against hand-computed values so we catch
/// accidental endianness flips that a cross-check between two equivalent
/// implementations would miss.
test "aligned fastpath known values" {
  let bview = b"\x01\x02\x03\x04\x05\x06\x07\x08"[:]
  let aview = b"\x01\x02\x03\x04\x05\x06\x07\x08".to_array()[:]
  inspect(bview.unsafe_extract_uint_le_aligned(0), content="67305985") // 0x04030201
  inspect(bview.unsafe_extract_uint_be_aligned(0), content="16909060") // 0x01020304
  inspect(aview.unsafe_extract_uint_le_aligned(0), content="67305985")
  inspect(aview.unsafe_extract_uint_be_aligned(0), content="16909060")
  inspect(
    bview.unsafe_extract_uint16_le_aligned(0).reinterpret_as_int(),
    content="513",
  ) // 0x0201
  inspect(
    bview.unsafe_extract_uint16_be_aligned(0).reinterpret_as_int(),
    content="258",
  ) // 0x0102
  inspect(
    aview.unsafe_extract_uint16_le_aligned(0).reinterpret_as_int(),
    content="513",
  )
  inspect(
    aview.unsafe_extract_uint16_be_aligned(0).reinterpret_as_int(),
    content="258",
  )
  inspect(
    bview.unsafe_extract_uint64_le_aligned(0) == 0x0807060504030201UL,
    content="true",
  )
  inspect(
    aview.unsafe_extract_uint64_be_aligned(0) == 0x0102030405060708UL,
    content="true",
  )
  // signed: 0xFF → -1 (sign-extended)
  let sview = b"\xFF\xFF\xFF\xFF"[:]
  inspect(sview.unsafe_extract_byte_signed_aligned(0), content="-1")
  inspect(sview.unsafe_extract_int16_le_aligned(0), content="-1")
  inspect(sview.unsafe_extract_int_le_aligned(0), content="-1")
}

// ----------------------------------------------------------------------
// Forwarder cross-checks: every Array[Byte] / FixedArray[Byte] / Bytes /
// ReadOnlyArray[Byte] accessor must agree with the BytesView reference on
// identical data. Covers the byte-offset aligned fastpaths too.
// ----------------------------------------------------------------------

///|
test "forwarders: bit / bit_signed (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for i in 0..<(by.length() * 8) {
    @test.assert_eq(by.unsafe_extract_bit(i, 1), bv.unsafe_extract_bit(i, 1))
    @test.assert_eq(arr.unsafe_extract_bit(i, 1), bv.unsafe_extract_bit(i, 1))
    @test.assert_eq(fa.unsafe_extract_bit(i, 1), bv.unsafe_extract_bit(i, 1))
    @test.assert_eq(ro.unsafe_extract_bit(i, 1), bv.unsafe_extract_bit(i, 1))
    @test.assert_eq(
      by.unsafe_extract_bit_signed(i, 1),
      bv.unsafe_extract_bit_signed(i, 1),
    )
    @test.assert_eq(
      arr.unsafe_extract_bit_signed(i, 1),
      bv.unsafe_extract_bit_signed(i, 1),
    )
    @test.assert_eq(
      fa.unsafe_extract_bit_signed(i, 1),
      bv.unsafe_extract_bit_signed(i, 1),
    )
    @test.assert_eq(
      ro.unsafe_extract_bit_signed(i, 1),
      bv.unsafe_extract_bit_signed(i, 1),
    )
  }
}

///|
test "forwarders: byte / byte_signed (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for i in 0..<=(by.length() * 8 - 8) {
    for len in [2, 3, 4, 5, 8] {
      @test.assert_eq(
        by.unsafe_extract_byte(i, len),
        bv.unsafe_extract_byte(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_byte(i, len),
        bv.unsafe_extract_byte(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_byte(i, len),
        bv.unsafe_extract_byte(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_byte(i, len),
        bv.unsafe_extract_byte(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_byte_signed(i, len),
        bv.unsafe_extract_byte_signed(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_byte_signed(i, len),
        bv.unsafe_extract_byte_signed(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_byte_signed(i, len),
        bv.unsafe_extract_byte_signed(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_byte_signed(i, len),
        bv.unsafe_extract_byte_signed(i, len),
      )
    }
  }
}

///|
test "forwarders: uint/int 9..32 le/be (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for i in 0..<=(by.length() * 8 - 32) {
    for len in [9, 12, 16, 23, 24, 32] {
      @test.assert_eq(
        by.unsafe_extract_uint_le(i, len),
        bv.unsafe_extract_uint_le(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_uint_le(i, len),
        bv.unsafe_extract_uint_le(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_uint_le(i, len),
        bv.unsafe_extract_uint_le(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_uint_le(i, len),
        bv.unsafe_extract_uint_le(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_uint_be(i, len),
        bv.unsafe_extract_uint_be(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_uint_be(i, len),
        bv.unsafe_extract_uint_be(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_uint_be(i, len),
        bv.unsafe_extract_uint_be(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_uint_be(i, len),
        bv.unsafe_extract_uint_be(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_int_le(i, len),
        bv.unsafe_extract_int_le(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_int_le(i, len),
        bv.unsafe_extract_int_le(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_int_le(i, len),
        bv.unsafe_extract_int_le(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_int_le(i, len),
        bv.unsafe_extract_int_le(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_int_be(i, len),
        bv.unsafe_extract_int_be(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_int_be(i, len),
        bv.unsafe_extract_int_be(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_int_be(i, len),
        bv.unsafe_extract_int_be(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_int_be(i, len),
        bv.unsafe_extract_int_be(i, len),
      )
    }
  }
}

///|
test "forwarders: uint/int 33..64 le/be (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for i in 0..<=(by.length() * 8 - 64) {
    for len in [33, 40, 45, 48, 56, 64] {
      @test.assert_eq(
        by.unsafe_extract_uint64_le(i, len),
        bv.unsafe_extract_uint64_le(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_uint64_le(i, len),
        bv.unsafe_extract_uint64_le(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_uint64_le(i, len),
        bv.unsafe_extract_uint64_le(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_uint64_le(i, len),
        bv.unsafe_extract_uint64_le(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_uint64_be(i, len),
        bv.unsafe_extract_uint64_be(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_uint64_be(i, len),
        bv.unsafe_extract_uint64_be(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_uint64_be(i, len),
        bv.unsafe_extract_uint64_be(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_uint64_be(i, len),
        bv.unsafe_extract_uint64_be(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_int64_le(i, len),
        bv.unsafe_extract_int64_le(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_int64_le(i, len),
        bv.unsafe_extract_int64_le(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_int64_le(i, len),
        bv.unsafe_extract_int64_le(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_int64_le(i, len),
        bv.unsafe_extract_int64_le(i, len),
      )
      @test.assert_eq(
        by.unsafe_extract_int64_be(i, len),
        bv.unsafe_extract_int64_be(i, len),
      )
      @test.assert_eq(
        arr.unsafe_extract_int64_be(i, len),
        bv.unsafe_extract_int64_be(i, len),
      )
      @test.assert_eq(
        fa.unsafe_extract_int64_be(i, len),
        bv.unsafe_extract_int64_be(i, len),
      )
      @test.assert_eq(
        ro.unsafe_extract_int64_be(i, len),
        bv.unsafe_extract_int64_be(i, len),
      )
    }
  }
}

///|
test "forwarders: bytesview (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  fn ck_av(a : ArrayView[Byte], e : BytesView) raise {
    @test.assert_eq(a.length(), e.length())
    for k in 0..<a.length() {
      @test.assert_eq(a[k], e[k])
    }
  }

  fn ck_bv(a : BytesView, e : BytesView) raise {
    @test.assert_eq(a.length(), e.length())
    for k in 0..<a.length() {
      @test.assert_eq(a[k], e[k])
    }
  }

  for i in 0..<=by.length() {
    for j in 0..<=(by.length() - i) {
      let e = bv.unsafe_extract_bytesview(i * 8, j * 8)
      ck_av(arr.unsafe_extract_bytesview(i * 8, j * 8), e)
      ck_av(fa.unsafe_extract_bytesview(i * 8, j * 8), e)
      ck_av(ro.unsafe_extract_bytesview(i * 8, j * 8), e)
      ck_bv(by.unsafe_extract_bytesview(i * 8, j * 8), e)
    }
  }
}

///|
test "forwarders aligned: byte (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for b in 0..<=(by.length() - 1) {
    @test.assert_eq(
      by.unsafe_extract_byte_aligned(b),
      bv.unsafe_extract_byte_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_byte_aligned(b),
      bv.unsafe_extract_byte_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_byte_aligned(b),
      bv.unsafe_extract_byte_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_byte_aligned(b),
      bv.unsafe_extract_byte_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_byte_signed_aligned(b),
      bv.unsafe_extract_byte_signed_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_byte_signed_aligned(b),
      bv.unsafe_extract_byte_signed_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_byte_signed_aligned(b),
      bv.unsafe_extract_byte_signed_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_byte_signed_aligned(b),
      bv.unsafe_extract_byte_signed_aligned(b),
    )
  }
}

///|
test "forwarders aligned: 16-bit (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for b in 0..<=(by.length() - 2) {
    @test.assert_eq(
      by.unsafe_extract_uint16_le_aligned(b),
      bv.unsafe_extract_uint16_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint16_le_aligned(b),
      bv.unsafe_extract_uint16_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint16_le_aligned(b),
      bv.unsafe_extract_uint16_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint16_le_aligned(b),
      bv.unsafe_extract_uint16_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_uint16_be_aligned(b),
      bv.unsafe_extract_uint16_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint16_be_aligned(b),
      bv.unsafe_extract_uint16_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint16_be_aligned(b),
      bv.unsafe_extract_uint16_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint16_be_aligned(b),
      bv.unsafe_extract_uint16_be_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int16_le_aligned(b),
      bv.unsafe_extract_int16_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int16_le_aligned(b),
      bv.unsafe_extract_int16_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int16_le_aligned(b),
      bv.unsafe_extract_int16_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int16_le_aligned(b),
      bv.unsafe_extract_int16_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int16_be_aligned(b),
      bv.unsafe_extract_int16_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int16_be_aligned(b),
      bv.unsafe_extract_int16_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int16_be_aligned(b),
      bv.unsafe_extract_int16_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int16_be_aligned(b),
      bv.unsafe_extract_int16_be_aligned(b),
    )
  }
}

///|
test "forwarders aligned: 32-bit (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for b in 0..<=(by.length() - 4) {
    @test.assert_eq(
      by.unsafe_extract_uint_le_aligned(b),
      bv.unsafe_extract_uint_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint_le_aligned(b),
      bv.unsafe_extract_uint_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint_le_aligned(b),
      bv.unsafe_extract_uint_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint_le_aligned(b),
      bv.unsafe_extract_uint_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_uint_be_aligned(b),
      bv.unsafe_extract_uint_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint_be_aligned(b),
      bv.unsafe_extract_uint_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint_be_aligned(b),
      bv.unsafe_extract_uint_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint_be_aligned(b),
      bv.unsafe_extract_uint_be_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int_le_aligned(b),
      bv.unsafe_extract_int_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int_le_aligned(b),
      bv.unsafe_extract_int_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int_le_aligned(b),
      bv.unsafe_extract_int_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int_le_aligned(b),
      bv.unsafe_extract_int_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int_be_aligned(b),
      bv.unsafe_extract_int_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int_be_aligned(b),
      bv.unsafe_extract_int_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int_be_aligned(b),
      bv.unsafe_extract_int_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int_be_aligned(b),
      bv.unsafe_extract_int_be_aligned(b),
    )
  }
}

///|
test "forwarders aligned: 64-bit (all types)" {
  let by = b"\x01\x23\x45\x67\x89\xab\xcd\xef\x12\x34\x56\x78\x9a\xbc\xde\xf0"
  let bv : BytesView = by
  let arr : Array[Byte] = by.to_array()
  let fa : FixedArray[Byte] = FixedArray::from_array(arr)
  let ro : ReadOnlyArray[Byte] = ReadOnlyArray::from_array(arr)
  for b in 0..<=(by.length() - 8) {
    @test.assert_eq(
      by.unsafe_extract_uint64_le_aligned(b),
      bv.unsafe_extract_uint64_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint64_le_aligned(b),
      bv.unsafe_extract_uint64_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint64_le_aligned(b),
      bv.unsafe_extract_uint64_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint64_le_aligned(b),
      bv.unsafe_extract_uint64_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_uint64_be_aligned(b),
      bv.unsafe_extract_uint64_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_uint64_be_aligned(b),
      bv.unsafe_extract_uint64_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_uint64_be_aligned(b),
      bv.unsafe_extract_uint64_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_uint64_be_aligned(b),
      bv.unsafe_extract_uint64_be_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int64_le_aligned(b),
      bv.unsafe_extract_int64_le_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int64_le_aligned(b),
      bv.unsafe_extract_int64_le_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int64_le_aligned(b),
      bv.unsafe_extract_int64_le_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int64_le_aligned(b),
      bv.unsafe_extract_int64_le_aligned(b),
    )
    @test.assert_eq(
      by.unsafe_extract_int64_be_aligned(b),
      bv.unsafe_extract_int64_be_aligned(b),
    )
    @test.assert_eq(
      arr.unsafe_extract_int64_be_aligned(b),
      bv.unsafe_extract_int64_be_aligned(b),
    )
    @test.assert_eq(
      fa.unsafe_extract_int64_be_aligned(b),
      bv.unsafe_extract_int64_be_aligned(b),
    )
    @test.assert_eq(
      ro.unsafe_extract_int64_be_aligned(b),
      bv.unsafe_extract_int64_be_aligned(b),
    )
  }
}
