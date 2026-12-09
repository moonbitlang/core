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
fn repeat_str(s : String, n : Int32) -> String {
  let sb = StringBuilder()
  for _ in 0..<n {
    sb.write_string(s)
  }
  sb.to_string()
}

///|
fn tar_err_msg(f : () -> Unit raise @tar.TarError) -> String {
  try {
    f()
    ""
  } catch {
    e => e.to_string()
  }
}

///|
fn set_header_checksum(buf : FixedArray[Byte], offset : Int32) -> Unit {
  for i in 0..<8 {
    buf[offset + 148 + i] = b' '
  }
  let mut sum = 0
  for i in 0..<512 {
    sum += buf[offset + i].to_int()
  }
  let mut v = sum
  for i = 5; i >= 0; i = i - 1 {
    buf[offset + 148 + i] = (b'0'.to_int() + (v & 7)).to_byte()
    v = v >> 3
  }
  buf[offset + 154] = b'\x00'
  buf[offset + 155] = b' '
}

///|
fn set_signed_header_checksum(buf : FixedArray[Byte], offset : Int32) -> Unit {
  for i in 0..<8 {
    buf[offset + 148 + i] = b' '
  }
  let mut sum = 0
  for i in 0..<512 {
    let b = buf[offset + i].to_int()
    sum += if b >= 128 { b - 256 } else { b }
  }
  let mut v = sum
  for i = 5; i >= 0; i = i - 1 {
    buf[offset + 148 + i] = (b'0'.to_int() + (v & 7)).to_byte()
    v = v >> 3
  }
  buf[offset + 154] = b'\x00'
  buf[offset + 155] = b' '
}

///|
fn write_dummy_regular_header(buf : FixedArray[Byte], offset : Int32) -> Unit {
  buf.blit_from_bytesview(offset, b"target.txt")
  buf.blit_from_bytesview(offset + 100, b"0000644\x00")
  buf.blit_from_bytesview(offset + 108, b"0000000\x00")
  buf.blit_from_bytesview(offset + 116, b"0000000\x00")
  buf.blit_from_bytesview(offset + 124, b"00000000000\x00")
  buf.blit_from_bytesview(offset + 136, b"00000000000\x00")
  buf[offset + 156] = b'0'
  buf.blit_from_bytesview(offset + 257, b"ustar\x0000")
  set_header_checksum(buf, offset)
}

///|
test "roundtrip empty archive" {
  let archive = @tar.Archive()
  let raw = @tar.write(archive)
  inspect(raw.length(), content="1024")
  let decoded = @tar.read_all(raw)
  inspect(decoded.entries().length(), content="0")
  inspect(decoded.get("missing") is None, content="true")
  // Also accept 0-byte input and single 512-byte zero block at EOF.
  inspect(@tar.read_all(b"").entries().length(), content="0")
  inspect(
    @tar.read_all(Bytes::make(512, b'\x00')).entries().length(),
    content="0",
  )
}

