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
pub impl[K : Eq, V : Eq] Eq for SortedMap[K, V] with fn equal(self, other) {
  guard self.size == other.size else { return false }
  let iter = self.iter()
  let iter1 = other.iter()
  while iter.next() is Some(a) && iter1.next() is Some(b) {
    guard a == b else { break false }
  } nobreak {
    true
  }
}

///|
/// Compares two maps: a map with fewer entries is smaller; maps of the same
/// size are compared lexicographically by their `(key, value)` entries in
/// ascending key order. This is the same ordering as
/// `@immut/sorted_map.SortedMap`. It returns `0` exactly when the maps are
/// equal under `==`, provided the `Compare` and `Eq` impls of `K` and `V` agree.
pub impl[K : Compare, V : Compare] Compare for SortedMap[K, V] with fn compare(
  self,
  other,
) -> Int32 {
  guard self.size == other.size else { return self.size - other.size }
  let iter = self.iter()
  let iter1 = other.iter()
  while iter.next() is Some(a) && iter1.next() is Some(b) {
    let cmp = a.compare(b)
    guard cmp is 0 else { break cmp }
  } nobreak {
    0
  }
}

///|
fn[K, V] new_sorted_map() -> SortedMap[K, V] {
  { root: None, size: 0, }
}

///|
/// Creates a sorted map from an array of key-value pairs.
/// Takes O(n) for strictly ascending or descending keys, otherwise O(n log n).
/// A strictly ordered prefix is built in O(k), then the remaining entries are
/// inserted normally. Keys must satisfy the `Compare` laws: floating keys and
/// floating components of derived/composite keys must not be NaN.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.SortedMap([(1, "one"), (2, "two")])
///   assert_true(map.get(1) == Some("one"))
/// }
/// ```
#alias(from_array)
#as_free_fn(from_array)
#alias(of, deprecated="Use from_array instead")
#as_free_fn(of, deprecated="Use from_array instead")
pub fn[K : Compare, V] SortedMap::SortedMap(
  entries : ArrayView[(K, V)],
) -> SortedMap[K, V] {
  let { length: prefix_len, ascending, } = sorted_map_ordered_prefix(entries)
  let prefix = entries[:prefix_len]
  let map = {
    root: sorted_map_build_ordered(prefix, 0, prefix_len, ascending),
    size: prefix_len,
  }
  for (key, value) in entries[prefix_len:] {
    map.set(key, value)
  }
  map
}

///|
#valtype
priv struct OrderedPrefix {
  length : Int32
  ascending : Bool
}

///|
// Return the length and direction of the strictly ordered prefix. The first
// duplicate or ordering violation belongs to the suffix inserted with set.
fn[K : Compare, V] sorted_map_ordered_prefix(
  entries : ArrayView[(K, V)],
) -> OrderedPrefix {
  let len = entries.length()
  if len < 2 {
    return { length: len, ascending: true, }
  }
  let ascending = entries[0].0 < entries[1].0
  if !ascending && !(entries[1].0 < entries[0].0) {
    return { length: 1, ascending: true, }
  }
  for i in 2..<len {
    let previous = entries[i - 1].0
    let current = entries[i].0
    if ascending {
      guard previous < current else { return { length: i, ascending, } }
    } else {
      guard current < previous else { return { length: i, ascending, } }
    }
  }
  { length: len, ascending, }
}

///|
fn[K, V] sorted_map_build_ordered(
  entries : ArrayView[(K, V)],
  start : Int32,
  end : Int32,
  ascending : Bool,
) -> Node[K, V]? {
  guard start < end else { return None }
  let middle = start + (end - start) / 2
  let index = if ascending { middle } else { entries.length() - 1 - middle }
  let (key, value) = entries[index]
  let left = sorted_map_build_ordered(entries, start, middle, ascending)
  let right = sorted_map_build_ordered(entries, middle + 1, end, ascending)
  let height = 1 + Int32::max(height(left), height(right))
  Some({ key, value, left, right, height, })
}

///|
/// FIXME: (remove this line will break formatter)
/// ```mbt check
/// test {
///   let map = @sorted_map.SortedMap([])
///   map.set(1, "a")
///   map.set(2, "b")
///   map.set(2, "c") // updates value for key 2
///   debug_inspect(map.get(1), content="Some(\"a\")")
///   debug_inspect(map.get(2), content="Some(\"c\")")
/// }
/// ```
#alias("_[_]=_")
#alias(add, deprecated="Use set instead")
#owned(value)
pub fn[K : Compare, V] SortedMap::set(
  self : SortedMap[K, V],
  key : K,
  value : V,
) -> Unit {
  let (new_root, inserted) = add_node(self.root, key, value)
  if self.root != new_root {
    self.root = new_root
  }
  if inserted {
    self.size += 1
  }
}

