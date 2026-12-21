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
/// Give Web Crypto and the Math.random fallback distinct, predictable seeds.
#cfg(target="js")
extern "js" fn with_stubbed_get_random_values(
  f : () -> Int32,
  refuse : Bool,
) -> Int32 =
  #|(f, refuse) => {
  #|  let calls = 0;
  #|  const getRandomValues = bytes => {
  #|    calls += 1;
  #|    if (refuse) throw new Error("refused");
  #|    bytes.set([0xfe, 0xff, 0xff, 0xff]);
  #|    return bytes;
  #|  };
  #|  const crypto = globalThis.crypto;
  #|  const [obj, key, value] = crypto == null
  #|    ? [globalThis, "crypto", { getRandomValues }]
  #|    : [crypto, "getRandomValues", getRandomValues];
  #|  const random = Math.random;
  #|  // Throws, failing the test, if the property cannot be replaced
  #|  const saved = Object.getOwnPropertyDescriptor(obj, key);
  #|  Object.defineProperty(obj, key, { value, configurable: true, writable: true });
  #|  try {
  #|    Math.random = () => 0.5;
  #|    const seed = f();
  #|    if (calls !== 1) throw new Error("expected one getRandomValues call");
  #|    return seed;
  #|  } finally {
  #|    Math.random = random;
  #|    if (saved === undefined) {
  #|      delete obj[key];
  #|    } else {
  #|      Object.defineProperty(obj, key, saved);
  #|    }
  #|  }
  #|}

///|
/// Calls `f` while `globalThis.crypto` is undefined, or `null` when `as_null`
/// is true, as on hosts without Web Crypto.
#cfg(target="js")
extern "js" fn with_missing_crypto(f : () -> Int32, as_null : Bool) -> Unit =
  #|(f, as_null) => {
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  Object.defineProperty(globalThis, "crypto", {
  #|    value: as_null ? null : undefined,
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (saved === undefined) {
  #|      delete globalThis.crypto;
  #|    } else {
  #|      Object.defineProperty(globalThis, "crypto", saved);
  #|    }
  #|  }
  #|}

///|
/// Whether `globalThis.crypto` has an own `getRandomValues`, which the stub
/// above must not leave behind.
#cfg(target="js")
extern "js" fn crypto_has_own_get_random_values() -> Bool =
  #|() => globalThis.crypto != null &&
  #|  Object.hasOwn(globalThis.crypto, "getRandomValues")

///|
#cfg(target="js")
test "random_seed reads four random bytes as a signed little-endian word" {
  inspect(with_stubbed_get_random_values(random_seed, false), content="-2")
}

///|
#cfg(target="js")
test "random_seed falls back when getRandomValues is refused" {
  let had_own = crypto_has_own_get_random_values()
  inspect(
    with_stubbed_get_random_values(random_seed, true),
    content="-2147483648",
  )
  inspect(crypto_has_own_get_random_values() == had_own, content="true")
}

///|
#cfg(target="js")
test "random_seed falls back without Web Crypto" {
  with_missing_crypto(() => random_seed(), false)
}

///|
#cfg(target="js")
test "random_seed falls back when crypto is null" {
  with_missing_crypto(() => random_seed(), true)
}
