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
test "panic abort" {
  abort("something went wrong")
}

///|
test "panic String range_equal negative self offset" {
  "abc".range_equal("abc", start=-1, other_start=0, len=1) |> ignore
}

///|
test "panic String range_equal negative other offset" {
  "abc".range_equal("abc", start=0, other_start=-1, len=1) |> ignore
}

///|
test "panic String range_equal negative length" {
  "abc".range_equal("abc", start=0, other_start=0, len=-1) |> ignore
}

///|
test "panic String range_equal self range out of bounds" {
  "abc".range_equal("abcd", start=1, other_start=0, len=3) |> ignore
}

///|
test "panic String range_equal other range out of bounds" {
  "abcd".range_equal("abc", start=0, other_start=1, len=3) |> ignore
}

///|
test "panic String range_equal empty self range past end" {
  "abc".range_equal("", start=4, other_start=0, len=0) |> ignore
}

///|
test "panic String range_equal empty other range past end" {
  "".range_equal("abc", start=0, other_start=4, len=0) |> ignore
}

///|
test "panic String range_equal overflowing length" {
  "abc".range_equal("abc", start=1, other_start=1, len=2147483647) |> ignore
}

///|
test "panic String range_equal overflowing self offset" {
  "abc".range_equal("abc", start=2147483647, other_start=0, len=1) |> ignore
}

///|
test "panic String range_equal overflowing other offset" {
  "abc".range_equal("abc", start=0, other_start=2147483647, len=1) |> ignore
}

///|
test "panic StringView range_equal negative start within backing string" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=-1, other_start=0, len=1) |> ignore
}

///|
test "panic StringView range_equal negative other start within backing string" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=0, other_start=-1, len=1) |> ignore
}

///|
test "panic StringView range_equal negative length" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=0, other_start=0, len=-1) |> ignore
}

///|
test "panic StringView range_equal self range past view within backing string" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=1, other_start=0, len=3) |> ignore
}

///|
test "panic StringView range_equal other range past view within backing string" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=0, other_start=1, len=3) |> ignore
}

///|
test "panic StringView range_equal empty self range past view" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=4, other_start=0, len=0) |> ignore
}

///|
test "panic StringView range_equal empty other range past view" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=0, other_start=4, len=0) |> ignore
}

///|
test "panic StringView range_equal overflowing length" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=1, other_start=1, len=2147483647) |> ignore
}

///|
test "panic StringView range_equal overflowing self start" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=2147483647, other_start=0, len=1) |> ignore
}

///|
test "panic StringView range_equal overflowing other start" {
  let view = "xabcy"[1:4]
  view.range_equal(view, start=0, other_start=2147483647, len=1) |> ignore
}

///|
test "panic array_swap" {
  [1, 2, 3].swap(1, 5)
}

///|
test "panic array_op_get" {
  [1, 2, 3][5] |> ignore
}

///|
test "panic array_set_out_of_bounds" {
  let arr : FixedArray[Int32] = [1, 2, 3]
  arr[3] = 4 // This should panic
}

///|
test "panic array_drain_out_of_bounds" {
  let arr = [1, 2, 3, 4, 5]
  arr.drain(3, 6) |> ignore // This should panic
}

///|
test "panic array_remove_out_of_bounds" {
  let arr = [1, 2, 3]
  arr.remove(3) |> ignore // This should panic
}

///|
test "panic array_insert_out_of_bounds" {
  let arr = [1, 2, 3]
  arr.insert(4, 42) // This should panic
}

///|
test "panic array_resize_negative" {
  let arr = [1, 2, 3]
  arr.resize(-1, 42) // This should panic
}

///|
test "panic array_view_start_index_error" {
  [1, 2, 3].exact_view(start=-1, end=0) |> ignore
}

///|
test "panic array_view_end_index_error" {
  [1, 2, 3].exact_view(start=0, end=-4) |> ignore
}

///|
test "panic array_view_length_index_error" {
  [1, 2, 3].exact_view(start=0, end=4) |> ignore
}

///|
test "panic arrayview_view_start_index_error" {
  [1, 2, 3][:].exact_view(start=-1, end=0) |> ignore
}

///|
test "panic arrayview_view_end_index_error" {
  [1, 2, 3][:].exact_view(start=0, end=-4) |> ignore
}

