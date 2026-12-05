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
fn wb_err_msg(f : () -> Unit raise TarError) -> String {
  try {
    f()
    ""
  } catch {
    e => e.to_string()
  }
}

///|
fn finalize_v7_header(buf : FixedArray[Byte], offset : Int32) -> Unit {
  let mut sum = 256
  for i in 0..<148 {
    sum += buf[offset + i].to_int()
  }
  for i in 156..<BLOCK_SIZE {
    sum += buf[offset + i].to_int()
  }
  write_octal_field(buf, offset + 148, 7, sum.to_int64())
  buf[offset + 155] = b' '
}

///|
fn write_wb_regular_header(buf : FixedArray[Byte], offset : Int32) -> Unit {
  buf.blit_from_bytesview(offset, b"next.txt")
  write_octal_field(buf, offset + 100, 8, 0o644L)
  write_octal_field(buf, offset + 124, 12, 0L)
  buf[offset + 156] = TYPE_REG
  finalize_ustar_header(buf, offset)
}

///|
test "parse_numeric GNU base-256 and strict octal validation" {
  // Positive 0
  inspect(
    parse_numeric(b"\x80\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"),
    content="0",
  )
  // Positive 10_000_000_000 (0x02_540b_e400)
  inspect(
    parse_numeric(b"\x80\x00\x00\x00\x00\x00\x00\x02\x54\x0b\xe4\x00"),
    content="10000000000",
  )
  // Negative -1
  inspect(
    parse_numeric(b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff"),
    content="-1",
  )
  // Int64::min_value (-2^63)
  inspect(
    parse_numeric(b"\xff\xff\xff\xff\x80\x00\x00\x00\x00\x00\x00\x00"),
    content="-9223372036854775808",
  )
  // Int64::max_value (2^63 - 1)
  inspect(
    parse_numeric(b"\x80\x00\x00\x00\x7f\xff\xff\xff\xff\xff\xff\xff"),
    content="9223372036854775807",
  )
  // Overflow: +2^63
  inspect(
    wb_err_msg(() => {
      ignore(parse_numeric(b"\x80\x00\x00\x00\x80\x00\x00\x00\x00\x00\x00\x00"))
    }),
    content="archive/tar: invalid header: base-256 integer overflow",
  )
  // Overflow: -2^63 - 1
  inspect(
    wb_err_msg(() => {
      ignore(parse_numeric(b"\xff\xff\xff\xfe\x7f\xff\xff\xff\xff\xff\xff\xff"))
    }),
    content="archive/tar: invalid header: base-256 integer overflow",
  )
  // Trailing non-padding garbage in octal field rejected
  inspect(
    wb_err_msg(() => ignore(parse_octal(b"000644\x00xyz"))),
    content="archive/tar: invalid header: trailing garbage in octal field",
  )
  inspect(parse_octal(b" 000644\x00 "), content="420")
}

///|
test "parse_pax_time edge cases" {
  inspect(parse_pax_time(b"0"), content="0")
  inspect(parse_pax_time(b"-0"), content="0")
  inspect(parse_pax_time(b"-0.000"), content="0")
  inspect(parse_pax_time(b"-0.5"), content="-1")
  inspect(parse_pax_time(b"-1.0"), content="-1")
  inspect(parse_pax_time(b"-1.25"), content="-2")
  inspect(parse_pax_time(b"1700000000.999999999"), content="1700000000")
  inspect(
    parse_pax_time(b"-9223372036854775808"),
    content="-9223372036854775808",
  )
  inspect(
    parse_pax_time(b"-9223372036854775807.5"),
    content="-9223372036854775808",
  )
  inspect(
    wb_err_msg(() => ignore(parse_pax_time(b"-9223372036854775808.5"))),
    content="archive/tar: invalid PAX record: mtime underflow",
  )
  inspect(
    wb_err_msg(() => ignore(parse_pax_time(b"9223372036854775808"))),
    content="archive/tar: invalid PAX record: mtime overflow",
  )
  inspect(
    wb_err_msg(() => ignore(parse_pax_time(b"123.abc"))),
    content="archive/tar: invalid PAX record: invalid mtime fractional digit",
  )
  inspect(
    wb_err_msg(() => ignore(parse_pax_time(b""))),
    content="archive/tar: invalid PAX record: empty mtime",
  )
  inspect(
    wb_err_msg(() => ignore(parse_pax_time(b"-"))),
    content="archive/tar: invalid PAX record: missing mtime integer seconds",
  )
}

///|
test "pax_record_length digit boundary transitions" {
  // key="a"(1), val="bcde"(4): base=8 -> "9 a=bcde\n" (9 bytes)
  inspect(pax_record_length(1, 4), content="9")
  // key="a"(1), val="bcdef"(5): base=9 -> "11 a=bcdef\n" (11 bytes)
  inspect(pax_record_length(1, 5), content="11")
  // base=97 -> 99; base=98 -> 101
  inspect(pax_record_length(4, 90), content="99")
  inspect(pax_record_length(4, 91), content="101")
}

///|
test "split_ustar_path boundaries" {
  // <= 100 bytes: no split needed
  inspect(split_ustar_path(b"a/b") is None, content="true")
  // 155-byte prefix + "/" + 100-byte suffix = 256 bytes (maximum valid USTAR)
  let p155 = FixedArray::make(256, b'a')
  p155[155] = b'/'
  let b256 = Bytes::from_array(p155)
  match split_ustar_path(b256) {
    Some((pre, suf)) => {
      inspect(pre.length(), content="155")
      inspect(suf.length(), content="100")
    }
    None => fail("expected USTAR split to succeed")
  }
  // 257 bytes: cannot split
  let p257 = FixedArray::make(257, b'a')
  p257[155] = b'/'
  inspect(split_ustar_path(Bytes::from_array(p257)) is None, content="true")
}

///|
test "dangling extended header and GNU longname embedded NUL rejected" {
  // Dangling 'x' header right before EOF
  let buf = FixedArray::make(2048, b'\x00')
  buf.blit_from_bytesview(0, b"PaxHeaders.0/x")
  write_octal_field(buf, 124, 12, 11L)
  buf[156] = TYPE_X_HEADER
  finalize_ustar_header(buf, 0)
  buf.blit_from_bytesview(512, b"11 path=ok\n")
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(buf)))),
    content="archive/tar: truncated: dangling extended header before end of archive",
  )

  // GNU longname with embedded NUL followed by a valid ordinary member
  let gnu = FixedArray::make(2560, b'\x00')
  gnu.blit_from_bytesview(0, b"././@LongLink")
  write_octal_field(gnu, 124, 12, 8L)
  gnu[156] = TYPE_GNU_LONG_NAME
  finalize_ustar_header(gnu, 0)
  gnu.blit_from_bytesview(512, b"foo\x00bar\x00")
  write_wb_regular_header(gnu, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(gnu)))),
    content="archive/tar: invalid header: embedded NUL byte in GNU longname",
  )
}

