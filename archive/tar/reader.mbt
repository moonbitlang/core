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
priv enum PaxOverride[T] {
  Unset
  Delete
  Set(T)
}

///|
priv struct PaxFields {
  mut path : PaxOverride[BytesView]
  mut linkpath : PaxOverride[BytesView]
  mut size : PaxOverride[BytesView]
  mut mtime : PaxOverride[BytesView]
}

///|
fn PaxFields::new() -> PaxFields {
  { path: Unset, linkpath: Unset, size: Unset, mtime: Unset, }
}

///|
fn PaxFields::reset(self : PaxFields) -> Unit {
  self.path = Unset
  self.linkpath = Unset
  self.size = Unset
  self.mtime = Unset
}

///|
fn is_gnu_sparse_key(key : BytesView) -> Bool {
  let prefix : Bytes = b"GNU.sparse."
  if key.length() < prefix.length() {
    return false
  }
  for i in 0..<prefix.length() {
    if key.unsafe_get(i) != prefix.unsafe_get(i) {
      return false
    }
  }
  true
}

///|
fn bytes_eq(a : BytesView, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a.unsafe_get(i) != b.unsafe_get(i) {
      return false
    }
  }
  true
}

///|
/// Parse PAX extended header records (`<length> <key>=<value>\n`) into `target`.
/// When `global_cache` is provided, only the cached fields whose keys appear in
/// `payload` are invalidated. Value decoding (UTF-8 / decimal size / timestamp)
/// is deferred until the winning record is selected for an entry, per POSIX PAX
/// keyword precedence.
fn parse_pax_payload(
  payload : BytesView,
  target : PaxFields,
  global_cache? : GlobalPax,
) -> Unit raise TarError {
  let len = payload.length()
  let mut pos = 0
  while pos < len {
    // Find space after decimal length prefix.
    let mut space = pos
    while space < len && payload.unsafe_get(space) != b' ' {
      space += 1
    }
    if space == pos || space >= len {
      raise InvalidPaxRecord("missing length delimiter")
    }
    // Parse record byte length.
    let mut rec_len = 0
    let remaining = len - pos
    for i in pos..<space {
      let b = payload.unsafe_get(i)
      guard b >= b'0' && b <= b'9' else {
        raise InvalidPaxRecord("invalid record length digit")
      }
      let d = (b - b'0').to_int()
      if rec_len > (remaining - d) / 10 {
        raise InvalidPaxRecord("record length exceeds payload")
      }
      rec_len = rec_len * 10 + d
    }
    let prefix_len = space - pos + 1
    if rec_len < 5 || rec_len > remaining || rec_len <= prefix_len + 1 {
      raise InvalidPaxRecord("invalid record length")
    }
    let rec_end = pos + rec_len
    if payload.unsafe_get(rec_end - 1) != b'\n' {
      raise InvalidPaxRecord("missing trailing newline")
    }
    // Split body at first '='.
    let body_start = space + 1
    let body_end = rec_end - 1
    let mut eq = body_start
    while eq < body_end && payload.unsafe_get(eq) != b'=' {
      eq += 1
    }
    if eq == body_start || eq >= body_end {
      raise InvalidPaxRecord("missing key=value separator")
    }
    let key = payload[body_start:eq]
    let val = payload[eq + 1:body_end]
    if has_nul_byte(key) {
      raise InvalidPaxRecord("NUL byte in key")
    }
    validate_utf8_bytes(key, "PAX key")
    if is_gnu_sparse_key(key) || bytes_eq(key, b"SUN.holesdata") {
      raise UnsupportedFeature("PAX sparse files are not supported")
    }
    if bytes_eq(key, b"path") {
      if has_nul_byte(val) {
        raise InvalidPaxRecord("NUL byte in path")
      }
      target.path = if val.is_empty() { Delete } else { Set(val) }
      if global_cache is Some(gc) {
        gc.cached_path = None
      }
    } else if bytes_eq(key, b"linkpath") {
      if has_nul_byte(val) {
        raise InvalidPaxRecord("NUL byte in linkpath")
      }
      target.linkpath = if val.is_empty() { Delete } else { Set(val) }
      if global_cache is Some(gc) {
        gc.cached_linkpath = None
      }
    } else if bytes_eq(key, b"size") {
      target.size = if val.is_empty() { Delete } else { Set(val) }
      if global_cache is Some(gc) {
        gc.cached_size = None
      }
    } else if bytes_eq(key, b"mtime") {
      target.mtime = if val.is_empty() { Delete } else { Set(val) }
      if global_cache is Some(gc) {
        gc.cached_mtime = None
      }
    } else if bytes_eq(key, b"uname") || bytes_eq(key, b"gname") {
      if has_nul_byte(val) {
        raise InvalidPaxRecord("NUL byte in uname/gname")
      }
    }
    pos = rec_end
  }
}