///|
test "panic arrayview_view_length_index_error" {
  [1, 2, 3][:].exact_view(start=0, end=4) |> ignore
}

///|
test "panic array_as_view_get_index_error" {
  [1, 2, 3][:][5] |> ignore
}

///|
test "panic div coverage for division by zero" {
  let a = BigInt::from_int(123456789)
  let b = BigInt::from_int(0)
  (a / b) |> ignore
}

///|
test "panic mod coverage for modulo by zero" {
  let a = BigInt::from_int(123456789)
  let b = BigInt::from_int(0)
  (a % b) |> ignore
}

///|
test "panic shl coverage for negative shift" {
  let a = BigInt::from_int(123456789)
  (a << -1) |> ignore
}

///|
test "panic shr coverage for negative shift" {
  let a = BigInt::from_int(123456789)
  (a >> -1) |> ignore
}

///|
test "panic pow coverage for negative exponent" {
  4N.pow(-13N, modulus=497N) |> ignore
}

///|
test "panic pow coverage for zero modulus" {
  4N.pow(13N, modulus=0N) |> ignore
}

///|
test "panic to_octets coverage for negative length" {
  123456789N.to_octets(length=-1) |> ignore
}

///|
test "panic to_octets coverage for zero length" {
  123456789N.to_octets(length=0) |> ignore
}

///|
test "panic to_octets coverage for negative number than required" {
  (-123456789N).to_octets() |> ignore
}

///|
test "panic sub_string with invalid byte_length" {
  let bytes = b"Hello, World!"
  bytes.to_unchecked_string(offset=0, len=-1) |> ignore
}

///|
test "panic sub_string with invalid byte_offset" {
  let bytes = b"Hello, World!"
  bytes.to_unchecked_string(offset=-1, len=5) |> ignore
}

///|
test "panic sub_string with invalid byte_offset + byte_length" {
  let bytes = b"Hello, World!"
  bytes.to_unchecked_string(offset=0, len=bytes.length() + 1) |> ignore
}

///|
test "panic blit_from_string with invalid length" {
  let bytes = FixedArray::make(10, b'\x00')
  let str = "Hello"
  bytes.blit_from_string(0, str, 0, -1) |> ignore
}

///|
test "panic blit_from_string with invalid bytes_offset" {
  let bytes = FixedArray::make(10, b'\x00')
  let str = "Hello"
  bytes.blit_from_string(-1, str, 0, str.length()) |> ignore
}

///|
test "panic blit_from_string with invalid str_offset" {
  let bytes = FixedArray::make(10, b'\x00')
  let str = "Hello"
  bytes.blit_from_string(0, str, -1, str.length()) |> ignore
}

///|
test "panic blit_from_string with invalid bytes_offset + length" {
  let bytes = FixedArray::make(10, b'\x00')
  let str = "Hello"
  bytes.blit_from_string(0, str, 0, bytes.length() + 1) |> ignore
}

///|
test "panic blit_from_string with invalid str_offset + length" {
  let bytes = FixedArray::make(10, b'\x00')
  let str = "Hello"
  bytes.blit_from_string(0, str, 0, str.length() + 1) |> ignore
}

///|
test "panic set_utf16le_char with invalid code point" {
  let arr = FixedArray::makei(10, _ => b'\x00')
  let char = (0x110000).unsafe_to_char()
  arr.set_utf16le_char(0, char) |> ignore
}

///|
test "panic set_utf16be_char with invalid code point" {
  let arr = FixedArray::makei(10, _ => b'\x00')
  let char = (0x110000).unsafe_to_char()
  arr.set_utf16be_char(0, char) |> ignore
}

///|
test "panic" {
  let _ : Int32 = Option::None.unwrap()
}

///|
test "panic Bytes range_equal negative self offset" {
  b"abc".range_equal(b"abc", start=-1, other_start=0, len=1) |> ignore
}

///|
test "panic Bytes range_equal negative other offset" {
  b"abc".range_equal(b"abc", start=0, other_start=-1, len=1) |> ignore
}

///|
test "panic Bytes range_equal negative length" {
  b"abc".range_equal(b"abc", start=0, other_start=0, len=-1) |> ignore
}