///|
fn[K : Compare, V] SortedMap::find_node(
  self : SortedMap[K, V],
  key : K,
) -> Node[K, V]? {
  for x = self.root {
    match x {
      Some(node) => {
        let cmp = key.compare(node.key)
        if cmp == 0 {
          break Some(node)
        } else if cmp > 0 {
          continue node.right
        } else {
          continue node.left
        }
      }
      None => break None
    }
  }
}

///|
/// Removes the entry for the given key. Does nothing if the key is not present.
pub fn[K : Compare, V] SortedMap::remove(
  self : SortedMap[K, V],
  key : K,
) -> Unit {
  ignore(self.remove_and_get(key))
}

///|
/// Removes the entry for `key` and returns its value, or returns `None` and
/// leaves the map unchanged if `key` is absent. The key is looked up once,
/// unlike a `get` followed by a `remove`.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.from_array([(1, "a"), (2, "b")])
///   debug_inspect(map.remove_and_get(1), content="Some(\"a\")")
///   debug_inspect(map.remove_and_get(1), content="None")
///   inspect(map.length(), content="1")
/// }
/// ```
pub fn[K : Compare, V] SortedMap::remove_and_get(
  self : SortedMap[K, V],
  key : K,
) -> V? {
  guard self.root is Some(old_root) else { return None }
  let (new_root, removed) = delete_node(old_root, key)
  if removed is Some(_) {
    self.root = new_root
    self.size -= 1
  }
  removed
}

///|
/// Returns the value associated with the key, or `None` if not found.
pub fn[K : Compare, V] SortedMap::get(self : SortedMap[K, V], key : K) -> V? {
  match self.find_node(key) {
    Some(node) => Some(node.value)
    None => None
  }
}

///|
/// Returns the value for the key. Panics if the key is not present.
#alias("_[_]")
pub fn[K : Compare, V] SortedMap::at(self : SortedMap[K, V], key : K) -> V {
  match self.find_node(key) {
    Some(node) => node.value
    None => panic()
  }
}

///|
/// Returns the value for the key if present, otherwise inserts the value
/// produced by `init` and returns it.
///
/// `init` may read or write `self`. Its result is stored under `key` once it
/// returns, replacing any value that `init` itself stored under `key`.
/// If `key` is present, `init` is not called. If `init` raises, the error is
/// propagated without inserting its result. Side effects performed by `init`,
/// including changes to this map, are not rolled back.
pub fn[K : Compare, V] SortedMap::get_or_init(
  self : SortedMap[K, V],
  key : K,
  init : () -> V raise?,
) -> V raise? {
  match self.get(key) {
    Some(v) => v
    None => {
      let v = init()
      self.set(key, v)
      v
    }
  }
}

///|
/// Inserts `default` for `key` if it is absent, otherwise replaces the existing
/// value with `f(existing)`. The pairing of an eager `default` value with a
/// modifier function lets the canonical counter pattern read literally:
///
/// # Example
/// ```mbt check
/// test {
///   let counts : @sorted_map.SortedMap[String, Int32] = SortedMap([])
///   counts.update_or_default("a", 1, x => x + 1)
///   counts.update_or_default("a", 1, x => x + 1)
///   counts.update_or_default("b", 1, x => x + 1)
///   debug_inspect(counts.get("a"), content="Some(2)")
///   debug_inspect(counts.get("b"), content="Some(1)")
/// }
/// ```
///
/// Note: `f` is *not* applied to `default` on first insertion — `default` is
/// the value stored when the key is absent. This mirrors Java's `Map.merge`
/// and Rust's `Entry::and_modify(f).or_insert(default)`.
///
/// `f` may read or write `self`. Its result is stored under `key` once it
/// returns, even if `f` removed `key`.
/// If `f` raises, the error is propagated without storing a replacement value.
/// Side effects performed by `f`, including changes to this map, are not rolled
/// back. For an absent key, `default` is inserted without calling `f`.
pub fn[K : Compare, V] SortedMap::update_or_default(
  self : SortedMap[K, V],
  key : K,
  default : V,
  f : (V) -> V raise?,
) -> Unit raise? {
  match self.find_node(key) {
    Some(node) => {
      let new_value = f(node.value)
      // Re-locate `key` in case `f` modified `self`.
      match self.find_node(key) {
        Some(cur) => cur.value = new_value
        None => self.set(key, new_value)
      }
    }
    None => self.set(key, default)
  }
}