///|
test "PAX delete semantics, hardlink payload rejection, type 7, true V7 dir, STAR prefix" {
  // 1. Global PAX 'g' sets mtime=12345 & linkpath=global_link;
  //    Per-file PAX 'x' deletes mtime= and linkpath= -> mtime=0, link_name="" (POSIX delete semantics).
  let buf = FixedArray::make(512 * 6, b'\x00')
  let g_rec : Bytes = b"15 mtime=12345\n24 linkpath=global_link\n"
  buf.blit_from_bytesview(0, b"GlobalHead.0.0")
  write_octal_field(buf, 124, 12, g_rec.length().to_int64())
  buf[156] = TYPE_X_GLOBAL_HEADER
  finalize_ustar_header(buf, 0)
  buf.blit_from_bytesview(512, g_rec)

  let x_rec : Bytes = b"9 mtime=\n13 linkpath=\n"
  buf.blit_from_bytesview(1024, b"PaxHeaders.0/a")
  write_octal_field(buf, 1024 + 124, 12, x_rec.length().to_int64())
  buf[1024 + 156] = TYPE_X_HEADER
  finalize_ustar_header(buf, 1024)
  buf.blit_from_bytesview(1536, x_rec)

  buf.blit_from_bytesview(2048, b"deleted.txt")
  write_octal_field(buf, 2048 + 100, 8, 0o644L)
  write_octal_field(buf, 2048 + 124, 12, 0L)
  write_octal_field(buf, 2048 + 136, 12, 77L)
  buf[2048 + 156] = TYPE_REG
  finalize_ustar_header(buf, 2048)

  let arch = read_all(Bytes::from_array(buf))
  inspect(arch.entries().length(), content="1")
  inspect(arch.entries()[0].name(), content="deleted.txt")
  inspect(arch.entries()[0].mtime(), content="0")
  inspect(arch.entries()[0].link_name(), content="")

  // 2. Per-file PAX deleting size= raises InvalidPaxRecord (not silent USTAR fallback)
  let del_size = FixedArray::make(2560, b'\x00')
  let ds_rec : Bytes = b"8 size=\n"
  del_size.blit_from_bytesview(0, b"PaxHeaders.0/s")
  write_octal_field(del_size, 124, 12, ds_rec.length().to_int64())
  del_size[156] = TYPE_X_HEADER
  finalize_ustar_header(del_size, 0)
  del_size.blit_from_bytesview(512, ds_rec)
  write_wb_regular_header(del_size, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(del_size)))),
    content="archive/tar: invalid PAX record: PAX size deleted by empty value",
  )

  // 3. PAX GNU.sparse.* followed by valid ordinary member raises UnsupportedFeature
  let sparse = FixedArray::make(2560, b'\x00')
  let sp_rec : Bytes = b"22 GNU.sparse.major=1\n"
  sparse.blit_from_bytesview(0, b"PaxHeaders.0/s")
  write_octal_field(sparse, 124, 12, sp_rec.length().to_int64())
  sparse[156] = TYPE_X_HEADER
  finalize_ustar_header(sparse, 0)
  sparse.blit_from_bytesview(512, sp_rec)
  write_wb_regular_header(sparse, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(sparse)))),
    content="archive/tar: unsupported feature: PAX sparse files are not supported",
  )

  // 4. Hardlink with non-zero payload size followed by another entry raises UnsupportedFeature
  let hl_data = FixedArray::make(2560, b'\x00')
  hl_data.blit_from_bytesview(0, b"hardlink_with_body")
  write_octal_field(hl_data, 100, 8, 0o644L)
  write_octal_field(hl_data, 124, 12, 4L)
  hl_data[156] = TYPE_LINK
  hl_data.blit_from_bytesview(157, b"orig.txt")
  finalize_ustar_header(hl_data, 0)
  hl_data.blit_from_bytesview(512, b"data")
  write_wb_regular_header(hl_data, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(hl_data)))),
    content="archive/tar: unsupported feature: hardlink with non-zero payload size is not supported",
  )

  // 5. Reject unsupported entry types (char/block/FIFO/GNU sparse), followed by valid member
  for flag in [b'3', b'4', b'6', b'S'] {
    let u = FixedArray::make(2048, b'\x00')
    u.blit_from_bytesview(0, b"special")
    write_octal_field(u, 100, 8, 0o644L)
    write_octal_field(u, 124, 12, 0L)
    u[156] = flag
    finalize_ustar_header(u, 0)
    write_wb_regular_header(u, 512)
    inspect(
      wb_err_msg(() => ignore(read_all(Bytes::from_array(u)))),
      content="archive/tar: unsupported entry type byte \{flag.to_int()}",
    )
  }

  // 6. POSIX contiguous file type '7' read as Regular
  let cont = FixedArray::make(2048, b'\x00')
  cont.blit_from_bytesview(0, b"contig.bin")
  write_octal_field(cont, 100, 8, 0o644L)
  write_octal_field(cont, 124, 12, 5L)
  cont[156] = TYPE_CONT
  finalize_ustar_header(cont, 0)
  cont.blit_from_bytesview(512, b"12345")
  let c = read_all(Bytes::from_array(cont))
  inspect(c.entries()[0].entry_type() == Regular, content="true")
  inspect(c.entries()[0].data() == b"12345", content="true")

  // 7. True legacy V7 TypeRegA ('\x00') with trailing '/' -> Directory (no USTAR magic)
  let v7dir = FixedArray::make(1536, b'\x00')
  v7dir.blit_from_bytesview(0, b"legacy_dir/")
  write_octal_field(v7dir, 100, 8, 0o755L)
  write_octal_field(v7dir, 124, 12, 0L)
  v7dir[156] = TYPE_REG_A
  finalize_v7_header(v7dir, 0)
  let d = read_all(Bytes::from_array(v7dir))
  inspect(d.entries().length(), content="1")
  inspect(d.entries()[0].entry_type() == Directory, content="true")

  // 8. STAR prefix (345..476 with "tar\x00" trailer at 508..512)
  let star = FixedArray::make(1536, b'\x00')
  star.blit_from_bytesview(0, b"leaf.txt")
  write_octal_field(star, 100, 8, 0o644L)
  write_octal_field(star, 124, 12, 0L)
  star[156] = TYPE_REG
  star.blit_from_bytesview(345, b"star/prefix")
  star.blit_from_bytesview(508, b"tar\x00")
  finalize_ustar_header(star, 0)
  let s = read_all(Bytes::from_array(star))
  inspect(s.entries()[0].name(), content="star/prefix/leaf.txt")

  // 9. Pure non-ASCII name and link target emit non-empty USTAR fallback fields
  let non_ascii = Archive()
  non_ascii.insert(
    Entry(name="日本語", entry_type=Symlink, link_name="目標"),
  )
  let raw = write(non_ascii)
  // Block 0: PAX header, Block 1: PAX payload, Block 2: main USTAR header
  inspect(parse_c_string(raw[1024:1124]) == b"pax_entry", content="true")
  inspect(
    parse_c_string(raw[1024 + 157:1024 + 257]) == b"pax_link",
    content="true",
  )

  // 10. Non-ASCII relative path preserves relativity in USTAR fallback and PAX 'x' header
  let rel_arch = Archive()
  rel_arch.insert(
    Entry(name="資料/readme", entry_type=Symlink, link_name="目錄/target"),
  )
  let rel_raw = write(rel_arch)
  inspect(
    parse_c_string(rel_raw[0:100]) == b"PaxHeaders.0/readme",
    content="true",
  )
  inspect(parse_c_string(rel_raw[1024:1124]) == b"readme", content="true")
  inspect(
    parse_c_string(rel_raw[1024 + 157:1024 + 257]) == b"target",
    content="true",
  )

  // 11. Absolute non-ASCII slash-heavy path keeps non-empty PAX 'x' header name
  let sb = StringBuilder()
  sb.write_char('/')
  for _ in 0..<100 {
    sb.write_string("日/")
  }
  sb.write_string("leaf")
  let slash_arch = Archive()
  slash_arch.insert(Entry(name=sb.to_string(), data=b"x"))
  let slash_raw = write(slash_arch)
  inspect(parse_c_string(slash_raw[0:100]) == b"PaxHeaders.0", content="true")

  // 12. Non-ASCII bytes between dots (".日./evil") never synthesize a ".." component in fallbacks
  let dot_arch = Archive()
  dot_arch.insert(
    Entry(name=".日./evil", entry_type=Symlink, link_name=".日./target"),
  )
  let dot_raw = write(dot_arch)
  inspect(parse_c_string(dot_raw[0:100]) == b"PaxHeaders.0", content="true")
  inspect(parse_c_string(dot_raw[1024:1124]) == b"pax_entry", content="true")
  inspect(
    parse_c_string(dot_raw[1024 + 157:1024 + 257]) == b"pax_link",
    content="true",
  )
  let dot_dec = read_all(dot_raw)
  inspect(dot_dec.entries()[0].name(), content=".日./evil")
  inspect(dot_dec.entries()[0].link_name(), content=".日./target")

  // 13. ASCII names/links containing ".." with PAX triggered by mtime=-1 roundtrip verbatim
  let dot_ascii = Archive()
  dot_ascii.insert(Entry(name="docs/../README", data=b"hi", mtime=-1L))
  dot_ascii.insert(
    Entry(
      name="docs/latest",
      entry_type=Symlink,
      link_name="../README",
      mtime=-1L,
    ),
  )
  let dot_ascii_dec = read_all(write(dot_ascii))
  inspect(dot_ascii_dec.entries()[0].name(), content="docs/../README")
  inspect(dot_ascii_dec.entries()[0].data() == b"hi", content="true")
  inspect(dot_ascii_dec.entries()[0].mtime(), content="-1")
  inspect(dot_ascii_dec.entries()[1].name(), content="docs/latest")
  inspect(dot_ascii_dec.entries()[1].link_name(), content="../README")
  inspect(dot_ascii_dec.entries()[1].mtime(), content="-1")
}