///|
test "roundtrip USTAR mixed types and boundary sizes" {
  let archive = @tar.Archive()
  archive.insert(Entry(name="dir/", entry_type=Directory, mtime=1700000000L))
  archive.insert(Entry(name="dir/empty.txt", data=b"", mtime=1700000001L))
  let b511 = Bytes::make(511, b'x')
  let b512 = Bytes::make(512, b'y')
  let b513 = Bytes::make(513, b'z')
  archive.insert(
    Entry(name="dir/f511", data=b511, mode=0o600, mtime=1700000002L),
  )
  archive.insert(
    Entry(name="dir/f512", data=b512, mode=0o644, mtime=1700000003L),
  )
  archive.insert(
    Entry(name="dir/f513", data=b513, mode=0o755, mtime=1700000004L),
  )
  archive.insert(
    Entry(
      name="dir/sym",
      entry_type=Symlink,
      mode=0o777,
      mtime=1700000005L,
      link_name="f512",
    ),
  )
  archive.insert(
    Entry(
      name="dir/hard",
      entry_type=Hardlink,
      mtime=1700000006L,
      link_name="dir/f511",
    ),
  )
  // USTAR prefix+name split (>100 ASCII bytes with '/')
  let split_name = repeat_str("segment123/", 12) + "leaf.txt"
  archive.insert(Entry(name=split_name, data=b"ustar-split", mtime=1700000007L))

  let raw = @tar.write(archive)
  // Pure USTAR (no PAX blocks): 8 headers + 1+1+2+1 payload blocks + 2 EOF blocks = 15 * 512 = 7680
  inspect(raw.length(), content="7680")

  let decoded = @tar.read_all(raw)
  let entries = decoded.entries()
  inspect(entries.length(), content="8")
  inspect(entries[0].name(), content="dir/")
  inspect(entries[0].entry_type() == Directory, content="true")
  inspect(entries[0].mode(), content="493") // 0o755
  inspect(entries[0].data().length(), content="0")

  inspect(entries[1].name(), content="dir/empty.txt")
  inspect(entries[1].entry_type() == Regular, content="true")
  inspect(entries[1].mode(), content="420") // 0o644
  inspect(entries[1].data().length(), content="0")

  inspect(entries[2].data() == b511, content="true")
  inspect(entries[2].mode(), content="384") // 0o600
  inspect(entries[3].data() == b512, content="true")
  inspect(entries[4].data() == b513, content="true")
  inspect(entries[4].mode(), content="493") // 0o755

  inspect(entries[5].entry_type() == Symlink, content="true")
  inspect(entries[5].link_name(), content="f512")
  inspect(entries[5].mode(), content="511") // 0o777

  inspect(entries[6].entry_type() == Hardlink, content="true")
  inspect(entries[6].link_name(), content="dir/f511")

  inspect(entries[7].name() == split_name, content="true")
  inspect(decoded.get(split_name) == Some(b"ustar-split"), content="true")
  inspect(entries[7].entry_type().equal(Regular), content="true")
}

///|
test "roundtrip PAX UTF-8, long names, long links, extreme mtimes" {
  let archive = @tar.Archive()
  let long_utf8_name = repeat_str("目录/日本語/", 12) +
    "🚀_" +
    repeat_str("a", 80) +
    ".txt"
  archive.insert(
    Entry(
      name=long_utf8_name,
      data=b"hello pax",
      mode=0o644,
      mtime=10_000_000_000L, // > 8 GiB octal limit
    ),
  )
  let long_link = repeat_str("目标/", 25) + "target.bin"
  archive.insert(
    Entry(
      name="符号链接",
      entry_type=Symlink,
      mode=0o777,
      mtime=-86400L, // negative mtime
      link_name=long_link,
    ),
  )
  // USTAR-splittable ASCII name (>100 bytes) combined with negative mtime
  // (exercises PAX path emission alongside mtime).
  let split_with_neg_mtime = repeat_str("sub1234567/", 12) + "file.txt"
  archive.insert(Entry(name=split_with_neg_mtime, data=b"combo", mtime=-1L))
  // Long ASCII name without slashes (>100 bytes, cannot split into USTAR prefix).
  let no_slash_long = repeat_str("x", 150) + ".bin"
  archive.insert(Entry(name=no_slash_long, data=b"noslash"))

  let raw = @tar.write(archive)
  let decoded = @tar.read_all(raw)
  let entries = decoded.entries()
  inspect(entries.length(), content="4")
  inspect(entries[0].name() == long_utf8_name, content="true")
  inspect(entries[0].data() == b"hello pax", content="true")
  inspect(entries[0].mtime(), content="10000000000")

  inspect(entries[1].name(), content="符号链接")
  inspect(entries[1].entry_type() == Symlink, content="true")
  inspect(entries[1].link_name() == long_link, content="true")
  inspect(entries[1].mtime(), content="-86400")

  inspect(entries[2].name() == split_with_neg_mtime, content="true")
  inspect(entries[2].data() == b"combo", content="true")
  inspect(entries[2].mtime(), content="-1")

  inspect(entries[3].name() == no_slash_long, content="true")
  inspect(entries[3].data() == b"noslash", content="true")
}

