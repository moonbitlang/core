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

// --- promoted: kept as regular methods ---

///|
pub extend Int128 with Add::{add}

///|
pub extend Int128 with BitAnd::{land}

///|
pub extend Int128 with BitOr::{lor}

///|
pub extend Int128 with BitXOr::{lxor}

///|
pub extend Int128 with Compare::{compare}

///|
pub extend Int128 with Div::{div}

///|
pub extend Int128 with Eq::{equal}

///|
pub extend Int128 with Hash::{hash}

///|
pub extend Int128 with Mod::{mod}

///|
pub extend Int128 with Mul::{mul}

///|
pub extend Int128 with Neg::{neg}

///|
pub extend Int128 with Shl::{shl}

///|
pub extend Int128 with Shr::{shr}

///|
pub extend Int128 with Sub::{sub}

// --- deprecated: hidden from the generated interface ---

///|
#deprecated("Use `Default::default` instead", skip_current_package=true)
#doc(hidden)
pub extend Int128 with Default::{default}

///|
#deprecated("Use `!=` instead", skip_current_package=true)
#doc(hidden)
pub extend Int128 with Eq::{not_equal}

///|
#deprecated("Use `Hash::hash_combine` instead", skip_current_package=true)
#doc(hidden)
pub extend Int128 with Hash::{hash_combine}