///|
/// Decode a GNU longname (`L`) or longlink (`K`) payload, trimming trailing NUL
/// terminators and rejecting any embedded NUL bytes.
fn decode_gnu_long_string(
  payload : BytesView,
  label : String,
) -> String raise TarError {
  let mut end = payload.length()
  while end > 0 && payload.unsafe_get(end - 1) == b'\x00' {
    end -= 1
  }
  let trimmed = payload[:end]
  if has_nul_byte(trimmed) {
    raise InvalidHeader("embedded NUL byte in \{label}")
  }
  decode_utf8_bytes(trimmed, label)
}

///|
fn read_special_payload(
  data : BytesView,
  pos : Int32,
  size : Int64,
  total_meta_bytes : Int64,
  label : String,
) -> (BytesView, Int32, Int64) raise TarError {
  if size < 0L {
    raise InvalidHeader("negative size for \{label}")
  }
  if size > MAX_SPECIAL_FILE_SIZE.to_int64() {
    raise LimitExceeded("\{label} exceeds maximum special header size")
  }
  if size > MAX_TOTAL_META_BYTES - total_meta_bytes {
    raise LimitExceeded("cumulative extended header bytes exceed limit")
  }
  let remaining = (data.length() - pos).to_int64()
  if size > remaining {
    raise Truncated("truncated \{label} payload")
  }
  let size_i32 = size.to_int()
  let pad = block_padding(size_i32)
  if data.length() - (pos + size_i32) < pad {
    raise Truncated("truncated \{label} block padding")
  }
  (data[pos:pos + size_i32], pos + size_i32 + pad, total_meta_bytes + size)
}

///|
fn decode_ustar_name(
  data : BytesView,
  pos : Int32,
  format : HeaderFormat,
) -> String raise TarError {
  let base_name = decode_utf8_bytes(
    parse_c_string(data[pos:pos + NAME_SIZE]),
    "entry name",
  )
  match format {
    Ustar => {
      let prefix_bytes = parse_c_string(data[pos + 345:pos + 345 + PREFIX_SIZE])
      if prefix_bytes.is_empty() {
        base_name
      } else {
        let prefix = decode_utf8_bytes(prefix_bytes, "USTAR prefix")
        "\{prefix}/\{base_name}"
      }
    }
    Star => {
      let prefix_bytes = parse_c_string(
        data[pos + 345:pos + 345 + STAR_PREFIX_SIZE],
      )
      if prefix_bytes.is_empty() {
        base_name
      } else {
        let prefix = decode_utf8_bytes(prefix_bytes, "STAR prefix")
        "\{prefix}/\{base_name}"
      }
    }
    V7 | Gnu => base_name
  }
}

///|
priv struct GlobalPax {
  fields : PaxFields
  mut cached_path : String?
  mut cached_linkpath : String?
  mut cached_size : Int64?
  mut cached_mtime : Int64?
}

///|
fn GlobalPax::new() -> GlobalPax {
  {
    fields: PaxFields::new(),
    cached_path: None,
    cached_linkpath: None,
    cached_size: None,
    cached_mtime: None,
  }
}

///|
fn GlobalPax::resolve_path(
  self : GlobalPax,
  local_val : PaxOverride[BytesView],
  data : BytesView,
  pos : Int32,
  format : HeaderFormat,
) -> String raise TarError {
  match local_val {
    Set(v) => decode_utf8_bytes(v, "PAX path")
    Delete => raise InvalidPaxRecord("PAX path deleted by empty value")
    Unset =>
      match self.fields.path {
        Set(v) =>
          match self.cached_path {
            Some(s) => s
            None => {
              let s = decode_utf8_bytes(v, "PAX path")
              self.cached_path = Some(s)
              s
            }
          }
        Delete => raise InvalidPaxRecord("PAX path deleted by empty value")
        Unset => decode_ustar_name(data, pos, format)
      }
  }
}

