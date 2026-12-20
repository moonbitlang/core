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
/// Get current time since Unix EPOCH in milliseconds.
/// The event loop uses the same timer as `now()` for timers.
pub fn now() -> Int64 {
  @env.now().reinterpret_as_int64()
}

///|
/// Perform a new round of scheduling by running all ready coroutines immediately.
/// While running these coroutines, new coroutines may get waken or spawned,
/// these new coroutines will *not* get executed immediately.
/// Instead, they will be executed in a later JavaScript task (see `yield_to_host`).
/// This give other code in the same JS event loop get a chance to execute and prevent starvation.
pub fn reschedule() -> Unit {
  guard !@coroutine.all_coroutines().is_empty() else {  }
  @coroutine.reschedule()
  // Instead of looping blockingly until there is no ready task,
  // we only perform one round of scheduling here
  // (i.e., only those tasks already ready when `reschedule` is called are run).
  // Remaining tasks are delayed until a later JS task,
  // so that those blocking jobs got a chance to execute instead of starving.
  yield_to_host(@coroutine.has_immediately_ready_task())
}

///|
/// Run `reschedule` again in a later JavaScript task if `more` is set.
///
/// Browsers clamp nested `setTimeout(0)` to at least 4 ms, and a coroutine
/// handoff (for example each chunk of an HTTP response body) waits one such
/// round, so reading a response used to cost about 1 s per MiB. Two runtimes
/// get an unclamped way to start a new task, which still lets timers, IO,
/// rendering and input run between rounds:
///
/// - Node and Bun (and Deno 2.4+, which reports a Node version) use
///   `setImmediate`.
/// - Browser pages and workers without Node integration use a native
///   `MessageChannel` message.
///
/// Every other host keeps `setTimeout`, because look-alikes break the
/// guarantee: Cloudflare Workers deliver channel messages as promise
/// reactions, React Native batches nested `setImmediate` callbacks, polyfills
/// may build `setImmediate` on `process.nextTick`, some sandboxes install a
/// throwing `setImmediate` stub, and a Node-backed message port (jsdom) keeps
/// the process from exiting.
///
/// As a backstop, after `FAST_ROUND_LIMIT` fast rounds every round goes
/// through `setTimeout` until one such round has run.
fn yield_to_host(more : Bool) -> Unit {
  guard more else {  }
  let post = if yield_to_host_cache is [post] {
    post
  } else {
    let post = make_yield_to_host(reschedule, FAST_ROUND_LIMIT)
    yield_to_host_cache.push(post)
    post
  }
  post()
}

///|
/// How many fast rounds may run before one round waits for a `setTimeout`.
const FAST_ROUND_LIMIT : Int32 = 1000

///|
/// The poster `yield_to_host` makes on first use: one `MessageChannel` for the
/// whole program rather than one per round.
let yield_to_host_cache : Array[() -> Unit] = []

///|
extern "js" fn make_yield_to_host(
  f : () -> Unit,
  round_limit : Int32,
) -> () -> Unit =
  #| (f, round_limit) => {
  #|   let fast = null
  #|   // Detection reads host objects that can throw (a cross-origin frame
  #|   // named "process" is `window.process`); any failure keeps `setTimeout`.
  #|   try {
  #|     const g = globalThis
  #|     const versions = typeof g.process === "object" && g.process !== null
  #|       ? g.process.versions || {}
  #|       : {}
  #|     const node_like = typeof versions.node === "string" ||
  #|       typeof versions.bun === "string"
  #|     const nav = typeof g.navigator === "object" && g.navigator !== null
  #|       ? g.navigator
  #|       : {}
  #|     const batched_host = nav.product === "ReactNative" ||
  #|       nav.userAgent === "Cloudflare-Workers"
  #|     const is_native = (fn) => typeof fn === "function" &&
  #|       /\{\s*\[native code\]\s*\}\s*$/.test(Function.prototype.toString.call(fn))
  #|     const browser = !node_like && (
  #|       (typeof g.document === "object" && g.document !== null && g.window === g) ||
  #|       (typeof g.WorkerGlobalScope === "function" && g instanceof g.WorkerGlobalScope)
  #|     )
  #|     if (batched_host) {
  #|       // `setTimeout` only.
  #|     } else if (node_like && typeof g.setImmediate === "function") {
  #|       // Looked up on each call, like `setTimeout`, so fake timers installed
  #|       // or removed later still apply.
  #|       // If it is missing or throws (a sandbox stub), use `setTimeout` for
  #|       // good.
  #|       fast = () => {
  #|         try {
  #|           if (typeof g.setImmediate === "function") {
  #|             g.setImmediate(f)
  #|             return
  #|           }
  #|         } catch (_) {
  #|           fast = null
  #|         }
  #|         setTimeout(f, 0)
  #|       }
  #|     } else if (browser && is_native(g.MessageChannel)) {
  #|       const channel = new g.MessageChannel()
  #|       if (typeof channel.port1.ref === "function") {
  #|         // A Node `worker_threads` port (jsdom), which keeps Node running.
  #|         channel.port1.close()
  #|       } else {
  #|         channel.port1.onmessage = () => f()
  #|         fast = () => channel.port2.postMessage(null)
  #|       }
  #|     }
  #|   } catch (_) {
  #|     fast = null
  #|   }
  #|   // Fast rounds posted since a `setTimeout` round last ran.
  #|   let rounds = 0
  #|   const run_slow = () => {
  #|     rounds = 0
  #|     f()
  #|   }
  #|   return () => {
  #|     if (fast === null) {
  #|       setTimeout(f, 0)
  #|     } else if (rounds >= round_limit) {
  #|       setTimeout(run_slow, 0)
  #|     } else {
  #|       rounds += 1
  #|       fast()
  #|     }
  #|   }
  #| }
