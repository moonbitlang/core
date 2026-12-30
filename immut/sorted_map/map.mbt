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
/// Returns a new map with the key-value pair added or updated.
/// O(log n).
///
#alias(add, deprecated="Use `insert` instead")
#owned(value)
pub fn[K : Compare, V] SortedMap::insert(
  self : SortedMap[K, V],
  key : K,
  value : V,
) -> SortedMap[K, V] {
  match self {
    Empty => singleton(key, value)
    Tree(k, value=v, l, r, ..) => {
      let c = key.compare(k)
      if c == 0 {
        make_tree(k, value, l, r)
      } else if c < 0 {
        balance(k, v, l.insert(key, value), r)
      } else {
        balance(k, v, l, r.insert(key, value))
      }
    }
  }
}

///|
fn[K, V] SortedMap::split_max(
  self : SortedMap[K, V],
) -> (K, V, SortedMap[K, V]) {
  match self {
    Tree(k, value=v, l, Empty, ..) => (k, v, l)
    Tree(k, value=v, l, r, ..) => {
      let (k1, v1, r) = r.split_max()
      (k1, v1, balance(k, v, l, r))
    }
    Empty => abort("Map::split_max error")
  }
}

///|
fn[K, V] SortedMap::split_min(
  self : SortedMap[K, V],
) -> (K, V, SortedMap[K, V]) {
  match self {
    Tree(k, value=v, Empty, r, ..) => (k, v, r)
    Tree(k, value=v, l, r, ..) => {
      let (k1, v1, l) = l.split_min()
      (k1, v1, balance(k, v, l, r))
    }
    Empty => abort("Map::split_min error")
  }
}

///|
fn[K, V] glue(l : SortedMap[K, V], r : SortedMap[K, V]) -> SortedMap[K, V] {
  match (l, r) {
    (Empty, r) => r
    (l, Empty) => l
    (l, r) =>
      if l.length() > r.length() {
        let (k, v, l) = l.split_max()
        balance(k, v, l, r)
      } else {
        let (k, v, r) = r.split_min()
        balance(k, v, l, r)
      }
  }
}

///|
/// Concatenates two trees where all keys in `l` < all keys in `r`. Unlike
/// `glue`, no assumption is made on the relative sizes of `l` and `r`.
fn[K, V] concat(l : SortedMap[K, V], r : SortedMap[K, V]) -> SortedMap[K, V] {
  match (l, r) {
    (Empty, r) => r
    (l, Empty) => l
    (l, r) => {
      let (k, v, r) = r.split_min()
      join(l, k, v, r)
    }
  }
}

///|
/// Returns a new map with the given key removed. O(log n).
/// If the key is not present, the original map is returned.
pub fn[K : Compare, V] SortedMap::remove(
  self : SortedMap[K, V],
  key : K,
) -> SortedMap[K, V] {
  match self {
    Empty => self
    Tree(k, value=v, l, r, ..) => {
      let c = key.compare(k)
      if c == 0 {
        glue(l, r)
      } else if c < 0 {
        let nl = l.remove(key)
        if physical_equal(nl, l) {
          self
        } else {
          balance(k, v, nl, r)
        }
      } else {
        let nr = r.remove(key)
        if physical_equal(nr, r) {
          self
        } else {
          balance(k, v, l, nr)
        }
      }
    }
  }
}

///|
/// Returns a new map with the entry for `key` replaced, inserted, or removed in
/// one step: `f` sees the current value if there is one, and its result becomes
/// the new value, or removes the key when it is `None`. O(log n).
///
/// If `f` raises, the error is propagated. `self` is never modified.
///
/// # Example
///
/// ```mbt check
/// test {
///   let m = @sorted_map.SortedMap([(1, "a"), (2, "b")])
///   let bumped = m.update(1, v => Some(v.unwrap_or("") + "!"))
///   debug_inspect(bumped.get(1), content="Some(\"a!\")")
///   let inserted = m.update(3, v => Some(v.unwrap_or("c")))
///   debug_inspect(
///     inserted.to_array(),
///     content="[(1, \"a\"), (2, \"b\"), (3, \"c\")]",
///   )
///   let cleared = m.update(2, _ => None)
///   debug_inspect(cleared.to_array(), content="[(1, \"a\")]")
///   debug_inspect(m.length(), content="2")
/// }
/// ```
pub fn[K : Compare, V] SortedMap::update(
  self : SortedMap[K, V],
  key : K,
  f : (V?) -> V? raise?,
) -> SortedMap[K, V] raise? {
  match f(self.get(key)) {
    Some(value) => self.insert(key, value)
    None => self.remove(key)
  }
}

