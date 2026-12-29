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
test "stringview basic" {
  let str = "Hello🤣🤣🤣"
  let start_offset = 1
  let end_offset = str.offset_of_nth_char(6).unwrap()
  inspect(str.exact_view(start=start_offset), content="ello🤣🤣🤣")
  inspect(str.exact_view(end=end_offset), content="Hello🤣")
  inspect(
    str.exact_view(start=start_offset, end=end_offset),
    content="ello🤣",
  )
  inspect(str.exact_view(), content="Hello🤣🤣🤣")
}

///|
test "stringview basic2" {
  let str = "He🤣🤣🤣llo"
  let start = 1
  let end = 10
  inspect(str.exact_view(start~), content="e🤣🤣🤣llo")
  inspect(str.exact_view(end~), content="He🤣🤣🤣ll")
  inspect(str.exact_view(start~, end~), content="e🤣🤣🤣ll")
  inspect(str.exact_view(), content="He🤣🤣🤣llo")
}

///|
test "stringview subview" {
  let str = "Hello🤣🤣🤣"
  let start = 1
  let end = 7
  let view = str.exact_view(start~, end~)
  inspect(view.exact_view(start=1), content="llo🤣")
  inspect(view.exact_view(start=1, end=4), content="llo")
  inspect(view.exact_view(end=4), content="ello")
  inspect(view.exact_view(), content="ello🤣")
}

///|
test "stringview access iter" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.iter().nth(4).unwrap(), content="🤣")
}

///|
test "stringview rev_get rev_iter" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.rev_iter().nth(0).unwrap(), content="🤣")
  inspect(view.rev_iter().nth(4).unwrap(), content="e")
}

///|
test "stringview data" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.data(), content="Hello🤣🤣🤣")
}

///|
test "stringview start_offset" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.start_offset(), content="1")
}

///|
test "stringview length" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.length(), content="6")
}

///|
test "stingview length_eq" {
  let str = "hello"
  let view = str.exact_view(start=1, end=4)
  inspect(view.char_length_eq(0), content="false")
  inspect(view.char_length_eq(1), content="false")
  inspect(view.char_length_eq(2), content="false")
  inspect(view.char_length_eq(3), content="true")
  inspect(view.char_length_eq(4), content="false")
  inspect(view.char_length_eq(5), content="false")
}

///|
test "stingview length_ge" {
  let str = "hello"
  let view = str.exact_view(start=1, end=4)
  inspect(view.char_length_ge(0), content="true")
  inspect(view.char_length_ge(1), content="true")
  inspect(view.char_length_ge(2), content="true")
  inspect(view.char_length_ge(3), content="true")
  inspect(view.char_length_ge(4), content="false")
  inspect(view.char_length_ge(5), content="false")
}

///|
test "stringview empty" {
  let str = "hello"
  let view = str.exact_view(start=0, end=0)
  inspect(view.length(), content="0")
}

///|
#panic
test "out of bounds1" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  let _ = view.iter().nth(5).unwrap()
}

///|
#panic
test "out of bounds2" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  let _ = view.exact_view(start=7)
}

///|
#panic
test "out of bounds3" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  let _ = view.exact_view(end=7)
}

///|
#panic
test "out of bounds4" {
  let str = "hello"
  let view = str.exact_view(start=0, end=0)
  let _ = view.iter().nth(0).unwrap()
}

///|
// test "index_at_rev" {
//   let str = "🤣🤣🤣"
//   let offset = str.index_at_rev(0)
//   inspect(offset, content="Some(StringIndex(6))")
//   let offset = str.index_at_rev(1)
//   inspect(offset, content="Some(StringIndex(4))")
//   let offset = str.index_at_rev(2)
//   inspect(offset, content="Some(StringIndex(2))")
//   let offset = str.index_at_rev(3)
//   inspect(offset, content="Some(StringIndex(0))")
//   let offset = str.index_at_rev(4)
//   inspect(offset, content="None")
//   let offset = str.index_at_rev(1).unwrap()
//   let offset = str.index_at_rev(1, end=offset)
//   inspect(offset, content="Some(StringIndex(2))")
// }

