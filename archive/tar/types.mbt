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
/// An error raised while reading or writing a tar archive.
#derive(@debug.Debug)
suberror TarError {
  Truncated(String)
  InvalidHeader(String)
  InvalidChecksum(expected~ : Int32, actual~ : Int32)
  InvalidUtf8(String)
  InvalidPaxRecord(String)
  UnsupportedEntryType(Byte)
  UnsupportedFeature(String)
  LimitExceeded(String)
  InvalidArgument(String)
  InvalidEntry(String)
}

///|
pub impl Show for TarError with fn output(self, logger) {
  match self {
    Truncated(msg) => logger.write_string("archive/tar: truncated: \{msg}")
    InvalidHeader(msg) =>
      logger.write_string("archive/tar: invalid header: \{msg}")
    InvalidChecksum(expected~, actual~) =>
      logger.write_string(
        "archive/tar: invalid checksum: expected \{expected}, got \{actual}",
      )
    InvalidUtf8(msg) =>
      logger.write_string("archive/tar: invalid UTF-8: \{msg}")
    InvalidPaxRecord(msg) =>
      logger.write_string("archive/tar: invalid PAX record: \{msg}")
    UnsupportedEntryType(flag) =>
      logger.write_string(
        "archive/tar: unsupported entry type byte \{flag.to_int()}",
      )
    UnsupportedFeature(msg) =>
      logger.write_string("archive/tar: unsupported feature: \{msg}")
    LimitExceeded(msg) =>
      logger.write_string("archive/tar: limit exceeded: \{msg}")
    InvalidArgument(msg) =>
      logger.write_string("archive/tar: invalid argument: \{msg}")
    InvalidEntry(msg) =>
      logger.write_string("archive/tar: invalid entry: \{msg}")
  }
}

///|
/// The filesystem object kind represented by a tar archive entry.
#non_exhaustive
#derive(Eq, @debug.Debug)
pub(all) enum EntryType {
  Regular
  Directory
  Symlink
  Hardlink
}

///|
/// A single entry in a tar archive, carrying its metadata and payload view.
struct Entry {
  name : String
  data : BytesView
  entry_type : EntryType
  mode : Int32
  mtime : Int64
  link_name : String
}

///|
/// Construct a tar archive entry.
///
/// Defaults:
/// - `data`: empty (`b""`)
/// - `entry_type`: `Regular`
/// - `mode`: `0o755` for `Directory`, `0o644` for all other entry types
/// - `mtime`: `0L` (Unix epoch seconds)
/// - `link_name`: `""`
///
/// `data` is copied into owned immutable storage so the entry does not retain a
/// slice of a larger caller buffer. Field invariants (non-empty `name`,
/// valid UTF-16 without NUL, `mode` in `0..=0o7777777`, empty `data` for
/// non-regular entries, and `link_name` matching `entry_type`) are validated by
/// `write`.
pub fn Entry::Entry(
  name~ : String,
  data~ : BytesView = b"",
  entry_type~ : EntryType = Regular,
  mode? : Int32,
  mtime~ : Int64 = 0L,
  link_name~ : String = "",
) -> Entry {
  let default_mode = match entry_type {
    Directory => 0o755
    Regular | Symlink | Hardlink => 0o644
  }
  let owned_data : BytesView = if data.is_empty() {
    b""
  } else {
    data.to_owned()
  }
  {
    name,
    data: owned_data,
    entry_type,
    mode: mode.unwrap_or(default_mode),
    mtime,
    link_name,
  }
}

///|
/// The entry path name decoded as UTF-8.
pub fn Entry::name(self : Entry) -> String {
  self.name
}

///|
/// The kind of filesystem object represented by this entry.
pub fn Entry::entry_type(self : Entry) -> EntryType {
  self.entry_type
}

///|
/// A read-only view of the entry payload bytes (empty for non-regular entries
/// read from an archive).
pub fn Entry::data(self : Entry) -> BytesView {
  self.data
}

///|
/// The Unix permission and mode bits stored in the tar header.
pub fn Entry::mode(self : Entry) -> Int32 {
  self.mode
}

///|
/// The modification time in seconds since the Unix epoch (may be negative).
pub fn Entry::mtime(self : Entry) -> Int64 {
  self.mtime
}

///|
/// The link target name (used by `Symlink` and `Hardlink` entries; empty by
/// default for other types).
pub fn Entry::link_name(self : Entry) -> String {
  self.link_name
}

///|
/// An in-memory tar archive holding an ordered sequence of entries.
struct Archive {
  entries : Array[Entry]
}

///|
/// Create an empty tar archive.
pub fn Archive::Archive() -> Archive {
  { entries: [], }
}

///|
/// Return the archive's entries in archive order.
pub fn Archive::entries(self : Archive) -> ArrayView[Entry] {
  self.entries
}

///|
/// Return the payload view of the first entry with the given `name`, or `None`
/// if no entry matches.
pub fn Archive::get(self : Archive, name : StringView) -> BytesView? {
  guard self.entries.search_by(entry => entry.name[:] == name) is Some(index) else {
    return None
  }
  Some(self.entries[index].data)
}

///|
/// Append an entry to the archive.
pub fn Archive::insert(self : Archive, entry : Entry) -> Unit {
  self.entries.push(entry)
}