///|
/// Returns a map containing only the key-value pairs that satisfy the predicate.
#alias(filter_with_key, deprecated)
pub fn[K, V] SortedMap::filter(
  self : SortedMap[K, V],
  pred : (K, V) -> Bool raise?,
) -> SortedMap[K, V] raise? {
  match self {
    Empty => Empty
    Tree(k, value=v, l, r, ..) => {
      let keep = pred(k, v)
      let kept_l = l.filter(pred)
      let kept_r = r.filter(pred)
      if keep {
        // Filtering only removes entries, so an unchanged size means every
        // key and value in this subtree was retained.
        if kept_l.length() + kept_r.length() + 1 == self.length() {
          self
        } else {
          join(kept_l, k, v, kept_r)
        }
      } else {
        match (kept_l, kept_r) {
          (Empty, right) => right
          (left, Empty) => left
          (left, right) => concat(left, right)
        }
      }
    }
  }
}

///|
/// Returns an array of all key-value pairs in ascending key order.
pub fn[K, V] SortedMap::to_array(self : SortedMap[K, V]) -> Array[(K, V)] {
  [
    for k, v in self => (k, v)
  ]
}

///|
/// Merges two immutable sorted maps into a new map. Returns a new map containing
/// all key-value pairs from both maps. When both maps contain the same key, the
/// value from `other` takes precedence.
///
/// This is a pure operation - it returns a new sorted map without modifying
/// either input.
///
/// Parameters:
///
/// * `self` : The first sorted map.
/// * `other` : The second sorted map whose values take precedence in case of key
/// conflicts.
///
/// Returns a new immutable sorted map containing all entries from both maps.
///
/// Example:
///
/// ```mbt check
/// test {
///   let map1 = @sorted_map.SortedMap([(1, "a"), (2, "b")])
///   let map2 = @sorted_map.SortedMap([(2, "c"), (3, "d")])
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
  match (self, other) {
    (Empty, _) => other
    (_, Empty) => self
    (_, Tree(k2, value=v2, l2, r2, ..)) => {
      let (l1, _, r1) = self.split(k2)
      let merged_l = l1.merge(l2)
      let merged_r = r1.merge(r2)
      join(merged_l, k2, v2, merged_r)
    }
  }
}

///|
/// Splits the map by a key into (keys < k, value at k, keys > k).
fn[K : Compare, V] SortedMap::split(
  self : SortedMap[K, V],
  key : K,
) -> (SortedMap[K, V], V?, SortedMap[K, V]) {
  match self {
    Empty => (Empty, None, Empty)
    Tree(k, value=v, l, r, ..) => {
      let c = key.compare(k)
      if c == 0 {
        (l, Some(v), r)
      } else if c < 0 {
        let (ll, found, lr) = l.split(key)
        (ll, found, join(lr, k, v, r))
      } else {
        let (rl, found, rr) = r.split(key)
        (join(l, k, v, rl), found, rr)
      }
    }
  }
}

///|
/// Joins two trees with a key-value pair where all keys in left < key < all keys in right.
fn[K, V] join(
  l : SortedMap[K, V],
  k : K,
  v : V,
  r : SortedMap[K, V],
) -> SortedMap[K, V] {
  match (l, r) {
    // One side is empty. If the other has at most one entry, no rotation is
    // needed. Otherwise it can be arbitrarily large, which one `balance` step
    // cannot repair, so add the pair as its new minimum / maximum instead,
    // rebalancing every node on the way.
    (Empty, _) =>
      if r.length() < 2 {
        make_tree(k, v, l, r)
      } else {
        r.add_min_entry(k, v)
      }
    (_, Empty) =>
      if l.length() < 2 {
        make_tree(k, v, l, r)
      } else {
        l.add_max_entry(k, v)
      }
    (Tree(lk, value=lv, ll, lr, size=ls), Tree(rk, value=rv, rl, rr, size=rs)) =>
      if too_heavy(rs, ls) {
        balance(rk, rv, join(l, k, v, rl), rr)
      } else if too_heavy(ls, rs) {
        balance(lk, lv, ll, join(lr, k, v, r))
      } else {
        make_tree(k, v, l, r)
      }
  }
}

///|
/// Adds an entry whose key is smaller than every key in the map.
fn[K, V] SortedMap::add_min_entry(
  self : SortedMap[K, V],
  k : K,
  v : V,
) -> SortedMap[K, V] {
  match self {
    Empty => singleton(k, v)
    Tree(k1, value=v1, l, r, ..) => balance(k1, v1, l.add_min_entry(k, v), r)
  }
}

