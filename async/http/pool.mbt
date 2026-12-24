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
#derive(Eq, Hash)
priv struct RouteKey {
  hostname : CaseInsensitiveString
  port : UInt16
  proxy : ProxyKey?
}

///|
// A permit covers checkout, opening a connection, and the active lease.
// Idle connections can be reused or evicted once a permit is acquired.
priv struct Route {
  key : RouteKey
  idle : Map[Int64, PhysicalConnection]
  limit : @semaphore.Semaphore
}

///|
priv struct Lease {
  pool : ConnectionPool
  route : Route
  id : Int64
}

///|
priv struct IdleConnection {
  conn : PhysicalConnection
  route : Route
  deadline : Int64
}

///|
priv struct ConnectionPool {
  max_per_host : Int32
  max_idle : Int32
  idle_timeout : Int64
  lifetime : Int64
  mut closed : Bool
  mut next_id : Int64
  routes : Map[RouteKey, Route]
  // Both indexes contain exactly the idle connections. Capacity eviction
  // follows return order, while the timer follows (deadline, connection ID).
  idle : Map[Int64, IdleConnection]
  expiration : @sorted_set.SortedSet[(Int64, Int64)]
  mut evict_worker : @coroutine.Coroutine?
  mut evict_timer : @event_loop.Timer?
}

///|
fn ConnectionPool::new(
  max_per_host : Int32,
  max_idle : Int32,
  idle_timeout : Int32,
  lifetime : Int32,
) -> ConnectionPool {
  let pool = {
    max_per_host,
    max_idle,
    idle_timeout: idle_timeout.to_int64(),
    lifetime: lifetime.to_int64(),
    closed: false,
    next_id: 0,
    routes: {},
    idle: {},
    expiration: SortedSet([]),
    evict_worker: None,
    evict_timer: None,
  }
  pool.evict_worker = Some(
    @coroutine.spawn(() => {
      for ;; {
        @coroutine.suspend()
        pool.evict_expired_idle_connections()
      }
    }),
  )
  pool
}

///|
fn ConnectionPool::close(self : ConnectionPool) -> Unit {
  guard !self.closed else { return }
  self.closed = true
  for _, route in self.routes {
    route.idle.clear()
    while route.limit.get_value() < self.max_per_host {
      // Wake all remaining waiters.
      // As for existing active connections,
      // they would skip `release` after the pool get closed.
      route.limit.release()
    }
  }
  self.routes.clear()
  for _, conn in self.idle {
    conn.conn.close()
  }
  self.idle.clear()
  self.expiration.clear()
  if self.evict_worker is Some(worker) {
    worker.cancel()
    self.evict_worker = None
  }
  if self.evict_timer is Some(timer) {
    timer.cancel()
  }
}

///|
// The timer callback only wakes the worker. Changing the event loop's timer
// set is safe in the worker, even if another operation already rearmed it.
fn ConnectionPool::rearm(self : ConnectionPool) -> Unit {
  guard self.evict_worker is Some(worker) else { return }
  guard self.expiration.iter().head() is Some((next, _)) else {
    if self.evict_timer is Some(timer) {
      self.evict_timer = None
      timer.cancel()
    }
    return
  }
  if self.evict_timer is Some(timer) {
    guard next < timer.expire_time else { return }
    timer.cancel()
  }
  let delay = (next - @event_loop.now()).clamp(
    min=0,
    max=@int.MAX_VALUE.to_int64(),
  )
  let timer = @event_loop.Timer::new(delay.to_int(), () => worker.wake())
  self.evict_timer = Some(timer)
}

///|
fn ConnectionPool::remove_idle(
  self : ConnectionPool,
  id : Int64,
) -> IdleConnection {
  let entry = self.idle.remove_and_get(id).unwrap()
  self.expiration.remove((entry.deadline, id))
  let route = entry.route
  route.idle.remove(id)
  if route.idle.is_empty() && route.limit.get_value() == self.max_per_host {
    self.routes.remove(route.key)
  }
  entry
}

///|
fn ConnectionPool::evict_expired_idle_connections(
  self : ConnectionPool,
) -> Unit {
  let now = @event_loop.now()
  if self.evict_timer is Some(timer) {
    timer.cancel()
    self.evict_timer = None
  }
  while self.expiration.iter().head() is Some((deadline, id)) && deadline <= now {
    self.remove_idle(id).conn.close()
  }
  self.rearm()
}