///|
// test "stringview negative index" {
//   let str = "Hello🤣🤣🤣"
//   let str_view = str[:]
//   let view = str_view[-1:]
//   inspect(view, content="🤣")
//   let view = str_view[-2:]
//   inspect(view, content="🤣🤣")
//   let view = str_view[-3:]
//   inspect(view, content="🤣🤣🤣")
//   let view = str_view[-4:]
//   inspect(view, content="o🤣🤣🤣")
//   let view = str_view[:-1]
//   inspect(view, content="Hello🤣🤣")
//   let view = str_view[:-2]
//   inspect(view, content="Hello🤣")
//   let view = str_view[:-3]
//   inspect(view, content="Hello")
//   let view = str_view[:-4]
//   inspect(view, content="Hell")
//   let view = str_view[-2:-1]
//   inspect(view, content="🤣")
//   let view = str_view[-3:-1]
//   inspect(view, content="🤣🤣")
//   let view = str_view[-4:-1]
//   inspect(view, content="o🤣🤣")
//   let view = str_view[-4:-2]
//   inspect(view, content="o🤣")
//   let view = str_view[-4:-4]
//   inspect(view, content="")
//   let view = str_view[-3:-3]
//   inspect(view, content="")
// }

///|
#panic
test "negative index 1" {
  // index_at_rev fails
  let str = "hello"
  let str_view = str[:]
  let _ = str_view.exact_view(start=-6)
}

///|
#panic
test "negative index 2" {
  // index_at_rev fails
  let str = "hello"
  let str_view = str.exact_view()
  let _ = str_view.exact_view(end=-6)
}

///|
#panic
test "negative index 3" {
  // index_at_rev returns an index not in bounds of the view
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(start=-4)
}

///|
#panic
test "negative index 4" {
  // index_at_rev returns an index not in bounds of the view
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(end=4)
}

///|
#panic
test "negative index 5" {
  // index_at_rev returns an index not in bounds of the view
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(start=4)
}

///|
#panic
test "negative index 7" {
  // start > end
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(start=-1, end=-2)
}

///|
#panic
test "negative index 8" {
  // start > end
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(start=-1, end=1)
}

///|
#panic
test "negative index 9" {
  // start > end
  let str = "hello"
  let str_view = str.exact_view(start=1, end=4)
  let _ = str_view.exact_view(start=2, end=-2)
}

///|
// test "panic rev_get2" {
//   let str = "Hello🤣🤣🤣"
//   let view = str[1:6]
//   let _ = view.rev_iter().nth(-1).unwrap()

// }

///|
test "stringview iter" {
  let str = "hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.iter().count(), content="5")
  debug_inspect(
    view.iter().to_array(),
    content=(
      #|['e', 'l', 'l', 'o', '🤣']
    ),
  )
}

///|
test "stringview rev_iter" {
  let str = "hello🤣🤣🤣"
  let view = str.exact_view(start=1, end=7)
  inspect(view.rev_iter().count(), content="5")
  debug_inspect(
    view.rev_iter().to_array(),
    content=(
      #|['🤣', 'o', 'l', 'l', 'e']
    ),
  )
}

///|
#panic
test "stringview negative index1" {
  let str = "hello🤣😭😂"
  let _ = str.exact_view(start=-9)
}

///|
#panic
test "stringview negative index2" {
  let str = "hello🤣😭😂"
  let _ = str.exact_view(end=-9)
}

///|
#panic
test "stringview negative index3" {
  let str = "hello🤣😭😂"
  let _ = str.exact_view(start=-1, end=-2)
}

///|
test "to_string" {
  let s = "Hello World"
  let view = s.exact_view(start=0, end=5)
  let ss = "\{view} Moonbit"
  inspect(ss, content="Hello Moonbit")
}

///|
test "length_eq test with surrogate pair" {
  // "🤣" is encoded as a surrogate pair
  let str = "🤣"
  let view = str[:]
  assert_true(view.char_length_eq(1))
}

///|
test "length_ge with high surrogate" {
  let str = "🐰" // This emoji is represented using a surrogate pair
  let view = str.exact_view(start=0)
  @test.assert_eq(view.char_length_ge(1), true)
  @test.assert_eq(view.char_length_ge(2), false)
}

///|
#panic
test "StringView::exact_view with invalid positive start index" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view()
  ignore(view.exact_view(start=100))
}

///|
#panic
test "on accessing negative index" {
  let str = "Hello🤣🤣🤣"
  let view = str.exact_view()
  ignore(view.exact_view(start=-1)) // This should panic due to invalid index
}

///|
#panic
test "on invalid start index" {
  let str = "Hello"
  ignore(str.exact_view(start=10))
}

///|
#panic
test "on invalid end index" {
  let str = "Hello"
  ignore(str.exact_view(start=0, end=10))
}

///|
#panic
test "length_eq should panic on invalid surrogate pair" {
  // Create a string with an invalid surrogate pair:
  // 0xD800 is a leading surrogate, but followed by a non-trailing surrogate character 'A'
  let str = String::from_array([(0xD800).unsafe_to_char(), 'A'])
  let view = str[:]
  // This will trigger abort("invalid surrogate pair") in length_eq
  ignore(view.char_length_eq(1))
}

