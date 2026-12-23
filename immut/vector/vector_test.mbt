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
test "is_empty" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let ve : @vector.Vector[Int32] = @vector.empty()
  inspect(v.is_empty(), content="false")
  inspect(ve.is_empty(), content="true")
}

///|
test "set with valid index" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let v1 = v.set(2, 10) // This should not trigger the panic
  debug_inspect(
    v1,
    content=(
      #|<Vector: [1, 2, 10, 4, 5]>
    ),
  )
}

///|
test "set with valid index at end" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let v1 = v.set(4, 10) // This should not trigger the panic
  debug_inspect(
    v1,
    content=(
      #|<Vector: [1, 2, 3, 4, 10]>
    ),
  )
}

///|
test "to_string" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let ve : @vector.Vector[Int32] = @vector.empty()
  debug_inspect(
    v,
    content=(
      #|<Vector: [1, 2, 3, 4, 5]>
    ),
  )
  debug_inspect(
    ve,
    content=(
      #|<Vector: []>
    ),
  )
}

///|
test "singleton" {
  let v = @vector.singleton(7)
  debug_inspect(
    v,
    content=(
      #|<Vector: [7]>
    ),
  )
  inspect(v.length(), content="1")
}

///|
test "make with full leaf" {
  let v = @vector.make(32, 7)
  inspect(v.length(), content="32")
  inspect(v[0], content="7")
  inspect(v[31], content="7")
}

///|
test "to_array" {
  let v = @vector.from_array([1, 2, 3, 4])
  debug_inspect(v.to_array(), content="[1, 2, 3, 4]")
  debug_inspect(v.push(5).to_array(), content="[1, 2, 3, 4, 5]")
}

///|
test "to_array empty" {
  let v : @vector.Vector[Int32] = @vector.empty()
  debug_inspect(v.to_array(), content="[]")
}

///|
test "to_json" {
  let v = @vector.from_iter((0).until(40))
  let expected = Json::array(Array::makei(40, i => Json(i)))
  @json.json_inspect(v, content=expected)
  let empty : @vector.Vector[Int32] = @vector.empty()
  @json.json_inspect(empty, content=[])
}

///|
test "from_json" {
  for xs in (@quickcheck.samples(20) : Array[@vector.Vector[Int32]]) {
    @debug.assert_eq(xs, @json.from_json(@json.to_json(xs)))
  }
}

///|
test "from_json rejects invalid input" {
  let not_array : Result[@vector.Vector[Int32], @json.JsonDecodeError] = Ok(
    @json.from_json({ "a": 1 }),
  ) catch {
    e => Err(e)
  }
  @json.json_inspect(not_array, content={
    "Err": ["JsonDecodeError", ["", "@immut/vector.from_json: expected array"]],
  })
  let bad_item : Result[@vector.Vector[Int32], @json.JsonDecodeError] = Ok(
    @json.from_json([1, "x", 3]),
  ) catch {
    e => Err(e)
  }
  @json.json_inspect(bad_item, content={
    "Err": ["JsonDecodeError", ["/1", "Int::from_json: expected number"]],
  })
}

///|
test "iter" {
  let buf = StringBuilder(capacity=20)
  let v = @vector.from_array([1, 2, 3])
  v.iter().each(e => buf <+ "[\{e}]")
  inspect(buf, content="[1][2][3]")
  buf.reset()
  v.iter().take(2).each(e => buf <+ "[\{e}]")
  inspect(buf, content="[1][2]")
}

///|
test "iter tree and tail" {
  let values = @vector.from_iter((0).until(70))
  @debug.assert_eq(values.iter().to_array(), Array::makei(70, i => i))
  inspect(values.iter().count(), content="70")
}

///|
test "iter sliced tree and tail" {
  let values = @vector.from_iter((0).until(96))
  let sliced = values.slice(17, 83)
  @debug.assert_eq(sliced.iter().to_array(), Array::makei(66, i => i + 17))
  inspect(sliced.iter().count(), content="66")
}

///|
test "iter concatenated vectors" {
  let left = @vector.from_iter((0).until(45))
  let right = @vector.from_iter((45).until(90))
  let combined = left.concat(right)
  @debug.assert_eq(combined.iter().to_array(), Array::makei(90, i => i))
  inspect(combined.iter().count(), content="90")
}

///|
test "concat preserves random access after normalizing singleton tail" {
  let v = @vector.from_iter((0).until(33)).concat(
    @vector.from_iter((33).until(65)),
  )
  @debug.assert_eq(v.iter().to_array(), Array::makei(65, i => i))
  for j in 0..<65 {
    @test.assert_eq(v.get(j), Some(j))
  }
}

