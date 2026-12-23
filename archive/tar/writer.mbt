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
priv struct PreparedEntry {
  entry : Entry
  name_bytes : Bytes
  link_bytes : Bytes
  ustar_prefix : BytesView?
  ustar_name : BytesView
  size : Int64
  mtime_fits_octal : Bool
  pax_linkpath : Bytes?
  pax_mtime : Bytes?
  pax_path : Bytes?
  pax_payload_len : Int32
}

///|
fn entry_type_flag(entry_type : EntryType) -> Byte {
  match entry_type {
    Regular => TYPE_REG
    Directory => TYPE_DIR
    Symlink => TYPE_SYMLINK
    Hardlink => TYPE_LINK
  }
}

///|
/// Build the best-effort ASCII header filename for a PAX extended header block
/// (`dir/PaxHeaders.0/file`), matching POSIX and Go `archive/tar`.
fn write_pax_header_name(
  buf : FixedArray[Byte],
  offset : Int32,
  name_bytes : Bytes,
) -> Unit {
  let len = name_bytes.length()
  let mut last_slash = -1
  for i = len - 1; i >= 0; i = i - 1 {
    if name_bytes.unsafe_get(i) == b'/' {
      last_slash = i
      break
    }
  }
  let was_absolute = len > 0 && name_bytes.unsafe_get(0) == b'/'
  let mut written = 0
  if last_slash >= 0 {
    for i in 0..<=last_slash {
      let b = name_bytes.unsafe_get(i)
      if b > b'\x00' && b < b'\x80' && written < NAME_SIZE {
        if !was_absolute && written == 0 && b == b'/' {
          continue
        }
        buf[offset + written] = b
        written += 1
      }
    }
  }
  let marker : Bytes = b"PaxHeaders.0/"
  for i in 0..<marker.length() {
    if written < NAME_SIZE {
      buf[offset + written] = marker.unsafe_get(i)
      written += 1
    }
  }
  for i in (last_slash + 1)..<len {
    let b = name_bytes.unsafe_get(i)
    if b > b'\x00' && b < b'\x80' && written < NAME_SIZE {
      buf[offset + written] = b
      written += 1
    }
  }
  while written > 0 && buf[offset + written - 1] == b'/' {
    written -= 1
    buf[offset + written] = b'\x00'
  }
  if written > 0 && has_dotdot_component(buf, offset, written) {
    for i in 0..<written {
      buf[offset + i] = b'\x00'
    }
    written = 0
  }
  if written == 0 {
    buf.blit_from_bytesview(offset, b"PaxHeaders.0")
  }
}