///|
#panic
test "length_ge invalid surrogate pair" {
  let invalid_surrogate_pair = String::from_array([
    (0xD800).unsafe_to_char(), // Leading surrogate
    'A', // Invalid trailing surrogate (just a regular 'A')
  ])
  let view = invalid_surrogate_pair[:]
  // This should abort with "invalid surrogate pair"
  let _ = view.char_length_ge(1)
}

///|
test "take first character from surrogate pairs" {
  let str = "Hello😀😃"
  let view = str.exact_view()
  let result = view.iter().take(6).collect().length()
  // 6 characters total: 5 ASCII + 1 emoji
  inspect(result, content="6")
}

///|
test "index_of_nth_char" {
  let str = "aa😭b😂cc"
  let view = str.exact_view(start=1, end=8)
  inspect(view, content="a😭b😂c")
  debug_inspect(view.offset_of_nth_char(0), content="Some(0)")
  debug_inspect(view.offset_of_nth_char(1), content="Some(1)")
  debug_inspect(view.offset_of_nth_char(2), content="Some(3)")
  debug_inspect(view.offset_of_nth_char(3), content="Some(4)")
  debug_inspect(view.offset_of_nth_char(4), content="Some(6)")
  debug_inspect(view.offset_of_nth_char(5), content="None")
  debug_inspect(view.offset_of_nth_char(-1), content="Some(6)")
  debug_inspect(view.offset_of_nth_char(-2), content="Some(4)")
  debug_inspect(view.offset_of_nth_char(-3), content="Some(3)")
  debug_inspect(view.offset_of_nth_char(-4), content="Some(1)")
  debug_inspect(view.offset_of_nth_char(-5), content="Some(0)")
  debug_inspect(view.offset_of_nth_char(-6), content="None")
}

///|
test "char_length" {
  let str = "aa😭b😂cc"
  let view = str.exact_view(start=1, end=8)
  inspect(view.char_length(), content="5")
}

///|
test "utf16 indexed view" {
  let str = "aa😭b😂cc"
  let v0 = str.exact_view()
  inspect(v0, content="aa😭b😂cc")
  inspect(v0.char_length(), content="7")
  let v1 = str.exact_view(start=1, end=8)
  inspect(v1, content="a😭b😂c")
  inspect(v1.char_length(), content="5")
  let v2 = str.exact_view(start=1)
  inspect(v2, content="a😭b😂cc")
  inspect(v2.char_length(), content="6")
  let v3 = str.exact_view(end=4)
  inspect(v3, content="aa😭")
  inspect(v3.char_length(), content="3")
  let v4 = str.exact_view(start=1, end=1)
  inspect(v4, content="")
  inspect(v4.char_length(), content="0")
  let v5 = str.exact_view(end=0)
  inspect(v5, content="")
  inspect(v5.char_length(), content="0")
  let v6 = str.exact_view(start=str.length())
  inspect(v6, content="")
  inspect(v6.char_length(), content="0")
  let v7 = str.exact_view(start=str.length(), end=str.length())
  inspect(v7, content="")
  inspect(v7.char_length(), content="0")
}

///|
test "view equal" {
  let str = "012301230123"
  inspect(str.exact_view() == str.exact_view(), content="true")
  inspect(str.exact_view() == str.exact_view(start=1), content="false")
  inspect(
    str.exact_view(start=0, end=4) == str.exact_view(start=4, end=8),
    content="true",
  )
  inspect(
    str.exact_view(start=0, end=4) == str.exact_view(start=8, end=12),
    content="true",
  )
  inspect(
    str.exact_view(start=0, end=3) == str.exact_view(start=4, end=7),
    content="true",
  )
  inspect(
    str.exact_view(start=0, end=3) == str.exact_view(start=0, end=4),
    content="false",
  )

  // Test with surrogate pairs
  let emoji_str = "🤣abc🤣def"
  inspect(
    emoji_str.exact_view(start=0, end=2) == emoji_str.exact_view(start=5, end=7),
    content="true",
  )
  inspect(
    emoji_str.exact_view(start=2, end=5) ==
    emoji_str.exact_view(start=7, end=10),
    content="false",
  )
  inspect(
    emoji_str.exact_view(start=0, end=5) ==
    emoji_str.exact_view(start=5, end=10),
    content="false",
  )

  // Test empty views
  inspect(
    str.exact_view(start=0, end=0) == str.exact_view(start=4, end=4),
    content="true",
  )
  inspect(
    str.exact_view(start=0, end=0) == str.exact_view(start=0, end=1),
    content="false",
  )

  // Test views from different strings
  let str1 = "bcabc"
  let str2 = "abcabc"
  inspect(str1.exact_view() == str2.exact_view(), content="false")
  inspect(str1.exact_view() == str2.exact_view(start=1), content="true")
}