///|
/// Adds an entry whose key is greater than every key in the map.
fn[K, V] SortedMap::add_max_entry(
  self : SortedMap[K, V],
  k : K,
  v : V,
) -> SortedMap[K, V] {
  match self {
    Empty => singleton(k, v)
    Tree(k1, value=v1, l, r, ..) => balance(k1, v1, l, r.add_max_entry(k, v))
  }
}

///|
/// Weight-balance parameter δ: a node is balanced when neither subtree holds
/// more than `DELTA` times as many entries as the other (subtrees with fewer
/// than 2 entries in total are always balanced).
///
/// (δ, γ) = (3, 2) is the pair Haskell's `Data.Map` uses, with the same
/// size-based (not size + 1) tests as `balance` here. Hirai & Yamamoto,
/// "Balancing weight-balanced trees" (JFP 2011), found that for this form of
/// the algorithm every other small integer pair except (4, 2), including the
/// (5, 1) used before, lets one `remove` leave a node unbalanced.
const DELTA = 3

///|
/// If the threshold exceeds Int32, no subtree can exceed it.
#inline
fn too_heavy(size : Int32, other : Int32) -> Bool {
  other <= 0x7fff_ffff / DELTA && size > DELTA * other
}

///|
/// Weight-balance parameter γ: when a node is out of balance, a single
/// rotation is used iff the heavier child's inner subtree holds fewer than
/// `GAMMA` times as many entries as its outer subtree; otherwise a double
/// rotation is used.
const GAMMA = 2

///|
/// For nonnegative sizes this is exactly `inner < GAMMA * outer`, without
/// overflowing when the outer subtree is large.
#inline
fn single_rotation(inner : Int32, outer : Int32) -> Bool {
  inner / GAMMA < outer
}

///|
fn[K, V] balance(
  key : K,
  value : V,
  l : SortedMap[K, V],
  r : SortedMap[K, V],
) -> SortedMap[K, V] {
  //       1                   2
  //      / \                 / \
  //     x   2       --->    1   z
  //        / \             / \
  //       y   z           x   y
  fn single_l(k1, v1, x, r : SortedMap[K, V]) {
    guard! r is Tree(k2, value=v2, y, z, ..)
    make_tree(k2, v2, make_tree(k1, v1, x, y), z)
  }

  fn single_r(k2, v2, l : SortedMap[K, V], z) {
    guard! l is Tree(k1, value=v1, x, y, ..)
    make_tree(k1, v1, x, make_tree(k2, v2, y, z))
  }

  //      1                 2
  //     / \              /   \
  //    x   3            1     3
  //       / \    -->   / \   / \
  //      2   z        x  y1 y2  z
  //     / \
  //    y1 y2
  fn double_l(k1, v1, x, r : SortedMap[K, V]) {
    guard! r is Tree(k3, value=v3, Tree(k2, value=v2, y1, y2, ..), z, ..)
    make_tree(k2, v2, make_tree(k1, v1, x, y1), make_tree(k3, v3, y2, z))
  }

  //      3                 2
  //     / \              /   \
  //    1   z            1     3
  //   / \        -->   / \   / \
  //  x  2             x  y1 y2  z
  //    / \
  //   y1 y2
  fn double_r(k3, v3, l : SortedMap[K, V], z) {
    guard! l is Tree(k1, value=v1, x, Tree(k2, value=v2, y1, y2, ..), ..)
    make_tree(k2, v2, make_tree(k1, v1, x, y1), make_tree(k3, v3, y2, z))
  }

  let ln = l.length()
  let rn = r.length()
  if ln + rn < 2 {
    make_tree(key, value, l, r)
  } else if too_heavy(rn, ln) {
    // right is too big
    guard! r is Tree(_, rl, rr, ..)
    if single_rotation(rl.length(), rr.length()) {
      single_l(key, value, l, r)
    } else {
      double_l(key, value, l, r)
    }
  } else if too_heavy(ln, rn) {
    // left is too big
    guard! l is Tree(_, ll, lr, ..)
    if single_rotation(lr.length(), ll.length()) {
      single_r(key, value, l, r)
    } else {
      double_r(key, value, l, r)
    }
  } else {
    make_tree(key, value, l, r)
  }
}