///|
fn ConnectionPool::release_active(self : ConnectionPool, route : Route) -> Unit {
  guard !self.closed else { return }
  route.limit.release()
  if route.limit.get_value() == self.max_per_host && route.idle.is_empty() {
    self.routes.remove(route.key)
  }
}

///|
fn Lease::detach(self : Lease) -> Unit {
  self.pool.release_active(self.route)
}

///|
fn Lease::release(self : Lease, conn : PhysicalConnection) -> Unit {
  let { pool, route, id, } = self
  let now = @event_loop.now()
  let lifetime_deadline = conn.start_time + pool.lifetime
  if !pool.closed && lifetime_deadline > now {
    if pool.idle.length() >= pool.max_idle {
      let oldest = pool.idle.keys().head().unwrap()
      pool.remove_idle(oldest).conn.close()
    }
    let deadline = @cmp.minimum(now + pool.idle_timeout, lifetime_deadline)
    route.idle[id] = conn
    pool.idle[id] = { conn, route, deadline, }
    pool.expiration.insert((deadline, id))
    pool.release_active(route)
    pool.rearm()
  } else {
    self.detach()
    conn.close()
  }
}

///|
// Prefer a compatible transport. At the limit an idle connection using
// the other protocol can give up its slot for a new connection.
async fn ConnectionPool::reserve(
  self : ConnectionPool,
  route : Route,
  protocol : Protocol,
) -> (Int64, PhysicalConnection)? {
  route.limit.acquire()
  guard !self.closed else { raise Failure("HTTP client is closed") }
  errdefer self.release_active(route)
  @coroutine.check_cancellation()

  // First try to find a reusable idle connection.
  // The connection may be an existing one, or a new one coming from the wait above.
  for id, conn in route.idle {
    if (conn.tls is Some(_)) == (protocol is Https) {
      let entry = self.remove_idle(id)
      self.rearm()
      return Some((id, entry.conn))
    }
  }

  let active_count = self.max_per_host - route.limit.get_value()
  if route.idle.length() + active_count <= self.max_per_host {
    // There is room for a brand new connection, no need to evict anything
    return None
  }

  // There is no room for a new connection in this route,
  // evict the oldest connection inside this route.
  let idle_id = route.idle.keys().head().unwrap()
  self.remove_idle(idle_id).conn.close()
  self.rearm()
  None
}

///|
// Walk through any CONNECT tunnels to the actual socket. Unsolicited bytes
// in any transport buffer, EOF, and read errors all rule out reuse.
async fn PhysicalConnection::healthy(
  self : PhysicalConnection,
) -> Bool noraise + nocancel {
  if self.tls is Some(tls) {
    let ctrl = @io.BinaryReaderImpl::get_controller(tls as &@io.BinaryReader)
    guard ctrl.buffered().is_empty() else { return false }
  }
  match self.transport {
    Proxied(proxy) => !proxy.closed && proxy.physical.healthy()
    Plain(tcp) => {
      let ctrl = @io.BinaryReaderImpl::get_controller(tcp as &@io.BinaryReader)
      guard ctrl.buffered().is_empty() else { return false }
      let status = poll_read(tcp) catch { _ => return false }
      match status {
        WouldBlock => true
        HasData | Eof => false
      }
    }
  }
}

///|
async fn Client::acquire(
  self : Client,
  host : String,
  protocol : Protocol,
  proxy : Proxy?,
) -> ClientConnection {
  let pool = self.pool
  guard !pool.closed else { raise Failure("HTTP client is closed") }
  let (hostname, port) = resolve_host(host, protocol~)
  let key = {
    hostname: CaseInsensitiveString(hostname.to_owned()),
    port,
    proxy: proxy.map(p => p.key),
  }
  let route = pool.routes.get_or_init(key, () => {
    key,
    idle: {},
    limit: Semaphore(pool.max_per_host),
  })
  let candidate = pool.reserve(route, protocol)
  errdefer pool.release_active(route)
  // From this point we own a slot, including when delivery raced cancellation.
  if candidate is Some((id, conn)) {
    if conn.healthy() {
      let lease = { pool, route, id, }
      return conn.checkout(host, self.headers, lease~)
    }
    conn.close()
  }
  let conn = PhysicalConnection::connect(hostname, port, protocol, proxy)
  pool.next_id += 1
  let id = pool.next_id
  conn.checkout(host, self.headers, lease={ pool, route, id, })
}
