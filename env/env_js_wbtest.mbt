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
/// Runs `f(buf)` with `globalThis.crypto` configured according to `mode`:
/// - `0`: `null`
/// - `1`: getter on `globalThis.crypto` that throws
/// - `2`: object whose `getRandomValues` getter throws
/// Falls back to a fresh `node:vm` realm when `globalThis.crypto` cannot be
/// replaced in place, returning `(result, getter_calls)` encoded as
/// `(result ? 100 : 0) + calls`.
extern "js" fn run_get_random_values_under_crypto_mode(
  f : (FixedArray[Byte]) -> Bool,
  buf : FixedArray[Byte],
  mode : Int32,
) -> Int32 =
  #|(f, buf, mode) => {
  #|  let calls = 0;
  #|  let desc;
  #|  if (mode === 0) {
  #|    desc = { value: null, configurable: true, writable: true };
  #|  } else if (mode === 1) {
  #|    desc = {
  #|      get() {
  #|        calls += 1;
  #|        throw new Error("crypto getter unavailable");
  #|      },
  #|      configurable: true,
  #|    };
  #|  } else {
  #|    desc = {
  #|      value: {
  #|        get getRandomValues() {
  #|          calls += 1;
  #|          throw new Error("getRandomValues getter unavailable");
  #|        },
  #|      },
  #|      configurable: true,
  #|      writable: true,
  #|    };
  #|  }
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  if (
  #|    (saved === undefined || saved.configurable) &&
  #|    Reflect.defineProperty(globalThis, "crypto", desc)
  #|  ) {
  #|    let ok = false;
  #|    try {
  #|      ok = f(buf);
  #|    } finally {
  #|      if (saved === undefined) {
  #|        delete globalThis.crypto;
  #|      } else {
  #|        Reflect.defineProperty(globalThis, "crypto", saved);
  #|      }
  #|    }
  #|    return (ok ? 100 : 0) + calls;
  #|  }
  #|  const vm = require("node:vm");
  #|  const ctx = vm.createContext({ __buf: buf });
  #|  Object.defineProperty(ctx, "crypto", desc);
  #|  const ok = vm.runInContext("(" + f.toString() + ")(__buf)", ctx);
  #|  return (ok ? 100 : 0) + calls;
  #|}

///|
test "get_random_values_js returns false when crypto is null or getters throw" {
  let buf = FixedArray::make(32, b'\x00')
  // mode 0: null -> false (0), 0 getter calls
  inspect(
    run_get_random_values_under_crypto_mode(get_random_values_js, buf, 0),
    content="0",
  )
  // mode 1: throwing globalThis.crypto getter -> false (0), 1 getter call
  inspect(
    run_get_random_values_under_crypto_mode(get_random_values_js, buf, 1),
    content="1",
  )
  // mode 2: throwing getRandomValues getter -> false (0), 1 getter call
  inspect(
    run_get_random_values_under_crypto_mode(get_random_values_js, buf, 2),
    content="1",
  )
}