///|
test "length" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let ve : @vector.Vector[Int32] = @vector.empty()
  inspect(v.length(), content="5")
  inspect(ve.length(), content="0")
}

///|
test "get" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  inspect(v[0], content="1")
  inspect(v[1], content="2")
  inspect(v[2], content="3")
  inspect(v[3], content="4")
  inspect(v[4], content="5")
}

///|
test "set" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let v1 = v.set(1, 10)
  let v2 = v.set(2, 10)
  debug_inspect(
    v1,
    content=(
      #|<Vector: [1, 10, 3, 4, 5]>
    ),
  )
  debug_inspect(
    v2,
    content=(
      #|<Vector: [1, 2, 10, 4, 5]>
    ),
  )
}

///|
test "push" {
  let v = @vector.empty().push(1).push(2).push(3)
  debug_inspect(
    v,
    content=(
      #|<Vector: [1, 2, 3]>
    ),
  )
  debug_inspect(
    v.push(1),
    content=(
      #|<Vector: [1, 2, 3, 1]>
    ),
  )
  debug_inspect(
    v.push(2),
    content=(
      #|<Vector: [1, 2, 3, 2]>
    ),
  )
  debug_inspect(
    v.push(3),
    content=(
      #|<Vector: [1, 2, 3, 3]>
    ),
  )
}

///|
test "from_array" {
  let v = @vector.from_array([1, 1, 4, 5, 1, 4])
  let vv = @vector.from_array(Array::make(30, 1))
  debug_inspect(
    v,
    content=(
      #|<Vector: [1, 1, 4, 5, 1, 4]>
    ),
  )
  debug_inspect(
    vv,
    content=(
      #|<Vector:
      #|  [
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|    1,
      #|  ]>
    ),
  )
}

///|
test "Vector constructor" {
  let v = @vector.Vector([1, 1, 4, 5, 1, 4])
  debug_inspect(
    v,
    content=(
      #|<Vector: [1, 1, 4, 5, 1, 4]>
    ),
  )
}

///|
test "iteri" {
  let v : @vector.Vector[Int32] = @vector.empty()
  v.eachi((_i, _e) => abort("never reach"))
  let v = @vector.from_array([1, 2, 3, 4, 5])
  let mut s = 0
  v.eachi((i, e) => s += i * e)
  inspect(s, content="40")
  let vec = []
  v.eachi((i, _e) => vec.push(i))
  debug_inspect(vec, content="[0, 1, 2, 3, 4]")
}

///|
test "equal" {
  let v0 : @vector.Vector[Int32] = @vector.from_array([])
  let v1 = @vector.from_array([1, 2, 3, 4, 5])
  let v2 = @vector.from_array([1, 2, 3, 4, 5])
  let v3 = @vector.from_array([1, 2, 3, 4, 6])
  let v4 = @vector.from_array([1, 2, 3, 4])
  let v5 = @vector.make(5, 1)
  let v6 = @vector.from_array([1, 1, 1, 1, 1])
  inspect(v0 == @vector.empty(), content="true")
  inspect(v1 == v2, content="true")
  inspect(v1 == v3, content="false")
  inspect(v1 == v4, content="false")
  inspect(v5 == v6, content="true")
}

///|
test "add concat" {
  let left = @vector.from_array([1, 2])
  let right = @vector.from_array([3, 4])
  debug_inspect(
    left + right,
    content=(
      #|<Vector: [1, 2, 3, 4]>
    ),
  )
}

///|
test "fold" {
  let e = @vector.empty()
  let v = @vector.from_array([1, 2, 3, 4, 5])
  inspect(e.fold((a, b) => a + b, init=0), content="0")
  inspect(v.fold((a, b) => a + b, init=0), content="15")
}

///|
test "rev_fold" {
  let e = @vector.empty()
  inspect(e.rev_fold((a, b) => a + b, init=0), content="0")
  let v = @vector.from_array([1, 2, 3, 4, 5])
  inspect(e.fold((a, b) => a + b, init=0), content="0")
  inspect(v.rev_fold((a, b) => a + b, init=0), content="15")
}

///|
test "map" {
  let v = @vector.from_array([1, 2, 3, 4, 5])
  debug_inspect(
    v.map(e => e * 2),
    content=(
      #|<Vector: [2, 4, 6, 8, 10]>
    ),
  )
  debug_inspect(
    v.map(e => e.to_string()),
    content=(
      #|<Vector: ["1", "2", "3", "4", "5"]>
    ),
  )
  debug_inspect(
    v.map(e => e % 2 == 0),
    content=(
      #|<Vector: [false, true, false, true, false]>
    ),
  )
  debug_inspect(
    @vector.empty().map((e : Int32) => e),
    content=(
      #|<Vector: []>
    ),
  )
}

