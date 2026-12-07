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
/// Error type `Malformed`.
#visibility(change_to="abstract")
#derive(@debug.Debug)
pub suberror Malformed {
  Malformed(BytesView)
}

///|
pub impl Show for Malformed with fn output(_self, logger) {
  logger.write_string("encoding/utf8: malformed UTF-8 input")
}

///|
fn drop_utf8_bom(bytes : BytesView, ignore_bom : Bool) -> BytesView {
  if ignore_bom && bytes is [.. b"\xef\xbb\xbf", .. rest] {
    rest
  } else {
    bytes
  }
}
