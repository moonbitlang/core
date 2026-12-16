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
  /// normalization), following Node `path.win32.parse().root` except for Win32
  /// namespace roots (`\\?\UNC\server\share\`, bare `\\?\` / `\\.\`), which
  /// keep their full namespace root boundary.
  root_end : Int32
}

///|
#derive(@json.ToJson, Hash, Eq)
priv enum WinNamespace {
  /// Win32 file/verbatim namespace prefix: `\\?\`
  Verbatim
  /// Win32 device namespace prefix: `\\.\`
  Device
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
  /// Bare Win32 namespace prefix: `\\?\` or `\\.\`
  ///
  /// Example: `\\?\` or `\\.\`
  NamespacePrefix(WinNamespace)
  /// Win32 namespace root or device path: `\\?\<root>\`, `\\?\<root>`,
  /// `\\.\<device>\`, or `\\.\<device>`
  ///
  /// Example: `\\?\C:\`, `\\?\Volume{...}\`, `\\.\COM56`, `\\.\pipe\`
  NamespaceRoot(ns~ : WinNamespace, root~ : String, trailing_sep~ : Bool)
  /// Win32 namespace UNC share root: `\\?\UNC\<server>\<share>\`
  ///
  /// Example: `\\?\UNC\server\share\`
  NamespaceUNC(
    ns~ : WinNamespace,
    unc~ : String,
    hostname~ : String,
    shared_folder~ : String,
  )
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
fn WinNamespace::prefix_string(self : WinNamespace) -> String {
  match self {
    Verbatim => VerbatimPrefix
    Device => DevicePrefix
  }
}

///|
impl Show for WinPrefix with fn output(self, logger) {
  match self {
    Root => logger.write_char(BackSlash)
    NamespacePrefix(ns) => logger.write_string(ns.prefix_string())
    NamespaceRoot(ns~, root~, trailing_sep~) => {
      logger.write_string(ns.prefix_string())
      logger.write_string(root)
      if trailing_sep {
        logger.write_char(BackSlash)
      }
    }
    NamespaceUNC(ns~, unc~, hostname~, shared_folder~) =>
      logger <+
        "\{ns.prefix_string()}\{unc}\{BackSlash}\{hostname}\{BackSlash}\{shared_folder}\{BackSlash}"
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
fn each_win_component(path : StringView, f : (StringView) -> Unit) -> Unit {
  for rest = path {
    lexmatch rest {
      (re"^[/\\]*" + (re"[^/\\]+" as part), after=next) => {
        f(part)
        continue next
      }
      _ => break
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
fn next_win_component(path : StringView) -> (StringView, Bool, StringView)? {
  lexmatch path {
    (re"^[/\\]*" + (re"[^/\\]+" as part) + (re"[/\\]*" as sep), after=rest) =>
      Some((part, !sep.is_empty(), rest))
    _ => None
  }
}

///|
fn compute_raw_namespace_root_end(
  path : StringView,
  ns_rest : StringView,
) -> Int32 {
  let trimmed = lexmatch ns_rest {
    (re"^[/\\]+", after=s) => s
    _ => ns_rest
  }
  lexmatch trimmed {
    (
      re"^[Uu][Nn][Cc]" +
      re"[/\\]+" +
      (re"[^/\\]+" as hostname) +
      re"[/\\]+" +
      (re"[^/\\]+" as shared_folder) +
      re"[/\\]?",
      after=rest,
    ) =>
      if !(hostname is ("." | "..")) && !(shared_folder is ("." | "..")) {
        return path.length() - rest.length()
      }
    _ => ()
  }
  lexmatch trimmed {
    ((re"^[^/\\]+" as root_part) + re"[/\\]?", after=rest) =>
      if !(root_part is ("." | "..")) {
        return path.length() - rest.length()
      }
    _ => ()
  }
  4
}

///|
fn parse_namespace_path(
  path : StringView,
  ns : WinNamespace,
  ns_rest : StringView,
) -> (WinPrefix, Int32, Array[StringView]) {
  let root_end = compute_raw_namespace_root_end(path, ns_rest)
  let first_root : (StringView, Bool, StringView)? = for cursor = ns_rest {
    match next_win_component(cursor) {
      Some(("." | "..", _, rest)) => continue rest
      Some(found) => break Some(found)
      None => break None
    }
  }
  guard first_root is Some((root_part, has_sep, rest_after_root)) else {
    return (NamespacePrefix(ns), root_end, [])
  }
  if root_part.equal_ignore_ascii_case("UNC") && has_sep {
    let (prefix, components) = for hostname = (None : StringView?), unc_cursor = rest_after_root {
      match next_win_component(unc_cursor) {
        Some((".", _, next_rest)) => continue hostname, next_rest
        Some(("..", _, next_rest)) => continue None, next_rest
        Some((part, _, next_rest)) =>
          match hostname {
            None => continue Some(part), next_rest
            Some(host) =>
              break (
                NamespaceUNC(
                  ns~,
                  unc=root_part.to_owned(),
                  hostname=host.to_owned(),
                  shared_folder=part.to_owned(),
                ),
                parse_windows_components(next_rest, allow_above_root=false),
              )
          }
        None => {
          let components : Array[StringView] = match hostname {
            Some(host) => [host]
            None => []
          }
          break (
            NamespaceRoot(ns~, root=root_part.to_owned(), trailing_sep=true),
            components,
          )
        }
      }
    }
    return (prefix, root_end, components)
  }
  (
    NamespaceRoot(ns~, root=root_part.to_owned(), trailing_sep=has_sep),
    root_end,
    parse_windows_components(rest_after_root, allow_above_root=false),
  )
}

///|
fn WinPath::parse(path : StringView) -> WinPath {
  let trailing_separator = path is [.., '/' | '\\']
  let (prefix, root_end, components) : (WinPrefix, Int32, Array[StringView]) = lexmatch
    path {
    (re"^[/\\]{2}\?[/\\]", after=ns_rest) =>
      parse_namespace_path(path, Verbatim, ns_rest)
    (re"^[/\\]{2}\.[/\\]", after=ns_rest) =>
      parse_namespace_path(path, Device, ns_rest)
    (
      re"^[/\\]{2}" +
      (re"[^/\\]+" as hostname) +
      re"[/\\]+" +
      (re"[^/\\]+" as shared_folder) +
      re"[/\\]?",
      after=rest,
    ) =>
      (
        UNC(
          hostname=hostname.to_owned(),
          shared_folder=shared_folder.to_owned(),
        ),
        path.length() - rest.length(),
        parse_windows_components(rest, allow_above_root=false),
      )
    (re"^[A-Za-z]:[/\\]", after=rest) =>
      (
        VolumeLetterRoot(path.unsafe_get(0).unsafe_to_char()),
        3,
        parse_windows_components(rest, allow_above_root=false),
      )
    (re"^[A-Za-z]:", after=rest) =>
      (
        VolumeLetter(path.unsafe_get(0).unsafe_to_char()),
        2,
        parse_windows_components(rest, allow_above_root=true),
      )
    (re"^[/\\]", after=rest) =>
      (Root, 1, parse_windows_components(rest, allow_above_root=false))
    _ => (None, 0, parse_windows_components(path, allow_above_root=true))
  }
  { prefix, trailing_separator, components, root_end, }
}
