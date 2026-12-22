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
let has_pending_reschedule : @ref.Ref[Bool] = Ref(false)

///|
extern "js" fn get_yield_to_host(f : () -> Unit) -> () -> Unit =
  #| (f) => {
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
  #|       const setImmediate = g.setImmediate
  #|       return () => setImmediate(f)
  #|     } else if (browser && is_native(g.MessageChannel)) {
  #|       const channel = new g.MessageChannel()
  #|       if (typeof channel.port1.ref === "function") {
  #|         // A Node `worker_threads` port (jsdom), which keeps Node running.
  #|         channel.port1.close()
  #|       } else {
  #|         channel.port1.onmessage = () => f()
  #|         return () => channel.port2.postMessage(null)
  #|       }
  #|     }
  #|   } catch (_) {
  #|   }
  #|   return () => setTimeout(f, 0)
  #| }

///|
let yield_to_host : @ref.Ref[(() -> Unit)?] = Ref(None)

///|
/// Perform a new round of scheduling by running all ready coroutines immediately.
/// While running these coroutines, new coroutines may get waken or spawned,
/// these new coroutines will *not* get executed immediately.
/// Instead, they will be executed on the next macrotask cycle of the JavaScript event loop.
/// This give other code in the same JS event loop get a chance to execute and prevent starvation.
pub fn reschedule() -> Unit {
  guard !@coroutine.all_coroutines().is_empty() else {  }
  @coroutine.reschedule()
  // Instead of looping blockingly until there is no ready task,
  // we only perform one round of scheduling here
  // (i.e., only those tasks already ready when `reschedule` is called are run).
  // Remaining tasks are delayed untin the next js event loop,
  // so that those blocking jobs got a chance to execute instead of starving.
  if @coroutine.has_immediately_ready_task() {
    schedule_round()
  }
}

///|
/// Run a round of scheduling in a later macrotask, unless one is already waiting.
/// Use this instead of `reschedule` in callbacks that must not run coroutines
/// before the current JavaScript task finishes.
pub fn schedule_round() -> Unit {
  guard !has_pending_reschedule.val else {  }
  has_pending_reschedule.val = true
  if yield_to_host.val is None {
    yield_to_host.val = Some(
      get_yield_to_host(() => {
        has_pending_reschedule.val = false
        reschedule()
      }),
    )
  }
  yield_to_host.val.unwrap()()
}
