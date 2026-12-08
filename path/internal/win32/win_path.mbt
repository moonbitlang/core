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
/// [Microsoft Naming a Volume](https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-volume)
/// [Microsoft Naming Files, Paths, and Namespaces](https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-file)
/// [Microsoft Maximum Path Length Limitation](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation)
/// [Microsoft GetFullPathNameW](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-getfullpathnamew)
/// [The Old New Thing: What are these environment variables like =C:?](https://devblogs.microsoft.com/oldnewthing/20100412-00/?p=14313)
#derive(@json.ToJson, Hash, Eq)
priv struct WinPath {
  prefix : WinPrefix
  trailing_separator : Bool
  components : Array[StringView]
  /// Index of the root's end in the original path string (before any
  /// normalization), following Node `path.win32.parse().root`.
  root_end : Int32
}

///|
/// #### Verbatim Prefix
///
/// refer to [Microsoft Win32 File Namespaces](https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-file#win32-file-namespaces)
/// > For file I/O,
/// > the "\\?\" prefix to a path string tells the Windows APIs to disable all string parsing and to send the string that follows it straight to the file system.
///
/// #### Windows Encoding
///
/// refer to [Microsoft Path Unicode Normalization](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation)
///
/// > There is no need to perform any Unicode normalization on path and file name strings for use by the Windows file I/O API functions
/// > because the file system treats path and file names as an opaque sequence of WCHARs.
/// > Any normalization that your application requires should be performed with this in mind,
/// > external of any calls to related Windows file I/O API functions.
///
/// #### Relative Paths Cannot use Verbatim Prefix
///
/// refer to [Microsoft Verbatim restriction](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation)
///
/// > Because you cannot use the "\\?\" prefix with a relative path,
/// > relative paths are always limited to a total of MAX_PATH characters.
///
#derive(@json.ToJson, Hash, Eq)
priv enum WinPrefix {
  /// Syntax: `\`
  ///
  /// Example: `\Users\username\Documents\`
  Root
  /// Syntax: `\\?\`
  ///
  /// Example: `\\?\C:\`
  VerbatimRoot
  /// Syntax: `\\.`
  ///
  /// Example: `\\.\COM56`
  DeviceRoot
  /// Syntax: `\\<SERVER>\<SHARE>\`
  ///
  /// Example: `\\server\share\`
  UNC(hostname~ : String, shared_folder~ : String)
  /// Syntax: `<L>:\`
  ///
  /// Example: `C:\`
  ///
  /// Warning: this letter is case-insensitive.
  VolumeLetterRoot(Char)
  /// Syntax: `<L>:<rest_of_path>`
  ///
  /// Example: `C:main.mbt`
  ///
  /// A drive-relative path is resolved against the current directory of
  /// drive `<L>`, following `GetFullPathNameW`. The per-drive current
  /// directory is read from the `=<L>:` environment variable.
  ///
  /// Warning: this letter is case-insensitive.
  VolumeLetter(Char)
  None
}

// In order to make code more clean,
// so we have to define many string constants to avoid escape sequences.

///|
const VerbatimPrefix : String =
  #|\\?\

///|
const ColonBackslash : String =
  #|:\

///|
const DevicePrefix : String =
  #|\\.\

///|
const UncPrefix : String =
  #|\\

///|
const BackSlash : Char = '\\'

///|
impl Show for WinPrefix with fn output(self, logger) {
  match self {
    Root => logger.write_char(BackSlash)
    VerbatimRoot => logger.write_string(VerbatimPrefix)
    DeviceRoot => logger.write_string(DevicePrefix)
    UNC(hostname~, shared_folder~) =>
      logger <+
        "\{UncPrefix}\{hostname}\{BackSlash}\{shared_folder}\{BackSlash}"
    VolumeLetterRoot(letter) => logger <+ "\{letter}\{ColonBackslash}"
    VolumeLetter(letter) => logger <+ "\{letter}:"
    None => ()
  }
}

///|
fn WinPath::output(self : WinPath, logger : &Logger) -> Unit {
  let { prefix, trailing_separator, components, .. } = self
  Show::output(prefix, logger)
  match components {
    [] =>
      match prefix {
        None | VolumeLetter(_) =>
          if trailing_separator {
            logger <+ ".\\"
          } else {
            logger.write_char('.')
          }
        _ => ()
      }
    [x, .. xs] => {
      logger.write_view(x)
      for component in xs {
        logger <+ "\{BackSlash}\{component}"
      }
      if trailing_separator {
        logger.write_char(BackSlash)
      }
    }
  }
}