///|
test "Go 1.26.5 interop: USTAR mixed archive" {
  let gz = @hex.decode(
    "1f8b08000000000002ffec98616af3300c8675949ca07de5d8d6714adacffd96917625f160dbe9473a0a69c62083d9a158cf1f9bfc531e5e21ebd2bf3c8743dc524200409cbb9e00e6e7f5ced6192b023b7e67083baa1c65e075884d4fc05f14392dee41b8f90fa74b7cdfc4b798c8bfb776a17f26b0f1a8a982facfe67f683fc2ce316ff6ed398d7ffce85f4426fecde85f3cd47f0e1aa564e6f9372be49feffbff57fe6ba7f9cfc15e299a59feeb75f2cfdff32f9aff1c1c94b221a5646efdbf6b621862c2fd8fc8c2f77f4d60cb5ea832298752edff77fe9f9afe5faadffcbbfd8f25b0077baa38c772a270ff5d688ebb63db8544bbbf65feddc4bf23d8b15f3cf8fc3784ffa7708e6ceaed5ad7e5e52b8aa228a5f1190000ffff2afa274a001e0000",
  )
  let raw = @gzip.decompress(gz)
  let archive = @tar.read_all(raw)
  let entries = archive.entries()
  inspect(entries.length(), content="8")
  inspect(entries[0].name(), content="project/")
  inspect(entries[0].entry_type() == Directory, content="true")
  inspect(entries[0].mode(), content="493")
  inspect(entries[0].mtime(), content="1700000000")

  inspect(entries[1].name(), content="project/empty.txt")
  inspect(entries[1].data().length(), content="0")

  inspect(entries[2].name(), content="project/size_511.bin")
  inspect(entries[2].data() == Bytes::make(511, b'a'), content="true")
  inspect(entries[3].name(), content="project/size_512.bin")
  inspect(entries[3].data() == Bytes::make(512, b'b'), content="true")
  inspect(entries[4].name(), content="project/size_513.bin")
  inspect(entries[4].data() == Bytes::make(513, b'c'), content="true")

  inspect(entries[5].name(), content="project/latest")
  inspect(entries[5].entry_type() == Symlink, content="true")
  inspect(entries[5].link_name(), content="size_512.bin")

  inspect(entries[6].name(), content="project/hard.bin")
  inspect(entries[6].entry_type() == Hardlink, content="true")
  inspect(entries[6].link_name(), content="project/size_511.bin")

  let expected_long = repeat_str("segment123/", 12) + "leaf_file.txt"
  inspect(entries[7].name() == expected_long, content="true")
  inspect(entries[7].data() == b"ustar", content="true")
}

///|
test "Go 1.26.5 interop: PAX long UTF-8 filenames and sub-second mtimes" {
  let gz = @hex.decode(
    "1f8b08000000000002ffd2c70102122b3c521353528b8af50cf4e31329020610c080833630353483b3c1e24666c6c6460c0a150c7400a5c52589450c06060c2313181b2ae49664e6a6da1a222240cfd2c2dcccd4c4d8c890cbd8c058a120b124c3f6f9ec754ff74ed57f367de9b3396b5eac9aa73f84053ecc9fd5406192c6047a2515255c432ffe71e57f6a860f284d999998e0ccff0686c668f9dfdccccc9841c16028e57f74cf0d1190919a9393af509058a1c8c5300a461e40aee7696507a1fadfd8d00035ff1b1a181a9b8dd6fff4008666260a399979d9b04afed98276fd4141bd9cbcef59df5270ad6a680a6da3e81aea1999721919429b246b963deddf0e51375a780d6200cad4e6e6e6b8eb7f74b6a1a1b98101838211b6860928458cd6ffa360148c8251403100040000ffff733cec9000120000",
  )
  let raw = @gzip.decompress(gz)
  let archive = @tar.read_all(raw)
  let entries = archive.entries()
  inspect(entries.length(), content="2")
  let expected_name = repeat_str("目录/日本語/", 12) +
    "🚀_" +
    repeat_str("a", 80) +
    ".txt"
  inspect(entries[0].name() == expected_name, content="true")
  inspect(entries[0].data() == b"hello pax!\n", content="true")
  inspect(entries[0].mtime(), content="10000000000")

  let expected_link = repeat_str("目标/", 20) + "链接.txt"
  inspect(entries[1].name(), content="符号链接")
  inspect(entries[1].entry_type() == Symlink, content="true")
  inspect(entries[1].link_name() == expected_link, content="true")
  inspect(entries[1].mtime(), content="-2")
}

