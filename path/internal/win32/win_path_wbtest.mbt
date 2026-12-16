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
test "fully qualified paths do not read cwd" {
  let mut calls = 0
  let unavailable : () -> String? = () => {
    calls += 1
    None
  }
  inspect(
    resolve_with_current_dir("C:\\a\\..\\b\\", unavailable),
    content="C:\\b",
  )
  inspect(
    resolve_with_current_dir("\\\\server\\share\\file\\", unavailable),
    content="\\\\server\\share\\file",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\C:\\file", unavailable),
    content="\\\\?\\C:\\file",
  )
  inspect(
    resolve_with_current_dir("\\\\.\\COM1", unavailable),
    content="\\\\.\\COM1",
  )
  inspect(
    relative_with_current_dir("C:\\a\\c", base="C:\\a\\b", unavailable),
    content="..\\c",
  )
  inspect(calls, content="0")
}

///|
test "resolve reports unavailable cwd" {
  for path in (["", "a", "C:a", "\\a"] : Array[String]) {
    try resolve_with_current_dir(path, () => None) catch {
      CurrentDirectoryUnavailable => ()
    } noraise {
      _ => fail("expected CurrentDirectoryUnavailable")
    }
  }
  inspect(
    resolve_with_current_dir("a", () => Some("C:\\work")),
    content="C:\\work\\a",
  )
}

///|
test "relative propagates cwd failure from either argument" {
  for
    (base, path) in (
      [("relative", "C:\\a"), ("C:\\a", "relative")] : Array[(String, String)]) {
    try relative_with_current_dir(path, base~, () => None) catch {
      CurrentDirectoryUnavailable => ()
    } noraise {
      _ => fail("expected CurrentDirectoryUnavailable")
    }
  }
}

///|
test "WinPath verbatim prefixes" {
  inspect(
    WinPath::parse("\\\\?\\GLOBALROOT\\file"),
    content="\\\\?\\GLOBALROOT\\file",
  )
  inspect(
    WinPath::parse("\\\\?\\GLOBALROOT\\folder\\"),
    content="\\\\?\\GLOBALROOT\\folder\\",
  )
  inspect(WinPath::parse("\\\\?\\GLOBALROOT"), content="\\\\?\\GLOBALROOT")
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\share\\file"),
    content="\\\\?\\UNC\\server\\share\\file",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\share\\folder\\"),
    content="\\\\?\\UNC\\server\\share\\folder\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\"),
    content="\\\\?\\UNC\\server\\",
  )
  inspect(WinPath::parse("\\\\?\\C:\\file"), content="\\\\?\\C:\\file")
  inspect(WinPath::parse("\\\\?\\C:\\folder\\"), content="\\\\?\\C:\\folder\\")
  inspect(WinPath::parse("\\\\?\\C:"), content="\\\\?\\C:")
  inspect(WinPath::parse("\\\\?\\C:\\..\\x"), content="\\\\?\\C:\\x")
  inspect(WinPath::parse("\\\\?\\C:\\a\\.."), content="\\\\?\\C:\\")
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\share\\..\\..\\x"),
    content="\\\\?\\UNC\\server\\share\\x",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\share\\.."),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\Volume{abc}\\..\\x"),
    content="\\\\?\\Volume{abc}\\x",
  )
  inspect(WinPath::parse("\\\\.\\pipe\\..\\x"), content="\\\\.\\pipe\\x")
}

///|
test "WinPath device and UNC prefixes" {
  inspect(WinPath::parse("\\\\.\\COM56\\file"), content="\\\\.\\COM56\\file")
  inspect(
    WinPath::parse("\\\\.\\COM56\\folder\\"),
    content="\\\\.\\COM56\\folder\\",
  )
  inspect(WinPath::parse("\\\\.\\COM56"), content="\\\\.\\COM56")
  inspect(
    WinPath::parse("\\\\server\\share\\file"),
    content="\\\\server\\share\\file",
  )
  inspect(
    WinPath::parse("\\\\server\\share\\folder\\"),
    content="\\\\server\\share\\folder\\",
  )
  inspect(WinPath::parse("\\\\server\\share"), content="\\\\server\\share\\")
  inspect(
    WinPath::parse("//server/share//folder"),
    content="\\\\server\\share\\folder",
  )
}

