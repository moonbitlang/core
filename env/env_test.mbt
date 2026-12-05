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
test {
  let args = @env.args()
  assert_true(!args.is_empty())
}

///|
test "now returns reasonable timestamp" {
  let timestamp = @env.now()
  assert_true(timestamp > 0) // 1970-01-01 00:00:00 UTC
  assert_true(timestamp < 96406502400000UL) // 5025-01-01 00:00:00 UTC
}

///|
test "current_dir returns reasonable directory" {
  let dir = @env.current_dir()
  assert_false(dir is None)
}

///|
test "rand returns requested length or none" {
  match @env.rand(32) {
    Some(bytes) => @test.assert_eq(bytes.length(), 32)
    None => () // acceptable on platforms without entropy
  }
}

///|
test "rand non-positive length probes availability" {
  for n in [0, -1] {
    match @env.rand(n) {
      Some(bytes) => @test.assert_eq(bytes.length(), 0)
      None => () // acceptable on platforms without entropy
    }
  }
}

///|
#cfg(target="wasm")
test "wasm rand succeeds on the test host" {
  guard @env.rand(32) is Some(bytes) else {
    fail("expected WASI random_get to be available")
  }
  @test.assert_eq(bytes.length(), 32)
}

///|
#cfg(target="wasm-gc")
test "wasm-gc rand empty request reports unsupported" {
  assert_true(@env.rand(0) is None)
}

///|
#cfg(target="js")
test "js rand chunks large requests" {
  match @env.rand(0) {
    Some(_) =>
      match @env.rand(65537) {
        Some(bytes) => @test.assert_eq(bytes.length(), 65537)
        None =>
          fail("expected large request to succeed when crypto is available")
      }
    None => () // acceptable when the JS environment has no crypto API
  }
}

///|
/// Calls `f` while `globalThis.crypto` is `null`, then restores it.
/// Returns `false` without calling `f` if `globalThis.crypto` is an existing
/// non-configurable property that is not a writable data property, or if
/// `Reflect.defineProperty` returns `false`; on such hosts, `env_js_wbtest.mbt`
/// still exercises the underlying `get_random_values_js` helper in a fresh
/// Node VM realm.
#cfg(target="js")
extern "js" fn with_null_crypto(f : () -> Unit) -> Bool =
  #|(f) => {
  #|  const saved = Object.getOwnPropertyDescriptor(globalThis, "crypto");
  #|  if (saved !== undefined && !saved.configurable) {
  #|    if ("value" in saved && saved.writable) {
  #|      globalThis.crypto = null;
  #|      try {
  #|        f();
  #|      } finally {
  #|        globalThis.crypto = saved.value;
  #|      }
  #|      return true;
  #|    }
  #|    return false;
  #|  }
  #|  if (!Reflect.defineProperty(globalThis, "crypto", {
  #|    value: null,
  #|    configurable: true,
  #|    writable: true,
  #|  })) {
  #|    return false;
  #|  }
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (saved === undefined) {
  #|      delete globalThis.crypto;
  #|    } else {
  #|      Reflect.defineProperty(globalThis, "crypto", saved);
  #|    }
  #|  }
  #|  return true;
  #|}

///|
#cfg(target="js")
test "js rand reports unsupported when crypto is null" {
  let mut results = []
  if with_null_crypto(() => results = [@env.rand(0), @env.rand(32)]) {
    @test.assert_eq(results, [None, None])
  }
}

///|
test "env var round trip" {
  let key = "__MOONBIT_CORE_ENV_TEST_\{@env.now()}"

  @test.assert_eq(@env.get_env_var(key), None)
  @test.assert_eq(@env.get_env_vars().get(key), None)

  @env.set_env_var(key, "")
  @test.assert_eq(@env.get_env_var(key), Some(""))
  @test.assert_eq(@env.get_env_vars().get(key), Some(""))

  let value = "value_\{@env.now()}"
  @env.set_env_var(key, value)
  @test.assert_eq(@env.get_env_var(key), Some(value))
  @test.assert_eq(@env.get_env_vars().get(key), Some(value))

  @env.unset_env_var(key)
  @test.assert_eq(@env.get_env_var(key), None)
  @test.assert_eq(@env.get_env_vars().get(key), None)
}

///|
test "unicode env var round trip" {
  let key = "__MOONBIT_CORE_ENV_TEST_中文字符_\{@env.now()}"

  @test.assert_eq(@env.get_env_var(key), None)
  @test.assert_eq(@env.get_env_vars().get(key), None)

  @env.set_env_var(key, "")
  @test.assert_eq(@env.get_env_var(key), Some(""))
  @test.assert_eq(@env.get_env_vars().get(key), Some(""))

  let value = "环境变量_\{@env.now()}"
  @env.set_env_var(key, value)
  @test.assert_eq(@env.get_env_var(key), Some(value))
  @test.assert_eq(@env.get_env_vars().get(key), Some(value))

  @env.unset_env_var(key)
  @test.assert_eq(@env.get_env_var(key), None)
  @test.assert_eq(@env.get_env_vars().get(key), None)
}

///|
#cfg(target="wasm")
test "WASIp1 env values preserve delimiters and the old sentinel" {
  let key = "__MOONBIT_CORE_ENV_WASI_TEST_" + @env.now().to_string()
  for value in ["a=b=c", "line1\nline2", "ffi_end_of_/string_array"] {
    @env.set_env_var(key, value)
    @test.assert_eq(@env.get_env_var(key), Some(value))
    @test.assert_eq(@env.get_env_vars().get(key), Some(value))
  }
  @env.unset_env_var(key)
  inspect(@env.get_env_var(key) is None, content="true")
}
