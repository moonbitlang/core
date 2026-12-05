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
pub extend ParseError with Show::{to_string}

///|
pub extend Addr with Eq::{equal}

///|
pub extend Addr with Compare::{compare}

///|
pub extend Addr with Hash::{hash}

///|
pub extend Addr with Show::{to_string}

///|
pub extend AddrPort with Eq::{equal}

///|
pub extend AddrPort with Compare::{compare}

///|
pub extend AddrPort with Hash::{hash}

///|
pub extend AddrPort with Show::{to_string}

///|
pub extend Prefix with Eq::{equal}

///|
pub extend Prefix with Compare::{compare}

///|
pub extend Prefix with Hash::{hash}

///|
pub extend Prefix with Show::{to_string}
