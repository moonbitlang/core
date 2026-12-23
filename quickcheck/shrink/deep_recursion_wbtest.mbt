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
/// The size these tests use. It has to clear the js and wasm-gc stack limits
/// (both are in the low tens of thousands of frames) while staying small
/// enough that building one candidate is cheap.
const DEEP : Int32 = 20000

///|
test "deferred constructs one iterator on first demand and continues it" {
  let mut builds = 0
  let xs = deferred(() => {
    builds += 1
    [4, 8].iter()
  })
  guard builds == 0 else { abort("built before first pull") }
  guard xs.next() == Some(4) && builds == 1 else { abort("first pull") }
  guard xs.next() == Some(8) && xs.next() == None && builds == 1 else {
    abort("the deferred iterator should be shared")
  }
}

///|
/// `removes_list` used to recurse once per removed block, with the recursive
/// call in argument position, so the whole descent ran while the iterator was
/// being built -- before it could yield anything. With `k = 1` that was one
/// stack frame per element, and this test overflowed the stack on js, wasm and
/// wasm-gc.
test "removes_list builds its candidates without recursing per element" {
  let xs : @list.List[Int32] = List(Array::makei(DEEP, i => i))
  guard removes_list(1, DEEP, xs).next() is Some(candidate) else {
    abort("expected a candidate")
  }
  guard candidate.length() == DEEP - 1 else {
    abort("expected \{DEEP - 1} elements, got \{candidate.length()}")
  }
}

///|
/// `removes_array` had the same shape and overflowed the same way. Its
/// candidate order reaches `k = 1` only at the end of the sequence, so a
/// property test would have hit this later than it hits the `List` case, but
/// the depth was the same.
test "removes_array builds its candidates without recursing per element" {
  let xs = Array::makei(DEEP, i => i)
  guard removes_array(1, DEEP, xs).next() is Some(candidate) else {
    abort("expected a candidate")
  }
  guard candidate.length() == DEEP - 1 else {
    abort("expected \{DEEP - 1} elements, got \{candidate.length()}")
  }
}

///|
/// The user-visible symptom this guards against: a property test whose
/// counterexample was a large list crashed while shrinking instead of
/// reporting the counterexample.
test "shrinking a large list yields a candidate" {
  let xs : @list.List[Int32] = List(Array::makei(DEEP, i => i))
  guard Shrink::shrink(xs).next() is Some(candidate) else {
    abort("expected a candidate")
  }
  guard candidate.length() == DEEP - 1 else {
    abort("expected \{DEEP - 1} elements, got \{candidate.length()}")
  }
}

///|
/// Exercise the element phase directly so reaching it does not require
/// allocating all O(n) structural candidates of length O(n) first.
/// Only the last element can shrink, so yielding the candidate must also
/// traverse a long run of empty element shrinkers without using the stack.
test "shrinking elements of a large array reaches the last element" {
  let xs = Array::make(DEEP, false)
  xs[DEEP - 1] = true
  let candidates = shrink_array_elements(xs)
  guard candidates.next() is Some(candidate) else {
    abort("expected an element candidate")
  }
  guard candidate.length() == DEEP && candidate.iter().all(x => !x) else {
    abort("expected a full-length candidate with only false elements")
  }
  guard xs[DEEP - 1] && candidates.next() is None else {
    abort("expected one candidate without changing the source")
  }
}

///|
test "shrinking elements of a large list reaches the last element" {
  let xs = Array::make(DEEP, false)
  xs[DEEP - 1] = true
  let candidates = shrink_list_elements(List(xs))
  guard candidates.next() is Some(candidate) else {
    abort("expected an element candidate")
  }
  guard candidate.length() == DEEP && candidate.iter().all(x => !x) else {
    abort("expected a full-length candidate with only false elements")
  }
  guard candidates.next() is None else { abort("expected only one candidate") }
}