///|
/// Replaces, inserts, or removes the entry for `key` in one step: `f` sees the
/// current value if there is one, and its result becomes the new value, or
/// removes the key when it is `None`.
///
/// * If the key exists and `f` returns `Some(new_value)`, the value is replaced.
/// * If the key exists and `f` returns `None`, the entry is removed.
/// * If the key doesn't exist and `f` returns `Some(new_value)`, a new entry is
///   inserted.
/// * If the key doesn't exist and `f` returns `None`, nothing changes.
///
/// `f` is called before the map is modified, so it may read or write `self`.
/// Its result is applied to the map as it stands once `f` returns.
/// If `f` raises, the error is propagated without modifying the map. Side
/// effects performed by `f` are not rolled back.
///
/// # Example
///
/// ```mbt check
/// test {
///   let map = @sorted_map.SortedMap([("a", 1), ("b", 2)])
///   map.update("a", v => Some(v.unwrap_or(0) + 10))
///   map.update("c", v => Some(v.unwrap_or(3)))
///   map.update("b", _ => None)
///   debug_inspect(map.to_array(), content="[(\"a\", 11), (\"c\", 3)]")
/// }
/// ```
pub fn[K : Compare, V] SortedMap::update(
  self : SortedMap[K, V],
  key : K,
  f : (V?) -> V? raise?,
) -> Unit raise? {
  match f(self.get(key)) {
    Some(value) => self.set(key, value)
    None => self.remove(key)
  }
}

///|
/// Returns the value for the key if present, otherwise returns `default`.
pub fn[K : Compare, V] SortedMap::get_or_default(
  self : SortedMap[K, V],
  key : K,
  default : V,
) -> V {
  match self.get(key) {
    Some(v) | (None with v = default) => v
  }
}

///|
/// Returns `true` if the map contains the given key.
pub fn[K : Compare, V] SortedMap::contains(
  self : SortedMap[K, V],
  key : K,
) -> Bool {
  self.find_node(key) is Some(_)
}

///|
/// Returns `true` if the map contains `key` and its associated value equals
/// `value`.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.from_array([(1, "a"), (2, "b")])
///   inspect(map.contains_kv(1, "a"), content="true")
///   inspect(map.contains_kv(1, "b"), content="false")
///   inspect(map.contains_kv(3, "a"), content="false")
/// }
/// ```
pub fn[K : Compare, V : Eq] SortedMap::contains_kv(
  self : SortedMap[K, V],
  key : K,
  value : V,
) -> Bool {
  self.find_node(key) is Some(node) && node.value == value
}

///|
/// Returns `true` if the map contains no entries.
pub fn[K, V] SortedMap::is_empty(self : SortedMap[K, V]) -> Bool {
  self.size == 0
}

///|
/// Returns the count of key-value pairs in the map.
#alias(size, deprecated)
pub fn[K, V] SortedMap::length(self : SortedMap[K, V]) -> Int32 {
  self.size
}

///|
/// Removes all entries from the map.
pub fn[K, V] SortedMap::clear(self : SortedMap[K, V]) -> Unit {
  self.root = None
  self.size = 0
}

///|
/// Calls `f` on each key-value pair in ascending key order.
///
/// If `f` structurally modifies the map (inserts or removes keys, or clears
/// it), the result is unspecified, though memory-safe.
pub fn[K, V] SortedMap::each(
  self : SortedMap[K, V],
  f : (K, V) -> Unit raise?,
) -> Unit raise? {
  fn dfs(root : Node[K, V]?) -> Unit raise? {
    if root is Some(root) {
      dfs(root.left)
      f(root.key, root.value)
      dfs(root.right)
    }
  }

  dfs(self.root)
}

///|
/// Calls `f` on each key-value pair with its index (0-based), in ascending key order.
///
/// If `f` structurally modifies the map (inserts or removes keys, or clears
/// it), the result is unspecified, though memory-safe.
pub fn[K, V] SortedMap::eachi(
  self : SortedMap[K, V],
  f : (Int32, K, V) -> Unit raise?,
) -> Unit raise? {
  let mut i = 0
  self.each((k, v) => {
    f(i, k, v)
    i += 1
  })
}

///|
/// Returns an iterator over the keys in ascending order.
///
/// If the map is structurally modified (keys inserted or removed, or the map
/// cleared) while the iterator is in use, what it yields is unspecified,
/// though memory-safe.
#alias(keys_as_iter, deprecated)
pub fn[K, V] SortedMap::keys(self : SortedMap[K, V]) -> Iter[K] {
  let todo_list = []
  let mut next_node = self.root
  Iter(
    fn() {
      for x = next_node {
        match x {
          Some({ left, key, value: _, right, height: _, }) =>
            if left is None {
              next_node = right
              break Some(key)
            } else {
              todo_list.push((key, right))
              continue left
            }
          None if todo_list.pop() is Some((key, right)) => {
            next_node = right
            break Some(key)
          }
          None => break None
        }
      }
    },
    size_hint=self.size,
  )
}

