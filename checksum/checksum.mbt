///|
/// Public non-cryptographic checksums shared by compression and archive code.
///
/// `crc32` and `adler32` compute a checksum in one shot. `Crc32` and `Adler32`
/// are incremental accumulators for callers that receive bytes over time.
pub using @internal_checksum {
  type Crc32,
  type Adler32,
  crc32,
  adler32,
}