///|
test "WinPath drive and rooted paths" {
  inspect(WinPath::parse("C:\\"), content="C:\\")
  inspect(WinPath::parse("C:\\file"), content="C:\\file")
  inspect(WinPath::parse("C:\\folder\\"), content="C:\\folder\\")
  inspect(WinPath::parse("C:\\..\\..\\c\\.."), content="C:\\")
  inspect(WinPath::parse("C:main.mbt"), content="C:main.mbt")
  inspect(WinPath::parse("C:temp\\.\\file"), content="C:temp\\file")
  inspect(
    WinPath::parse("C:.\\..\\dir\\..\\main.mbt"),
    content="C:..\\main.mbt",
  )
  inspect(WinPath::parse("\\folder\\file"), content="\\folder\\file")
  inspect(WinPath::parse("\\..\\folder\\file"), content="\\folder\\file")
}

///|
test "WinPath relative normalization" {
  inspect(WinPath::parse(""), content=".")
  inspect(WinPath::parse("."), content=".")
  inspect(WinPath::parse(".\\"), content=".\\")
  inspect(WinPath::parse(".\\folder\\file"), content="folder\\file")
  inspect(
    WinPath::parse("containers\\finger_tree"),
    content="containers\\finger_tree",
  )
  inspect(
    WinPath::parse("containers\\finger_tree\\finger_tree.mbt"),
    content="containers\\finger_tree\\finger_tree.mbt",
  )
  inspect(WinPath::parse(".."), content="..")
  inspect(WinPath::parse("..\\"), content="..\\")
  inspect(WinPath::parse("a\\.."), content=".")
  inspect(WinPath::parse("a\\..\\"), content=".\\")
  inspect(WinPath::parse("..\\a"), content="..\\a")
  inspect(WinPath::parse("a\\..\\b"), content="b")
  inspect(WinPath::parse("a\\b\\.."), content="a")
  inspect(WinPath::parse("a\\b\\..\\"), content="a\\")
  inspect(WinPath::parse("a\\b\\..\\c"), content="a\\c")
  inspect(WinPath::parse(".\\a\\b\\.\\c\\..\\d\\..\\.."), content="a")
}

///|
test "WinPath separator and trailing normalization" {
  inspect(WinPath::parse(".\\a\\\\b\\\\\\\\c"), content="a\\b\\c")
  inspect(WinPath::parse("C:\\\\\\\\a\\b"), content="C:\\a\\b")
  inspect(WinPath::parse(".\\\\\\a\\b\\c\\\\e"), content="a\\b\\c\\e")
  inspect(WinPath::parse("a/b//c"), content="a\\b\\c")
  inspect(WinPath::parse("C:\\folder\\\\"), content="C:\\folder\\")
  inspect(WinPath::parse(".\\a\\b\\c\\\\\\"), content="a\\b\\c\\")
  inspect(WinPath::parse("a\\b\\c\\"), content="a\\b\\c\\")
  inspect(WinPath::parse("a\\.\\b\\..\\c\\"), content="a\\c\\")
}

///|
test "WinPath reserved-looking names are path components" {
  inspect(WinPath::parse("C:\\temp\\CON"), content="C:\\temp\\CON")
  inspect(WinPath::parse("C:\\temp\\PRN.txt"), content="C:\\temp\\PRN.txt")
  inspect(
    WinPath::parse("C:\\temp\\question?mark"),
    content="C:\\temp\\question?mark",
  )
  inspect(WinPath::parse("C:\\temp\\star*name"), content="C:\\temp\\star*name")
}