///|
test "Go 1.26.5 interop: GNU longname, longlink, and base-256 mtimes" {
  let gz = @hex.decode(
    "1f8b08000000000002ffec953d6e833014809fbaf612be40f1c306bc762f6377e40ad7b28a8c64ccce897aaa9c23892214862861e34ff6b7f0402cd6f3a72fa109fd2c5bab4b63ff601970e4d51359964ff3f85d88bc0052c20af49d978e1008146dfbaa69adae6ae3e8ce5e7e4da3925a7a881c7aff37a98b19ff11055cee9cff07e4222b52207824ff1f0f779cfd7ffc181b4508945df43f7dd27f06e42bf67f71bc745af9aa539a6e363a259bd8f90dfbbf9cfa93ff428899fe230ce3af6fdfef27409e71ce80b035ae61e0fd8f4422e1720d0000ffff4e5f657200120000",
  )
  let raw = @gzip.decompress(gz)
  let archive = @tar.read_all(raw)
  let entries = archive.entries()
  inspect(entries.length(), content="2")
  let expected_name = repeat_str("gnu_long_dir/", 12) + "file.dat"
  inspect(entries[0].name() == expected_name, content="true")
  inspect(entries[0].data() == b"gnu-bin", content="true")
  inspect(entries[0].mode(), content="384") // 0o600
  inspect(entries[0].mtime(), content="-86400")

  let expected_link = repeat_str("target_seg/", 12) + "real.dat"
  inspect(entries[1].name(), content="gnu_link")
  inspect(entries[1].entry_type() == Symlink, content="true")
  inspect(entries[1].link_name() == expected_link, content="true")
  inspect(entries[1].mtime(), content="10000000000")
}

///|
test "Go 1.26.5 interop: PAX global headers" {
  let gz = @hex.decode(
    "1f8b08000000000002ffecd5414ac43014c6f1b79e53e4028ddf4b9b8c9b59ebd22ba4f63916260ecc44a8b797aa2054065719ac79bf4d4337a594afffbbc3b18f877b8983850515814f97ae40f0dfe7f93ec33990d9d315bc9e733c1140756ad93c1e539297bcdb8fb999cf636e0689432ff2b471cea43c26d9f1965ddbf9b0bdb57e43eabf88364fb9f0333e26de7597f70fb7dc3ffb40066bdafff2e556e279d40dd4ec214e73fce574b6b8e9cbfc0c7eed3f87c5fed9016426ed7f71dc7d05bef18086bd3afd9fe87ffba3ff01daffab7cff37d11128a55485de030000ffff46b534c400140000",
  )
  let raw = @gzip.decompress(gz)
  let archive = @tar.read_all(raw)
  let entries = archive.entries()
  inspect(entries.length(), content="2")
  inspect(entries[0].name(), content="a.txt")
  inspect(entries[0].data() == b"hi", content="true")
  inspect(entries[0].mtime(), content="1712345678")
  inspect(entries[1].name(), content="b.txt")
  inspect(entries[1].data() == b"bye", content="true")
  inspect(entries[1].mtime(), content="-500")
}

