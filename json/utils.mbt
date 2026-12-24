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
fn offset_to_position(input : StringView, offset : Int32) -> Position {
  for code_unit in input[:offset].code_unit_iter(); line = 1, column = 0 {
    if code_unit == '\n' {
      continue line + 1, 0
    } else {
      continue line, column + 1
    }
  } nobreak {
    { line, column, }
  }
}

///|
fn[T] ParseContext::invalid_char(
  ctx : ParseContext,
  shift~ : Int32 = 0,
) -> T raise ParseError {
  let offset = ctx.offset + shift
  let replacement_char : Char = '\u{fffd}'
  raise InvalidChar(
    offset_to_position(ctx.input, offset),
    ctx.input.get_char(offset).unwrap_or(replacement_char),
  )
}