///|
test "resolve with Windows cwd anchors drive-less rooted paths" {
  inspect(
    resolve_with_cwd("\\foo", "C:\\Users\\alice\\project"),
    content="C:\\foo",
  )
  inspect(resolve_with_cwd("/", "C:\\Users\\alice\\project"), content="C:\\")
  inspect(resolve_with_cwd("\\", "C:\\Users\\alice\\project"), content="C:\\")
  inspect(
    resolve_with_cwd("\\a\\..\\b\\c", "C:\\Users\\alice\\project"),
    content="C:\\b\\c",
  )
  inspect(
    resolve_with_cwd(
      "\\Users\\..\\Windows\\System32", "C:\\Users\\alice\\project",
    ),
    content="C:\\Windows\\System32",
  )
  inspect(
    resolve_with_cwd("\\\\server\\share\\.\\file", "C:\\Users\\alice\\project"),
    content="\\\\server\\share\\file",
  )
  inspect(resolve_with_cwd("\\foo", "/home/alice/project"), content="\\foo")
  let unc_cwd = "\\\\server\\share\\dir"
  inspect(resolve_with_cwd("\\foo", unc_cwd), content="\\\\server\\share\\foo")
  inspect(resolve_with_cwd("/", unc_cwd), content="\\\\server\\share\\")
  inspect(
    resolve_with_cwd("\\foo\\..\\bar", unc_cwd),
    content="\\\\server\\share\\bar",
  )
  inspect(
    resolve_with_cwd("\\foo", "\\\\server\\share"),
    content="\\\\server\\share\\foo",
  )
}

///|
test "resolve drive-relative against cwd on another drive" {
  inspect(resolve_with_cwd("C:", "D:\\a\\x\\x"), content="C:\\")
  inspect(resolve_with_cwd("C:a", "D:\\a\\x\\x"), content="C:\\a")
  inspect(resolve_with_cwd("C:a\\..\\b", "D:\\a\\x\\x"), content="C:\\b")
  inspect(resolve_with_cwd("C:a", "C:\\work"), content="C:\\work\\a")
  inspect(resolve_with_cwd("c:a", "C:\\work"), content="C:\\work\\a")
  inspect(resolve_with_cwd("C:a", "c:/work"), content="c:\\work\\a")
  inspect(resolve_with_cwd("C:a", "C:work"), content="C:work\\a")
  inspect(resolve_with_cwd("C:a", "D:work"), content="D:work\\a")
  inspect(resolve_with_cwd("C:a", "/work"), content="C:\\work\\a")
  inspect(resolve_with_cwd("C:a", "work"), content="C:\\work\\a")
  inspect(resolve_with_cwd("C:a", ""), content="C:\\a")
  inspect(
    resolve_with_cwd("C:a", "\\\\server\\share"),
    content="C:\\server\\share\\a",
  )
}

///|
fn relative_with_cwd(base : String, path : String, cwd : String) -> String {
  let resolved_from = resolve_with_cwd(base, cwd)
  let resolved_to = resolve_with_cwd(path, cwd)
  relative_resolved_paths(resolved_from, resolved_to)
}

///|
test "relative with Windows cwd anchors drive-less rooted paths" {
  let cwd = "C:\\Users\\alice\\project"
  inspect(relative_with_cwd("\\a", "\\b", cwd), content="..\\b")
  inspect(relative_with_cwd("/a/b", "/c/d", cwd), content="..\\..\\c\\d")
  inspect(relative_with_cwd("/a/b", "/a/c", cwd), content="..\\c")
  inspect(
    relative_with_cwd("\\a", "\\b", "\\\\server\\share\\dir"),
    content="..\\b",
  )
}

///|
test "relative with Windows cwd extreme" {
  let cwd = "C:\\Users\\alice\\project"
  inspect(relative_with_cwd("C:\\a\\b", "C:\\a\\c", cwd), content="..\\c")
  inspect(relative_with_cwd("C:\\a\\b\\c", "C:\\a\\b", cwd), content="..")
  inspect(relative_with_cwd("C:\\ABC", "C:\\AB", cwd), content="..\\AB")
  inspect(relative_with_cwd("C:\\AB", "C:\\ABC", cwd), content="..\\ABC")
  inspect(relative_with_cwd("C:\\a\\bX", "C:\\a\\b", cwd), content="..\\b")
  inspect(relative_with_cwd("C:\\a\\b", "C:\\a\\bX", cwd), content="..\\bX")
  inspect(relative_with_cwd("c:\\a\\B", "C:\\a\\b\\x", cwd), content="x")
  inspect(relative_with_cwd("C:\\a", "c:\\a\\b", cwd), content="b")
  inspect(
    relative_with_cwd("\\\\server\\share", "\\\\server\\share\\a", cwd),
    content="a",
  )
  inspect(relative_with_cwd("C:\\a\\b", "C:\\a\\b", cwd), content="")
}