///|
/// Returns an iterator over the values in ascending key order.
///
/// If the map is structurally modified (keys inserted or removed, or the map
/// cleared) while the iterator is in use, what it yields is unspecified,
/// though memory-safe.
#alias(values_as_iter, deprecated)
pub fn[K, V] SortedMap::values(self : SortedMap[K, V]) -> Iter[V] {
  let todo_list = []
  let mut next_node = self.root
  Iter(
    fn() {
      for x = next_node {
        match x {
          Some({ left, key: _, value, right, height: _, }) =>
            if left is None {
              next_node = right
              break Some(value)
            } else {
              todo_list.push((value, right))
              continue left
            }
          None if todo_list.pop() is Some((value, right)) => {
            next_node = right
            break Some(value)
          }
          None => break None
        }
      }
    },
    size_hint=self.size,
  )
}

///|
/// Returns an array of all key-value pairs in ascending key order.
pub fn[K, V] SortedMap::to_array(self : SortedMap[K, V]) -> Array[(K, V)] {
  [
    for k, v in self => (k, v)
  ]
}

///|
/// Return an iterator via `iter`.
///
/// If the map is structurally modified (keys inserted or removed, or the map
/// cleared) while the iterator is in use, what it yields is unspecified,
/// though memory-safe.
#alias(iterator, deprecated)
pub fn[K, V] SortedMap::iter(self : SortedMap[K, V]) -> Iter[(K, V)] {
  let todo_list = []
  let mut next_node = self.root
  Iter(
    fn() {
      for x = next_node {
        match x {
          Some({ left, key, value, right, height: _, }) =>
            // With no left subtree, yield immediately instead of allocating
            // a pending-entry tuple only to pop it in the next loop step.
            if left is None {
              next_node = right
              break Some((key, value))
            } else {
              todo_list.push((key, value, right))
              continue left
            }
          None if todo_list.pop() is Some((key, value, right)) => {
            next_node = right
            break Some((key, value))
          }
          None => break None
        }
      }
    },
    size_hint=self.size,
  )
}

///|
/// Return an iterator via `iter2`.
///
/// If the map is structurally modified (keys inserted or removed, or the map
/// cleared) while the iterator is in use, what it yields is unspecified,
/// though memory-safe.
#alias(iterator2, deprecated)
pub fn[K, V] SortedMap::iter2(self : SortedMap[K, V]) -> Iter2[K, V] {
  self.iter()
}

///|
/// Creates a sorted map from an iterator of key-value pairs.
#as_free_fn
#alias(from_iterator, deprecated)
#as_free_fn(from_iterator, deprecated)
pub fn[K : Compare, V] SortedMap::from_iter(
  iter : Iter[(K, V)],
) -> SortedMap[K, V] {
  let m = new_sorted_map()
  while iter.next() is Some((k, v)) {
    m[k] = v
  }
  m
}

///|
/// Returns an iterator over the key-value pairs whose keys are within the
/// specified range [low, high] (both bounds inclusive).
///
/// If the map is structurally modified (keys inserted or removed, or the map
/// cleared) while the iterator is in use, what it yields is unspecified,
/// though memory-safe.
#label_migration(low, allow_positional=true)
#label_migration(high, allow_positional=true)
pub fn[K : Compare, V] SortedMap::range(
  self : SortedMap[K, V],
  low~ : K,
  high~ : K,
) -> Iter2[K, V] {
  let todo_list = []
  let mut next_node = self.root
  Iter(fn() {
    for x = next_node {
      match x {
        Some({ left, key, value, right, height: _, }) => {
          let cmp_key_low = key.compare(low)
          let cmp_key_high = key.compare(high)
          if cmp_key_low < 0 {
            // `key < low`, the left subtree and the key itself
            // are all below the range, skip to the right subtree
            continue right
          } else if cmp_key_high > 0 {
            // `key > high`, the right subtree and the key itself
            // are all above the range, skip to the left subtree
            continue left
            // `low <= key <= high`,
            // the value itself falls in the range,
            // and both the left and right sub tree need to be visited
          } else if left is None {
            next_node = right
            break Some((key, value))
          } else {
            todo_list.push((key, value, right))
            continue left
          }
        }
        None if todo_list.pop() is Some((key, value, right)) => {
          next_node = right
          break Some((key, value))
        }
        None => break None
      }
    }
  })
}

