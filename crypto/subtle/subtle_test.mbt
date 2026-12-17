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
const INT32_MAX : Int32 = 2147483647

///|
const INT32_MIN : Int32 = -2147483648

///|
test "constant_time_byte_eq exhaustive 256x256" {
  for a in 0..<256 {
    let ba = a.to_byte()
    for b in 0..<256 {
      let bb = b.to_byte()
      let expected = if a == b { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_byte_eq(ba, bb), expected)
    }
  }
}

///|
test "constant_time_eq signed Int32 boundaries" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    INT32_MIN + 1,
    -65536,
    -256,
    -2,
    -1,
    0,
    1,
    2,
    255,
    256,
    65535,
    0x3fff_ffff,
    INT32_MAX - 1,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      let expected = if x == y { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_eq(x, y), expected)
    }
  }
  // Single-bit differences at every bit position 0..31.
  for bit in 0..<32 {
    let delta = (1U << bit).reinterpret_as_int()
    @test.assert_eq(@subtle.constant_time_eq(0, delta), 0)
    @test.assert_eq(@subtle.constant_time_eq(delta, 0), 0)
    @test.assert_eq(@subtle.constant_time_eq(delta, delta), 1)
    @test.assert_eq(@subtle.constant_time_eq(-1, -1 ^ delta), 0)
  }
}

///|
test "constant_time_less_or_eq signed Int32 boundaries" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    INT32_MIN + 1,
    -0x4000_0000,
    -1000,
    -2,
    -1,
    0,
    1,
    2,
    10,
    20,
    1000,
    0x4000_0000,
    INT32_MAX - 1,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      let expected = if x <= y { 1 } else { 0 }
      @test.assert_eq(@subtle.constant_time_less_or_eq(x, y), expected)
    }
  }
}

///|
test "constant_time_select" {
  let values : FixedArray[Int32] = [
    INT32_MIN,
    -1,
    0,
    1,
    42,
    -42,
    0x5555_5555,
    -0x5555_5556,
    INT32_MAX,
  ]
  for x in values {
    for y in values {
      @test.assert_eq(@subtle.constant_time_select(1, x, y), x)
      @test.assert_eq(@subtle.constant_time_select(0, x, y), y)
    }
  }
}

///|
test "constant_time_compare basic and length mismatches" {
  // Golden cases from Go's crypto/subtle test suite.
  inspect(@subtle.constant_time_compare(b"", b""), content="1")
  inspect(@subtle.constant_time_compare(b"\x11", b"\x11"), content="1")
  inspect(@subtle.constant_time_compare(b"\x12", b"\x11"), content="0")
  inspect(@subtle.constant_time_compare(b"\x11", b"\x11\x12"), content="0")
  inspect(@subtle.constant_time_compare(b"\x11\x12", b"\x11"), content="0")
  inspect(@subtle.constant_time_compare(b"", b"\x00"), content="0")
  inspect(@subtle.constant_time_compare(b"\x00", b""), content="0")
}

///|
test "constant_time_compare across SIMD boundaries and non-zero offsets" {
  let lengths : FixedArray[Int32] = [
    0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 47, 48, 49, 63, 64, 65, 100, 128, 129, 192,
    193,
  ]
  for len in lengths {
    for off_x in 0..<4 {
      for off_y in 0..<4 {
        let bx = Bytes::makei(off_x + len + 5, i => {
          ((i - off_x) * 37 + 13).to_byte()
        })
        let by = Bytes::makei(off_y + len + 5, i => {
          ((i - off_y) * 37 + 13).to_byte()
        })
        let vx = bx[off_x:off_x + len]
        let vy = by[off_y:off_y + len]
        @test.assert_eq(@subtle.constant_time_compare(vx, vy), 1)

        if len > 0 {
          // Test single-bit flips across all four 16B vectors of the first 64B
          // block, subsequent 64B blocks, and tail positions.
          let probes : Array[Int32] = [0, len / 2, len - 1]
          let fixed_probes : FixedArray[Int32] = [
            3, 15, 16, 19, 31, 32, 35, 47, 48, 51, 63, 64, 80, 96, 112, 127,
          ]
          for p in fixed_probes {
            if len > p {
              probes.push(p)
            }
          }
          for pos in probes {
            for bit in [0, 7] {
              let mutated = Bytes::makei(off_y + len + 5, i => {
                let b = by[i]
                if i == off_y + pos {
                  b ^ (1 << bit).to_byte()
                } else {
                  b
                }
              })
              @test.assert_eq(
                @subtle.constant_time_compare(vx, mutated[off_y:off_y + len]),
                0,
              )
            }
          }
        }
      }
    }
  }
}