///|
impl Show for WinPath with fn output(self, logger) {
  WinPath::output(self, logger)
}

///|
fn push_windows_component(
  components : Array[StringView],
  component : StringView,
  allow_above_root~ : Bool,
) -> Unit {
  match component {
    "." => ()
    ".." =>
      match components.last() {
        Some("..") | None => if allow_above_root { components.push("..") }
        Some(_) => ignore(components.pop())
      }
    _ => components.push(component)
  }
}

///|
fn first_win_sep(path : StringView) -> Int32? {
  for i in 0..<path.length() {
    let ch = path.unsafe_get(i)
    if ch == '/' || ch == '\\' {
      return Some(i)
    }
  }
  None
}

///|
fn each_win_component(path : StringView, f : (StringView) -> Unit) -> Unit {
  for rest = path.trim_start(chars="/\\") {
    guard !rest.is_empty() else { break }
    match first_win_sep(rest) {
      None => {
        f(rest)
        break
      }
      Some(idx) => {
        f(rest[:idx])
        continue rest[idx + 1:].trim_start(chars="/\\")
      }
    }
  }
}

///|
fn parse_windows_components(
  path : StringView,
  allow_above_root~ : Bool,
) -> Array[StringView] {
  let components : Array[StringView] = []
  each_win_component(path, fn(component) {
    push_windows_component(components, component, allow_above_root~)
  })
  components
}

///|
fn component_root_end(path : StringView, rest : StringView) -> Int32 {
  match first_win_sep(rest) {
    None => path.length()
    Some(idx) => path.length() - rest.length() + idx + 1
  }
}

///|
fn parse_unc_prefix(
  path : StringView,
  after_two_seps : StringView,
) -> (WinPrefix, Int32, StringView)? {
  guard !after_two_seps.is_empty() && !(after_two_seps is ['/' | '\\', ..]) else {
    return None
  }
  guard first_win_sep(after_two_seps) is Some(host_end) else { return None }
  let hostname = after_two_seps[:host_end]
  let share_start = after_two_seps[host_end + 1:].trim_start(chars="/\\")
  guard !share_start.is_empty() else { return None }
  let (shared_folder, rest) = match first_win_sep(share_start) {
    None => (share_start, ""[:])
    Some(share_end) => (share_start[:share_end], share_start[share_end + 1:])
  }
  // The root includes the first separator after the share, when present.
  Some(
    (
      UNC(hostname=hostname.to_owned(), shared_folder=shared_folder.to_owned()),
      path.length() - rest.length(),
      rest,
    ),
  )
}

///|
fn WinPath::parse(path : StringView) -> WinPath {
  let trailing_separator = path is [.., '/' | '\\']
  let (prefix, root_end, rest, allow_above_root) : (
    WinPrefix,
    Int32,
    StringView,
    Bool,
  ) = lexmatch path {
    (re"^[/\\]{2}\?[/\\]", after=rest) =>
      (VerbatimRoot, component_root_end(path, rest), rest, false)
    (re"^[/\\]{2}\.[/\\]", after=rest) =>
      (DeviceRoot, component_root_end(path, rest), rest, false)
    (re"^[/\\]{2}", after=after_two_seps) =>
      match parse_unc_prefix(path, after_two_seps) {
        Some((prefix, root_end, rest)) => (prefix, root_end, rest, false)
        None => (Root, 1, after_two_seps, false)
      }
    (re"^[A-Za-z]:[/\\]", after=rest) =>
      (VolumeLetterRoot(path.unsafe_get(0).unsafe_to_char()), 3, rest, false)
    (re"^[A-Za-z]:", after=rest) =>
      (VolumeLetter(path.unsafe_get(0).unsafe_to_char()), 2, rest, true)
    (re"^[/\\]", after=rest) => (Root, 1, rest, false)
    _ => (None, 0, path, true)
  }
  {
    prefix,
    trailing_separator,
    components: parse_windows_components(rest, allow_above_root~),
    root_end,
  }
}