///|
fn prepare_entry(entry : Entry) -> PreparedEntry raise TarError {
  if entry.name.is_empty() {
    raise InvalidEntry("entry name may not be empty")
  }
  if entry.name.length() > MAX_SPECIAL_FILE_SIZE {
    raise LimitExceeded("entry name exceeds maximum PAX header size")
  }
  if entry.link_name.length() > MAX_SPECIAL_FILE_SIZE {
    raise LimitExceeded("link_name exceeds maximum PAX header size")
  }
  validate_utf16_no_nul(entry.name, "entry name")
  validate_utf16_no_nul(entry.link_name, "link_name")
  if entry.mode < 0 || entry.mode > MAX_OCTAL_MODE {
    raise InvalidEntry("mode out of USTAR octal range (0..0o7777777)")
  }
  match entry.entry_type {
    Regular => {
      if entry.name.has_suffix("/") {
        raise InvalidEntry("regular file name may not have trailing slash")
      }
      if !entry.link_name.is_empty() {
        raise InvalidEntry("regular file may not have link_name")
      }
    }
    Directory => {
      if !entry.data.is_empty() {
        raise InvalidEntry("directory entry may not have payload data")
      }
      if !entry.link_name.is_empty() {
        raise InvalidEntry("directory entry may not have link_name")
      }
    }
    Symlink | Hardlink => {
      if !entry.data.is_empty() {
        raise InvalidEntry("link entry may not have payload data")
      }
      if entry.link_name.is_empty() {
        raise InvalidEntry("link entry requires non-empty link_name")
      }
    }
  }

  let name_bytes = @utf8.encode(entry.name)
  let link_bytes = @utf8.encode(entry.link_name)
  // Entry data length is Int32 (< 2 GiB), which always fits in 11-digit octal (< 8 GiB).
  let size : Int64 = match entry.entry_type {
    Regular => entry.data.length().to_int64()
    Directory | Symlink | Hardlink => 0L
  }
  let mtime_fits_octal = fits_in_octal_12(entry.mtime)

  // Determine whether USTAR suffices or PAX records are needed.
  let mut ustar_prefix : BytesView? = None
  let mut ustar_name : BytesView = name_bytes
  let mut pax_path : Bytes? = None
  if is_ascii_bytes(name_bytes) {
    if name_bytes.length() > NAME_SIZE {
      match split_ustar_path(name_bytes) {
        Some((prefix, suffix)) => {
          ustar_prefix = Some(prefix)
          ustar_name = suffix
        }
        None => pax_path = Some(name_bytes)
      }
    }
  } else {
    pax_path = Some(name_bytes)
  }

  let pax_linkpath : Bytes? = if is_ascii_bytes(link_bytes) &&
    link_bytes.length() <= NAME_SIZE {
    None
  } else {
    Some(link_bytes)
  }

  let pax_mtime : Bytes? = if mtime_fits_octal {
    None
  } else {
    Some(@utf8.encode(entry.mtime.to_string()))
  }

  // If any other field already forces PAX and the name required USTAR
  // prefix+suffix splitting, emit PAX `path` as well (matching Go archive/tar)
  // because the PAX fallback header does not populate the USTAR prefix field.
  if pax_path is None &&
    ustar_prefix is Some(_) &&
    (pax_linkpath is Some(_) || pax_mtime is Some(_)) {
    pax_path = Some(name_bytes)
    ustar_prefix = None
  }

  let mut pax_payload_len = 0
  if pax_linkpath is Some(v) {
    if v.length() > MAX_SPECIAL_FILE_SIZE {
      raise LimitExceeded("PAX extended header exceeds maximum size")
    }
    pax_payload_len += pax_record_length(8, v.length()) // "linkpath"
  }
  if pax_mtime is Some(v) {
    pax_payload_len += pax_record_length(5, v.length()) // "mtime"
  }
  if pax_path is Some(v) {
    if v.length() > MAX_SPECIAL_FILE_SIZE {
      raise LimitExceeded("PAX extended header exceeds maximum size")
    }
    pax_payload_len += pax_record_length(4, v.length()) // "path"
  }
  if pax_payload_len > MAX_SPECIAL_FILE_SIZE {
    raise LimitExceeded("PAX extended header exceeds maximum size")
  }

  {
    entry,
    name_bytes,
    link_bytes,
    ustar_prefix,
    ustar_name,
    size,
    mtime_fits_octal,
    pax_linkpath,
    pax_mtime,
    pax_path,
    pax_payload_len,
  }
}