///|
fn GlobalPax::resolve_linkpath(
  self : GlobalPax,
  local_val : PaxOverride[BytesView],
  data : BytesView,
  pos : Int32,
) -> String raise TarError {
  match local_val {
    Set(v) => decode_utf8_bytes(v, "PAX linkpath")
    Delete => ""
    Unset =>
      match self.fields.linkpath {
        Set(v) =>
          match self.cached_linkpath {
            Some(s) => s
            None => {
              let s = decode_utf8_bytes(v, "PAX linkpath")
              self.cached_linkpath = Some(s)
              s
            }
          }
        Delete => ""
        Unset =>
          decode_utf8_bytes(
            parse_c_string(data[pos + 157:pos + 157 + NAME_SIZE]),
            "link name",
          )
      }
  }
}

///|
fn GlobalPax::resolve_size(
  self : GlobalPax,
  local_val : PaxOverride[BytesView],
  data : BytesView,
  pos : Int32,
) -> Int64 raise TarError {
  match local_val {
    Set(v) => parse_pax_size(v)
    Delete => raise InvalidPaxRecord("PAX size deleted by empty value")
    Unset =>
      match self.fields.size {
        Set(v) =>
          match self.cached_size {
            Some(n) => n
            None => {
              let n = parse_pax_size(v)
              self.cached_size = Some(n)
              n
            }
          }
        Delete => raise InvalidPaxRecord("PAX size deleted by empty value")
        Unset => parse_numeric(data[pos + 124:pos + 136])
      }
  }
}

///|
fn GlobalPax::resolve_mtime(
  self : GlobalPax,
  local_val : PaxOverride[BytesView],
  data : BytesView,
  pos : Int32,
) -> Int64 raise TarError {
  match local_val {
    Set(v) => parse_pax_time(v)
    Delete => 0L
    Unset =>
      match self.fields.mtime {
        Set(v) =>
          match self.cached_mtime {
            Some(n) => n
            None => {
              let n = parse_pax_time(v)
              self.cached_mtime = Some(n)
              n
            }
          }
        Delete => 0L
        Unset => parse_numeric(data[pos + 136:pos + 148])
      }
  }
}