///|
test "stringview compare" {
  let str = "abcabc"

  // Test equal views
  inspect(
    str.exact_view(start=0, end=3).compare(str.exact_view(start=3, end=6)),
    content="0",
  )

  // Test lexicographically smaller view
  inspect(
    str.exact_view(start=0, end=3).compare(str.exact_view(start=2, end=5)),
    content="-1",
  )

  // Test lexicographically larger view
  inspect(
    str.exact_view(start=1, end=4).compare(str.exact_view(start=3, end=6)),
    content="1",
  )

  // Test different length views
  inspect(
    str.exact_view(start=0, end=3).compare(str.exact_view(start=0, end=4)),
    content="-1",
  )
  inspect(
    str.exact_view(start=1, end=5).compare(str.exact_view(start=2, end=5)),
    content="1",
  )

  // Test with surrogate pairs
  let emoji_str = "🤣abc🤣def"
  inspect(
    emoji_str
    .exact_view(start=0, end=5)
    .compare(emoji_str.exact_view(start=5, end=10)),
    content="-1",
  )

  // Test empty views
  inspect(
    str.exact_view(start=0, end=0).compare(str.exact_view(start=4, end=4)),
    content="0",
  )

  // Test views from different strings with same content
  let str1 = "bcabc"
  let str2 = "abcabc"
  inspect(str1.exact_view().compare(str2.exact_view(start=1)), content="0")
}

///|
test "view of view" {
  let v1 = "00abc😭def😂ghi11".exact_view(start=2, end=15)
  let v2 = v1.exact_view(start=3, end=6)
  inspect(v2, content="😭d")
  let v3 = v2.exact_view(start=2, end=3)
  inspect(v3, content="d")
  let v4 = v1.exact_view(start=2, end=6)
  inspect(v4, content="c😭d")
  let v6 = v1.exact_view(start=5, end=5)
  inspect(v6, content="")
  let v7 = v1.exact_view()
  inspect(v7, content="abc😭def😂ghi")
  let v8 = v1.exact_view(start=3, end=10)
  inspect(v8, content="😭def😂")
}

///|
test "iter2" {
  let str = "aa😭b😂cc"
  let view = str.exact_view(start=1, end=8)
  debug_inspect(
    view.iter2().iter().collect(),
    content="[(0, 'a'), (1, '😭'), (2, 'b'), (3, '😂'), (4, 'c')]",
  )
}

///|
test "from_array" {
  let v = StringView::from_array(['a', '😭', 'b', '😂', 'c'])
  inspect(v, content="a😭b😂c")
}

///|
test "from_iter" {
  let v = StringView::from_iter([|'a', '😭', 'b', '😂', 'c'|])
  inspect(v, content="a😭b😂c")
}

///|
test "make" {
  let v = StringView::make(5, 'a')
  inspect(v, content="aaaaa")
}

///|
test "to_json" {
  let v = "hello".exact_view(start=1, end=4)
  debug_inspect(
    Json(v),
    content=(
      #|String("ell")
    ),
  )
}

///|
test "hash" {
  let a = "abc"
  let b = "def"
  let c = "abc"
  @test.assert_eq(hash(a), hash(c))
  @test.assert_not_eq(hash(a), hash(b))
}

///|
/// This test checks the invariance that the hash of a string and its view are the same.
/// 
/// This is necessary because we may want to use a string view as a key in a hash map,
/// and we need to ensure that the hash remains consistent with the original string.
test "string view hash invariant" {
  let strings : Array[String] = @quickcheck.samples(20)
  for s in strings {
    let view = s[:]
    @test.assert_eq(hash(s), hash(view))
  }
}

///|
test "StringView::replace" {
  inspect("hello"[:].replace(old="o", new="a"), content="hella")
  inspect("hello"[:].replace(old="world", new="x"), content="hello")
  inspect("abc"[:].replace(old="", new="x"), content="xabc")
}

///|
test "StringView::repeat" {
  inspect("ab"[:].repeat(1), content="ab")
  inspect("ab"[:].repeat(0), content="")
}

///|
#panic
test "StringView::repeat negative" {
  let _ = "ab"[:].repeat(-2)
}

///|
test "StringView::split take" {
  debug_inspect(
    "a,b,c,d"[:].split(",").take(2).map(x => x.to_owned()).collect(),
    content=(
      #|["a", "b"]
    ),
  )
}

///|
test "String::clamped_view basic usage" {
  let str = "Hello🤣World"

  // Basic usage - positive indices
  let view1 = str[0:5]
  inspect(view1, content="Hello")

  // Indexing from position 7
  let view2 = str[7:]
  inspect(view2, content="World")

  // Full string view
  let view3 = str[:]
  inspect(view3, content="Hello🤣World")

  // Start from middle
  let view4 = str[5:]
  inspect(view4, content="🤣World")

  // End before middle
  let view5 = str[:5]
  inspect(view5, content="Hello")
}

