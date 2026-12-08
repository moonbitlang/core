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
test "resolve only reads cwd for relative paths" {
  let mut calls = 0
  let unavailable : () -> String? = () => {
    calls += 1
    None
  }
  inspect(resolve_with_current_dir("/a/../b/", unavailable), content="/b")
  inspect(calls, content="0")
  inspect(
    resolve_with_current_dir("a/../b/", () => Some("/work")),
    content="/work/b",
  )
  for path in (["", ".", "../a"] : Array[String]) {
    try resolve_with_current_dir(path, unavailable) catch {
      CurrentDirectoryUnavailable => ()
    } noraise {
      _ => fail("expected CurrentDirectoryUnavailable")
    }
  }
  inspect(calls, content="3")
}

///|
test "relative propagates cwd failure only when needed" {
  let mut calls = 0
  let unavailable : () -> String? = () => {
    calls += 1
    None
  }
  inspect(
    relative_with_current_dir("/a/c", base="/a/b", unavailable),
    content="../c",
  )
  inspect(calls, content="0")
  for
    (base, path) in (
      [("relative", "/a"), ("/a", "relative")] : Array[(String, String)]) {
    try relative_with_current_dir(path, base~, unavailable) catch {
      CurrentDirectoryUnavailable => ()
    } noraise {
      _ => fail("expected CurrentDirectoryUnavailable")
    }
  }
  inspect(calls, content="2")
}

///|
test "UnixPath absolute normalization" {
  inspect(UnixPath::parse("/../folder/file"), content="/folder/file")
  inspect(UnixPath::parse("/folder/file"), content="/folder/file")
  inspect(UnixPath::parse("/"), content="/")
  inspect(UnixPath::parse("/."), content="/")
  inspect(UnixPath::parse("/./"), content="/")
  inspect(UnixPath::parse("/.."), content="/")
  inspect(UnixPath::parse("/../"), content="/")
  inspect(UnixPath::parse("/a/.."), content="/")
  inspect(UnixPath::parse("/a/../"), content="/")
  inspect(UnixPath::parse("/a/../b"), content="/b")
}

///|
test "UnixPath relative normalization" {
  inspect(UnixPath::parse(""), content=".")
  inspect(UnixPath::parse("."), content=".")
  inspect(UnixPath::parse("./"), content="./")
  inspect(UnixPath::parse("./folder/file"), content="folder/file")
  inspect(
    UnixPath::parse("containers/finger_tree"),
    content="containers/finger_tree",
  )
  inspect(
    UnixPath::parse("containers/finger_tree/finger_tree.mbt"),
    content="containers/finger_tree/finger_tree.mbt",
  )
  inspect(UnixPath::parse(".."), content="..")
  inspect(UnixPath::parse("../"), content="../")
  inspect(UnixPath::parse("a/.."), content=".")
  inspect(UnixPath::parse("a/../"), content="./")
  inspect(UnixPath::parse("../a"), content="../a")
  inspect(UnixPath::parse("a/../b"), content="b")
  inspect(UnixPath::parse("a/b/.."), content="a")
  inspect(UnixPath::parse("a/b/../"), content="a/")
  inspect(UnixPath::parse("a/b/../c"), content="a/c")
}

///|
test "UnixPath slash and trailing separator normalization" {
  inspect(UnixPath::parse("./a//b////c"), content="a/b/c")
  inspect(
    UnixPath::parse("///home/username/project"),
    content="/home/username/project",
  )
  inspect(UnixPath::parse(".//a/b//c/e////d"), content="a/b/c/e/d")
  inspect(UnixPath::parse("//"), content="/")
  inspect(UnixPath::parse("///"), content="/")
  inspect(UnixPath::parse("//a//b"), content="/a/b")
  inspect(UnixPath::parse("///a///b"), content="/a/b")
  inspect(UnixPath::parse("/folder//"), content="/folder/")
  inspect(UnixPath::parse("./a/b/c///"), content="a/b/c/")
  inspect(UnixPath::parse("./a/b/c////"), content="a/b/c/")
  inspect(UnixPath::parse("a/./"), content="a/")
  inspect(UnixPath::parse("a/b/c/"), content="a/b/c/")
  inspect(UnixPath::parse("a/./b/../c/"), content="a/c/")
}

///|
test "unpaired UTF-16 surrogates" {
  let hi = String::from_array([(0xD800).unsafe_to_char()])
  let lo = String::from_array([(0xDC00).unsafe_to_char()])
  assert_true(hi.length() == 1 && lo.length() == 1)
  assert_true(normalize("/a" + hi + "b/c") == "/a" + hi + "b/c")
  assert_true(normalize(hi + "/a") == hi + "/a")
  assert_true(normalize("a/" + lo) == "a/" + lo)
  assert_true(normalize("/a/" + lo + hi + "/b") == "/a/" + lo + hi + "/b")
  assert_true(dirname("/a/" + hi) == "/a")
  assert_true(dirname(hi + "/a") == hi)
  assert_true(basename("/a/" + hi) == hi)
  assert_true(extname("/a/" + hi + ".txt") == ".txt")
  assert_true(join("/a", hi) == "/a/" + hi)
  assert_true(
    resolve_with_current_dir("/a/" + hi + "/", () => None) == "/a/" + hi,
  )
  assert_true(
    resolve_with_current_dir("/a/" + lo + "/", () => None) == "/a/" + lo,
  )
  assert_true(
    relative_with_current_dir("/a/" + lo, base="/a/" + hi, () => None) ==
    "../" + lo,
  )
}
