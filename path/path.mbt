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
/// Path utilities with the existing MoonBit API surface.
///
/// Behavior generally follows Node `node:path` for the active platform flavor
/// (with Win32 namespace roots such as `\\?\C:\`, `\\?\UNC\server\share\`,
/// `\\?\Volume{...}\`, and `\\.\device\` preserved as root boundaries rather
/// than allowing `..`, trailing-separator trimming, or `relative` to escape or
/// strip them). The package selects the POSIX or Windows implementation at
/// runtime.

///|
let is_windows : Bool = @ffi.is_windows()

///|
pub using @error {type ResolveError}

///|
/// A string wrapper providing path operations.
///
/// Equality compares the underlying strings exactly, including case and
/// separators. It does not normalize paths or determine whether they refer to
/// the same filesystem entry.
#derive(Eq, @debug.Debug)
pub(all) struct Path(String)

///|
pub impl Show for Path with fn output(path, logger) {
  logger.write_object(path.0)
}

///|
pub impl Show for Path with fn to_string(path) {
  path.0
}

///|
/// Returns the last path component of the given path.
///
/// Trailing separators are ignored, following Node `path.basename`.
///
/// ```mbt check
/// test {
///   let path : @path.Path = "usr/local/bin"
///   inspect(path.basename(), content="bin")
/// }
/// ```
pub fn Path::basename(path : Path) -> StringView {
  if is_windows {
    @win32.basename(path.0)
  } else {
    @posix.basename(path.0)
  }
}

///|
/// Returns the directory portion of the path, generally following Node
/// `path.dirname` (on Windows, namespace roots such as `\\?\UNC\server\share\`
/// and bare `\\?\` / `\\.\` preserve their full root boundary).
///
/// ```mbt check
/// test {
///   let path : @path.Path = "usr/local/bin"
///   inspect(path.dirname(), content="usr/local")
/// }
/// ```
pub fn Path::dirname(path : Path) -> Path {
  if is_windows {
    Path(@win32.dirname(path.0))
  } else {
    Path(@posix.dirname(path.0))
  }
}

///|
/// Returns the extension of the last path component, following Node
/// `path.extname` dotfile rules.
///
/// ```mbt check
/// test {
///   let path : @path.Path = "archive.tar.gz"
///   inspect(path.extname(), content=".gz")
/// }
/// ```
pub fn Path::extname(path : Path) -> StringView {
  if is_windows {
    @win32.extname(path.0)
  } else {
    @posix.extname(path.0)
  }
}

///|
/// Returns whether the given path is absolute.
///
/// edge cases: when path is empty, return false
///
/// ```mbt check
/// test {
///   let path1 : @path.Path = "/usr/local/bin"
///   let path2 : @path.Path = "usr/local/bin"
///   json_inspect(path1.is_absolute(), content=true)
///   json_inspect(path2.is_absolute(), content=false)
/// }
/// ```
pub fn Path::is_absolute(path : Path) -> Bool {
  if is_windows {
    @win32.is_absolute(path.0)
  } else {
    @posix.is_absolute(path.0)
  }
}

///|
/// Concatenates two path strings with the active separator, then normalizes.
///
/// Absolute right-hand paths do not override `lhs`. When both inputs are empty,
/// the result is `"."`.
///
pub fn Path::join(lhs : Path, rhs : Path) -> Path {
  if is_windows {
    Path(@win32.join(lhs.0, rhs.0))
  } else {
    Path(@posix.join(lhs.0, rhs.0))
  }
}

///|
/// Joins two paths, equivalent to `Path::join(lhs, rhs)`.
///
/// Each `/` normalizes the result using the active platform's path rules.
/// Absolute right-hand paths do not replace the left-hand path.
///
/// ```mbt check
/// test {
///   let path : @path.Path = "usr"
///   let joined = path / "local" / "bin"
///   inspect(joined == path.join("local").join("bin"), content="true")
/// }
/// ```
pub impl Div for Path with fn div(lhs, rhs) {
  lhs.join(rhs)
}

///|
/// 1. resolve `.` by directly removing it
/// 2. resolve `..` by removing the preceding path component if exists, otherwise keep it
///    (clamping at roots, including Win32 namespace roots).
/// 3. remove redundant slashes or backslashes
/// 4. preserve trailing slash or backslash
///
/// edge cases:
///   1. when path is empty, return `.`
///   2. POSIX leading `//` is normalized to `/`, following Node behavior.
///   3. on Windows, Win32 namespace roots (`\\?\C:\`, `\\?\UNC\server\share\`,
///      `\\?\Volume{...}\`, `\\.\device\`) clamp `..` at the namespace root.
pub fn Path::normalize(path : Path) -> Path {
  if is_windows {
    Path(@win32.normalize(path.0))
  } else {
    Path(@posix.normalize(path.0))
  }
}

///|
/// Returns the relative path from `base` to `path`.
///
/// property: joining `base` with the returned relative path yields
/// `@path.resolve(path)`.
///
/// edge cases:
///  1. when `@path.resolve(base) == @path.resolve(path)`, return empty string
///  2. on Windows, different roots (including differing Win32 namespace
///     roots/prefixes) return the resolved target path
///
/// Warning: cwd is already resolve symbolic link and normalized, but path doesn't.
///
/// Raises `ResolveError::CurrentDirectoryUnavailable` if either path needs
/// the current working directory and it cannot be determined.
pub fn Path::relative(path : Path, base~ : Path) -> Path raise ResolveError {
  if is_windows {
    Path(@win32.relative(path.0, base=base.0))
  } else {
    Path(@posix.relative(path.0, base=base.0))
  }
}

///|
/// 1. if path is already absolute, normalize it and remove non-root trailing separators
///    (preserving root trailing separators, including Win32 namespace roots).
/// 2. if path is relative, join current working directory and path, normalize it,
///    and remove non-root trailing separators.
///
/// Warning: cwd is already resolve symbolic link and normalized, but path doesn't.
///
/// Raises `ResolveError::CurrentDirectoryUnavailable` if the path needs the
/// current working directory and it cannot be determined.
pub fn Path::resolve(path : Path) -> Path raise ResolveError {
  if is_windows {
    Path(@win32.resolve(path.0))
  } else {
    Path(@posix.resolve(path.0))
  }
}

///|
/// OS platform specific path delimiter for environment variables. e.g., PATH
pub let delimiter : Char = if is_windows { ';' } else { ':' }

///|
/// OS platform specific path component separator.
pub let sep : Char = if is_windows { '\\' } else { '/' }