///|
#panic
test "String::exact_view splits surrogate pair end" {
  ignore("Hello🤣World".exact_view(end=6))
}

///|
#panic
test "String::exact_view beyond string length" {
  ignore("Hello🤣World".exact_view(start=0, end=20))
}

///|
#panic
test "String::exact_view negative index too large" {
  ignore("Hello🤣World".exact_view(start=-20))
}

///|
#panic
test "String::exact_view start > end" {
  ignore("Hello🤣World".exact_view(start=5, end=3))
}

///|
#panic
test "String::exact_view start on trailing surrogate" {
  ignore("Hello🤣World".exact_view(start=6, end=8))
}

///|
test "String::clamped_view with surrogate pairs" {
  let str = "Hello🤣😭😂World"

  // View containing complete emoji
  let view1 = str[5:7]
  inspect(view1, content="🤣")

  // View containing multiple emojis
  let view2 = str[5:11]
  inspect(view2, content="🤣😭😂")

  // View from middle of emoji sequence
  let view3 = str[7:9]
  inspect(view3, content="😭")
}

///|
#panic
test "String::exact_view splits first emoji" {
  ignore("Hello🤣😭😂World".exact_view(start=5, end=6))
}

///|
#panic
test "String::exact_view splits second emoji" {
  ignore("Hello🤣😭😂World".exact_view(start=7, end=8))
}

///|
test "StringView::clamped_view basic usage" {
  let str = "Hello🤣World"[1:11] // "ello🤣Worl"

  // Basic subview creation
  let view1 = str[0:6]
  inspect(view1, content="ello🤣")

  // Indexing from position 8
  let view2 = str[8:]
  inspect(view2, content="rl")

  // Full view
  let view3 = str[:]
  inspect(view3, content="ello🤣Worl")

  // Start from middle
  let view4 = str[4:]
  inspect(view4, content="🤣Worl")

  // End before middle
  let view5 = str[:4]
  inspect(view5, content="ello")
}

///|
#panic
test "StringView::exact_view beyond view range" {
  ignore("Hello🤣World"[1:11].exact_view(start=0, end=15))
}

///|
#panic
test "StringView::exact_view negative index too large" {
  ignore("Hello🤣World"[1:11].exact_view(start=-20))
}

///|
#panic
test "StringView::exact_view start > end" {
  ignore("Hello🤣World"[1:11].exact_view(start=5, end=3))
}

///|
#panic
test "StringView::exact_view splits surrogate pair" {
  ignore("Hello🤣World"[1:11].exact_view(end=5))
}

///|
#panic
test "StringView::exact_view start beyond view" {
  ignore("Hello🤣World"[1:11].exact_view(start=11))
}

///|
test "StringView::clamped_view with surrogate pairs" {
  let str = "Hello🤣😭😂World"[1:15] // "ello🤣😭😂Worl"

  // View containing complete emoji
  let view1 = str[4:6]
  inspect(view1, content="🤣")

  // View containing multiple emojis
  let view2 = str[4:10]
  inspect(view2, content="🤣😭😂")

  // View from middle of emoji sequence
  let view3 = str[6:8]
  inspect(view3, content="😭")
}

///|
#panic
test "StringView::exact_view splits first emoji in view" {
  ignore("Hello🤣😭😂World"[1:15].exact_view(start=4, end=5))
}

///|
#panic
test "StringView::exact_view splits second emoji in view" {
  ignore("Hello🤣😭😂World"[1:15].exact_view(start=6, end=7))
}

///|
test "nested StringView::clamped_view operations" {
  let str = "Hello🤣World"

  // Create first view
  let view1 = str[1:11] // "ello🤣Worl"
  inspect(view1, content="ello🤣Worl")

  // Create subview from first view
  let view2 = view1[2:6] // "lo🤣"
  inspect(view2, content="lo🤣")

  // Create subview from second view
  let view3 = view2[2:] // "🤣"
  inspect(view3, content="🤣")

  // Create subview from a later range
  let view4 = view1[6:9] // "Wor"
  inspect(view4, content="Wor")
}

///|
test "StringView::clamped_view edge cases" {
  let str = "Hello🤣World"

  // Empty view at start
  let view1 = str[0:0]
  inspect(view1, content="")

  // Empty view at end
  let view2 = str[str.length():str.length()]
  inspect(view2, content="")

  // Single character view
  let view3 = str[0:1]
  inspect(view3, content="H")

  // Single emoji view
  let view4 = str[5:7]
  inspect(view4, content="🤣")

  // View with only ASCII characters
  let view5 = str[0:5]
  inspect(view5, content="Hello")
}