///|
/// Creates a shallow copy of the sorted map.
///
/// This operation creates a new map with the same structure and contents as the
/// original map. The copy is independent - modifications to the copy will not
/// affect the original map and vice versa.
///
/// This is more efficient than creating a new map and inserting all elements,
/// as it preserves the tree structure without needing to rebalance.
///
/// Parameters:
///
/// * `self` : The sorted map to copy.
///
/// Returns a new sorted map with the same contents and structure.
///
/// Example:
///
/// ```mbt check
/// test {
///   let map1 = @sorted_map.from_array([(1, "a"), (2, "b"), (3, "c")])
///   let map2 = map1.copy()
///   map2.set(4, "d")
///   inspect(map1.length(), content="3")
///   inspect(map2.length(), content="4")
/// }
/// ```
#alias(clone, deprecated)
pub fn[K, V] SortedMap::copy(self : SortedMap[K, V]) -> SortedMap[K, V] {
  fn copy_node(node : Node[K, V]?) -> Node[K, V]? {
    match node {
      None => None
      Some({ key, value, left, right, height, }) =>
        Some({
          key,
          value,
          left: copy_node(left),
          right: copy_node(right),
          height,
        })
    }
  }

  { root: copy_node(self.root), size: self.size, }
}

///|
/// Applies `f` to each key-value pair in ascending key order and returns a new
/// map with the results, keeping the original keys. `self` is unchanged.
///
/// If `f` raises, iteration stops immediately and the error propagates.
/// If `f` structurally modifies `self`, the result is unspecified, though
/// memory-safe.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.from_array([(1, 10), (2, 20)])
///   let doubled = map.map((k, v) => k + v)
///   debug_inspect(doubled.to_array(), content="[(1, 11), (2, 22)]")
///   debug_inspect(map.to_array(), content="[(1, 10), (2, 20)]")
/// }
/// ```
pub fn[K, V, V2] SortedMap::map(
  self : SortedMap[K, V],
  f : (K, V) -> V2 raise?,
) -> SortedMap[K, V2] raise? {
  let mut size = 0
  fn map_node(node : Node[K, V]?) -> Node[K, V2]? raise? {
    match node {
      None => None
      Some({ key, value, left, right, .. }) => {
        let left = map_node(left)
        let value = f(key, value)
        let right = map_node(right)
        size += 1
        let height = 1 + Int32::max(height(left), height(right))
        Some({ key, value, left, right, height, })
      }
    }
  }

  let root = map_node(self.root)
  { root, size, }
}

///|
/// Returns a new sorted map holding the key-value pairs for which `f` returns
/// `true`. `self` is unchanged.
///
/// `true` means *keep*, as with `Array::filter`. To filter in place instead,
/// use `SortedMap::retain`.
///
/// If `f` structurally modifies `self`, the result is unspecified, though
/// memory-safe.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.from_array([("a", 1), ("b", 2), ("c", 3), ("d", 4)])
///   let even = map.filter((_k, v) => v % 2 == 0)
///   debug_inspect(even.to_array(), content="[(\"b\", 2), (\"d\", 4)]")
///   inspect(map.length(), content="4")
/// }
/// ```
pub fn[K, V] SortedMap::filter(
  self : SortedMap[K, V],
  f : (K, V) -> Bool raise?,
) -> SortedMap[K, V] raise? {
  let kept : Array[(K, V)] = []
  self.each((k, v) => if f(k, v) { kept.push((k, v)) })
  {
    root: sorted_map_build_ordered(kept, 0, kept.length(), true),
    size: kept.length(),
  }
}

///|
/// Keeps only the key-value pairs for which `f` returns `true`, removing the
/// rest in place.
///
/// `true` means *keep*, as with `SortedMap::filter`, which returns a new map
/// and leaves `self` unchanged; use `retain` when the original is no longer
/// needed. `f` must not modify the map: the result is then unspecified, though
/// memory-safe.
///
/// # Example
/// ```mbt check
/// test {
///   let map = @sorted_map.from_array([("a", 1), ("b", 2), ("c", 3), ("d", 4)])
///   map.retain((_k, v) => v % 2 == 0)
///   debug_inspect(map.to_array(), content="[(\"b\", 2), (\"d\", 4)]")
/// }
/// ```
#locals(f)
pub fn[K, V] SortedMap::retain(
  self : SortedMap[K, V],
  f : (K, V) -> Bool,
) -> Unit {
  guard self.root is Some(old_root) else { return }
  // Detach the old tree upfront so kept nodes can be relinked in place without
  // risking cycles even if `f` writes to `self`.
  self.root = None
  self.size = 0
  let kept : Array[Node[K, V]] = []
  let todo : Array[Node[K, V]] = []
  for cur = (Some(old_root) : Node[K, V]?) {
    match cur {
      Some(n) => {
        todo.push(n)
        continue n.left
      }
      None =>
        match todo.pop() {
          Some(n) => {
            let right = n.right
            if f(n.key, n.value) {
              kept.push(n)
            }
            continue right
          }
          None => break
        }
    }
  }
  self.root = rebuild_ordered_nodes(kept, 0, kept.length())
  self.size = kept.length()
}