///|
test "insert" {
  let m = SortedMap([(3, "three"), (8, "eight"), (1, "one")])
  inspect(m.debug_tree(), content="(3,three,(1,one,_,_),(8,eight,_,_))")
  let m = m
    .insert(5, "five")
    .insert(2, "two")
    .insert(0, "zero")
    .insert(1, "one_updated")
  inspect(
    m.debug_tree(),
    content="(3,three,(1,one_updated,(0,zero,_,_),(2,two,_,_)),(8,eight,(5,five,_,_),_))",
  )
}

///|
test "remove" {
  let m1 = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  inspect(
    m1.debug_tree(),
    content="(3,three,(1,one,(0,zero,_,_),(2,two,_,_)),(8,eight,_,_))",
  )
  let m2 = m1.remove(1).remove(3)
  inspect(m2.debug_tree(), content="(2,two,(0,zero,_,_),(8,eight,_,_))")
  let m3 = m1.remove(8)
  inspect(
    m3.debug_tree(),
    content=(
      #|(1,one,(0,zero,_,_),(3,three,(2,two,_,_),_))
    ),
  )
  let e : SortedMap[Int32, Int32] = Empty
  inspect(e.remove(1).debug_tree(), content="_")
}

///|
test "contains" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  inspect(
    m.debug_tree(),
    content="(3,three,(1,one,(0,zero,_,_),(2,two,_,_)),(8,eight,_,_))",
  )
  inspect(m.contains(8), content="true")
  inspect(m.contains(2), content="true")
  inspect(m.contains(4), content="false")
}

///|
test "map" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let n = m.map((_, v) => v + "X")
  @test.assert_eq(
    n.debug_tree(),
    "(3,threeX,(1,oneX,(0,zeroX,_,_),(2,twoX,_,_)),(8,eightX,_,_))",
  )
}

///|
test "map_with_key" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let n = m.map((k, v) => "\{k}-\{v}")
  @test.assert_eq(
    n.debug_tree(),
    "(3,3-three,(1,1-one,(0,0-zero,_,_),(2,2-two,_,_)),(8,8-eight,_,_))",
  )
}

///|
test "filter" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let fm = m.filter((_, v) => v.length() > 3)
  inspect(fm.debug_tree(), content="(3,three,(0,zero,_,_),(8,eight,_,_))")
}

///|
test "filter_with_key" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let fm = m.filter((k, v) => k > 3 && v.length() > 3)
  inspect(fm.debug_tree(), content="(8,eight,_,_)")
}

///|
test "singleton" {
  let m = singleton(3, "three")
  inspect(m.debug_tree(), content="(3,three,_,_)")
}

///|
test "empty" {
  let m : SortedMap[Int32, Int32] = empty()
  inspect(m.debug_tree(), content="_")
}

///|
test "split_max" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  @test.assert_eq(
    m.debug_tree(),
    "(3,three,(1,one,(0,zero,_,_),(2,two,_,_)),(8,eight,_,_))",
  )
  let (k, v, r) = m.split_max()
  inspect(k, content="8")
  inspect(v, content="eight")
  inspect(
    r.debug_tree(),
    content=(
      #|(1,one,(0,zero,_,_),(3,three,(2,two,_,_),_))
    ),
  )
}

///|
test "split_min" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (2, "two"),
    (1, "one"),
    (0, "zero"),
  ])
  @test.assert_eq(
    m.debug_tree(),
    "(3,three,(1,one,(0,zero,_,_),(2,two,_,_)),(8,eight,_,_))",
  )
  let (k, v, r) = m.split_min()
  inspect(k, content="0")
  inspect(v, content="zero")
  inspect(
    r.debug_tree(),
    content="(3,three,(1,one,_,(2,two,_,_)),(8,eight,_,_))",
  )
}

///|
test "glue" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  @test.assert_eq(
    m.debug_tree(),
    "(3,three,(1,one,(0,zero,_,_),(2,two,_,_)),(8,eight,_,_))",
  )
  let (l, r) = match m {
    Tree(_, l, r, ..) => (l, r)
    _ => abort("unreachable")
  }
  let m = glue(l, r)
  inspect(
    m.debug_tree(),
    content="(2,two,(1,one,(0,zero,_,_),_),(8,eight,_,_))",
  )
}

///|
test "split_max with non-empty tree" {
  let m = SortedMap([
    (3, "three"),
    (8, "eight"),
    (1, "one"),
    (2, "two"),
    (0, "zero"),
  ])
  let (k, v, r) = m.split_max()
  inspect(k, content="8")
  inspect(v, content="eight")
  inspect(
    r.debug_tree(),
    content=(
      #|(1,one,(0,zero,_,_),(3,three,(2,two,_,_),_))
    ),
  )
}