///|
test "StringView::clamped_view with complex Unicode" {
  let str = "Hello🤣😭😂🌍World"

  // View with multiple emojis
  let view1 = str[5:13]
  inspect(view1, content="🤣😭😂🌍")

  // View with mixed content
  let view2 = str[4:14]
  inspect(view2, content="o🤣😭😂🌍W")

  // View ending with emoji
  let view3 = str[11:]
  inspect(view3, content="🌍World")

  // View starting with emoji
  let view4 = str[5:]
  inspect(view4, content="🤣😭😂🌍World")
}

///|
#panic
test "String::exact_view splits emoji in complex Unicode" {
  ignore("Hello🤣😭😂🌍World".exact_view(start=5, end=6))
}

///|
test "StringView::clamped_view performance characteristics" {
  let str = "Hello🤣World"

  // Test that operations are O(1) - multiple operations
  let view1 = str[1:11]
  let view2 = view1[1:9]
  let view3 = view2[1:7]
  let view4 = view3[1:5]
  inspect(view4, content="o🤣W")

  // Test with longer string
  let long_str = "Hello🤣WorldHello🤣WorldHello🤣World"
  let long_view1 = long_str[5:15]
  let long_view2 = long_view1[2:8]
  inspect(long_view2, content="WorldH")
}

///|
test "StringView::clamped_view with empty and single character strings" {
  let empty_str = ""

  // Empty string operations
  let view1 = empty_str[:]
  inspect(view1, content="")
  let view2 = empty_str[0:0]
  inspect(view2, content="")

  // Single character string
  let single_str = "A"
  let view3 = single_str[:]
  inspect(view3, content="A")
  let view4 = single_str[0:1]
  inspect(view4, content="A")
  let view5 = single_str[0:0]
  inspect(view5, content="")
}

///|
test "StringView::clamped_view boundary validation" {
  let str = "Hello🤣World"

  // Test boundary conditions
  let view1 = str[0:str.length()]
  inspect(view1, content="Hello🤣World")
  let view2 = str[str.length():str.length()]
  inspect(view2, content="")

  // Test full-range boundary conditions
  let view3 = str[0:]
  inspect(view3, content="Hello🤣World")
  let view4 = str[11:]
  inspect(view4, content="d")
}

///|
#panic
test "String::exact_view boundary beyond length" {
  let str = "Hello🤣World"
  ignore(str.exact_view(start=str.length() + 1))
}

///|
#panic
test "String::exact_view boundary negative too large" {
  let str = "Hello🤣World"
  ignore(str.exact_view(start=-str.length() - 1))
}

///|
test "StringView add" {
  let str = "Hello🤣World"
  let view1 = str[0:5]
  let view2 = str[5:]
  inspect(view1 + view2, content="Hello🤣World")

  // more tests
  let view3 = str[0:5]
  let view4 = str[5:]
  inspect(view3 + view4, content="Hello🤣World")
  let view5 = str[0:5]
  let view6 = str[5:]
  inspect(view5 + view6, content="Hello🤣World")
  let view7 = str[0:5]
  let view8 = str[5:]
  inspect(view7 + view8, content="Hello🤣World")
}

// Added test to ensure StringView::at abort is covered
// Accessing an index beyond the view length should panic
// and cover the "Index out of bounds" branch in StringView::at.

///|
#panic
test "view access out of bounds" {
  let str = "Hello"
  let view = str.exact_view(start=0, end=5)
  view[5] |> ignore
}

///|
#panic
test "StringView::exact_view start on trailing surrogate" {
  let base = "Hello🤣😭😂World"
  let view = base[1:15] // "ello🤣😭😂Worl"
  ignore(view.exact_view(start=5))
}