///|
fn[K, V] rebuild_ordered_nodes(
  nodes : Array[Node[K, V]],
  start : Int32,
  end : Int32,
) -> Node[K, V]? {
  guard start < end else { return None }
  let mid = start + (end - start) / 2
  let node = nodes[mid]
  let left = rebuild_ordered_nodes(nodes, start, mid)
  let right = rebuild_ordered_nodes(nodes, mid + 1, end)
  node.left = left
  node.right = right
  node.height = 1 + Int32::max(height(left), height(right))
  Some(node)
}

///|
/// Merges two sorted maps into a new map. Returns a new map containing all
/// key-value pairs from both maps. When both maps contain the same key, the
/// value from `other` takes precedence.
///
/// This is a pure operation - it does not modify either of the input maps.
///
/// Parameters:
///
/// * `self` : The first sorted map.
/// * `other` : The second sorted map whose values take precedence in case of
/// key conflicts.
///
/// Returns a new sorted map containing all entries from both maps.
///
/// Example:
///
/// ```mbt check
/// test {
///   let map1 = @sorted_map.from_array([(1, "a"), (2, "b")])
///   let map2 = @sorted_map.from_array([(2, "c"), (3, "d")])
///   let merged = map1.merge(map2)
///   debug_inspect(merged.get(1), content="Some(\"a\")")
///   debug_inspect(merged.get(2), content="Some(\"c\")")
///   debug_inspect(merged.get(3), content="Some(\"d\")")
/// }
/// ```
pub fn[K : Compare, V] SortedMap::merge(
  self : SortedMap[K, V],
  other : SortedMap[K, V],
) -> SortedMap[K, V] {
  let result = self.copy()
  other.each((k, v) => result.set(k, v))
  result
}

///|
/// Merges another sorted map into this map in-place. Updates the current map by
/// adding all key-value pairs from `other`. When both maps contain the same key,
/// the value from `other` overwrites the value in this map.
///
/// This is a mutating operation - it modifies the receiver map.
///
/// Parameters:
///
/// * `self` : The sorted map to be modified.
/// * `other` : The sorted map whose entries will be added to `self`.
///
/// Example:
///
/// ```mbt check
/// test {
///   let map1 = @sorted_map.from_array([(1, "a"), (2, "b")])
///   let map2 = @sorted_map.from_array([(2, "c"), (3, "d")])
///   map1.merge_in_place(map2)
///   debug_inspect(map1.get(1), content="Some(\"a\")")
///   debug_inspect(map1.get(2), content="Some(\"c\")")
///   debug_inspect(map1.get(3), content="Some(\"d\")")
/// }
/// ```
pub fn[K : Compare, V] SortedMap::merge_in_place(
  self : SortedMap[K, V],
  other : SortedMap[K, V],
) -> Unit {
  other.each((k, v) => self.set(k, v))
}

// AVL tree operations

///|
fn[K, V] replace_root_with_min(
  root : Node[K, V],
  node : Node[K, V],
) -> Node[K, V]? {
  let (l, r) = (node.left, node.right)
  match l {
    None => {
      root.key = node.key
      root.value = node.value
      r
    }
    Some(ln) => {
      node.left = replace_root_with_min(root, ln)
      Some(balance(node))
    }
  }
}

///|
fn[K, V] Node::update_height(self : Node[K, V]) -> Unit {
  self.height = 1 + height(self.left).max(height(self.right))
}

///|
fn[K, V] height_ge(x1 : Node[K, V]?, x2 : Node[K, V]?) -> Bool {
  match (x1, x2) {
    (
      Some({ height: h1, .. })
      | (None with h1 = 0),
      Some({ height: h2, .. })
      | (None with h2 = 0),
    ) => h1 >= h2
  }
}

///|
#owned(root)
fn[K, V] balance(root : Node[K, V]) -> Node[K, V] {
  let (l, r) = (root.left, root.right)
  let (hl, hr) = (height(l), height(r))
  let new_root = if hl > hr + 1 {
    let { left: ll, right: lr, .. } = l.unwrap()
    if height_ge(ll, lr) {
      rotate_r(root)
    } else {
      rotate_lr(root)
    }
  } else if hr > hl + 1 {
    let { left: rl, right: rr, .. } = r.unwrap()
    if height_ge(rr, rl) {
      rotate_l(root)
    } else {
      rotate_rl(root)
    }
  } else {
    root
  }
  new_root.update_height()
  new_root
}