///|
/// Parse a tar archive from `data` into an in-memory `Archive`.
///
/// Supports POSIX USTAR (`prefix` + `name`), STAR `prefix`, POSIX PAX extended
/// headers (`x` per-file and `g` global: `path`, `linkpath`, `size`, `mtime`),
/// GNU longname (`L`) and longlink (`K`), GNU base-256 binary numeric fields,
/// V7/USTAR type `7` contiguous files (read as `Regular`), and legacy signed
/// header checksums.
///
/// End-of-archive policy (matching Go `archive/tar`): stops cleanly on two
/// consecutive 512-byte zero blocks, a single trailing zero block at EOF, or
/// clean EOF on a 512-byte member boundary; rejects truncated headers,
/// payloads, or padding, non-zero blocks after a zero block, and dangling
/// per-file extended headers.
///
/// Resource limits:
/// - `max_entries` (default `100_000`) bounds the number of entries emitted.
/// - `max_total_bytes` (default `256 MiB`) bounds cumulative entry payload bytes.
/// - Extended metadata headers are independently bounded (1 MiB per header,
///   16 MiB cumulative metadata bytes, and at most 64 consecutive headers per
///   entry).
///
/// Entry payloads reference `data` directly without copying.
pub fn read_all(
  data : BytesView,
  max_entries~ : Int32 = DEFAULT_MAX_ENTRIES,
  max_total_bytes~ : Int64 = DEFAULT_MAX_TOTAL_BYTES,
) -> Archive raise TarError {
  if max_entries < 0 {
    raise InvalidArgument("max_entries must be non-negative")
  }
  if max_total_bytes < 0L {
    raise InvalidArgument("max_total_bytes must be non-negative")
  }
  let entries : Array[Entry] = []
  let global_pax = GlobalPax::new()
  let local_pax = PaxFields::new()
  let mut has_pending_meta = false
  let mut consecutive_meta = 0
  let mut total_meta_headers = 0L
  let max_total_meta_headers = max_entries.to_int64() * 4L +
    MAX_CONSECUTIVE_META_HEADERS.to_int64()
  let mut total_meta_bytes = 0L
  let mut gnu_long_name : BytesView? = None
  let mut gnu_long_link : BytesView? = None
  let mut total_bytes = 0L
  let len = data.length()
  let mut pos = 0

  while pos < len {
    let rem = len - pos
    if rem < BLOCK_SIZE {
      raise Truncated("incomplete 512-byte header block")
    }
    if is_zero_block(data, pos) {
      if has_pending_meta {
        raise Truncated("dangling extended header before end of archive")
      }
      let next_pos = pos + BLOCK_SIZE
      let rem_after = len - next_pos
      if rem_after == 0 {
        break // Single trailing zero block at EOF
      }
      if rem_after < BLOCK_SIZE {
        raise Truncated("incomplete trailing zero block")
      }
      if is_zero_block(data, next_pos) {
        break // Two consecutive zero blocks mark end of archive
      }
      raise InvalidHeader("non-zero block following zero block")
    }

    // Verify 512-byte header checksum (POSIX unsigned or legacy signed).
    let stored_chksum = parse_octal(
      data[pos + 148:pos + 156],
      require_digits=true,
    )
    let (unsigned_sum, signed_sum) = compute_checksums(data, pos)
    if stored_chksum != unsigned_sum.to_int64() &&
      stored_chksum != signed_sum.to_int64() {
      let actual = if stored_chksum > 0x7fff_ffffL {
        0x7fff_ffff
      } else {
        stored_chksum.to_int()
      }
      raise InvalidChecksum(expected=unsigned_sum, actual~)
    }

    let typeflag = data.unsafe_get(pos + 156)
    let payload_pos = pos + BLOCK_SIZE

    if typeflag == TYPE_X_HEADER {
      consecutive_meta += 1
      total_meta_headers += 1L
      if consecutive_meta > MAX_CONSECUTIVE_META_HEADERS ||
        total_meta_headers > max_total_meta_headers {
        raise LimitExceeded("too many extended headers")
      }
      let header_size = parse_numeric(data[pos + 124:pos + 136])
      let (payload, next_pos, new_meta_bytes) = read_special_payload(
        data, payload_pos, header_size, total_meta_bytes, "PAX extended header",
      )
      total_meta_bytes = new_meta_bytes
      // A subsequent per-file 'x' header replaces the previous one (matching Go/GNU/BSD tar).
      local_pax.reset()
      parse_pax_payload(payload, local_pax)
      has_pending_meta = true
      pos = next_pos
      continue
    }

    if typeflag == TYPE_X_GLOBAL_HEADER {
      if has_pending_meta {
        raise InvalidHeader(
          "global PAX header cannot follow per-file extended header",
        )
      }
      consecutive_meta += 1
      total_meta_headers += 1L
      if consecutive_meta > MAX_CONSECUTIVE_META_HEADERS ||
        total_meta_headers > max_total_meta_headers {
        raise LimitExceeded("too many extended headers")
      }
      let header_size = parse_numeric(data[pos + 124:pos + 136])
      let (payload, next_pos, new_meta_bytes) = read_special_payload(
        data, payload_pos, header_size, total_meta_bytes, "PAX global header",
      )
      total_meta_bytes = new_meta_bytes
      parse_pax_payload(payload, global_pax.fields, global_cache=global_pax)
      pos = next_pos
      continue
    }

    if typeflag == TYPE_GNU_LONG_NAME {
      consecutive_meta += 1
      total_meta_headers += 1L
      if consecutive_meta > MAX_CONSECUTIVE_META_HEADERS ||
        total_meta_headers > max_total_meta_headers {
        raise LimitExceeded("too many extended headers")
      }
      let header_size = parse_numeric(data[pos + 124:pos + 136])
      let (payload, next_pos, new_meta_bytes) = read_special_payload(
        data, payload_pos, header_size, total_meta_bytes, "GNU longname",
      )
      total_meta_bytes = new_meta_bytes
      gnu_long_name = Some(payload)
      has_pending_meta = true
      pos = next_pos
      continue
    }

    if typeflag == TYPE_GNU_LONG_LINK {
      consecutive_meta += 1
      total_meta_headers += 1L
      if consecutive_meta > MAX_CONSECUTIVE_META_HEADERS ||
        total_meta_headers > max_total_meta_headers {
        raise LimitExceeded("too many extended headers")
      }
      let header_size = parse_numeric(data[pos + 124:pos + 136])
      let (payload, next_pos, new_meta_bytes) = read_special_payload(
        data, payload_pos, header_size, total_meta_bytes, "GNU longlink",
      )
      total_meta_bytes = new_meta_bytes
      gnu_long_link = Some(payload)
      has_pending_meta = true
      pos = next_pos
      continue
    }

    let format = detect_header_format(data, pos)
    let header_mode = parse_numeric(data[pos + 100:pos + 108])
    if header_mode < 0L || header_mode > MAX_OCTAL_MODE.to_int64() {
      raise InvalidHeader("mode out of range")
    }

    // Select effective name source before decoding fallback USTAR/V7 bytes so a
    // truncated multi-byte UTF-8 sequence in the 100-byte field is ignored when
    // GNU 'L' or PAX 'path' supplies the full name.
    let name : String = match gnu_long_name {
      Some(long_name) => decode_gnu_long_string(long_name, "GNU longname")
      None => global_pax.resolve_path(local_pax.path, data, pos, format)
    }

    let entry_type : EntryType = if typeflag == TYPE_REG ||
      typeflag == TYPE_CONT {
      Regular
    } else if typeflag == TYPE_REG_A {
      if name.has_suffix("/") {
        Directory
      } else {
        Regular
      }
    } else if typeflag == TYPE_DIR {
      Directory
    } else if typeflag == TYPE_SYMLINK {
      Symlink
    } else if typeflag == TYPE_LINK {
      Hardlink
    } else {
      raise UnsupportedEntryType(typeflag)
    }

    // Resolve link_name only for link entries so global PAX linkpath, unused
    // GNU 'K' payloads, or raw linkname bytes do not pollute regular files or
    // directories.
    let link_name : String = match entry_type {
      Symlink | Hardlink =>
        match gnu_long_link {
          Some(long_link) => decode_gnu_long_string(long_link, "GNU longlink")
          None => global_pax.resolve_linkpath(local_pax.linkpath, data, pos)
        }
      Regular | Directory => ""
    }

    // Select winning size and mtime before parsing numeric fields.
    let size = global_pax.resolve_size(local_pax.size, data, pos)
    let mtime = global_pax.resolve_mtime(local_pax.mtime, data, pos)

    // Clear per-file extended metadata now that it has been consumed.
    local_pax.reset()
    gnu_long_name = None
    gnu_long_link = None
    has_pending_meta = false
    consecutive_meta = 0

    if size < 0L {
      raise InvalidHeader("negative entry size")
    }

    if entries.length() >= max_entries {
      raise LimitExceeded("entry count exceeds max_entries (\{max_entries})")
    }

    let (entry_data, next_pos) : (BytesView, Int32) = match entry_type {
      Regular => {
        if size > max_total_bytes - total_bytes {
          raise LimitExceeded(
            "total payload bytes exceed max_total_bytes (\{max_total_bytes})",
          )
        }
        let rem_payload = (len - payload_pos).to_int64()
        if size > rem_payload {
          raise Truncated("truncated entry payload for \{name}")
        }
        let size_i32 = size.to_int()
        let pad = block_padding(size_i32)
        if len - (payload_pos + size_i32) < pad {
          raise Truncated("truncated entry padding for \{name}")
        }
        total_bytes += size
        (data[payload_pos:payload_pos + size_i32], payload_pos + size_i32 + pad)
      }
      Hardlink => {
        if size > 0L {
          raise UnsupportedFeature(
            "hardlink with non-zero payload size is not supported",
          )
        }
        (b"", payload_pos)
      }
      Directory | Symlink => (b"", payload_pos)
    }

    entries.push({
      name,
      data: entry_data,
      entry_type,
      mode: header_mode.to_int(),
      mtime,
      link_name,
    })
    pos = next_pos
  }

  if has_pending_meta {
    raise Truncated("dangling extended header at end of archive")
  }

  { entries, }
}