///|
test "copy and xor accept a digest directly and in slices" {
  let digest = @sha256.sum256(b"abc")
  let dst = FixedArray::make(32, b'\x00')
  @subtle.constant_time_copy(1, dst.mut_view(), digest)
  inspect(Bytes::from_array(dst) == digest, content="true")
  @subtle.constant_time_copy(0, dst.mut_view(start=1), digest[:31])
  inspect(Bytes::from_array(dst) == digest, content="true")
  @subtle.constant_time_copy(1, dst.mut_view(end=17), digest[3:20])
  inspect(
    Bytes::from_array(dst) == digest[3:20].to_owned() + digest[17:].to_owned(),
    content="true",
  )
  inspect(@subtle.xor_bytes(dst.mut_view(), digest, digest), content="32")
  inspect(Bytes::from_array(dst) == Bytes::make(32, b'\x00'), content="true")
}

///|
test "xor mixes byte and array views with independent offsets and lengths" {
  let dst = b".....".to_fixedarray()
  let mask : ReadOnlyArray[Byte] = [b' ', b' ', b' ']
  inspect(
    @subtle.xor_bytes(dst.mut_view(start=1), b"-abc-"[1:], mask),
    content="3",
  )
  inspect(Bytes::from_array(dst), content="b\".ABC.\"")
  let extra : Array[Byte] = [b' ', b' ']
  inspect(
    @subtle.xor_bytes(dst.mut_view(start=1), extra, b"-ABC"[1:]),
    content="2",
  )
  inspect(Bytes::from_array(dst), content="b\".abC.\"")
  inspect(@subtle.xor_bytes(dst.mut_view(), dst, b""), content="0")
}

///|
test "constant_time_copy disjoint and non-zero offsets" {
  let lengths : FixedArray[Int32] = [0, 1, 2, 15, 16, 17, 31, 32, 33, 48, 65]
  for len in lengths {
    for off_x in 0..<4 {
      for off_y in 0..<4 {
        for v in [0, 1] {
          let x_backing = FixedArray::makei(off_x + len + 5, i => {
            (i * 17 + 3).to_byte()
          })
          let orig_x = x_backing.copy()
          let y_backing = FixedArray::makei(off_y + len + 5, i => {
            (i * 29 + 97).to_byte()
          })
          @subtle.constant_time_copy(
            v,
            x_backing.mut_view(start=off_x, end=off_x + len),
            y_backing[off_y:off_y + len],
          )
          // Guard bytes outside the view must remain untouched.
          for i in 0..<off_x {
            @test.assert_eq(x_backing[i], orig_x[i])
          }
          for i in (off_x + len)..<x_backing.length() {
            @test.assert_eq(x_backing[i], orig_x[i])
          }
          for i in 0..<len {
            let expected = if v == 1 {
              y_backing[off_y + i]
            } else {
              orig_x[off_x + i]
            }
            @test.assert_eq(x_backing[off_x + i], expected)
          }
        }
      }
    }
  }
}

///|
test "constant_time_copy overlapping slices" {
  let lengths : FixedArray[Int32] = [
    0, 1, 5, 15, 16, 17, 32, 33, 49, 63, 64, 65, 129,
  ]
  let shifts : FixedArray[Int32] = [0, 1, 3, 15, 16, 17, 32, 63, 64, 65]
  for len in lengths {
    for shift in shifts {
      let total = len + shift + 8
      for v in [0, 1] {
        // Case 1: dst starts before src (x_start <= y_start)
        let buf1 = FixedArray::makei(total, i => (i * 31 + 7).to_byte())
        let orig1 = buf1.copy()
        let x_start = 2
        let y_start = 2 + shift
        @subtle.constant_time_copy(
          v,
          buf1.mut_view(start=x_start, end=x_start + len),
          buf1[y_start:y_start + len],
        )
        for i in 0..<total {
          let expected = if v == 1 && i >= x_start && i < x_start + len {
            orig1[y_start + (i - x_start)]
          } else {
            orig1[i]
          }
          @test.assert_eq(buf1[i], expected)
        }

        // Case 2: dst starts after src (x_start > y_start) -> backward copy
        let buf2 = FixedArray::makei(total, i => (i * 31 + 7).to_byte())
        let orig2 = buf2.copy()
        let y_start2 = 2
        let x_start2 = 2 + shift
        @subtle.constant_time_copy(
          v,
          buf2.mut_view(start=x_start2, end=x_start2 + len),
          buf2[y_start2:y_start2 + len],
        )
        for i in 0..<total {
          let expected = if v == 1 && i >= x_start2 && i < x_start2 + len {
            orig2[y_start2 + (i - x_start2)]
          } else {
            orig2[i]
          }
          @test.assert_eq(buf2[i], expected)
        }
      }
    }
  }
}

