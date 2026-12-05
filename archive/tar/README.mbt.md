# Archive Tar

In-memory tar archive reader and writer supporting POSIX USTAR, PAX extended
headers, and GNU longname/longlink extensions.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/archive/tar",
}
```

Create an archive, serialize it, and read entries back:

```mbt check
///|
test "tar roundtrip" {
  let archive = @tar.Archive()
  archive.insert(Entry(name="docs/", entry_type=Directory))
  archive.insert(
    Entry(name="docs/hello.txt", data=b"Hello, tar!\n", mtime=1700000000L),
  )
  archive.insert(
    Entry(name="docs/latest.txt", entry_type=Symlink, link_name="hello.txt"),
  )
  let bytes = @tar.write(archive)
  let decoded = @tar.read_all(bytes)
  inspect(decoded.entries().length(), content="3")
  inspect(
    decoded.get("docs/hello.txt") == Some(b"Hello, tar!\n"),
    content="true",
  )
  inspect(decoded.entries()[2].entry_type() == Symlink, content="true")
  inspect(decoded.entries()[2].link_name(), content="hello.txt")
}
```

## Format Support and Limits

- **Reading (`read_all`)**: reads POSIX USTAR (`prefix` + `name`), STAR
  `prefix`, PAX extended headers (`x` per-file and `g` global: `path`,
  `linkpath`, `size`, `mtime`), GNU longname (`L`) and longlink (`K`), GNU
  base-256 numeric fields, V7/USTAR type `7` contiguous files (as `Regular`),
  and both POSIX unsigned and legacy signed header checksums. Names and link
  targets must be valid UTF-8. Device nodes, FIFOs, sparse files, and hard
  links with non-zero payloads raise `TarError`.
- **EOF policy**: stops cleanly on two consecutive 512-byte zero blocks, a
  single trailing zero block at EOF, or clean EOF at a 512-byte member
  boundary (matching Go `archive/tar`), while rejecting truncated headers,
  payloads, or padding, non-zero blocks after a zero block, and dangling
  per-file extended headers.
- **Resource limits**: `max_entries` (default `100_000`) bounds returned
  entries and `max_total_bytes` (default `256 MiB`) bounds cumulative payload
  bytes. Extended metadata headers are also capped (1 MiB per header and
  16 MiB cumulative). Entry payloads are zero-copy `BytesView` slices of the
  input.
- **Writing (`write`)**: emits POSIX USTAR when an entry fits within USTAR
  limits and automatically emits a local PAX extended header (`x`) for
  non-ASCII UTF-8 paths, paths longer than USTAR limits, or timestamps outside
  the 11-digit octal range (`0 <= mtime < 2^33`). Repacking an archive does not
  preserve unmodeled metadata such as ownership, fractional timestamps, or
  custom PAX attributes.
