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
/// Calls `f` while `crypto.getRandomValues` throws, as Cloudflare Workers
/// does while a module loads, and returns how many times it was called.
///
/// Without a global `crypto` (or if reading `globalThis.crypto` throws), a fake
/// one whose `getRandomValues` throws is installed instead. If the property
/// cannot be replaced in place (non-configurable or non-extensible global),
/// runs the compiled function in a fresh `node:vm` realm.
#cfg(target="js")
extern "js" fn with_refused_get_random_values(f : () -> Int32) -> Int32 =
  #|(f) => {
  #|  let calls = 0;
  #|  const refuse = () => {
  #|    calls += 1;
  #|    throw new Error("refused");
  #|  };
  #|  let crypto;
  #|  try {
  #|    crypto = globalThis.crypto;
  #|  } catch (_) {
  #|    crypto = null;
  #|  }
  #|  const isObjectLike =
  #|    crypto != null &&
  #|    (typeof crypto === "object" || typeof crypto === "function");
  #|  const [obj, key, value] = isObjectLike
  #|    ? [crypto, "getRandomValues", refuse]
  #|    : [globalThis, "crypto", { getRandomValues: refuse }];
  #|  const saved = Object.getOwnPropertyDescriptor(obj, key);
  #|  if (
  #|    (saved === undefined || saved.configurable) &&
  #|    Reflect.defineProperty(obj, key, {
  #|      value,
  #|      configurable: true,
  #|      writable: true,
  #|    })
  #|  ) {
  #|    try {
  #|      f();
  #|    } finally {
  #|      if (saved === undefined) {
  #|        delete obj[key];
  #|      } else {
  #|        Reflect.defineProperty(obj, key, saved);
  #|      }
  #|    }
  #|    return calls;
  #|  }
  #|  const vm = require("node:vm");
  #|  const ctx = vm.createContext({});
  #|  Object.defineProperty(ctx, "crypto", {
  #|    value: { getRandomValues: refuse },
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  vm.runInContext("(" + f.toString() + ")()", ctx);
  #|  return calls;
  #|}

///|
/// Calls `f` while `globalThis.crypto` is undefined, or `null` when `as_null`
/// is true, as on hosts without Web Crypto. Falls back to a fresh `node:vm`
/// realm when `globalThis.crypto` cannot be replaced in place.
#cfg(target="js")
extern "js" fn with_missing_crypto(f : () -> Int32, as_null : Bool) -> Unit =
  #|(f, as_null) => {
  #|  const desc = {
  #|    value: as_null ? null : undefined,
  #|    configurable: true,
  #|    writable: true,
  #|  };
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  if (
  #|    (saved === undefined || saved.configurable) &&
  #|    Reflect.defineProperty(globalThis, "crypto", desc)
  #|  ) {
  #|    try {
  #|      f();
  #|    } finally {
  #|      if (saved === undefined) {
  #|        delete globalThis.crypto;
  #|      } else {
  #|        Reflect.defineProperty(globalThis, "crypto", saved);
  #|      }
  #|    }
  #|    return;
  #|  }
  #|  const vm = require("node:vm");
  #|  const ctx = vm.createContext({});
  #|  Object.defineProperty(ctx, "crypto", desc);
  #|  vm.runInContext("(" + f.toString() + ")()", ctx);
  #|}

///|
/// Whether `globalThis.crypto` has an own `getRandomValues`, which the stub
/// above must not leave behind.
#cfg(target="js")
extern "js" fn crypto_has_own_get_random_values() -> Bool =
  #|() => {
  #|  try {
  #|    const c = globalThis.crypto;
  #|    return c != null &&
  #|      (typeof c === "object" || typeof c === "function") &&
  #|      Object.hasOwn(c, "getRandomValues");
  #|  } catch (_) {
  #|    return false;
  #|  }
  #|}

///|
#cfg(target="js")
test "random_seed falls back when getRandomValues is refused" {
  let had_own = crypto_has_own_get_random_values()
  inspect(with_refused_get_random_values(random_seed), content="1")
  inspect(crypto_has_own_get_random_values() == had_own, content="true")
}

///|
#cfg(target="js")
test "random_seed falls back without Web Crypto" {
  with_missing_crypto(random_seed, false)
}

///|
#cfg(target="js")
test "random_seed falls back when crypto is null" {
  with_missing_crypto(random_seed, true)
}

///|
#cfg(target="js")
extern "js" fn with_throwing_crypto_getter(
  f : () -> Int32,
  throw_on_member : Bool,
) -> Int32 =
  #|(f, throw_on_member) => {
  #|  let calls = 0;
  #|  const desc = throw_on_member
  #|    ? {
  #|        value: {
  #|          get getRandomValues() {
  #|            calls += 1;
  #|            throw new Error("getRandomValues getter refused");
  #|          },
  #|        },
  #|        configurable: true,
  #|        writable: true,
  #|      }
  #|    : {
  #|        get() {
  #|          calls += 1;
  #|          throw new Error("crypto getter refused");
  #|        },
  #|        configurable: true,
  #|      };
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  if (
  #|    (saved === undefined || saved.configurable) &&
  #|    Reflect.defineProperty(globalThis, "crypto", desc)
  #|  ) {
  #|    try {
  #|      f();
  #|    } finally {
  #|      if (saved === undefined) {
  #|        delete globalThis.crypto;
  #|      } else {
  #|        Reflect.defineProperty(globalThis, "crypto", saved);
  #|      }
  #|    }
  #|    return calls;
  #|  }
  #|  // Fallback when globalThis.crypto is non-configurable or globalThis is
  #|  // non-extensible: run the compiled function in a fresh VM realm.
  #|  const vm = require("node:vm");
  #|  const ctx = vm.createContext({});
  #|  Object.defineProperty(ctx, "crypto", desc);
  #|  vm.runInContext("(" + f.toString() + ")()", ctx);
  #|  return calls;
  #|}

///|
#cfg(target="js")
test "random_seed falls back when crypto or getRandomValues getter throws" {
  inspect(with_throwing_crypto_getter(random_seed, false), content="1")
  inspect(with_throwing_crypto_getter(random_seed, true), content="1")
}