///|
test "constant_time_copy works with Array backing" {
  let buf : Array[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04', b'\x05', b'\x06']
  @subtle.constant_time_copy(1, buf.mut_view(start=1, end=5), buf[0:4])
  inspect(Bytes::from_array(buf), content="b\"\\x01\\x01\\x02\\x03\\x04\\x06\"")
}

///|
test "panic constant_time_copy length mismatch" {
  let x : FixedArray[Byte] = [b'\x01', b'\x02']
  let y : FixedArray[Byte] = [b'\x03', b'\x04', b'\x05']
  @subtle.constant_time_copy(1, x.mut_view(), y)
}

///|
test "xor_bytes disjoint, alignment offsets, and exact overlaps" {
  let lengths : FixedArray[Int32] = [
    0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 47, 48, 49, 64, 65, 130,
  ]
  for n in lengths {
    for align_p in 0..<4 {
      for align_q in 0..<4 {
        for align_d in 0..<4 {
          let extra_p = if (n & 1) == 0 { 7 } else { 0 }
          let extra_q = if (n & 1) != 0 { 7 } else { 0 }
          let p_backing = FixedArray::makei(align_p + n + extra_p + 4, i => {
            (i * 41 + 11).to_byte()
          })
          let q_backing = FixedArray::makei(align_q + n + extra_q + 4, i => {
            (i * 59 + 23).to_byte()
          })
          let d_backing = FixedArray::makei(align_d + n + 10, i => {
            (i * 13 + 5).to_byte()
          })
          let p = p_backing.mut_view(start=align_p, end=align_p + n + extra_p)
          let q = q_backing.mut_view(start=align_q, end=align_q + n + extra_q)
          let want = d_backing.copy()
          for i in 0..<n {
            want[align_d + i] = p[i] ^ q[i]
          }

          // Disjoint dst, x, y (with one operand longer than n).
          let written = @subtle.xor_bytes(
            d_backing.mut_view(start=align_d),
            p,
            q,
          )
          @test.assert_eq(written, n)
          @test.assert_eq(d_backing, want)

          // Exact overlap: dst == x.
          let p_orig = p_backing.copy()
          let p1 = p_orig[align_p:align_p + n + extra_p]
          @test.assert_eq(@subtle.xor_bytes(p, p, q), n)
          for i in 0..<n {
            @test.assert_eq(p[i], want[align_d + i])
          }

          // Exact overlap: dst == y.
          @test.assert_eq(@subtle.xor_bytes(q, p1, q), n)
          for i in 0..<n {
            @test.assert_eq(q[i], want[align_d + i])
          }

          // Exact overlap: dst == x == y (zeroes all p.length() bytes).
          @test.assert_eq(@subtle.xor_bytes(p, p, p), p.length())
          for i in 0..<p.length() {
            @test.assert_eq(p[i], b'\x00')
          }
        }
      }
    }
  }
}

///|
test "xor_bytes empty inputs and adjacent non-overlapping views" {
  // When n == 0, even an empty dst succeeds and returns 0.
  let empty : FixedArray[Byte] = []
  let non_empty : FixedArray[Byte] = [b'\xaa', b'\xbb']
  inspect(@subtle.xor_bytes(empty.mut_view(), empty, non_empty), content="0")
  inspect(@subtle.xor_bytes(empty.mut_view(), non_empty, empty), content="0")

  // Adjacent non-overlapping views in the same backing buffer succeed.
  let buf : FixedArray[Byte] = [
    b'\x01', b'\x02', b'\x10', b'\x20', b'\xf0', b'\x0f',
  ]
  // dst = [0..2), x = [2..4), y = [4..6)
  inspect(
    @subtle.xor_bytes(buf.mut_view(start=0, end=2), buf[2:4], buf[4:6]),
    content="2",
  )
  inspect(
    buf[0],
    content=(
      #|224
    ),
  )
  inspect(
    buf[1],
    content=(
      #|47
    ),
  )

  // Overlap beyond n does not count as inexact overlap (matches Go).
  let buf2 : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let short_y : FixedArray[Byte] = [b'\x10', b'\x20']
  // n = 2: dst[:2] is [0..2), x[:2] is [2..4) -> disjoint!
  inspect(@subtle.xor_bytes(buf2.mut_view(), buf2[2:4], short_y), content="2")
  inspect(Bytes::from_array(buf2), content="b\"\\x13$\\x03\\x04\"")

  // x and y overlapping each other while dst is disjoint is allowed.
  let dst : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  let src : FixedArray[Byte] = [b'\x01', b'\x02', b'\x04', b'\x08']
  inspect(@subtle.xor_bytes(dst.mut_view(), src[0:3], src[1:4]), content="3")
  inspect(Bytes::from_array(dst), content="b\"\\x03\\x06\\x0c\"")
}

///|
test "panic xor_bytes dst empty when n > 0" {
  let dst : FixedArray[Byte] = []
  let x : FixedArray[Byte] = [b'\x01']
  let y : FixedArray[Byte] = [b'\x02']
  ignore(@subtle.xor_bytes(dst.mut_view(), x, y))
}

///|
test "panic xor_bytes dst too short" {
  let dst : FixedArray[Byte] = [b'\xaa']
  let x : FixedArray[Byte] = [b'\x01', b'\x02']
  let y : FixedArray[Byte] = [b'\x03', b'\x04', b'\x05']
  ignore(@subtle.xor_bytes(dst.mut_view(), x, y))
}

///|
test "panic xor_bytes inexact overlap with x" {
  let x : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03']
  let y : FixedArray[Byte] = [b'\x10', b'\x20']
  ignore(@subtle.xor_bytes(x.mut_view(), x[1:], y))
}

///|
test "panic xor_bytes inexact overlap with y" {
  let x : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03']
  let y : FixedArray[Byte] = [b'\x10', b'\x20']
  ignore(@subtle.xor_bytes(x.mut_view(), y, x[1:]))
}

///|
test "panic xor_bytes inexact overlap Array backing" {
  let x : Array[Byte] = [b'\x01', b'\x02', b'\x03']
  let y : Array[Byte] = [b'\x10', b'\x20']
  ignore(@subtle.xor_bytes(x.mut_view(start=1), x[0:2], y))
}

///|
#cfg(target="js")
extern "js" fn js_subarray(
  buf : FixedArray[Byte],
  start : Int32,
  end : Int32,
) -> FixedArray[Byte] =
  #|(buf, start, end) => buf.subarray(start, end)

///|
#cfg(target="js")
extern "js" fn js_shared_buf(len : Int32) -> FixedArray[Byte] =
  #|(len) => {
  #|  if (typeof SharedArrayBuffer === "function") {
  #|    return new Uint8Array(new SharedArrayBuffer(len));
  #|  }
  #|  const mem = new WebAssembly.Memory({ initial: 1, maximum: 1, shared: true });
  #|  return new Uint8Array(mem.buffer, 0, len);
  #|}

///|
#cfg(target="js")
extern "js" fn js_shared_clone_subarray(
  buf : FixedArray[Byte],
  start : Int32,
  end : Int32,
) -> FixedArray[Byte] =
  #|(buf, start, end) => new Uint8Array(structuredClone(buf.buffer), buf.byteOffset + start, end - start)

///|
#cfg(target="js")
extern "js" fn js_try_cross_realm_shared_buf(len : Int32) -> FixedArray[Byte]? =
  #|(len) => {
  #|  const vm = globalThis.process?.getBuiltinModule?.("vm");
  #|  if (!vm) return undefined;
  #|  return new Uint8Array(vm.runInNewContext(`new SharedArrayBuffer(${len})`));
  #|}

///|
#cfg(target="js")
extern "js" fn js_set_ab_proto(buf : FixedArray[Byte]) -> Unit =
  #|(buf) => { if (Object.isExtensible(buf.buffer)) Object.setPrototypeOf(buf.buffer, ArrayBuffer.prototype); }

///|
#cfg(target="js")
extern "js" fn js_spoofed_subarray(
  buf : FixedArray[Byte],
  start : Int32,
  end : Int32,
) -> FixedArray[Byte] =
  #|(buf, start, end) => {
  #|  class SpoofedUint8Array extends Uint8Array {
  #|    get byteOffset() { return 0; }
  #|    get buffer() { throw new Error("spoofed buffer getter"); }
  #|  }
  #|  return new SpoofedUint8Array(buf.buffer, buf.byteOffset + start, end - start);
  #|}

///|
#cfg(target="js")
extern "js" fn js_with_replaced_ab_bytelength(f : () -> Unit) -> Unit =
  #|(f) => {
  #|  const desc = Object.getOwnPropertyDescriptor(ArrayBuffer.prototype, "byteLength");
  #|  Object.defineProperty(ArrayBuffer.prototype, "byteLength", {
  #|    value: 0,
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (desc !== undefined) {
  #|      Object.defineProperty(ArrayBuffer.prototype, "byteLength", desc);
  #|    } else {
  #|      delete ArrayBuffer.prototype.byteLength;
  #|    }
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_with_callable_ab_bytelength(f : () -> Unit) -> Unit =
  #|(f) => {
  #|  const desc = Object.getOwnPropertyDescriptor(ArrayBuffer.prototype, "byteLength");
  #|  Object.defineProperty(ArrayBuffer.prototype, "byteLength", {
  #|    get() { return 0; },
  #|    configurable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (desc !== undefined) {
  #|      Object.defineProperty(ArrayBuffer.prototype, "byteLength", desc);
  #|    } else {
  #|      delete ArrayBuffer.prototype.byteLength;
  #|    }
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_catch_message(f : () -> Unit) -> String =
  #|(f) => {
  #|  try {
  #|    f();
  #|    return "";
  #|  } catch (e) {
  #|    return String(e && e.message !== undefined ? e.message : e);
  #|  }
  #|}

///|
#cfg(target="js")
extern "js" fn js_wasm_shared_grow_pair() -> (
  FixedArray[Byte],
  FixedArray[Byte],
) =
  #|() => {
  #|  const mem = new WebAssembly.Memory({ initial: 1, maximum: 2, shared: true });
  #|  const before = new Uint8Array(mem.buffer, 0, 4);
  #|  mem.grow(1);
  #|  const after = new Uint8Array(mem.buffer, 1, 3);
  #|  return { _0: before, _1: after };
  #|}

///|
#cfg(target="js")
extern "js" fn js_with_hidden_sab_global(f : () -> Unit) -> Unit =
  #|(f) => {
  #|  const desc = Object.getOwnPropertyDescriptor(globalThis, "SharedArrayBuffer");
  #|  Object.defineProperty(globalThis, "SharedArrayBuffer", {
  #|    value: undefined,
  #|    configurable: true,
  #|    writable: true,
  #|  });
  #|  try {
  #|    f();
  #|  } finally {
  #|    if (desc !== undefined) {
  #|      Object.defineProperty(globalThis, "SharedArrayBuffer", desc);
  #|    } else {
  #|      delete globalThis.SharedArrayBuffer;
  #|    }
  #|  }
  #|}

///|
#cfg(target="js")
test "js distinct Uint8Array and SharedArrayBuffer views in constant_time_copy and xor_bytes" {
  // Overlapping copy via distinct Uint8Array views over the same ArrayBuffer.
  let backing : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let src = js_subarray(backing, 0, 3)
  let dst = js_subarray(backing, 1, 4)
  @subtle.constant_time_copy(1, dst.mut_view(), src)
  inspect(Bytes::from_array(backing), content="b\"\\x01\\x01\\x02\\x03\"")

  // Uint8Array subclass overriding byteOffset to 0 cannot defeat overlap detection.
  let spoof_backing : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let spoof_src = js_subarray(spoof_backing, 0, 3)
  let spoof_dst = js_spoofed_subarray(spoof_backing, 1, 4)
  @subtle.constant_time_copy(1, spoof_dst.mut_view(), spoof_src)
  inspect(Bytes::from_array(spoof_backing), content="b\"\\x01\\x01\\x02\\x03\"")

  // Exact overlap via distinct Uint8Array views at the same effective byte offset.
  let backing2 : FixedArray[Byte] = [b'\x10', b'\x20', b'\x30', b'\x40']
  let dst_exact = js_subarray(backing2, 1, 4)
  let mask : FixedArray[Byte] = [b'\xff', b'\x0f', b'\xf0']
  inspect(
    @subtle.xor_bytes(dst_exact.mut_view(), backing2[1:4], mask),
    content="3",
  )
  inspect(Bytes::from_array(backing2), content="b\"\\x10\\xdf?\\xb0\"")

  // Overlapping copy (v == 1 and v == 0) and XOR across structured-cloned
  // SharedArrayBuffer wrappers, including when ArrayBuffer.prototype is
  // assigned to the SharedArrayBuffer.
  let shared = js_shared_buf(4)
  js_set_ab_proto(shared)
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  let shared_src = js_subarray(shared, 0, 3)
  let shared_dst = js_shared_clone_subarray(shared, 1, 4)
  // v == 0 on the JS snapshot-copy path must leave the entire backing untouched.
  @subtle.constant_time_copy(0, shared_dst.mut_view(), shared_src)
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x02\\x03\\x04\"")
  // v == 1 copies with snapshot semantics.
  @subtle.constant_time_copy(1, shared_dst.mut_view(), shared_src)
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x01\\x02\\x03\"")
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  // x-only shared overlap
  inspect(
    @subtle.xor_bytes(shared_dst.mut_view(), shared_src, zeros),
    content="3",
  )
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x01\\x02\\x03\"")
  // y-only shared overlap
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  inspect(
    @subtle.xor_bytes(shared_dst.mut_view(), zeros, shared_src),
    content="3",
  )
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x01\\x02\\x03\"")
  // Both x ([0,3)) and y ([1,4)) start before dst ([2,5)) via distinct cloned
  // wrappers so omitting either snapshot corrupts unread bytes.
  let shared5 = js_shared_buf(5)
  let init5 : FixedArray[Byte] = [b'\x11', b'\x22', b'\x44', b'\x88', b'\x0f']
  for i in 0..<5 {
    shared5[i] = init5[i]
  }
  let x_clone = js_shared_clone_subarray(shared5, 0, 3)
  let y_clone = js_shared_clone_subarray(shared5, 1, 4)
  let dst_tail = js_subarray(shared5, 2, 5)
  let expected5 = init5.copy()
  for i in 0..<3 {
    expected5[2 + i] = init5[i] ^ init5[1 + i]
  }
  inspect(@subtle.xor_bytes(dst_tail.mut_view(), x_clone, y_clone), content="3")
  @test.assert_eq(Bytes::from_array(shared5), Bytes::from_array(expected5))

  // Two independent equal-length SharedArrayBuffers at intersecting offsets succeed in xor_bytes.
  let ind_dst = js_shared_buf(4)
  let ind_src = js_shared_buf(4)
  ind_dst[0] = b'\xaa'
  ind_dst[1] = b'\xbb'
  ind_dst[2] = b'\xcc'
  ind_dst[3] = b'\xdd'
  ind_src[0] = b'\x11'
  ind_src[1] = b'\x22'
  ind_src[2] = b'\x33'
  ind_src[3] = b'\x44'
  let xor_mask : FixedArray[Byte] = [b'\x0f', b'\xf0', b'\xff']
  inspect(
    @subtle.xor_bytes(ind_dst.mut_view(start=1, end=4), ind_src[0:3], xor_mask),
    content="3",
  )
  inspect(Bytes::from_array(ind_dst), content="b\"\\xaa\\x1e\\xd2\\xcc\"")

  // Fallback when ArrayBuffer.prototype.byteLength is replaced with a data
  // property or a callable getter returning 0: distinct shared wrappers with
  // overlapping offsets still snapshot safely.
  let fb_shared = js_shared_buf(4)
  let fb_src = js_subarray(fb_shared, 0, 3)
  let fb_dst = js_shared_clone_subarray(fb_shared, 1, 4)
  js_with_replaced_ab_bytelength(fn() {
    fb_shared[0] = b'\x01'
    fb_shared[1] = b'\x02'
    fb_shared[2] = b'\x03'
    fb_shared[3] = b'\x04'
    @subtle.constant_time_copy(1, fb_dst.mut_view(), fb_src)
  })
  inspect(Bytes::from_array(fb_shared), content="b\"\\x01\\x01\\x02\\x03\"")
  let mut fb_xor_n = 0
  js_with_replaced_ab_bytelength(fn() {
    fb_shared[0] = b'\x01'
    fb_shared[1] = b'\x02'
    fb_shared[2] = b'\x03'
    fb_shared[3] = b'\x04'
    fb_xor_n = @subtle.xor_bytes(fb_dst.mut_view(), fb_src, zeros)
  })
  inspect(fb_xor_n, content="3")
  inspect(Bytes::from_array(fb_shared), content="b\"\\x01\\x01\\x02\\x03\"")
  js_with_callable_ab_bytelength(fn() {
    fb_shared[0] = b'\x01'
    fb_shared[1] = b'\x02'
    fb_shared[2] = b'\x03'
    fb_shared[3] = b'\x04'
    @subtle.constant_time_copy(1, fb_dst.mut_view(), fb_src)
  })
  inspect(Bytes::from_array(fb_shared), content="b\"\\x01\\x01\\x02\\x03\"")
  js_with_callable_ab_bytelength(fn() {
    fb_shared[0] = b'\x01'
    fb_shared[1] = b'\x02'
    fb_shared[2] = b'\x03'
    fb_shared[3] = b'\x04'
    fb_xor_n = @subtle.xor_bytes(fb_dst.mut_view(), fb_src, zeros)
  })
  inspect(fb_xor_n, content="3")
  inspect(Bytes::from_array(fb_shared), content="b\"\\x01\\x01\\x02\\x03\"")

  // Short-destination, inexact-overlap, and spoofed-view XOR panics must report
  // the subtle diagnostic (not a subclass getter error) and leave dst untouched.
  let short_dst : FixedArray[Byte] = [b'\xaa', b'\xbb']
  let long_x : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03']
  let long_y : FixedArray[Byte] = [b'\x10', b'\x20', b'\x30']
  inspect(
    js_catch_message(fn() {
      ignore(@subtle.xor_bytes(short_dst.mut_view(), long_x, long_y))
    }),
    content="subtle.xor_bytes: dst too short",
  )
  inspect(Bytes::from_array(short_dst), content="b\"\\xaa\\xbb\"")
  let overlap_buf : FixedArray[Byte] = [b'\x11', b'\x22', b'\x33', b'\x44']
  let overlap_mask : FixedArray[Byte] = [b'\xff', b'\xff', b'\xff']
  inspect(
    js_catch_message(fn() {
      ignore(
        @subtle.xor_bytes(
          overlap_buf.mut_view(start=1, end=4),
          overlap_buf[0:3],
          overlap_mask,
        ),
      )
    }),
    content="subtle.xor_bytes: invalid overlap",
  )
  inspect(
    Bytes::from_array(overlap_buf),
    content=(
      #|b"\x11\x223D"
    ),
  )
  let spoof_xor_buf : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let spoof_xor_src = js_subarray(spoof_xor_buf, 0, 3)
  let spoof_xor_dst = js_spoofed_subarray(spoof_xor_buf, 1, 4)
  inspect(
    js_catch_message(fn() {
      ignore(@subtle.xor_bytes(spoof_xor_dst.mut_view(), spoof_xor_src, zeros))
    }),
    content="subtle.xor_bytes: invalid overlap",
  )
  inspect(Bytes::from_array(spoof_xor_buf), content="b\"\\x01\\x02\\x03\\x04\"")
  // y-only overlap panic must report exact diagnostic and leave dst untouched.
  let overlap_y_buf : FixedArray[Byte] = [b'\x11', b'\x22', b'\x33', b'\x44']
  inspect(
    js_catch_message(fn() {
      ignore(
        @subtle.xor_bytes(
          overlap_y_buf.mut_view(start=1, end=4),
          overlap_mask,
          overlap_y_buf[0:3],
        ),
      )
    }),
    content="subtle.xor_bytes: invalid overlap",
  )
  inspect(
    Bytes::from_array(overlap_y_buf),
    content=(
      #|b"\x11\x223D"
    ),
  )
  // Same-SharedArrayBuffer inexact overlap must report exact diagnostic and leave buffer untouched.
  let same_sab = js_shared_buf(4)
  same_sab[0] = b'\x01'
  same_sab[1] = b'\x02'
  same_sab[2] = b'\x03'
  same_sab[3] = b'\x04'
  let same_sab_src = js_subarray(same_sab, 0, 3)
  let same_sab_dst = js_subarray(same_sab, 1, 4)
  inspect(
    js_catch_message(fn() {
      ignore(@subtle.xor_bytes(same_sab_dst.mut_view(), same_sab_src, zeros))
    }),
    content="subtle.xor_bytes: invalid overlap",
  )
  inspect(Bytes::from_array(same_sab), content="b\"\\x01\\x02\\x03\\x04\"")
}