///|
test "stringview lexical_compare" {
  // Test equal views
  let str = "abc"
  inspect(
    str
    .exact_view(start=0, end=3)
    .lexical_compare(str.exact_view(start=0, end=3)),
    content="0",
  )

  // Test identical views from different strings
  let str1 = "abc"
  let str2 = "abc"
  inspect(str1.exact_view().lexical_compare(str2.exact_view()), content="0")

  // Test lexicographically less than
  inspect(
    str.exact_view(start=0, end=3).lexical_compare("abd".exact_view()),
    content="-1",
  )
  inspect("ab".exact_view().lexical_compare("abc".exact_view()), content="-1")
  inspect("".exact_view().lexical_compare("a".exact_view()), content="-1")

  // Test lexicographically greater than
  inspect("abd".exact_view().lexical_compare(str.exact_view()), content="1")
  inspect("abc".exact_view().lexical_compare("ab".exact_view()), content="1")
  inspect("a".exact_view().lexical_compare("".exact_view()), content="1")

  // Test different lengths with same prefix - Java behavior
  // In lexicographical comparison, "ab" < "abc" (shorter string is less when it's a prefix)
  inspect("ab".exact_view().lexical_compare("abc".exact_view()), content="-1")
  inspect("abc".exact_view().lexical_compare("ab".exact_view()), content="1")

  // Test case sensitivity
  inspect("ABC".exact_view().lexical_compare("abc".exact_view()), content="-1") // uppercase letters have lower code points

  // Test with numbers
  inspect("123".exact_view().lexical_compare("124".exact_view()), content="-1")
  inspect("124".exact_view().lexical_compare("123".exact_view()), content="1")

  // Test with surrogate pairs (emoji)
  let emoji1 = "🤣"
  let emoji2 = "😭"
  // Different emojis have different UTF-16 code units
  inspect(emoji1.exact_view().lexical_compare(emoji2.exact_view()), content="1")
  inspect(
    emoji2.exact_view().lexical_compare(emoji1.exact_view()),
    content="-1",
  )
  inspect(emoji1.exact_view().lexical_compare(emoji1.exact_view()), content="0")

  // Test mixed ASCII and emoji
  inspect(
    "a🤣".exact_view().lexical_compare("a😭".exact_view()),
    content="1",
  )
  inspect(
    "abc🤣".exact_view().lexical_compare("abc".exact_view()),
    content="1",
  )
  inspect(
    "abc".exact_view().lexical_compare("abc🤣".exact_view()),
    content="-1",
  )

  // Test with views that have offsets
  let long_str = "xyzabcdefghijkl"
  inspect(
    long_str
    .exact_view(start=3, end=6)
    .lexical_compare(long_str.exact_view(start=3, end=9)),
    content="-1",
  )
  inspect(
    long_str
    .exact_view(start=3, end=9)
    .lexical_compare(long_str.exact_view(start=3, end=6)),
    content="1",
  )

  // Test views from different positions but same content
  inspect(
    long_str
    .exact_view(start=3, end=6)
    .lexical_compare(long_str.exact_view(start=10, end=13)),
    content="-1",
  ) // "abc" vs "jkl"

  // Test empty views
  inspect("".exact_view().lexical_compare("".exact_view()), content="0")

  // Test comparing common prefixes with different suffixes
  let str_a = "testing"
  let str_b = "tested"
  inspect(str_b.exact_view().lexical_compare(str_a.exact_view()), content="-1") // "tested" < "testing"

  // Test comparison with special characters
  inspect(
    "hello!".exact_view().lexical_compare("hello?".exact_view()),
    content="-1",
  ) // '!' < '?'
}

///|
test "stringview compare_ignore_ascii_case" {
  // Equal under ASCII folding
  inspect(
    "".exact_view().compare_ignore_ascii_case("".exact_view()),
    content="0",
  )
  inspect(
    "abc".exact_view().compare_ignore_ascii_case("ABC".exact_view()),
    content="0",
  )
  inspect(
    "MoonBit".exact_view().compare_ignore_ascii_case("MOONBIT".exact_view()),
    content="0",
  )

  // Less / greater after folding
  inspect(
    "ABC".exact_view().compare_ignore_ascii_case("abd".exact_view()),
    content="-1",
  )
  inspect(
    "abd".exact_view().compare_ignore_ascii_case("ABC".exact_view()),
    content="1",
  )

  // Prefix relationship
  inspect(
    "ab".exact_view().compare_ignore_ascii_case("ABC".exact_view()),
    content="-1",
  )
  inspect(
    "ABC".exact_view().compare_ignore_ascii_case("ab".exact_view()),
    content="1",
  )

  // Sub-views with different start offsets but equal-under-fold contents
  let long_a = "xyzHELLOxyz"
  let long_b = "qqhelloqq"
  inspect(
    long_a
    .exact_view(start=3, end=8)
    .compare_ignore_ascii_case(long_b.exact_view(start=2, end=7)),
    content="0",
  )

  // Sub-views where the underlying strings differ outside the view bounds —
  // only the view contents should affect the result.
  let s = "AAABBBccc"
  let t = "XXXbbbDDD"
  inspect(
    s
    .exact_view(start=3, end=6)
    .compare_ignore_ascii_case(t.exact_view(start=3, end=6)),
    content="0",
  )

  // Non-ASCII letters are NOT folded
  assert_true(
    "Ä".exact_view().compare_ignore_ascii_case("ä".exact_view()) != 0,
  )

  // Surrogate pairs
  inspect(
    "A🤣".exact_view().compare_ignore_ascii_case("a🤣".exact_view()),
    content="0",
  )
  assert_true(
    "a🤣".exact_view().compare_ignore_ascii_case("a😭".exact_view()) != 0,
  )
}