///|
test "Go 1.26.5 upstream testdata: gnu-utf8, pax-multi-hdrs, star, v7" {
  // gnu-utf8.tar: 100-byte fallback name is truncated mid-UTF-8 char; GNU 'L' supplies full name.
  let gnu_utf8_gz = @hex.decode(
    "1f8b08000000000002ffd3d3d7d377f0c9cf4bf7c9cccb66a00d3080005cb4819189319c0d11373737356150f061a003282d2e492c52506018a1e0d18c5d8f66ec7e3463e7a065308c82211effa04c6d666202cae386e6a606c8b4017a5900669b9a199a99312818d033ff039d8b3fa066ed24a9901b05a360148c82410e00815e70f9000a0000",
  )
  let gnu_utf8 = @tar.read_all(@gzip.decompress(gnu_utf8_gz))
  inspect(gnu_utf8.entries().length(), content="1")
  inspect(
    gnu_utf8.entries()[0].name(),
    content="☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹☺☻☹",
  )

  // pax-multi-hdrs.tar: later local 'x' header replaces earlier local 'x' header.
  let pax_multi_gz = @hex.decode(
    "1f8b08000000000002ff2b482cc9d02fc9d72f4a4d4cc94da50d6500010c386803031343041b246e6c646064caa050c14007505a5c925804b49e5273d03d374480b1b142013009d806384618ea83899cfcbc745d90986e5e626e2a17c32818cea06034ff8fe67f48fe37d20713a3f97f34ffd339ff9b62c9ff66a3f99f1ec0c4502127332f1b560618eb8309701900131f2d0746f3ff68fe1f19f9df441f4c8ce6ff91029280899fd68060fec7609b1b1a1a312818a5e5e70f99fc3f44010028c9d3d700120000",
  )
  let pax_multi = @tar.read_all(@gzip.decompress(pax_multi_gz))
  inspect(pax_multi.entries().length(), content="1")
  inspect(pax_multi.entries()[0].name(), content="bar")
  inspect(pax_multi.entries()[0].entry_type() == Symlink, content="true")
  inspect(
    pax_multi.entries()[0].link_name(),
    content="PAX4/PAX4/long-linkpath-name",
  )

  // star.tar and v7.tar
  let star_gz = @hex.decode(
    "1f8b08000000000002ffedd4c10ac3200c0660cf7b0a9fa0243af51176d85394b6948156581c6c6fbf78e82883d153bb43f39d94e46002bf94da189bf22c6a3bc0fc193418f40e5003207ae4fb87d38806ad0bce60a8751f2cd7d50e1e54da3b3fb1a757ca534fbffa86695c1d92cd4369f57fcb9d2ecf73bd0e7ebdc5424a1c15d5fc9b6d3f80d5fca3fdce7fe016c9ff0ef9bfe43cc6a1e9723a49188410e240dee83e755c000c0000",
  )
  let star = @tar.read_all(@gzip.decompress(star_gz))
  inspect(star.entries().length(), content="2")
  inspect(star.entries()[0].name(), content="small.txt")
  inspect(star.entries()[1].name(), content="small2.txt")

  let v7_gz = @hex.decode(
    "1f8b08000000000002ff2bce4dccc9d12ba92861a01d5050503031315160303234333530546050303434333450008943812950c8c8d0d8d4dcd4dcc800c83733303362506018053407de993925c5082ee301dbdee92a8e39d3d9c834cf45e951ffcbf5d317362a3eec7fa2f4b0ff853b379070e206894d04d2531a18183c80e6df907edcaff0e751bfcfe7fffb91f5af476277c83cee9f8e66fe42206682a52bd9c7fd1371b8e3b4c9c37ec3d287fd5384809e5ac4c09001b4e75cd9c37e90bd2037c0c43d24164d049903720b4cef8d478ffa3d3eff67e401b24de631303083c484206a41f219407781cc03e903b14166b203c503f31e80d920352b80f257a17c907dc8e6c3000b1abfca0968cfb7fffbb57d181824befcdfafdff310ac672650ff0da0796fa296a279f7ffff928ca2d4c494f88cd49c82d4a26290080a60706897677890c0c4c7b05c9a214198950f2408b2570668feacf98b271683f2bf116d0b0082f9dfd0183dff1b9a198fe67f7a00f7fcfcf49c54bde4fc5c2e72f23f58bd887dce744632f33f58fd49e7a570f58120f53edc20b18940ba0ba81e643e4c7d0d301f20e7ff9368e585335afe5f2a84565ee0c8ffc8e5c56760213303a9bce882aa0789471c590a2f2fe0f91f585e5460292f406a41fa416a66a095170c68e5c50da4f2a20b5a5ea0e77ff4f2e28f26a2bcf0402a2ffa1be0e50058dde3dc85133580f2fd401a56708ca6fc51300a46c12818d900008dac0f56000e0000",
  )
  let v7 = @tar.read_all(@gzip.decompress(v7_gz))
  inspect(v7.entries().length(), content="2")
  inspect(v7.entries()[0].name(), content="small.txt")
  inspect(v7.entries()[1].name(), content="small2.txt")
}