///|
test "WinPath parse extreme" {
  // bare verbatim/device prefixes keep the full prefix, unlike Node which
  // parses them as a UNC host
  inspect(WinPath::parse("\\\\?\\"), content="\\\\?\\")
  inspect(WinPath::parse("\\\\.\\"), content="\\\\.\\")
  inspect(WinPath::parse("\\\\?\\UNC\\server\\.."), content="\\\\?\\UNC\\")
  inspect(WinPath::parse("\\\\.\\COM1\\..\\..\\a"), content="\\\\.\\COM1\\a")
  inspect(WinPath::parse("C:a\\b\\.."), content="C:a")
  inspect(WinPath::parse("C:..\\..\\a"), content="C:..\\..\\a")
  inspect(WinPath::parse("a\\b\\..\\"), content="a\\")
  inspect(WinPath::parse("..\\..\\a"), content="..\\..\\a")
  inspect(WinPath::parse("\\\\\\a"), content="\\a")
  inspect(WinPath::parse("////a"), content="\\a")
  inspect(WinPath::parse("C:\\\\a\\\\"), content="C:\\a\\")
  inspect(
    WinPath::parse("\\\\?\\C:\\temp\\..\\file"),
    content="\\\\?\\C:\\file",
  )
  inspect(
    WinPath::parse("\\\\server\\share\\folder\\..\\.."),
    content="\\\\server\\share\\",
  )
  inspect(WinPath::parse("\\\\server\\..\\.."), content="\\\\server\\..\\")
  inspect(WinPath::parse("a::b"), content="a::b")
  inspect(WinPath::parse("C:\\a\\b.."), content="C:\\a\\b..")
  inspect(WinPath::parse("\\\\?"), content="\\?")
  inspect(WinPath::parse("\\\\."), content="\\")
  inspect(WinPath::parse("\\\\?\\\\foo"), content="\\\\?\\foo")
  inspect(root("\\\\?\\\\foo"), content="\\\\?\\\\foo")
  inspect(WinPath::parse("//?/a/b"), content="\\\\?\\a\\b")
  inspect(WinPath::parse("\\\\?a\\b"), content="\\\\?a\\b\\")
  inspect(WinPath::parse("\\\\..\\a"), content="\\\\..\\a\\")
  inspect(
    WinPath::parse("//host//share//file"),
    content="\\\\host\\share\\file",
  )
  inspect(WinPath::parse("C:.\\"), content="C:.\\")
  inspect(WinPath::parse("C:a\\..\\"), content="C:.\\")
  inspect(WinPath::parse("1:\\foo"), content="1:\\foo")
  inspect(normalize("a\\..\\C:foo"), content=".\\C:foo")
  inspect(join("\\\\?", "a"), content="\\\\?\\a")
  inspect(join("\\\\.", "COM1"), content="\\\\.\\COM1")
  inspect(join("\\\\.\\", "COM1"), content="\\\\.\\COM1")
  inspect(join("\\\\?", "\\a"), content="\\\\?\\a")
  inspect(join("\\", "\\"), content="\\")
  inspect(join("/", "/"), content="\\")
}

