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
async test "read_all_binary preserves multiple prefixes" {
  let reader = MemoryReader() <| writer => { writer.write(b"body") }
  defer reader.close()
  let prefixes : FixedArray[BytesView] = [b"a", b"bc"]
  inspect(
    @utf8.decode(read_all_binary(reader, prefix_list=prefixes, chunk_size=2)),
    content="abcbody",
  )
}

///|
async test "read_all_binary keeps every byte as its buffer grows" {
  // 1 + 2 + 4 + 8 + 8 + 8 + 3 bytes: the buffer doubles from 1 to the cap of
  // 8, then stays there, and the last buffer is partly filled.
  let data = Bytes::makei(34, i => (i % 251).to_byte())
  let reader = MemoryReader() <| writer => { writer.write(data) }
  defer reader.close()
  let prefixes : FixedArray[BytesView] = [b"p"]
  let result = read_all_binary(
    reader,
    prefix_list=prefixes,
    chunk_size=1,
    max_chunk_size=8,
  )
  inspect(result.length(), content="35")
  inspect(result[0] == b'p' && result[1:] == data, content="true")
}

///|
test "BinaryReaderController reserves aligned prefix storage" {
  let controller = BinaryReaderController()
  inspect(controller.buf_start, content="8")
  inspect(controller.buf.length(), content="8")
  controller.enlarge_to(1024)
  inspect(controller.buf_start, content="8")
  assert_true(controller.buf.length() >= 1032)
  controller.clear()
  inspect(controller.buf_start, content="8")
  inspect(controller.buf.length(), content="8")
}

///|
priv struct ReaderErrorTestReader {
  ctrl : BinaryReaderController
  fail : Bool
}

///|
impl BinaryReader for ReaderErrorTestReader

///|
impl BinaryReaderImpl for ReaderErrorTestReader with fn get_controller(self) {
  self.ctrl
}

///|
impl BinaryReaderImpl for ReaderErrorTestReader with fn name(_self) {
  "wrapper"
}

///|
impl BinaryReaderImpl for ReaderErrorTestReader with fn raw_read_impl(
  self,
  _buf,
  offset~,
  max_len~,
) {
  ignore(offset)
  ignore(max_len)
  if self.fail {
    raise UnexpectedEof
  }
  0
}

///|
extend ReaderErrorTestReader with BinaryReader::{peek_at_least}

///|
async test "reader API distinguishes EOF from an inner UnexpectedEof" {
  let eof_reader = { ctrl: BinaryReaderController(), fail: false, }
  @debug.debug_inspect(
    @test.expect_error_async(() => eof_reader.peek_at_least(1)),
    content=(
      #|UnexpectedEof
    ),
  )
  let failing_reader = { ctrl: BinaryReaderController(), fail: true, }
  @debug.debug_inspect(
    @test.expect_error_async(() => failing_reader.peek_at_least(1)),
    content=(
      #|TransportError(UnexpectedEof, context="wrapper")
    ),
  )
}

///|
async test "growing the reader buffer preserves buffered bytes" {
  let data = Bytes::makei(20000, i => (i % 251).to_byte())
  let reader = MemoryReader() <| writer => {
    writer.write(data[:10])
    writer.write(data[10:])
  }
  defer reader.close()
  inspect(BinaryReader::peek_exactly(reader, 10) == data[:10], content="true")
  // Move the start of the buffered data, then force several reallocations.
  BinaryReader::drop_exactly(reader, 3)
  for len in [100, 5000, 19997] {
    assert_true(BinaryReader::peek_exactly(reader, len) == data[3:3 + len])
  }
}
