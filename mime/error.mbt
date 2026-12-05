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
/// Error raised when parsing or formatting a MIME media type fails.
#derive(@debug.Debug)
suberror MimeError {
  NoMediaType
  ExpectedSlashAfterFirstToken
  ExpectedTokenAfterSlash
  UnexpectedContentAfterMediaSubtype
  InvalidMediaParameter
  DuplicateParamName
  InvalidMediaType
  InvalidParamName
}

///|
pub impl Show for MimeError with fn output(self, logger) {
  let msg = match self {
    NoMediaType => "mime: no media type"
    ExpectedSlashAfterFirstToken => "mime: expected slash after first token"
    ExpectedTokenAfterSlash => "mime: expected token after slash"
    UnexpectedContentAfterMediaSubtype =>
      "mime: unexpected content after media subtype"
    InvalidMediaParameter => "mime: invalid media parameter"
    DuplicateParamName => "mime: duplicate parameter name"
    InvalidMediaType => "mime: invalid media type"
    InvalidParamName => "mime: invalid parameter name"
  }
  logger.write_string(msg)
}