///|
test "Go 1.26.5 interop: tar.gz roundtrip with compress/gzip" {
  let gz = @hex.decode(
    "1f8b08000000000000ff0a727574f175d52ba92861a0193030303030333101d3060606e8b48181a11983a189a99189b9b9810948dcd0c0dcc48841c180764e4280d2e292c42206038aed42f7dc100119a93939f90a2589457ae9558a5c03ed9a51300a46c1281805f40280000000ffff619a10d400080000",
  )
  let archive = @tar.read_all(@gzip.decompress(gz))
  inspect(archive.get("README.txt") == Some(b"hello tar.gz!\n"), content="true")

  // Re-pack as .tar.gz and verify roundtrip
  let repacked_gz = @gzip.compress(@tar.write(archive))
  let reopened = @tar.read_all(@gzip.decompress(repacked_gz))
  inspect(
    reopened.get("README.txt") == Some(b"hello tar.gz!\n"),
    content="true",
  )
}

///|
test "non-zero BytesView offset slicing" {
  let archive = @tar.Archive()
  archive.insert(Entry(name="hello.txt", data=b"world"))
  let raw = @tar.write(archive)
  let padded = FixedArray::make(raw.length() + 17, b'\xaa')
  padded.blit_from_bytesview(17, raw)
  let view = Bytes::from_array(padded)[17:]
  let decoded = @tar.read_all(view)
  inspect(decoded.get("hello.txt") == Some(b"world"), content="true")
}

///|
test "legacy signed checksum fallback and V7 typeflag 0x00" {
  let buf = FixedArray::make(1536, b'\x00')
  // UTF-8 bytes >= 0x80 so signed and unsigned checksums differ!
  let name : Bytes = b"\xc3\xa9.txt" // "é.txt"
  buf.blit_from_bytesview(0, name)
  buf.blit_from_bytesview(100, b"0000644\x00")
  buf.blit_from_bytesview(108, b"0000000\x00")
  buf.blit_from_bytesview(116, b"0000000\x00")
  buf.blit_from_bytesview(124, b"00000000003\x00")
  buf.blit_from_bytesview(136, b"00000000000\x00")
  buf[156] = b'\x00' // legacy V7 TypeRegA
  set_signed_header_checksum(buf, 0)
  buf.blit_from_bytesview(512, b"abc")

  let decoded = @tar.read_all(Bytes::from_array(buf))
  inspect(decoded.entries().length(), content="1")
  inspect(decoded.entries()[0].name(), content="é.txt")
  inspect(decoded.entries()[0].entry_type() == Regular, content="true")
  inspect(decoded.entries()[0].data() == b"abc", content="true")
}