///|
test "filter" {
  let values = @vector.from_iter((0).until(40))
  debug_inspect(
    values.filter(x => x % 7 == 0),
    content=(
      #|<Vector: [0, 7, 14, 21, 28, 35]>
    ),
  )
  debug_inspect(
    values.filter(_ => false),
    content=(
      #|<Vector: []>
    ),
  )
}

///|
test "rev" {
  let values = @vector.from_iter((0).until(40))
  debug_inspect(
    values.rev(),
    content=(
      #|<Vector:
      #|  [
      #|    39,
      #|    38,
      #|    37,
      #|    36,
      #|    35,
      #|    34,
      #|    33,
      #|    32,
      #|    31,
      #|    30,
      #|    29,
      #|    28,
      #|    27,
      #|    26,
      #|    25,
      #|    24,
      #|    23,
      #|    22,
      #|    21,
      #|    20,
      #|    19,
      #|    18,
      #|    17,
      #|    16,
      #|    15,
      #|    14,
      #|    13,
      #|    12,
      #|    11,
      #|    10,
      #|    9,
      #|    8,
      #|    7,
      #|    6,
      #|    5,
      #|    4,
      #|    3,
      #|    2,
      #|    1,
      #|    0,
      #|  ]>
    ),
  )
  debug_inspect(
    (@vector.empty() : @vector.Vector[Int32]).rev(),
    content=(
      #|<Vector: []>
    ),
  )
}

///|
test "contains" {
  let values = @vector.from_iter((0).until(40))
  inspect(values.contains(0), content="true")
  inspect(values.contains(31), content="true")
  inspect(values.contains(39), content="true")
  inspect(values.contains(40), content="false")
  inspect(
    (@vector.empty() : @vector.Vector[Int32]).contains(1),
    content="false",
  )
}

///|
test "make" {
  let v = @vector.make(5, 1)
  let v2 = @vector.make(33, 10)
  debug_inspect(
    v,
    content=(
      #|<Vector: [1, 1, 1, 1, 1]>
    ),
  )
  debug_inspect(
    v2,
    content=(
      #|<Vector:
      #|  [
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|    10,
      #|  ]>
    ),
  )
}

///|
test "makei" {
  let v = @vector.makei(5, i => i)
  let v2 = @vector.makei(33, i => i * 10)
  debug_inspect(
    v,
    content=(
      #|<Vector: [0, 1, 2, 3, 4]>
    ),
  )
  debug_inspect(
    v2,
    content=(
      #|<Vector:
      #|  [
      #|    0,
      #|    10,
      #|    20,
      #|    30,
      #|    40,
      #|    50,
      #|    60,
      #|    70,
      #|    80,
      #|    90,
      #|    100,
      #|    110,
      #|    120,
      #|    130,
      #|    140,
      #|    150,
      #|    160,
      #|    170,
      #|    180,
      #|    190,
      #|    200,
      #|    210,
      #|    220,
      #|    230,
      #|    240,
      #|    250,
      #|    260,
      #|    270,
      #|    280,
      #|    290,
      #|    300,
      #|    310,
      #|    320,
      #|  ]>
    ),
  )
}

///|
test "from_iter multiple elements iter" {
  debug_inspect(
    @vector.from_iter([|1, 2, 3|]),
    content=(
      #|<Vector: [1, 2, 3]>
    ),
  )
  debug_inspect(
    (0).until(32) |> @vector.from_iter(),
    content=(
      #|<Vector:
      #|  [
      #|    0,
      #|    1,
      #|    2,
      #|    3,
      #|    4,
      #|    5,
      #|    6,
      #|    7,
      #|    8,
      #|    9,
      #|    10,
      #|    11,
      #|    12,
      #|    13,
      #|    14,
      #|    15,
      #|    16,
      #|    17,
      #|    18,
      #|    19,
      #|    20,
      #|    21,
      #|    22,
      #|    23,
      #|    24,
      #|    25,
      #|    26,
      #|    27,
      #|    28,
      #|    29,
      #|    30,
      #|    31,
      #|  ]>
    ),
  )
  debug_inspect(
    (0).until(33) |> @vector.from_iter(),
    content=(
      #|<Vector:
      #|  [
      #|    0,
      #|    1,
      #|    2,
      #|    3,
      #|    4,
      #|    5,
      #|    6,
      #|    7,
      #|    8,
      #|    9,
      #|    10,
      #|    11,
      #|    12,
      #|    13,
      #|    14,
      #|    15,
      #|    16,
      #|    17,
      #|    18,
      #|    19,
      #|    20,
      #|    21,
      #|    22,
      #|    23,
      #|    24,
      #|    25,
      #|    26,
      #|    27,
      #|    28,
      #|    29,
      #|    30,
      #|    31,
      #|    32,
      #|  ]>
    ),
  )
}