///|
test "PAX deferred precedence, global delete, linkpath isolation, SUN.holesdata, and metadata limits" {
  // 1. Overridden overflowing PAX mtime + malformed raw size/mtime succeed when winning PAX record is valid
  let buf = FixedArray::make(512 * 5, b'\x00')
  let pax_rec : Bytes = b"29 mtime=9223372036854775808\n12 mtime=42\n9 size=0\n"
  buf.blit_from_bytesview(0, b"PaxHeaders.0/f")
  write_octal_field(buf, 124, 12, pax_rec.length().to_int64())
  buf[156] = TYPE_X_HEADER
  finalize_ustar_header(buf, 0)
  buf.blit_from_bytesview(512, pax_rec)

  buf.blit_from_bytesview(1024, b"ok.txt")
  write_octal_field(buf, 1024 + 100, 8, 0o644L)
  // Malformed raw size and mtime fields (non-octal '9') overridden by PAX
  buf.blit_from_bytesview(1024 + 124, b"99999999999\x00")
  buf.blit_from_bytesview(1024 + 136, b"99999999999\x00")
  buf[1024 + 156] = TYPE_REG
  finalize_ustar_header(buf, 1024)

  let arch = read_all(Bytes::from_array(buf))
  inspect(arch.entries().length(), content="1")
  inspect(arch.entries()[0].mtime(), content="42")
  inspect(arch.entries()[0].data().length(), content="0")

  // 2. Global PAX delete (mtime=) suppresses raw header mtime AND global linkpath does not pollute Regular
  let gdel = FixedArray::make(512 * 5, b'\x00')
  let g_rec : Bytes = b"9 mtime=\n20 linkpath=ignored\n"
  gdel.blit_from_bytesview(0, b"GlobalHead.0.0")
  write_octal_field(gdel, 124, 12, g_rec.length().to_int64())
  gdel[156] = TYPE_X_GLOBAL_HEADER
  finalize_ustar_header(gdel, 0)
  gdel.blit_from_bytesview(512, g_rec)

  gdel.blit_from_bytesview(1024, b"reg.txt")
  write_octal_field(gdel, 1024 + 100, 8, 0o644L)
  write_octal_field(gdel, 1024 + 124, 12, 0L)
  write_octal_field(gdel, 1024 + 136, 12, 77L)
  gdel[1024 + 156] = TYPE_REG
  finalize_ustar_header(gdel, 1024)

  let g_arch = read_all(Bytes::from_array(gdel))
  inspect(g_arch.entries()[0].mtime(), content="0")
  inspect(g_arch.entries()[0].link_name(), content="")
  // Repacking succeeds because link_name is "" on Regular
  inspect(read_all(write(g_arch)).entries().length(), content="1")

  // 3. Invalid UTF-8 PAX key followed by valid member raises InvalidUtf8
  let bad_key = FixedArray::make(2560, b'\x00')
  let bk_rec : Bytes = b"6 \xff=x\n"
  bad_key.blit_from_bytesview(0, b"PaxHeaders.0/k")
  write_octal_field(bad_key, 124, 12, bk_rec.length().to_int64())
  bad_key[156] = TYPE_X_HEADER
  finalize_ustar_header(bad_key, 0)
  bad_key.blit_from_bytesview(512, bk_rec)
  write_wb_regular_header(bad_key, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(bad_key)))),
    content="archive/tar: invalid UTF-8: PAX key",
  )

  // 4. Solaris SUN.holesdata sparse marker followed by valid member raises UnsupportedFeature
  let sun_sparse = FixedArray::make(2560, b'\x00')
  let ss_rec : Bytes = b"22 SUN.holesdata=0,10\n"
  sun_sparse.blit_from_bytesview(0, b"PaxHeaders.0/s")
  write_octal_field(sun_sparse, 124, 12, ss_rec.length().to_int64())
  sun_sparse[156] = TYPE_X_HEADER
  finalize_ustar_header(sun_sparse, 0)
  sun_sparse.blit_from_bytesview(512, ss_rec)
  write_wb_regular_header(sun_sparse, 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(sun_sparse)))),
    content="archive/tar: unsupported feature: PAX sparse files are not supported",
  )

  // 5. Consecutive extended header boundary: 64 OK, 65 fails
  let meta_64 = FixedArray::make((64 + 3) * 512, b'\x00')
  for i in 0..<64 {
    meta_64.blit_from_bytesview(i * 512, b"GlobalHead.0.0")
    write_octal_field(meta_64, i * 512 + 124, 12, 0L)
    meta_64[i * 512 + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(meta_64, i * 512)
  }
  write_wb_regular_header(meta_64, 64 * 512)
  inspect(read_all(Bytes::from_array(meta_64)).entries().length(), content="1")

  let meta_65 = FixedArray::make((65 + 3) * 512, b'\x00')
  for i in 0..<65 {
    meta_65.blit_from_bytesview(i * 512, b"GlobalHead.0.0")
    write_octal_field(meta_65, i * 512 + 124, 12, 0L)
    meta_65[i * 512 + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(meta_65, i * 512)
  }
  write_wb_regular_header(meta_65, 65 * 512)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(meta_65)))),
    content="archive/tar: limit exceeded: too many extended headers",
  )

  // 6. Global PAX caching across multiple members & cache invalidation on new 'g' header,
  //    plus invalid UTF-8 GNU 'K' ignored on Regular entry
  let gcache = FixedArray::make(512 * 10, b'\x00')
  let g1 : Bytes = b"14 path=first\n"
  gcache.blit_from_bytesview(0, b"GlobalHead.0.0")
  write_octal_field(gcache, 124, 12, g1.length().to_int64())
  gcache[156] = TYPE_X_GLOBAL_HEADER
  finalize_ustar_header(gcache, 0)
  gcache.blit_from_bytesview(512, g1)

  write_wb_regular_header(gcache, 1024)
  write_wb_regular_header(gcache, 1536)

  let g2 : Bytes = b"15 path=second\n"
  gcache.blit_from_bytesview(2048, b"GlobalHead.0.1")
  write_octal_field(gcache, 2048 + 124, 12, g2.length().to_int64())
  gcache[2048 + 156] = TYPE_X_GLOBAL_HEADER
  finalize_ustar_header(gcache, 2048)
  gcache.blit_from_bytesview(2560, g2)

  // Invalid UTF-8 GNU 'K' (longlink) before a Regular entry is ignored because link_name is unused
  gcache.blit_from_bytesview(3072, b"././@LongLink")
  write_octal_field(gcache, 3072 + 124, 12, 2L)
  gcache[3072 + 156] = TYPE_GNU_LONG_LINK
  finalize_ustar_header(gcache, 3072)
  gcache.blit_from_bytesview(3584, b"\xff\x00")
  write_wb_regular_header(gcache, 4096)

  let gc = read_all(Bytes::from_array(gcache))
  inspect(gc.entries().length(), content="3")
  inspect(gc.entries()[0].name(), content="first")
  inspect(gc.entries()[1].name(), content="first")
  inspect(gc.entries()[2].name(), content="second")

  // Verify unrelated global PAX update (mtime only) preserves cached_path
  let gp = GlobalPax::new()
  parse_pax_payload(b"14 path=first\n", gp.fields, global_cache=gp)
  inspect(
    gp.resolve_path(Unset, Bytes::make(512, b'\x00'), 0, Ustar),
    content="first",
  )
  inspect(gp.cached_path == Some("first"), content="true")
  parse_pax_payload(b"12 mtime=42\n", gp.fields, global_cache=gp)
  inspect(gp.cached_path == Some("first"), content="true")
  parse_pax_payload(b"15 path=second\n", gp.fields, global_cache=gp)
  inspect(gp.cached_path is None, content="true")

  // 7. Total metadata header count boundary across entries (max_entries=1 -> max 68 meta headers):
  //    34 before entry 1 + 34 after entry 1 = 68 (exact limit -> PASS); 34 + 35 = 69 (one over -> FAIL)
  let total_68 = FixedArray::make((34 + 1 + 34 + 2) * 512, b'\x00')
  let mut off = 0
  for _ in 0..<34 {
    total_68.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_68, off + 124, 12, 0L)
    total_68[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_68, off)
    off += 512
  }
  write_wb_regular_header(total_68, off)
  off += 512
  for _ in 0..<34 {
    total_68.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_68, off + 124, 12, 0L)
    total_68[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_68, off)
    off += 512
  }
  inspect(
    read_all(Bytes::from_array(total_68), max_entries=1).entries().length(),
    content="1",
  )

  let total_69 = FixedArray::make((34 + 1 + 35 + 2) * 512, b'\x00')
  off = 0
  for _ in 0..<34 {
    total_69.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_69, off + 124, 12, 0L)
    total_69[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_69, off)
    off += 512
  }
  write_wb_regular_header(total_69, off)
  off += 512
  for _ in 0..<35 {
    total_69.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_69, off + 124, 12, 0L)
    total_69[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_69, off)
    off += 512
  }
  inspect(
    wb_err_msg(() => {
      ignore(read_all(Bytes::from_array(total_69), max_entries=1))
    }),
    content="archive/tar: limit exceeded: too many extended headers",
  )

  // Also test total metadata header boundary with a trailing ordinary member (max_entries=2 -> max 72):
  // 36 + entry 1 + 36 + entry 2 = 72 (PASS); 36 + entry 1 + 37 + entry 2 = 73 (FAIL)
  let total_72 = FixedArray::make((36 + 1 + 36 + 1 + 2) * 512, b'\x00')
  off = 0
  for _ in 0..<36 {
    total_72.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_72, off + 124, 12, 0L)
    total_72[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_72, off)
    off += 512
  }
  write_wb_regular_header(total_72, off)
  off += 512
  for _ in 0..<36 {
    total_72.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_72, off + 124, 12, 0L)
    total_72[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_72, off)
    off += 512
  }
  write_wb_regular_header(total_72, off)
  inspect(
    read_all(Bytes::from_array(total_72), max_entries=2).entries().length(),
    content="2",
  )

  let total_73 = FixedArray::make((36 + 1 + 37 + 1 + 2) * 512, b'\x00')
  off = 0
  for _ in 0..<36 {
    total_73.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_73, off + 124, 12, 0L)
    total_73[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_73, off)
    off += 512
  }
  write_wb_regular_header(total_73, off)
  off += 512
  for _ in 0..<37 {
    total_73.blit_from_bytesview(off, b"GlobalHead.0.0")
    write_octal_field(total_73, off + 124, 12, 0L)
    total_73[off + 156] = TYPE_X_GLOBAL_HEADER
    finalize_ustar_header(total_73, off)
    off += 512
  }
  write_wb_regular_header(total_73, off)
  inspect(
    wb_err_msg(() => {
      ignore(read_all(Bytes::from_array(total_73), max_entries=2))
    }),
    content="archive/tar: limit exceeded: too many extended headers",
  )

  // 8. Writer & reader exact 16 MiB cumulative metadata boundary (exact 16 MiB PASS, exact 16 MiB + 1 FAIL)
  // PAX record for a 1_048_562-byte ASCII name: "1048576 path=<1048562 bytes>\n" = exact 1 MiB (1_048_576 B)!
  let name_exact_1m_sb = StringBuilder()
  for _ in 0..<1_048_562 {
    name_exact_1m_sb.write_char('a')
  }
  let name_exact_1m = name_exact_1m_sb.to_string()
  inspect(pax_record_length(4, name_exact_1m.length()), content="1048576")

  let exact_16m = Archive()
  for _ in 0..<16 {
    exact_16m.insert(Entry(name=name_exact_1m))
  }
  let exact_16m_bytes = write(exact_16m)
  inspect(read_all(exact_16m_bytes).entries().length(), content="16")

  // Exact 16 MiB + 1 byte on writer: 15 * 1_048_576 + 1_048_565 + 12 = 16_777_217
  let name_1m_minus_11_sb = StringBuilder()
  for _ in 0..<1_048_551 {
    name_1m_minus_11_sb.write_char('a')
  }
  let name_1m_minus_11 = name_1m_minus_11_sb.to_string()
  inspect(pax_record_length(4, name_1m_minus_11.length()), content="1048565")
  inspect(pax_record_length(4, 3), content="12")
  let over_16m_by_1 = Archive()
  for _ in 0..<15 {
    over_16m_by_1.insert(Entry(name=name_exact_1m))
  }
  over_16m_by_1.insert(Entry(name=name_1m_minus_11))
  over_16m_by_1.insert(Entry(name="日"))
  inspect(
    wb_err_msg(() => ignore(write(over_16m_by_1))),
    content="archive/tar: limit exceeded: cumulative PAX extended header bytes exceed limit",
  )

  // Reader exact 16 MiB vs 16 MiB + 1 byte (followed by valid ordinary member)
  let one_mb = MAX_SPECIAL_FILE_SIZE
  let block_step = BLOCK_SIZE + one_mb
  let read_exact_16m = FixedArray::make(16 * block_step + 1536, b'\x00')
  for i in 0..<16 {
    let base = i * block_step
    read_exact_16m.blit_from_bytesview(base, b"././@LongLink")
    write_octal_field(read_exact_16m, base + 124, 12, one_mb.to_int64())
    read_exact_16m[base + 156] = TYPE_GNU_LONG_NAME
    finalize_ustar_header(read_exact_16m, base)
    read_exact_16m[base + BLOCK_SIZE] = b'a'
  }
  write_wb_regular_header(read_exact_16m, 16 * block_step)
  inspect(
    read_all(Bytes::from_array(read_exact_16m)).entries().length(),
    content="1",
  )

  let read_over_16m = FixedArray::make(16 * block_step + 2560, b'\x00')
  for i in 0..<16 {
    let base = i * block_step
    read_over_16m.blit_from_bytesview(base, b"././@LongLink")
    write_octal_field(read_over_16m, base + 124, 12, one_mb.to_int64())
    read_over_16m[base + 156] = TYPE_GNU_LONG_NAME
    finalize_ustar_header(read_over_16m, base)
    read_over_16m[base + BLOCK_SIZE] = b'a'
  }
  let extra_base = 16 * block_step
  read_over_16m.blit_from_bytesview(extra_base, b"././@LongLink")
  write_octal_field(read_over_16m, extra_base + 124, 12, 1L)
  read_over_16m[extra_base + 156] = TYPE_GNU_LONG_NAME
  finalize_ustar_header(read_over_16m, extra_base)
  read_over_16m[extra_base + BLOCK_SIZE] = b'b'
  write_wb_regular_header(read_over_16m, extra_base + 1024)
  inspect(
    wb_err_msg(() => ignore(read_all(Bytes::from_array(read_over_16m)))),
    content="archive/tar: limit exceeded: cumulative extended header bytes exceed limit",
  )
}
