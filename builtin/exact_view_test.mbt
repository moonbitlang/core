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
test "exact_view uses the same bounds on all array types" {
  let arr = [1, 2, 3, 4]
  let fixed : FixedArray[Int32] = [1, 2, 3, 4]
  let ro : ReadOnlyArray[Int32] = [1, 2, 3, 4]
  let view = [0, 1, 2, 3, 4, 5][1:5]
  let mutable = arr.mut_view()
  let raw = @builtin.UninitializedArray::make(4)
  for i in 0..<4 {
    raw[i] = i + 1
  }
  for
    result in [
      arr.exact_view(start=1, end=3),
      fixed.exact_view(start=1, end=3),
      ro.exact_view(start=1, end=3),
      view.exact_view(start=1, end=3),
      mutable.exact_view(start=1, end=3),
      raw.exact_view(start=1, end=3),
    ] {
    assert_eq(result.to_owned(), [2, 3])
    assert_eq(result.exact_view().to_owned(), [2, 3])
    assert_eq(result.exact_view(start=1).to_owned(), [3])
    assert_eq(result.exact_view(end=1).to_owned(), [2])
  }
  let result = mutable.exact_view(start=1)
  mutable[1] = 20
  json_inspect(result.to_owned(), content=[20, 3, 4])
}

///|
test "exact_view strings and bytes use start and end" {
  let text = "ab😀cd"
  let view = "xxab😀cdyy"[2:8]
  inspect(text.exact_view(start=2, end=4), content="😀")
  inspect(view.exact_view(start=2, end=4), content="😀")
  inspect(view.exact_view(start=4), content="cd")
  inspect(view.exact_view(end=2), content="ab")
  inspect(view.exact_view(), content="ab😀cd")
  let bytes = b"abcd"
  let view = b"xabcdx"[1:5]
  inspect(bytes.exact_view(start=1, end=3).to_owned(), content="b\"bc\"")
  inspect(view.exact_view(start=1, end=3).to_owned(), content="b\"bc\"")
  inspect(view.exact_view(start=2).to_owned(), content="b\"cd\"")
  inspect(view.exact_view(end=2).to_owned(), content="b\"ab\"")
  inspect(view.exact_view().to_owned(), content="b\"abcd\"")
}

///|
#panic
test "exact_view rejects a negative array bound" {
  ignore([1, 2, 3].exact_view(start=-1))
}

///|
#panic
test "exact_view rejects an oversized fixed array bound" {
  let fixed : FixedArray[Int32] = [1, 2, 3]
  ignore(fixed.exact_view(end=4))
}

///|
#panic
test "exact_view rejects bounds outside an array view" {
  ignore([0, 1, 2, 3][1:3].exact_view(end=3))
}

///|
#panic
test "exact_view rejects bounds outside a mutable view" {
  ignore([0, 1, 2, 3].mut_view(start=1, end=3).exact_view(end=3))
}

///|
#panic
test "exact_view rejects uninitialized array bounds" {
  let raw : @builtin.UninitializedArray[Int32] = @builtin.UninitializedArray::make(
    3,
  )
  ignore(raw.exact_view(end=4))
}

///|
#panic
test "exact_view rejects a negative byte bound" {
  ignore(b"abc".exact_view(start=-1))
}

///|
#panic
test "exact_view rejects bounds outside a byte view" {
  ignore(b"abcd"[1:3].exact_view(end=3))
}

///|
#panic
test "exact_view rejects a split string surrogate pair" {
  ignore("ab😀cd".exact_view(end=3))
}

///|
#panic
test "exact_view rejects a split string view surrogate pair" {
  ignore("xxab😀cdyy"[2:8].exact_view(start=3))
}

///|
#panic
test "exact_view rejects an empty slice inside a surrogate pair" {
  ignore("ab😀cd".exact_view(start=3, end=3))
}

///|
#panic
test "exact_view rejects inverted string bounds" {
  ignore("ab😀cd".exact_view(start=4, end=2))
}

///|
#panic
test "exact_view rejects overflowing string view start" {
  ignore("xxab😀cdyy"[2:8].exact_view(start=2147483647))
}

///|
test "exact_view agrees with unsafe_exact offset helpers" {
  let text = "ab😀cd"
  let view = "xxab😀cdyy"[2:8]
  let valid_bounds = [0, 1, 2, 4, 5, 6]
  for start in valid_bounds {
    let text_lo = text.unsafe_exact_start_offset(0, text.length(), start)
    assert_eq(
      text.exact_view(start~),
      text.unsafe_view(start=text_lo, end=text.length()),
    )
    let view_lo = "xxab😀cdyy".unsafe_exact_start_offset(2, 8, start)
    assert_eq(
      view.exact_view(start~),
      "xxab😀cdyy".unsafe_view(start=view_lo, end=8),
    )
    for end in valid_bounds {
      if end >= start {
        let text_hi = text.unsafe_exact_end_offset(
          0,
          text_lo,
          text.length(),
          end,
        )
        assert_eq(
          text.exact_view(start~, end~),
          text.unsafe_view(start=text_lo, end=text_hi),
        )
        let view_hi = "xxab😀cdyy".unsafe_exact_end_offset(2, view_lo, 8, end)
        assert_eq(
          view.exact_view(start~, end~),
          "xxab😀cdyy".unsafe_view(start=view_lo, end=view_hi),
        )
      }
    }
  }
}

///|
test "text operations retain raw UTF-16 behavior" {
  // Testing a nonmatching one-unit prefix/suffix must not split the emoji
  // through exact_view and panic before the comparison can return None.
  debug_inspect("😀".strip_prefix("a"), content="None")
  debug_inspect("😀".strip_suffix("a"), content="None")
  let low = "😀".unsafe_substring(start=1, end=2)
  let text = "a" + low + "b"
  let stripped = text.strip_prefix("a").unwrap()
  inspect(stripped.length(), content="2")
  inspect(stripped[0] == low[0], content="true")
  inspect(text.replace(old="a", new="x").length(), content="3")
}

///|
#warnings("-deprecated")
test "view retains split UTF-16 pairs and relative offsets" {
  let text = "ab😀cd"
  let nested = "xxab😀cdyy".view(start_offset=2, end_offset=8)
  inspect(text.view(), content="ab😀cd")
  inspect(nested.view(), content="ab😀cd")
  for head in [text.view(end_offset=3), nested.view(end_offset=3)] {
    assert_eq(head.length(), 3)
    assert_eq(head[2].to_int(), 0xD83D)
  }
  for tail in [text.view(start_offset=3), nested.view(start_offset=3)] {
    assert_eq(tail.length(), 3)
    assert_eq(tail[0].to_int(), 0xDE00)
    assert_eq(tail.view(start_offset=1).to_owned(), "cd")
  }
  inspect(text.view(start_offset=3, end_offset=3).length(), content="0")
  inspect(nested.view(start_offset=3, end_offset=3).length(), content="0")
}

///|
#warnings("-deprecated")
#panic
test "view rejects negative string bounds" {
  ignore("abc".view(start_offset=-1))
}

///|
#warnings("-deprecated")
#panic
test "view checks bounds against the nested view" {
  ignore("xabcx".view(start_offset=1, end_offset=4).view(end_offset=4))
}