///|
test "panic Bytes range_equal self range out of bounds" {
  b"abc".range_equal(b"abcd", start=1, other_start=0, len=3) |> ignore
}

///|
test "panic Bytes range_equal other range out of bounds" {
  b"abcd".range_equal(b"abc", start=0, other_start=1, len=3) |> ignore
}

///|
test "panic Bytes range_equal empty self range past end" {
  b"abc".range_equal(b"", start=4, other_start=0, len=0) |> ignore
}

///|
test "panic Bytes range_equal empty other range past end" {
  b"".range_equal(b"abc", start=0, other_start=4, len=0) |> ignore
}

///|
test "panic Bytes range_equal overflowing length" {
  b"abc".range_equal(b"abc", start=1, other_start=1, len=2147483647) |> ignore
}

///|
test "panic Bytes range_equal overflowing self offset" {
  b"abc".range_equal(b"abc", start=2147483647, other_start=0, len=1) |> ignore
}

///|
test "panic Bytes range_equal overflowing other offset" {
  b"abc".range_equal(b"abc", start=0, other_start=2147483647, len=1) |> ignore
}

///|
test "panic BytesView range_equal negative start within backing bytes" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=-1, other_start=0, len=1) |> ignore
}

///|
test "panic BytesView range_equal negative other start within backing bytes" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=0, other_start=-1, len=1) |> ignore
}

///|
test "panic BytesView range_equal negative length" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=0, other_start=0, len=-1) |> ignore
}

///|
test "panic BytesView range_equal self range past view within backing bytes" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=1, other_start=0, len=3) |> ignore
}

///|
test "panic BytesView range_equal other range past view within backing bytes" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=0, other_start=1, len=3) |> ignore
}

///|
test "panic BytesView range_equal empty self range past view" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=4, other_start=0, len=0) |> ignore
}

///|
test "panic BytesView range_equal empty other range past view" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=0, other_start=4, len=0) |> ignore
}

///|
test "panic BytesView range_equal overflowing length" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=1, other_start=1, len=2147483647) |> ignore
}

///|
test "panic BytesView range_equal overflowing self start" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=2147483647, other_start=0, len=1) |> ignore
}

///|
test "panic BytesView range_equal overflowing other start" {
  let view = b"xabcy"[1:4]
  view.range_equal(view, start=0, other_start=2147483647, len=1) |> ignore
}

///|
test "panic FixedArray::blit_to negative len" {
  let src = FixedArray::make(4, 1)
  let dst = FixedArray::make(4, 0)
  src.blit_to(dst, len=-1)
}

///|
test "panic FixedArray::blit_to src_offset + len overflows" {
  let src = FixedArray::make(4, 1)
  let dst = FixedArray::make(4, 0)
  src.blit_to(dst, len=1, src_offset=2147483647)
}

///|
test "panic FixedArray::blit_to dst_offset + len overflows" {
  let src = FixedArray::make(4, 1)
  let dst = FixedArray::make(4, 0)
  src.blit_to(dst, len=2, dst_offset=2147483647)
}

///|
test "panic FixedArray::make_and_blit src_offset + len overflows" {
  let src = FixedArray::make(4, 1)
  FixedArray::make_and_blit(
    src,
    allocate_len=1,
    init=0,
    len=1,
    src_offset=2147483647,
  )
  |> ignore
}

///|
test "panic FixedArray::make_and_blit dst_offset + len overflows" {
  let src = FixedArray::make(4, 1)
  FixedArray::make_and_blit(
    src,
    allocate_len=1,
    init=0,
    len=2,
    dst_offset=2147483647,
  )
  |> ignore
}

///|
test "panic UninitializedArray::make_and_blit src_offset + len overflows" {
  let src : UninitializedArray[Int32] = UninitializedArray::make(4)
  UninitializedArray::make_and_blit(
    src,
    allocate_len=1,
    len=1,
    src_offset=2147483647,
  )
  |> ignore
}

///|
test "panic UninitializedArray::make_and_blit dst_offset + len overflows" {
  let src : UninitializedArray[Int32] = UninitializedArray::make(4)
  UninitializedArray::make_and_blit(
    src,
    allocate_len=1,
    len=2,
    dst_offset=2147483647,
  )
  |> ignore
}