///|
/// Serialize an `Archive` into tar archive bytes.
///
/// Emits POSIX USTAR headers whenever an entry fits within USTAR limits (ASCII
/// names fitting in 100 bytes or `prefix` + `name` <= 155 + 100 bytes, ASCII
/// `link_name <= 100` bytes, `0 <= mtime < 8 GiB`), and automatically precedes
/// an entry with a local POSIX PAX extended header (`x`) otherwise. All
/// payloads are padded to 512-byte boundaries and terminated with two 512-byte
/// zero blocks.
pub fn write(archive : Archive) -> Bytes raise TarError {
  let entries = archive.entries
  let prepared : Array[PreparedEntry] = Array(capacity=entries.length())
  let mut total_size : Int64 = 1024L // Two 512-byte EOF zero blocks
  let mut total_pax_bytes : Int64 = 0L

  for entry in entries {
    let p = prepare_entry(entry)
    let mut entry_bytes : Int64 = 512L // Main entry header
    if p.pax_payload_len > 0 {
      let pax_len = p.pax_payload_len.to_int64()
      if pax_len > MAX_TOTAL_META_BYTES - total_pax_bytes {
        raise LimitExceeded("cumulative PAX extended header bytes exceed limit")
      }
      total_pax_bytes += pax_len
      entry_bytes += 512L + pax_len + block_padding_i64(pax_len)
    }
    entry_bytes += p.size + block_padding_i64(p.size)
    if entry_bytes > 0x7fff_ffffL - total_size {
      raise LimitExceeded("archive output exceeds maximum Bytes length")
    }
    total_size += entry_bytes
    prepared.push(p)
  }

  let out = FixedArray::make(total_size.to_int(), b'\x00')
  let mut pos = 0

  for p in prepared {
    let needs_pax = p.pax_payload_len > 0
    if needs_pax {
      // Emit PAX extended header block ('x').
      write_pax_header_name(out, pos, p.name_bytes)
      write_octal_field(out, pos + 100, 8, 0L)
      write_octal_field(out, pos + 108, 8, 0L)
      write_octal_field(out, pos + 116, 8, 0L)
      write_octal_field(out, pos + 124, 12, p.pax_payload_len.to_int64())
      write_octal_field(out, pos + 136, 12, 0L)
      out[pos + 156] = TYPE_X_HEADER
      finalize_ustar_header(out, pos)
      pos += BLOCK_SIZE

      // Emit PAX key=value records in deterministic alphabetical order.
      let mut pax_pos = pos
      if p.pax_linkpath is Some(v) {
        pax_pos = write_pax_record(out, pax_pos, b"linkpath", v)
      }
      if p.pax_mtime is Some(v) {
        pax_pos = write_pax_record(out, pax_pos, b"mtime", v)
      }
      if p.pax_path is Some(v) {
        pax_pos = write_pax_record(out, pax_pos, b"path", v)
      }
      pos += p.pax_payload_len + block_padding(p.pax_payload_len)
    }

    // Emit main entry USTAR header block.
    // Only sanitize/fallback a field when its exact value is carried in PAX;
    // otherwise the field is already guaranteed pure ASCII <= 100 bytes (or
    // USTAR prefix+name when !needs_pax) and is written verbatim.
    if p.pax_path is Some(_) {
      write_ascii_fallback(
        out,
        pos,
        NAME_SIZE,
        p.name_bytes,
        strip_trailing_slash=p.entry.entry_type == Regular,
        default_if_empty=b"pax_entry",
      )
    } else {
      out.blit_from_bytesview(pos, p.ustar_name)
      if p.ustar_prefix is Some(prefix) {
        out.blit_from_bytesview(pos + 345, prefix)
      }
    }
    if p.pax_linkpath is Some(_) {
      write_ascii_fallback(
        out,
        pos + 157,
        NAME_SIZE,
        p.link_bytes,
        default_if_empty=match p.entry.entry_type {
          Symlink | Hardlink => b"pax_link"
          Regular | Directory => b""
        },
      )
    } else if !p.link_bytes.is_empty() {
      out.blit_from_bytesview(pos + 157, p.link_bytes)
    }
    write_octal_field(out, pos + 100, 8, p.entry.mode.to_int64())
    write_octal_field(out, pos + 108, 8, 0L)
    write_octal_field(out, pos + 116, 8, 0L)
    write_octal_field(out, pos + 124, 12, p.size)
    write_octal_field(
      out,
      pos + 136,
      12,
      if p.mtime_fits_octal {
        p.entry.mtime
      } else {
        0L
      },
    )
    out[pos + 156] = entry_type_flag(p.entry.entry_type)
    write_octal_field(out, pos + 329, 8, 0L)
    write_octal_field(out, pos + 337, 8, 0L)
    finalize_ustar_header(out, pos)
    pos += BLOCK_SIZE

    // Emit payload (padding bytes are already zero-initialized).
    if p.size > 0L {
      let data_len = p.entry.data.length()
      out.blit_from_bytesview(pos, p.entry.data)
      pos += data_len + block_padding(data_len)
    }
  }

  // Final 1024-byte EOF trailer is already zero-initialized.
  out.unsafe_reinterpret_as_bytes()
}