///|
#owned(n)
fn[K, V] rotate_l(n : Node[K, V]) -> Node[K, V] {
  let r = n.right.unwrap()
  n.right = r.left
  // Update n's height before storing it: the store consumes the owned `n`
  // reference, and touching `n` afterwards would force an extra
  // incref/decref pair to keep it alive across the store.
  n.update_height()
  r.left = Some(n)
  r.update_height()
  r
}

///|
#owned(n)
fn[K, V] rotate_r(n : Node[K, V]) -> Node[K, V] {
  let l = n.left.unwrap()
  n.left = l.right
  // See rotate_l: keep the consuming store as the last use of `n`.
  n.update_height()
  l.right = Some(n)
  l.update_height()
  l
}

///|
#owned(n)
fn[K, V] rotate_lr(n : Node[K, V]) -> Node[K, V] {
  let l = n.left.unwrap()
  let v = rotate_l(l)
  n.left = Some(v)
  rotate_r(n)
}

///|
#owned(n)
fn[K, V] rotate_rl(n : Node[K, V]) -> Node[K, V] {
  let r = n.right.unwrap()
  let v = rotate_r(r)
  n.right = Some(v)
  rotate_l(n)
}

///|
#owned(value)
fn[K : Compare, V] add_node(
  root : Node[K, V]?,
  key : K,
  value : V,
) -> (Node[K, V]?, Bool) {
  match root {
    None => (Some(new_node(key, value)), true)
    Some(n) =>
      if key == n.key {
        n.value = value
        (Some(n), false)
      } else {
        let (l, r) = (n.left, n.right)
        if key < n.key {
          let (nl, inserted) = add_node(l, key, value)
          n.left = nl
          (Some(balance(n)), inserted)
        } else {
          let (nr, inserted) = add_node(r, key, value)
          n.right = nr
          (Some(balance(n)), inserted)
        }
      }
  }
}

///|
fn[K : Compare, V] delete_node(root : Node[K, V], key : K) -> (Node[K, V]?, V?) {
  let cmp = key.compare(root.key)
  if cmp == 0 {
    let removed = root.value
    let (l, r) = (root.left, root.right)
    let n = match (l, r) {
      (Some(_), Some(nr)) => {
        root.right = replace_root_with_min(root, nr)
        Some(balance(root))
      }
      (None, Some(_)) => r
      (Some(_), None) | (None, None) => l
    }
    (n, Some(removed))
  } else if cmp < 0 {
    match root.left {
      None => (Some(root), None)
      Some(l) => {
        let (nl, removed) = delete_node(l, key)
        root.left = nl
        let root = if removed is Some(_) { balance(root) } else { root }
        (Some(root), removed)
      }
    }
  } else {
    match root.right {
      None => (Some(root), None)
      Some(r) => {
        let (nr, removed) = delete_node(r, key)
        root.right = nr
        let root = if removed is Some(_) { balance(root) } else { root }
        (Some(root), removed)
      }
    }
  }
}

///|
test "new" {
  let map : SortedMap[Int32, String] = new_sorted_map()
  inspect(map.debug_tree(), content="_")
  inspect(map.length(), content="0")
}

///|
test "of" {
  let map = from_array([(3, "c"), (2, "b"), (1, "a")])
  inspect(map.debug_tree(), content="([2]2,b,([1]1,a,_,_),([1]3,c,_,_))")
  inspect(map.length(), content="3")
}

///|
test "add1" {
  let map = new_sorted_map()
  map.set(6, "a")
  map.set(5, "b")
  map.set(4, "c")
  map.set(3, "d")
  map.set(2, "e")
  map.set(1, "f")
  inspect(
    map.debug_tree(),
    content="([3]3,d,([2]2,e,([1]1,f,_,_),_),([2]5,b,([1]4,c,_,_),([1]6,a,_,_)))",
  )
  inspect(map.length(), content="6")
}

///|
test "add2" {
  let map = new_sorted_map()
  map.set(1, "a")
  map.set(2, "b")
  map.set(3, "c")
  map.set(4, "d")
  map.set(5, "e")
  map.set(6, "f")
  inspect(
    map.debug_tree(),
    content="([3]4,d,([2]2,b,([1]1,a,_,_),([1]3,c,_,_)),([2]5,e,_,([1]6,f,_,_)))",
  )
  inspect(map.length(), content="6")
}

///|
test "add3" {
  let map = new_sorted_map()
  map.set(4, "a")
  map.set(1, "b")
  map.set(3, "c")
  map.set(2, "d")
  inspect(
    map.debug_tree(),
    content="([3]3,c,([2]1,b,_,([1]2,d,_,_)),([1]4,a,_,_))",
  )
}