///|
#cfg(target="js")
test "js shared WebAssembly.Memory grow with hidden SharedArrayBuffer" {
  let (wasm_before, wasm_after) = js_wasm_shared_grow_pair()
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  js_with_hidden_sab_global(fn() {
    wasm_before[0] = b'\x01'
    wasm_before[1] = b'\x02'
    wasm_before[2] = b'\x03'
    wasm_before[3] = b'\x04'
    @subtle.constant_time_copy(0, wasm_after.mut_view(), wasm_before[0:3])
  })
  inspect(Bytes::from_array(wasm_before), content="b\"\\x01\\x02\\x03\\x04\"")
  js_with_hidden_sab_global(fn() {
    @subtle.constant_time_copy(1, wasm_after.mut_view(), wasm_before[0:3])
  })
  inspect(Bytes::from_array(wasm_before), content="b\"\\x01\\x01\\x02\\x03\"")
  let mut wasm_xor_n = 0
  js_with_hidden_sab_global(fn() {
    wasm_before[0] = b'\x01'
    wasm_before[1] = b'\x02'
    wasm_before[2] = b'\x03'
    wasm_before[3] = b'\x04'
    wasm_xor_n = @subtle.xor_bytes(
      wasm_after.mut_view(),
      zeros,
      wasm_before[0:3],
    )
  })
  inspect(wasm_xor_n, content="3")
  inspect(Bytes::from_array(wasm_before), content="b\"\\x01\\x01\\x02\\x03\"")
}