///|
test "stringview equal_ignore_ascii_case" {
  // Equal under ASCII folding
  inspect(
    "".exact_view().equal_ignore_ascii_case("".exact_view()),
    content="true",
  )
  inspect(
    "abc".exact_view().equal_ignore_ascii_case("ABC".exact_view()),
    content="true",
  )
  inspect(
    "MoonBit".exact_view().equal_ignore_ascii_case("MOONBIT".exact_view()),
    content="true",
  )

  // Length mismatch fast path
  inspect(
    "ab".exact_view().equal_ignore_ascii_case("ABC".exact_view()),
    content="false",
  )
  inspect(
    "ABC".exact_view().equal_ignore_ascii_case("ab".exact_view()),
    content="false",
  )

  // Same length but different content
  inspect(
    "abc".exact_view().equal_ignore_ascii_case("abd".exact_view()),
    content="false",
  )

  // Sub-views with different start offsets but equal-under-fold contents
  let long_a = "xyzHELLOxyz"
  let long_b = "qqhelloqq"
  inspect(
    long_a
    .exact_view(start=3, end=8)
    .equal_ignore_ascii_case(long_b.exact_view(start=2, end=7)),
    content="true",
  )

  // Sub-views where the underlying strings differ outside the view bounds —
  // only the view contents should affect the result.
  let s = "AAABBBccc"
  let t = "XXXbbbDDD"
  inspect(
    s
    .exact_view(start=3, end=6)
    .equal_ignore_ascii_case(t.exact_view(start=3, end=6)),
    content="true",
  )

  // Non-ASCII letters are NOT folded
  inspect(
    "Ä".exact_view().equal_ignore_ascii_case("ä".exact_view()),
    content="false",
  )

  // Surrogate pairs
  inspect(
    "A🤣".exact_view().equal_ignore_ascii_case("a🤣".exact_view()),
    content="true",
  )
  inspect(
    "a🤣".exact_view().equal_ignore_ascii_case("a😭".exact_view()),
    content="false",
  )

  // Cross-check with compare_ignore_ascii_case
  let cases = [("Foo", "FOO"), ("Foo", "Bar"), ("Foo", "FoO!"), ("ä", "Ä")]
  for (x, y) in cases {
    @test.assert_eq(
      x.exact_view().equal_ignore_ascii_case(y.exact_view()),
      x.exact_view().compare_ignore_ascii_case(y.exact_view()) == 0,
    )
  }
}

///|
// Every pair of single code units drawn from Latin-1, units whose low byte is
// an ASCII letter (U+0141, U+0161, U+1041, U+1061), and fullwidth 'Ａ'/'ａ'
// (U+FF21, U+FF41), checked against a naive per-character fold.
// This pins the bit-5 near-misses that a bare `c | 0x20` would get wrong:
// '@'/'`', '['/'{', NUL/' ', 'Ä'/'ä', 'ß'/'ÿ', and U+0141/U+0161.
test "ignore_ascii_case matches naive fold on single code units" {
  let units : Array[Int32] = [0x141, 0x161, 0x1041, 0x1061, 0xFF21, 0xFF41]
  for c in 0..<0x100 {
    units.push(c)
  }
  for x in units {
    for y in units {
      let a = x.unsafe_to_char()
      let b = y.unsafe_to_char()
      let fa = a.to_ascii_lowercase().to_int()
      let fb = b.to_ascii_lowercase().to_int()
      let expected = fa.compare(fb)
      let sa = String::make(1, a)
      let sb = String::make(1, b)
      let got = sa[:].compare_ignore_ascii_case(sb)
      assert_eq(got.compare(0), expected, msg="compare \{x} \{y}")
      assert_eq(
        sa[:].equal_ignore_ascii_case(sb),
        expected == 0,
        msg="equal \{x} \{y}",
      )
    }
  }
}

///|
test "compare_ignore_ascii_case orders by the folded unit" {
  // Raw '_' (0x5F) > 'A' (0x41), but after folding 'A' -> 'a' (0x61) it is less.
  inspect("_".compare_ignore_ascii_case("A"), content="-1")
  inspect("A".compare_ignore_ascii_case("_"), content="1")
  // The deciding position comes after a run of case-differing letters.
  inspect("HELLO_".compare_ignore_ascii_case("helloa"), content="-1")
  inspect("helloA".compare_ignore_ascii_case("HELLO_"), content="1")
  // Lengths decide once the common prefix matches under folding.
  inspect("HeLLo".compare_ignore_ascii_case("hello!"), content="-1")
}