///|
test "add4" {
  let map = new_sorted_map()
  map.set(1, "a")
  map.set(4, "b")
  map.set(2, "c")
  map.set(3, "d")
  inspect(
    map.debug_tree(),
    content="([3]2,c,([1]1,a,_,_),([2]4,b,([1]3,d,_,_),_))",
  )
}

///|
test "add duplicate key" {
  let map = from_array([(3, "c"), (2, "b"), (1, "a")])
  inspect(map.debug_tree(), content="([2]2,b,([1]1,a,_,_),([1]3,c,_,_))")
  map.set(1, "x")
  inspect(map.debug_tree(), content="([2]2,b,([1]1,x,_,_),([1]3,c,_,_))")
}

///|
test "remove" {
  // Build by insertion to keep the deletion and rotation scenarios fixed.
  let map = new_sorted_map()
  for
    (key, value) in [
      (1, "a"),
      (2, "b"),
      (3, "c"),
      (4, "d"),
      (5, "e"),
      (6, "f"),
      (7, "g"),
      (8, "h"),
    ] {
    map.set(key, value)
  }
  inspect(
    map.debug_tree(),
    content="([4]4,d,([2]2,b,([1]1,a,_,_),([1]3,c,_,_)),([3]6,f,([1]5,e,_,_),([2]7,g,_,([1]8,h,_,_))))",
  )
  inspect(map.length(), content="8")
  map.remove(6)
  inspect(
    map.debug_tree(),
    content="([3]4,d,([2]2,b,([1]1,a,_,_),([1]3,c,_,_)),([2]7,g,([1]5,e,_,_),([1]8,h,_,_)))",
  )
  inspect(map.length(), content="7")
  map.remove(4)
  inspect(
    map.debug_tree(),
    content="([3]5,e,([2]2,b,([1]1,a,_,_),([1]3,c,_,_)),([2]7,g,_,([1]8,h,_,_)))",
  )
  inspect(map.length(), content="6")
  map.remove(2)
  inspect(
    map.debug_tree(),
    content="([3]5,e,([2]3,c,([1]1,a,_,_),_),([2]7,g,_,([1]8,h,_,_)))",
  )
  inspect(map.length(), content="5")
  map.remove(3)
  inspect(
    map.debug_tree(),
    content="([3]5,e,([1]1,a,_,_),([2]7,g,_,([1]8,h,_,_)))",
  )
  inspect(map.length(), content="4")
  map.remove(5)
  inspect(map.debug_tree(), content="([2]7,g,([1]1,a,_,_),([1]8,h,_,_))")
  inspect(map.length(), content="3")
  map.remove(7)
  inspect(map.debug_tree(), content="([2]8,h,([1]1,a,_,_),_)")
  inspect(map.length(), content="2")
  map.remove(8)
  inspect(map.debug_tree(), content="([1]1,a,_,_)")
  inspect(map.length(), content="1")
  map.remove(1)
  inspect(map.debug_tree(), content="_")
  inspect(map.size, content="0")
}

///|
test "_[_]=_" {
  let map = new_sorted_map()
  map[1] = "a"
  map[2] = "b"
  map[3] = "c"
  inspect(map.debug_tree(), content="([2]2,b,([1]1,a,_,_),([1]3,c,_,_))")
}

///|
test "clear" {
  let map = from_array([(3, "c"), (2, "b"), (1, "a")])
  map.clear()
  inspect(map.debug_tree(), content="_")
  inspect(map.length(), content="0")
}

///|
test "copy" {
  let map1 = from_array([
    (1, "a"),
    (2, "b"),
    (3, "c"),
    (4, "d"),
    (5, "e"),
    (6, "f"),
  ])
  let map2 = map1.copy()
  inspect(map1.debug_tree(), content=map2.debug_tree())
  inspect(map1.length(), content="6")
  inspect(map2.length(), content="6")

  // Verify independence - modifying copy doesn't affect original
  map2.set(7, "g")
  inspect(map1.length(), content="6")
  inspect(map2.length(), content="7")
  @debug.debug_inspect(map1.get(7), content="None")
  @debug.debug_inspect(map2.get(7), content="Some(\"g\")")

  // Verify independence - modifying original doesn't affect copy
  map1.remove(1)
  inspect(map1.length(), content="5")
  inspect(map2.length(), content="7")
  @debug.debug_inspect(map1.get(1), content="None")
  @debug.debug_inspect(map2.get(1), content="Some(\"a\")")
}

///|
pub impl[K, V] Default for SortedMap[K, V] with fn default() {
  new_sorted_map()
}
