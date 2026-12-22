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
test "platform packages share ResolveError" {
  let resolve_posix : (String) -> String raise @path.ResolveError = @posix.resolve
  let resolve_win32 : (String) -> String raise @path.ResolveError = @win32.resolve
  inspect(resolve_posix("/a/../b"), content="/b")
  inspect(resolve_win32("C:\\a\\..\\b"), content="C:\\b")
  let error = @posix.ResolveError::CurrentDirectoryUnavailable
  let error : @win32.ResolveError = error
  debug_inspect(error, content="CurrentDirectoryUnavailable")
}

///|
test "catch ResolveError across the public and internal packages" {
  // Construct and raise the error using the public and internal package aliases.
  // Erase its type to Error so the catch also checks runtime type identity.
  fn fail_path() -> Unit raise @path.ResolveError {
    raise CurrentDirectoryUnavailable
  }
  fn fail_posix() -> Unit raise @posix.ResolveError {
    raise CurrentDirectoryUnavailable
  }
  fn fail_win32() -> Unit raise @win32.ResolveError {
    raise CurrentDirectoryUnavailable
  }
  let failures : Array[() -> Unit raise] = [
    () => fail_path(),
    () => fail_posix(),
    () => fail_win32(),
  ]
  let handled : Array[String] = []
  for failure in failures {
    try failure() catch {
      @path.ResolveError::CurrentDirectoryUnavailable => handled.push("path")
      _ => fail("expected the public path ResolveError")
    } noraise {
      _ => fail("expected a resolution error")
    }
    try failure() catch {
      @posix.ResolveError::CurrentDirectoryUnavailable => handled.push("posix")
      _ => fail("expected the public posix ResolveError")
    } noraise {
      _ => fail("expected a resolution error")
    }
    try failure() catch {
      @win32.ResolveError::CurrentDirectoryUnavailable => handled.push("win32")
      _ => fail("expected the public win32 ResolveError")
    } noraise {
      _ => fail("expected a resolution error")
    }
  }
  debug_inspect(
    handled,
    content=(
      #|[
      #|  "path",
      #|  "posix",
      #|  "win32",
      #|  "path",
      #|  "posix",
      #|  "win32",
      #|  "path",
      #|  "posix",
      #|  "win32",
      #|]
    ),
  )
}

///|
test "debug" {
  let path : @path.Path = "a/b"
  debug_inspect(path, content="Path(\"a/b\")")
}

///|
test "Path::to_string" {
  let path : @path.Path = "a/b"
  inspect(path.to_string(), content="a/b")
}

///|
test "Path division chains with platform join semantics" {
  let path : @path.Path = "a"
  let y : @path.Path = "b"
  let z : @path.Path = "c"
  inspect(path / y / z == path.join(y).join(z), content="true")
  inspect(path / "b" / "../c" == path.join("c"), content="true")
  inspect(path / "/b" == path.join("/b"), content="true")
  inspect((@path.Path("") / "").to_string(), content=".")
}

///|
test "node-compatible top-level dispatch smoke" {
  let path : @path.Path = "a"
  if @path.sep == '/' {
    inspect(path / "/b", content="a/b")
    inspect(@path.Path::normalize(""), content=".")
    inspect(@path.Path::extname(".hidden"), content="")
  } else {
    inspect(path / "\\b", content="a\\b")
    inspect(@path.Path::normalize(""), content=".")
    inspect(@path.Path::extname(".hidden"), content="")
  }
}

///|
test "Win32 namespace roots via Path and win32 flavor" {
  // Always verify Win32 namespace root semantics regardless of host OS.
  inspect(@win32.resolve("\\\\?\\C:\\"), content="\\\\?\\C:\\")
  inspect(
    @win32.resolve("\\\\?\\UNC\\server\\share\\"),
    content="\\\\?\\UNC\\server\\share\\",
  )
  inspect(@win32.normalize("\\\\?\\C:\\..\\x"), content="\\\\?\\C:\\x")
  inspect(@win32.normalize("\\\\.\\pipe\\..\\x"), content="\\\\.\\pipe\\x")
  inspect(
    @win32.normalize("\\\\?\\UNC\\server\\share\\..\\..\\x"),
    content="\\\\?\\UNC\\server\\share\\x",
  )
  inspect(
    @win32.relative("\\\\?\\D:\\b", base="\\\\?\\C:\\a"),
    content="\\\\?\\D:\\b",
  )
  inspect(
    @win32.relative("\\\\?\\UNC\\a\\c\\", base="\\\\?\\UNC\\a\\b\\"),
    content="\\\\?\\UNC\\a\\c\\",
  )
  inspect(
    @win32.relative("\\\\.\\COM1", base="\\\\.\\pipe\\"),
    content="\\\\.\\COM1",
  )

  // Public Path dispatch on Windows.
  if @path.sep == '\\' {
    let drive_ns : @path.Path = "\\\\?\\C:\\"
    let unc_ns : @path.Path = "\\\\?\\UNC\\server\\share\\"
    let pipe_ns : @path.Path = "\\\\.\\pipe\\"
    inspect(drive_ns.resolve(), content="\\\\?\\C:\\")
    inspect((drive_ns / "..\\x").to_string(), content="\\\\?\\C:\\x")
    inspect(drive_ns.join("..\\x").to_string(), content="\\\\?\\C:\\x")
    inspect(
      @path.Path::normalize("\\\\?\\C:\\..\\x").to_string(),
      content="\\\\?\\C:\\x",
    )
    inspect(unc_ns.resolve(), content="\\\\?\\UNC\\server\\share\\")
    inspect(
      (unc_ns / "..\\..\\x").to_string(),
      content="\\\\?\\UNC\\server\\share\\x",
    )
    inspect(
      unc_ns.join("file").dirname().to_string(),
      content="\\\\?\\UNC\\server\\share\\",
    )
    inspect(pipe_ns.resolve(), content="\\\\.\\pipe\\")
    inspect((pipe_ns / "..\\x").to_string(), content="\\\\.\\pipe\\x")
    inspect(
      @path.Path("\\\\?\\D:\\b").relative(base="\\\\?\\C:\\a").to_string(),
      content="\\\\?\\D:\\b",
    )
    inspect(
      @path.Path("\\\\?\\UNC\\a\\c\\")
      .relative(base="\\\\?\\UNC\\a\\b\\")
      .to_string(),
      content="\\\\?\\UNC\\a\\c\\",
    )
    inspect(
      @path.Path("\\\\.\\COM1").relative(base="\\\\.\\pipe\\").to_string(),
      content="\\\\.\\COM1",
    )
    inspect(drive_ns.is_absolute(), content="true")
    inspect(unc_ns.is_absolute(), content="true")
    inspect(pipe_ns.is_absolute(), content="true")
  }
}
