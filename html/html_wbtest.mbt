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
fn bucket_first_char(b : Int32) -> Char {
  if b < 26 {
    (0x41 + b).unsafe_to_char()
  } else {
    (0x61 + (b - 26)).unsafe_to_char()
  }
}

///|
fn fnv_mix(hash : UInt64, s : String) -> UInt64 {
  let mut h = hash
  for ch in s {
    h = (h ^ ch.to_int().to_uint64()) * 1099511628211UL
  }
  (h ^ 0xFFFFFFFFUL) * 1099511628211UL
}

///|
test "entity table invariants and counts" {
  inspect(entity_bucket_starts.length(), content="53")
  inspect(entity_bucket_names.length(), content="52")
  inspect(entity_bucket_starts[0], content="0")
  inspect(entity_bucket_starts[52], content="2125")
  inspect(entity_values.length(), content="2125")
  inspect(entity_offsets.length(), content="2177")
  inspect(replacement_table.length(), content="32")
  inspect(second_codepoints.length(), content="9")
  let mut single_count = 0
  let mut double_count = 0
  let mut legacy_count = 0
  let mut max_name_len = 0
  let mut max_legacy_len = 0
  for b in 0..<52 {
    let val_start = entity_bucket_starts[b].to_int()
    let val_end = entity_bucket_starts[b + 1].to_int()
    let count = val_end - val_start
    assert_true(count > 0)
    let off_base = val_start + b
    let blob = entity_bucket_names[b]
    @test.assert_eq(entity_offsets[off_base].to_int(), 0)
    @test.assert_eq(entity_offsets[off_base + count].to_int(), blob.length())
    let first_ch = bucket_first_char(b)
    let mut prev = ""
    for k in 0..<count {
      let off_s = entity_offsets[off_base + k].to_int()
      let off_e = entity_offsets[off_base + k + 1].to_int()
      assert_true(off_e > off_s)
      let name_buf = StringBuilder()
      name_buf.write_char(first_ch)
      for j in off_s..<off_e {
        name_buf.write_char(blob[j].to_char())
      }
      let name = name_buf.to_string()
      if k > 0 {
        assert_true(prev.lexical_compare(name) < 0)
      }
      prev = name
      if name.length() > max_name_len {
        max_name_len = name.length()
      }
      let packed = entity_values[val_start + k]
      let cp1 = packed & ENTITY_CP1_MASK
      let cp2_idx = (packed >> ENTITY_CP2_SHIFT) & ENTITY_CP2_MASK
      let is_legacy = (packed & ENTITY_LEGACY_BIT) != 0
      assert_true(cp1 > 0 && cp1 <= 0x10FFFF)
      assert_false(cp1 >= 0xD800 && cp1 <= 0xDFFF)
      assert_true(cp2_idx >= 0 && cp2_idx < second_codepoints.length())
      if cp2_idx == 0 {
        single_count += 1
      } else {
        double_count += 1
        assert_false(is_legacy)
      }
      if is_legacy {
        legacy_count += 1
        if name.length() > max_legacy_len {
          max_legacy_len = name.length()
        }
      }
      // Verify unescape_string matches expected decoded characters
      let expected_buf = StringBuilder()
      expected_buf.write_char(cp1.unsafe_to_char())
      if cp2_idx != 0 {
        expected_buf.write_char(second_codepoints[cp2_idx])
      }
      let expected = expected_buf.to_string()
      @test.assert_eq(unescape_string("&" + name + ";"), expected)
      if is_legacy {
        @test.assert_eq(unescape_string("&" + name), expected)
      }
    }
  }
  inspect(single_count, content="2032")
  inspect(double_count, content="93")
  inspect(legacy_count, content="106")
  inspect(max_name_len, content="31")
  inspect(max_legacy_len, content="6")
}

///|
test "golden hashes match Go 1.26.5 across all 2229 Go entities" {
  let go_semi : Array[String] = []
  let go_legacy : Array[String] = []
  for b in 0..<52 {
    let val_start = entity_bucket_starts[b].to_int()
    let val_end = entity_bucket_starts[b + 1].to_int()
    let count = val_end - val_start
    let off_base = val_start + b
    let blob = entity_bucket_names[b]
    let first_ch = bucket_first_char(b)
    for k in 0..<count {
      let off_s = entity_offsets[off_base + k].to_int()
      let off_e = entity_offsets[off_base + k + 1].to_int()
      let name_buf = StringBuilder()
      name_buf.write_char(first_ch)
      for j in off_s..<off_e {
        name_buf.write_char(blob[j].to_char())
      }
      let name = name_buf.to_string()
      // Go 1.26.5 comments out nLt; and nGt; in entity.go due to its in-place
      // UTF-8 buffer constraint; we support both per WHATWG HTML5.
      if name != "nLt" && name != "nGt" {
        go_semi.push(name + ";")
      }
      if (entity_values[val_start + k] & ENTITY_LEGACY_BIT) != 0 {
        go_legacy.push(name)
      }
    }
  }
  go_semi.sort_by(fn(a, b) { a.lexical_compare(b) })
  go_legacy.sort_by(fn(a, b) { a.lexical_compare(b) })
  inspect(go_semi.length(), content="2123")
  inspect(go_legacy.length(), content="106")
  let mut h_semi = 14695981039346656037UL
  for k in go_semi {
    let got = unescape_string("&" + k)
    h_semi = fnv_mix(h_semi, k)
    h_semi = fnv_mix(h_semi, got)
  }
  @test.assert_eq(h_semi, 0x2ebde53b15ee417bUL)
  let mut h_legacy = 14695981039346656037UL
  for k in go_legacy {
    let got = unescape_string("&" + k)
    h_legacy = fnv_mix(h_legacy, k)
    h_legacy = fnv_mix(h_legacy, got)
  }
  @test.assert_eq(h_legacy, 0x6002690ec2d3300aUL)
}
