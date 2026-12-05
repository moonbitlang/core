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
/// Error raised when decoding a varint fails due to truncated input or 64-bit
/// overflow.
#derive(@debug.Debug)
suberror VarintError {
  Truncated
  Overflow
}

///|
pub impl Show for VarintError with fn output(self, logger) {
  match self {
    Truncated => logger.write_string("varint: input truncated")
    Overflow => logger.write_string("varint: value overflows 64-bit integer")
  }
}