///|
test "error handling: corrupt checksum, truncation, malformed PAX, limits, invalid write" {
  let archive = @tar.Archive()
  archive.insert(Entry(name="a.txt", data=b"hello"))
  archive.insert(Entry(name="b.txt", data=b"world"))
  let raw = @tar.write(archive)

  // 1. Corrupt checksum
  let bad_cksum = raw.to_fixedarray()
  bad_cksum[0] = b'b'
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(Bytes::from_array(bad_cksum)))),
    content="archive/tar: invalid checksum: expected 4210, got 4209",
  )

  // 2. Truncated header, payload, and padding
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw[:100]))),
    content="archive/tar: truncated: incomplete 512-byte header block",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw[:514]))),
    content="archive/tar: truncated: truncated entry payload for a.txt",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw[:600]))),
    content="archive/tar: truncated: truncated entry padding for a.txt",
  )

  // 3. Zero block followed by non-zero block
  let z_then_nz = FixedArray::make(1024, b'\x00')
  z_then_nz[512] = b'x'
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(Bytes::from_array(z_then_nz)))),
    content="archive/tar: invalid header: non-zero block following zero block",
  )

  // 4. Exact resource limit boundaries (2 entries, 10 total bytes)
  inspect(
    @tar.read_all(raw, max_entries=2, max_total_bytes=10L).entries().length(),
    content="2",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw, max_entries=1))),
    content="archive/tar: limit exceeded: entry count exceeds max_entries (1)",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw, max_total_bytes=9L))),
    content="archive/tar: limit exceeded: total payload bytes exceed max_total_bytes (9)",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw, max_entries=-1))),
    content="archive/tar: invalid argument: max_entries must be non-negative",
  )
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(raw, max_total_bytes=-1L))),
    content="archive/tar: invalid argument: max_total_bytes must be non-negative",
  )

  // 5. Malformed PAX record followed by valid ordinary member
  let bad_pax = FixedArray::make(2560, b'\x00')
  bad_pax.blit_from_bytesview(0, b"PaxHeaders.0/a")
  bad_pax.blit_from_bytesview(124, b"00000000010\x00") // 8 bytes
  bad_pax[156] = b'x'
  bad_pax.blit_from_bytesview(257, b"ustar\x0000")
  set_header_checksum(bad_pax, 0)
  bad_pax.blit_from_bytesview(512, b"99 a=b\n ")
  write_dummy_regular_header(bad_pax, 1024)
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(Bytes::from_array(bad_pax)))),
    content="archive/tar: invalid PAX record: record length exceeds payload",
  )

  // 6. PAX record with NUL byte in path followed by valid ordinary member
  let nul_pax = FixedArray::make(2560, b'\x00')
  nul_pax.blit_from_bytesview(0, b"PaxHeaders.0/a")
  nul_pax.blit_from_bytesview(124, b"00000000014\x00") // 12 bytes: "12 path=a\x00b\n"
  nul_pax[156] = b'x'
  nul_pax.blit_from_bytesview(257, b"ustar\x0000")
  set_header_checksum(nul_pax, 0)
  nul_pax.blit_from_bytesview(512, b"12 path=a\x00b\n")
  write_dummy_regular_header(nul_pax, 1024)
  inspect(
    tar_err_msg(() => ignore(@tar.read_all(Bytes::from_array(nul_pax)))),
    content="archive/tar: invalid PAX record: NUL byte in path",
  )

  // 7. Invalid write cases (NUL, empty name, unpaired UTF-16 surrogates, link/data invariants, mode)
  let a_nul = @tar.Archive()
  a_nul.insert(Entry(name="bad\u0000name"))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_nul))),
    content="archive/tar: invalid entry: entry name contains NUL byte",
  )

  let a_empty = @tar.Archive()
  a_empty.insert(Entry(name=""))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_empty))),
    content="archive/tar: invalid entry: entry name may not be empty",
  )

  let high_surr = String::from_array([(0xD800).unsafe_to_char()])
  let low_surr = String::from_array([(0xDC00).unsafe_to_char()])
  let reversed_surr = String::from_array([
    (0xDC00).unsafe_to_char(),
    (0xD800).unsafe_to_char(),
  ])
  let a_hi_surr = @tar.Archive()
  a_hi_surr.insert(Entry(name=high_surr))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_hi_surr))),
    content="archive/tar: invalid entry: entry name contains unpaired UTF-16 surrogate",
  )

  let a_lo_surr = @tar.Archive()
  a_lo_surr.insert(Entry(name="ok", entry_type=Symlink, link_name=low_surr))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_lo_surr))),
    content="archive/tar: invalid entry: link_name contains unpaired UTF-16 surrogate",
  )

  let a_rev_surr = @tar.Archive()
  a_rev_surr.insert(Entry(name=reversed_surr))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_rev_surr))),
    content="archive/tar: invalid entry: entry name contains unpaired UTF-16 surrogate",
  )

  let a_dir_data = @tar.Archive()
  a_dir_data.insert(Entry(name="d/", entry_type=Directory, data=b"nope"))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_dir_data))),
    content="archive/tar: invalid entry: directory entry may not have payload data",
  )

  let a_reg_slash = @tar.Archive()
  a_reg_slash.insert(Entry(name="not_a_dir/", data=b"x"))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_reg_slash))),
    content="archive/tar: invalid entry: regular file name may not have trailing slash",
  )

  let a_reg_link = @tar.Archive()
  a_reg_link.insert(Entry(name="f.txt", link_name="other"))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_reg_link))),
    content="archive/tar: invalid entry: regular file may not have link_name",
  )

  let a_sym_nolink = @tar.Archive()
  a_sym_nolink.insert(Entry(name="s", entry_type=Symlink))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_sym_nolink))),
    content="archive/tar: invalid entry: link entry requires non-empty link_name",
  )

  let a_bad_mode = @tar.Archive()
  a_bad_mode.insert(Entry(name="m.txt", mode=-1))
  inspect(
    tar_err_msg(() => ignore(@tar.write(a_bad_mode))),
    content="archive/tar: invalid entry: mode out of USTAR octal range (0..0o7777777)",
  )
}
