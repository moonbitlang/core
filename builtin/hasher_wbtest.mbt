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
  failures : Int32,
  expected_calls : Int32,
) -> Int32 =
  #|(f, failures, expectedCalls) => {
  #|  let calls = 0;
  #|  const getRandomValues = bytes => {
  #|    calls += 1;
  #|    bytes.set([0xfe, 0xff, 0xff, 0xff]);
  #|    if (calls <= failures) throw new Error("refused");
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
  #|    if (calls !== expectedCalls) throw new Error("unexpected getRandomValues call count: " + calls);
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
extern "js" fn with_missing_crypto(f : () -> Int32, as_null : Bool) -> Int32 =
  #|(f, as_null) => {
  #|  const random = Math.random;
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  Object.defineProperty(globalThis, "crypto", {
  #|    value: as_null ? null : undefined,
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  try {
  #|    Math.random = () => 0.5;
  #|    return f();
  #|  } finally {
  #|    Math.random = random;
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
  inspect(with_stubbed_get_random_values(random_seed, 0, 1), content="-2")
}

///|
#cfg(target="js")
test "random_seed retries a failed getRandomValues call once" {
  inspect(with_stubbed_get_random_values(random_seed, 1, 2), content="-2")
}

///|
#cfg(target="js")
test "random_seed falls back to Math.random after two failures" {
  let had_own = crypto_has_own_get_random_values()
  inspect(
    with_stubbed_get_random_values(random_seed, 2, 2),
    content="-2147483648",
  )
  inspect(crypto_has_own_get_random_values() == had_own, content="true")
}

///|
#cfg(target="js")
test "random_seed falls back without Web Crypto" {
  inspect(with_missing_crypto(random_seed, false), content="-2147483648")
}

///|
#cfg(target="js")
test "random_seed falls back when crypto is null" {
  inspect(with_missing_crypto(random_seed, true), content="-2147483648")
}