///|
test "from_iter single element iter" {
  debug_inspect(
    @vector.from_iter([|1|]),
    content=(
      #|<Vector: [1]>
    ),
  )
}

///|
test "from_iter empty iter" {
  let pq : @vector.Vector[Int32] = @vector.from_iter([||])
  debug_inspect(
    pq,
    content=(
      #|<Vector: []>
    ),
  )
}

///|
test "hash" {
  let l1 = @vector.from_array([1, 2, 3, 4, 5])
  let l2 = @vector.from_array([1, 2, 3, 4, 5])
  inspect(Hash::hash(l1) == Hash::hash(l2), content="true")
  let l3 = @vector.from_array([5, 4, 3, 2, 1])
  inspect(Hash::hash(l1) == Hash::hash(l3), content="false")
  let l4 : @vector.Vector[Int32] = @vector.from_array([])
  inspect(Hash::hash(l1) == Hash::hash(l4), content="false")
  inspect(Hash::hash(l4) == Hash::hash(l4), content="true")
}

///|
test "concat_empty" {
  let a = @vector.from_array([1, 2, 3])
  let b : @vector.Vector[Int32] = @vector.empty()
  let c = a.concat(b)
  debug_inspect(
    c,
    content=(
      #|<Vector: [1, 2, 3]>
    ),
  )
  let a : @vector.Vector[Int32] = @vector.empty()
  let b = @vector.from_array([1, 2, 3])
  let c = a.concat(b)
  debug_inspect(
    c,
    content=(
      #|<Vector: [1, 2, 3]>
    ),
  )
}

///|
test "split" {
  let values = @vector.from_iter((0).until(40))
  let (left, right) = values.split(13)
  @debug.assert_eq(left.to_array(), Array::makei(13, i => i))
  @debug.assert_eq(right.to_array(), Array::makei(27, i => i + 13))
  let (empty, all) = values.split(0)
  @debug.assert_eq(empty.to_array(), [])
  @debug.assert_eq(all, values)
  let (all, empty) = values.split(40)
  @debug.assert_eq(all, values)
  @debug.assert_eq(empty.to_array(), [])
}

///|
test "take drop and slice" {
  let values = @vector.from_iter((0).until(40))
  @debug.assert_eq(values.take(5).to_array(), [0, 1, 2, 3, 4])
  @debug.assert_eq(values.take(100), values)
  @debug.assert_eq(values.take(-1).to_array(), [])
  @debug.assert_eq(values.drop(35).to_array(), [35, 36, 37, 38, 39])
  @debug.assert_eq(values.drop(100).to_array(), [])
  @debug.assert_eq(values.drop(-1), values)
  @debug.assert_eq(values.slice(7, 12).to_array(), [7, 8, 9, 10, 11])
  @debug.assert_eq(values.slice(0, 40), values)
  debug_inspect(
    values.slice(10, 20),
    content=(
      #|<Vector: [10, 11, 12, 13, 14, 15, 16, 17, 18, 19]>
    ),
  )
}

///|
test "compare" {
  let arr1 = @vector.from_array([1, 2, 3])
  let arr2 = @vector.from_array([1, 2, 4])
  let arr3 = @vector.from_array([1, 2])
  let empty : @vector.Vector[Int32] = @vector.empty()
  inspect(arr1.compare(arr2), content="-1")
  inspect(arr1.compare(arr3), content="1")
  inspect(arr3.compare(arr1), content="-1")
  inspect(arr1.compare(arr1), content="0")
  inspect(empty.compare(empty), content="0")
}

///|
test "@vector.get/normal" {
  let arr = @vector.from_array([1, 2, 3, 4, 5])
  debug_inspect(arr.get(2), content="Some(3)")
}

///|
test "@vector.get/first" {
  let arr = @vector.from_array([42])
  debug_inspect(arr.get(0), content="Some(42)")
}

///|
test "@vector.get/out_of_bounds" {
  let arr = @vector.from_array([1, 2, 3])
  debug_inspect(arr.get(-1), content="None")
  debug_inspect(arr.get(3), content="None")
}

///|
test "Default is the empty vector" {
  let v : @vector.Vector[Int32] = Default::default()
  inspect(v.is_empty(), content="true")
  inspect(v == @vector.empty(), content="true")
  debug_inspect(
    v.push(1),
    content=(
      #|<Vector: [1]>
    ),
  )
}

