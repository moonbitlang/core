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
/// Check the original OS state at process exit, after event loop cleanup.
#cfg(target="native")
fn install_state_check() -> Unit raise {
  guard watch_state() else { fail("could not snapshot terminal state") }
}

///|
#cfg(target="native")
extern "C" fn watch_state() -> Bool = "ttyd_watch_state"

///|
/// On Wasm, `moonrun` owns process teardown; terminal state restoration is
/// still exercised by `@tty`'s event-loop exit hook and host unit tests.
#cfg(target="wasm")
fn install_state_check() -> Unit {

}