///|
#cfg(target="js")
test "panic js xor_bytes inexact overlap via spoofed byteOffset Uint8Array subclass" {
  let backing : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let src = js_subarray(backing, 0, 3)
  let dst = js_spoofed_subarray(backing, 1, 4)
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  ignore(@subtle.xor_bytes(dst.mut_view(), src, zeros))
}

///|
#cfg(target="js")
test "js cross-realm SharedArrayBuffer overlap in constant_time_copy and xor_bytes" {
  guard js_try_cross_realm_shared_buf(4) is Some(shared) else {
    println("SKIP: host cannot create a second JS realm via vm")
    return
  }
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  let shared_src = js_subarray(shared, 0, 3)
  let shared_dst = js_shared_clone_subarray(shared, 1, 4)
  @subtle.constant_time_copy(1, shared_dst.mut_view(), shared_src)
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x01\\x02\\x03\"")
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  inspect(
    @subtle.xor_bytes(shared_dst.mut_view(), shared_src, zeros),
    content="3",
  )
  inspect(Bytes::from_array(shared), content="b\"\\x01\\x01\\x02\\x03\"")
}

///|
#cfg(target="js")
test "panic js xor_bytes inexact overlap via distinct Uint8Array subarrays" {
  let backing : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let src = js_subarray(backing, 0, 3)
  let dst = js_subarray(backing, 1, 4)
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  ignore(@subtle.xor_bytes(dst.mut_view(), src, zeros))
}

///|
#cfg(target="js")
test "panic js xor_bytes inexact overlap via same SharedArrayBuffer subarrays" {
  let shared = js_shared_buf(4)
  shared[0] = b'\x01'
  shared[1] = b'\x02'
  shared[2] = b'\x03'
  shared[3] = b'\x04'
  let shared_src = js_subarray(shared, 0, 3)
  let shared_dst = js_subarray(shared, 1, 4)
  let zeros : FixedArray[Byte] = [b'\x00', b'\x00', b'\x00']
  ignore(@subtle.xor_bytes(shared_dst.mut_view(), shared_src, zeros))
}