///|
test "makei calls f in ascending index order" {
  // sizes with only a tail, a tail plus one or several leaves, no tail, and
  // a tree deeper than one level
  for n in [1, 32, 33, 34, 64, 100, 1024, 1100] {
    let order : Array[Int32] = []
    let v = @vector.makei(n, i => {
      order.push(i)
      i
    })
    @test.assert_eq(order, Array::makei(n, i => i))
    @test.assert_eq(v.to_array(), Array::makei(n, i => i))
  }
  // a counter-based callback fills the vector in index order
  let mut counter = 0
  let v = @vector.makei(34, _ => {
    counter += 1
    counter - 1
  })
  @test.assert_eq(v.to_array(), Array::makei(34, i => i))
  // the error from the lowest failing index is the one raised
  let msg = try
    @vector.makei(100, i => {
      if i >= 40 {
        fail("index \{i}")
      }
      i
    })
  catch {
    Failure(msg) => msg
  } noraise {
    _ => "no error"
  }
  inspect(msg.has_suffix("index 40"), content="true")
}

///|
test "Vector from empty array" {
  let v : @vector.Vector[Int32] = Vector([])
  inspect(v.is_empty(), content="true")
  inspect(v.push(1).length(), content="1")
}

///|
/// Regression test for `radix_indexing` wrapping shifts >= 32 modulo 32.
///
/// How this public-API counterexample reaches a strict (`None`) node at
/// `shift = 35` without exceeding `Int32` length:
///
/// 1. Start with a 32,800-element vector (`shift = 15`: child 0 holds 32^3 =
///    32,768 elements, child 1 holds 32) and slice 2 elements across the root
///    boundary (`32767..32769`). Because the root still has 2 children,
///    `shrink_top` cannot reduce `shift`, leaving a 2-element relaxed vector
///    at `shift = 15`.
/// 2. Repeatedly double it with `big = big.concat(big)`. `rebalance` packs
///    based on immediate child counts (`local_size`) rather than total element
///    counts, so 14 doublings (32,768 elements) overflow `shift = 15` to
///    `shift = 20`. Slicing 2 elements across the new root boundary
///    (`30078..30080`) drops back to length 2 while preserving `shift = 20`.
/// 3. Repeating 15 doublings (65,536 elements) + boundary slice
///    (`60030..60032`) climbs `shift = 20 -> 25 -> 30 -> 35 -> 40` at a fixed
///    size of 65,536 elements per step.
/// 4. Slicing the `shift = 40` vector to its first child (`0..60031`) yields a
///    relaxed `shift = 35` vector whose right-spine child counts are
///    `[32, 32, 32, 1, 1, 1, 2]`.
/// 5. Concatenating a 32-element chunk takes the tail-only `normalize_tree` ->
///    `append_right_leaf` path, which never rebalances, so the top three `32`s
///    stay intact. After `32^4 = 1,048,576` chunks, the remaining 4 levels
///    fill and overflow `shift = 35` into a relaxed `shift = 40` root whose
///    second child is `new_branch_left(chunk, 35)` — a unary strict (`None`)
///    radix subtree at `shift = 35`.
/// 6. Reading/updating/slicing offset `8` inside that strict branch enters
///    `radix_indexing(8, 35)`. Without `guard shift < 32`, `35 & 31 = 3`
///    computes `(8 >> 3) & 31 = 1` and aborts indexing past the single child.
test "tall vector radix indexing does not wrap shift above 32 bits" {
  let mut u = @vector.makei(32800, i => i).slice(32767, 32769)
  let mut big = u
  for _ in 0..<14 {
    big = big.concat(big)
  }
  u = big.slice(30078, 30080)
  for _ in 0..<4 {
    big = u
    for _ in 0..<15 {
      big = big.concat(big)
    }
    u = big.slice(60030, 60032)
  }
  let mut v = big.slice(0, 60031)
  let chunk = @vector.makei(32, i => i)
  for _ in 0..<1_048_576 {
    v = v.concat(chunk)
  }
  // The last 32 elements sit in `v.tail`; the 32 elements before them live in
  // the newly created strict (`None`) branch at `shift = 35`, so `length - 56`
  // lands at offset 8 inside that branch.
  let idx = v.length() - 56
  inspect(v[idx], content="8")
  let updated = v.set(idx, -1)
  inspect(updated[idx], content="-1")
  inspect(v[idx], content="8")
  let sliced = v.slice(idx, idx + 2)
  inspect(sliced.length(), content="2")
  inspect(sliced[0], content="8")
  inspect(sliced[1], content="9")
}
