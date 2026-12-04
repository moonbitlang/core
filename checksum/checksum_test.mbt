///|
test "public checksum API matches known vectors" {
  assert_eq(@checksum.crc32(b"123456789"), 0xCBF43926U)
  assert_eq(@checksum.adler32(b"123456789"), 0x091E01DEU)
}

///|
test "public checksum accumulators match one-shot results" {
  let crc = @checksum.Crc32()
  crc.update(b"1234")
  crc.update(b"56789")
  assert_eq(crc.finish(), @checksum.crc32(b"123456789"))

  let adler = @checksum.Adler32()
  adler.update(b"1234")
  adler.update(b"56789")
  assert_eq(adler.finish(), @checksum.adler32(b"123456789"))
}