///|
test "Win32 namespace roots preserve root boundaries in parse, resolve, and relative" {
  let mut calls = 0
  let unavailable : () -> String? = () => {
    calls += 1
    None
  }
  inspect(
    resolve_with_current_dir("\\\\?\\C:\\", unavailable),
    content="\\\\?\\C:\\",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\C:\\..\\x", unavailable),
    content="\\\\?\\C:\\x",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\C:", unavailable),
    content="\\\\?\\C:",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\UNC\\server\\share\\", unavailable),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\UNC\\server\\share", unavailable),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    resolve_with_current_dir(
      "\\\\?\\UNC\\server\\share\\..\\..\\x", unavailable,
    ),
    content="\\\\?\\UNC\\server\\share\\x",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\Volume{abc}\\", unavailable),
    content="\\\\?\\Volume{abc}\\",
  )
  inspect(
    resolve_with_current_dir("\\\\.\\pipe\\", unavailable),
    content="\\\\.\\pipe\\",
  )
  inspect(
    resolve_with_current_dir("\\\\.\\pipe\\..\\x", unavailable),
    content="\\\\.\\pipe\\x",
  )
  inspect(
    resolve_with_current_dir("\\\\.\\COM1\\", unavailable),
    content="\\\\.\\COM1\\",
  )
  inspect(resolve_with_current_dir("\\\\?\\", unavailable), content="\\\\?\\")
  inspect(resolve_with_current_dir("\\\\.\\", unavailable), content="\\\\.\\")
  inspect(
    relative_with_current_dir("\\\\?\\D:\\b", base="\\\\?\\C:\\a", unavailable),
    content="\\\\?\\D:\\b",
  )
  inspect(
    relative_with_current_dir(
      "\\\\?\\UNC\\a\\c\\",
      base="\\\\?\\UNC\\a\\b\\",
      unavailable,
    ),
    content="\\\\?\\UNC\\a\\c\\",
  )
  inspect(
    relative_with_current_dir("\\\\.\\COM1", base="\\\\.\\pipe\\", unavailable),
    content="\\\\.\\COM1",
  )

  // Redundant separators and ./.. before namespace roots preserve clamping & raw root_end.
  inspect(WinPath::parse("\\\\?\\\\C:\\..\\x"), content="\\\\?\\C:\\x")
  inspect(WinPath::parse("\\\\?\\.\\C:\\..\\x"), content="\\\\?\\C:\\x")
  inspect(WinPath::parse("\\\\?\\..\\C:\\..\\x"), content="\\\\?\\C:\\x")
  inspect(WinPath::parse("\\\\.\\\\pipe\\\\..\\x"), content="\\\\.\\pipe\\x")
  inspect(WinPath::parse("\\\\.\\.\\pipe\\..\\x"), content="\\\\.\\pipe\\x")
  inspect(
    WinPath::parse("\\\\?\\UNC\\\\server\\share\\..\\..\\x"),
    content="\\\\?\\UNC\\server\\share\\x",
  )
  inspect(
    WinPath::parse("\\\\?\\\\UNC\\server\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\.\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\.\\server\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\..\\server\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\.\\UNC\\server\\share"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\..\\other\\share\\..\\..\\x"),
    content="\\\\?\\UNC\\other\\share\\x",
  )
  inspect(
    WinPath::parse("\\\\?\\UNC\\server\\..\\share"),
    content="\\\\?\\UNC\\share",
  )
  inspect(root("\\\\?\\\\"), content="\\\\?\\")
  inspect(root("\\\\.\\\\"), content="\\\\.\\")
  inspect(root("\\\\?\\..\\a"), content="\\\\?\\")
  inspect(root("\\\\?\\UNC\\server\\.."), content="\\\\?\\UNC\\")
  inspect(
    root("\\\\?\\UNC\\\\server\\share\\file"),
    content="\\\\?\\UNC\\\\server\\share\\",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\\\C:\\..\\x", unavailable),
    content="\\\\?\\C:\\x",
  )
  inspect(
    resolve_with_current_dir("\\\\?\\UNC\\\\server\\share", unavailable),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    resolve_with_current_dir("\\\\.\\\\pipe\\\\", unavailable),
    content="\\\\.\\pipe\\",
  )
  inspect(
    relative_with_current_dir(
      "\\\\?\\UNC\\a\\.\\b\\y",
      base="\\\\?\\UNC\\\\a\\b\\x",
      unavailable,
    ),
    content="..\\y",
  )
  inspect(
    relative_with_current_dir(
      "\\\\?\\.\\C:\\..\\b",
      base="\\\\?\\\\C:\\a",
      unavailable,
    ),
    content="..\\b",
  )
  inspect(calls, content="0")

  // Drive-less rooted paths anchor onto namespace cwd roots when applicable.
  inspect(
    resolve_with_cwd("\\foo", "\\\\?\\C:\\work"),
    content="\\\\?\\C:\\foo",
  )
  inspect(
    resolve_with_cwd("\\foo", "\\\\?\\\\C:\\work"),
    content="\\\\?\\C:\\foo",
  )
  inspect(
    resolve_with_cwd("\\foo", "\\\\?\\.\\C:\\work"),
    content="\\\\?\\C:\\foo",
  )
  inspect(
    resolve_with_cwd("/", "\\\\?\\UNC\\server\\share\\dir"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    resolve_with_cwd("/", "\\\\?\\UNC\\\\server\\.\\share\\dir"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(
    resolve_with_cwd("\\foo", "\\\\?\\Volume{abc}\\dir"),
    content="\\\\?\\Volume{abc}\\foo",
  )
  inspect(resolve_with_cwd("\\foo", "\\\\.\\COM1"), content="\\foo")
  inspect(resolve_with_cwd("\\foo", "\\\\?\\"), content="\\foo")
  inspect(resolve_with_cwd("\\foo", "\\\\?\\\\"), content="\\foo")

  // Verify normalize and resolve idempotency across edge cases.
  let edge_cases : Array[String] = [
    "\\\\?\\", "\\\\?\\\\", "\\\\?\\.", "\\\\?\\.\\", "\\\\?\\..", "\\\\?\\..\\",
    "\\\\?\\.\\..", "\\\\?\\..\\a", "\\\\?\\..\\a\\..", "\\\\?\\\\C:\\..\\x", "\\\\?\\.\\C:\\..\\x",
    "\\\\?\\..\\C:\\..\\x", "\\\\?\\.\\C:", "\\\\?\\..\\C:\\", "\\\\.\\", "\\\\.\\\\",
    "\\\\.\\.", "\\\\.\\..", "\\\\.\\..\\a", "\\\\.\\\\pipe\\\\", "\\\\.\\.\\pipe\\",
    "\\\\.\\..\\pipe\\..\\x", "\\\\.\\\\COM1", "\\\\.\\..\\COM1\\", "\\\\?\\UNC",
    "\\\\?\\UNC\\", "\\\\?\\UNC\\\\", "\\\\?\\UNC\\.", "\\\\?\\UNC\\..", "\\\\?\\UNC\\server",
    "\\\\?\\UNC\\server\\", "\\\\?\\UNC\\server\\.", "\\\\?\\UNC\\server\\.\\", "\\\\?\\UNC\\server\\..",
    "\\\\?\\UNC\\server\\..\\", "\\\\?\\UNC\\server\\..\\share", "\\\\?\\UNC\\server\\..\\share\\",
    "\\\\?\\UNC\\server\\..\\other\\share", "\\\\?\\UNC\\server\\..\\other\\share\\..\\..\\x",
    "\\\\?\\UNC\\server\\share", "\\\\?\\UNC\\\\server\\share", "\\\\?\\\\UNC\\server\\share",
    "\\\\?\\UNC\\server\\.\\share", "\\\\?\\UNC\\.\\server\\share", "\\\\?\\UNC\\..\\server\\share",
    "\\\\?\\.\\UNC\\server\\share", "\\\\?\\..\\UNC\\server\\share", "\\\\?\\UNC\\\\server\\\\share\\..\\..\\x\\",
    "\\\\.\\UNC\\server\\.\\share\\..\\..\\x", "//?//C:/../x", "//?/./UNC//server/./share/../../x",
    "//././pipe/../x",
  ]
  for p in edge_cases {
    let norm = normalize(p)
    if normalize(norm) != norm {
      fail("normalize not idempotent for \{p}: \{norm} vs \{normalize(norm)}")
    }
    let res = resolve_with_current_dir(p, unavailable)
    if resolve_with_current_dir(res, unavailable) != res {
      fail(
        "resolve not idempotent for \{p}: \{res} vs \{resolve_with_current_dir(res, unavailable)}",
      )
    }
  }
}
