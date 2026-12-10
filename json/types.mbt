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
/// Type `Position` used by this package APIs.
#derive(Eq, ToJson)
pub(all) struct Position {
  line : Int32 // 1-based
  column : Int32 // 0-based
}

///|
/// Error type `ParseError`.
#derive(Eq, ToJson)
#visibility(change_to="abstract")
pub(all) suberror ParseError {
  InvalidChar(Position, Char)
  InvalidEof
  InvalidNumber(Position, String)
  InvalidIdentEscape(Position)
  /// A repeated decoded object key, positioned at its second opening quote.
  DuplicateKey(Position, String)
  DepthLimitExceeded
}

///|
pub impl Show for ParseError with fn output(self, logger) {
  match self {
    InvalidChar({ line, column, }, c) =>
      logger <+
        $|Invalid character \{c.escape()} at line \{line}, column \{column}
    InvalidEof => logger <+ "Unexpected end of file"
    DuplicateKey({ line, column, }, key) =>
      logger <+
        $|Duplicate key \{key.escape()} at line \{line}, column \{column}
    InvalidNumber({ line, column, }, s) =>
      logger <+
        $|Invalid number \{s} at line \{line}, column \{column}
    InvalidIdentEscape({ line, column, }) =>
      logger <+
        $|Invalid escape sequence in identifier at line \{line}, column \{column}
    DepthLimitExceeded =>
      logger <+
        $|Depth limit exceeded, please increase the max_nesting_depth parameter
  }
}

///|
#deprecated("Use Debug instead of Show for debugging purposes. See https://github.com/moonbitlang/core/blob/main/debug/README.mbt.md")
pub impl Show for Json

///|
#warnings("-deprecated")
pub impl Show for Json with fn output(self, logger) {
  match self {
    Null => logger <+ "Null"
    True => logger <+ "True"
    False => logger <+ "False"
    Number(n, repr~) => {
      fn write_contents(cb : &Logger) -> Unit {
        Show::output(n, cb)
        if repr is Some(repr) {
          cb <+ ", repr=Some(\{repr})"
        }
      }
      logger <+ "Number(\{cb => write_contents(cb)})"
    }
    String(s) => logger <+ "String(\{cb => Show::output(s, cb)})"
    Array(a) => logger <+ "Array(\{cb => cb.write_iter(a.iter())})"
    Object(o) => {
      logger <+ "Object({"
      let mut first = true
      for k, v in o {
        if first {
          first = false
        } else {
          logger <+ ", "
        }
        logger <+ "\{cb => cb.write_object(k)}: \{cb => cb.write_object(v)}"
      }
      logger <+ "})"
    }
  }
}
