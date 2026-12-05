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
/// Point on Edwards25519 (`-x^2 + y^2 = 1 + d*x^2*y^2`) in extended twisted
/// Edwards coordinates `(X : Y : Z : T)` with `x = X/Z`, `y = Y/Z`, `xy = T/Z`.
priv struct ExtendedPoint {
  x : FieldElement
  y : FieldElement
  z : FieldElement
  t : FieldElement
}

///|
/// Projective point `(X : Y : Z)` for intermediate doublings.
priv struct ProjectivePoint {
  x : FieldElement
  y : FieldElement
  z : FieldElement
}

///|
/// Completed point `(X : Y : Z : T)` in P^1 x P^1 (`x = X/Z`, `y = Y/T`).
priv struct CompletedPoint {
  x : FieldElement
  y : FieldElement
  z : FieldElement
  t : FieldElement
}

///|
/// Precomputed affine cached point `(y + x, y - x, 2*d*x*y)` with `Z = 1`.
priv struct AffineCached {
  y_plus_x : FieldElement
  y_minus_x : FieldElement
  t2d : FieldElement
}

///|
/// Cached projective point `(Y + X, Y - X, Z, 2*d*T)` for variable-base tables.
priv struct ProjCached {
  y_plus_x : FieldElement
  y_minus_x : FieldElement
  z : FieldElement
  t2d : FieldElement
}

///|
fn ExtendedPoint::identity() -> ExtendedPoint {
  {
    x: FieldElement::zero(),
    y: FieldElement::one(),
    z: FieldElement::one(),
    t: FieldElement::zero(),
  }
}

///|
fn ProjectivePoint::identity() -> ProjectivePoint {
  { x: FieldElement::zero(), y: FieldElement::one(), z: FieldElement::one(), }
}

///|
fn CompletedPoint::identity() -> CompletedPoint {
  {
    x: FieldElement::zero(),
    y: FieldElement::one(),
    z: FieldElement::one(),
    t: FieldElement::one(),
  }
}

///|
fn AffineCached::identity() -> AffineCached {
  {
    y_plus_x: FieldElement::one(),
    y_minus_x: FieldElement::one(),
    t2d: FieldElement::zero(),
  }
}

///|
fn ProjCached::identity() -> ProjCached {
  {
    y_plus_x: FieldElement::one(),
    y_minus_x: FieldElement::one(),
    z: FieldElement::one(),
    t2d: FieldElement::zero(),
  }
}

///|
fn ExtendedPoint::clone(self : ExtendedPoint) -> ExtendedPoint {
  {
    x: self.x.clone(),
    y: self.y.clone(),
    z: self.z.clone(),
    t: self.t.clone(),
  }
}

///|
fn ExtendedPoint::negate(self : ExtendedPoint) -> ExtendedPoint {
  let nx = FieldElement::zero()
  let nt = FieldElement::zero()
  nx.set_neg(self.x)
  nt.set_neg(self.t)
  { x: nx, y: self.y.clone(), z: self.z.clone(), t: nt, }
}

///|
fn ExtendedPoint::set_from_completed(
  self : ExtendedPoint,
  p : CompletedPoint,
) -> Unit {
  self.x.set_mul(p.x, p.t)
  self.y.set_mul(p.y, p.z)
  self.z.set_mul(p.z, p.t)
  self.t.set_mul(p.x, p.y)
}

///|
fn ExtendedPoint::set_from_projective(
  self : ExtendedPoint,
  p : ProjectivePoint,
) -> Unit {
  self.x.set_mul(p.x, p.z)
  self.y.set_mul(p.y, p.z)
  self.z.set_square(p.z)
  self.t.set_mul(p.x, p.y)
}

///|
fn ProjectivePoint::set_from_extended(
  self : ProjectivePoint,
  p : ExtendedPoint,
) -> Unit {
  self.x.set(p.x)
  self.y.set(p.y)
  self.z.set(p.z)
}

///|
fn ProjectivePoint::set_from_completed(
  self : ProjectivePoint,
  p : CompletedPoint,
) -> Unit {
  self.x.set_mul(p.x, p.t)
  self.y.set_mul(p.y, p.z)
  self.z.set_mul(p.z, p.t)
}

///|
fn ProjCached::from_extended(p : ExtendedPoint) -> ProjCached {
  let y_plus_x = FieldElement::zero()
  let y_minus_x = FieldElement::zero()
  let t2d = FieldElement::zero()
  y_plus_x.set_add(p.y, p.x)
  y_minus_x.set_sub(p.y, p.x)
  t2d.set_mul(p.t, fe_d2)
  { y_plus_x, y_minus_x, z: p.z.clone(), t2d, }
}

///|
fn AffineCached::set_identity(self : AffineCached) -> Unit {
  self.y_plus_x.set_one()
  self.y_minus_x.set_one()
  self.t2d.set_zero()
}

///|
fn AffineCached::cmov_mask(
  self : AffineCached,
  src : AffineCached,
  mask : Int32,
) -> Unit {
  self.y_plus_x.cmov_mask(src.y_plus_x, mask)
  self.y_minus_x.cmov_mask(src.y_minus_x, mask)
  self.t2d.cmov_mask(src.t2d, mask)
}

///|
fn AffineCached::cneg_mask(self : AffineCached, mask : Int32) -> Unit {
  self.y_plus_x.cswap_mask(self.y_minus_x, mask)
  self.t2d.cneg_mask(mask)
}

///|
/// Scratch registers reused inside point-arithmetic hot loops to avoid heap
/// allocations per group operation.
priv struct PointScratch {
  a : FieldElement
  b : FieldElement
  c : FieldElement
  d : FieldElement
  e : FieldElement
  f : FieldElement
}

///|
fn PointScratch::new() -> PointScratch {
  {
    a: FieldElement::zero(),
    b: FieldElement::zero(),
    c: FieldElement::zero(),
    d: FieldElement::zero(),
    e: FieldElement::zero(),
    f: FieldElement::zero(),
  }
}

///|
/// Complete doubling `dst = 2 * p` (P2 -> P1xP1).
fn CompletedPoint::set_double(
  self : CompletedPoint,
  p : ProjectivePoint,
  s : PointScratch,
) -> Unit {
  s.a.set_square(p.x) // XX
  s.b.set_square(p.y) // YY
  s.c.set_square2(p.z) // 2*ZZ
  s.d.set_add(p.x, p.y)
  s.d.set_square(s.d) // (X+Y)^2
  self.y.set_add(s.b, s.a) // YY + XX
  self.z.set_sub(s.b, s.a) // YY - XX
  self.x.set_sub(s.d, self.y) // (X+Y)^2 - (YY+XX) = 2XY
  self.t.set_sub(s.c, self.z) // 2*ZZ - (YY - XX)
}

///|
/// Complete addition `dst = p + q` (P3 + AffineCached -> P1xP1).
fn CompletedPoint::set_add_affine(
  self : CompletedPoint,
  p : ExtendedPoint,
  q : AffineCached,
  s : PointScratch,
) -> Unit {
  s.a.set_add(p.y, p.x)
  s.b.set_sub(p.y, p.x)
  s.c.set_mul(s.a, q.y_plus_x) // PP
  s.d.set_mul(s.b, q.y_minus_x) // MM
  s.e.set_mul(p.t, q.t2d) // TT2d
  s.f.set_add(p.z, p.z) // 2*Z
  self.x.set_sub(s.c, s.d)
  self.y.set_add(s.c, s.d)
  self.z.set_add(s.f, s.e)
  self.t.set_sub(s.f, s.e)
}

///|
/// Complete subtraction `dst = p - q` (P3 - AffineCached -> P1xP1).
fn CompletedPoint::set_sub_affine(
  self : CompletedPoint,
  p : ExtendedPoint,
  q : AffineCached,
  s : PointScratch,
) -> Unit {
  s.a.set_add(p.y, p.x)
  s.b.set_sub(p.y, p.x)
  s.c.set_mul(s.a, q.y_minus_x)
  s.d.set_mul(s.b, q.y_plus_x)
  s.e.set_mul(p.t, q.t2d)
  s.f.set_add(p.z, p.z)
  self.x.set_sub(s.c, s.d)
  self.y.set_add(s.c, s.d)
  self.z.set_sub(s.f, s.e)
  self.t.set_add(s.f, s.e)
}

///|
/// Complete addition `dst = p + q` (P3 + ProjCached -> P1xP1).
fn CompletedPoint::set_add_proj(
  self : CompletedPoint,
  p : ExtendedPoint,
  q : ProjCached,
  s : PointScratch,
) -> Unit {
  s.a.set_add(p.y, p.x)
  s.b.set_sub(p.y, p.x)
  s.c.set_mul(s.a, q.y_plus_x)
  s.d.set_mul(s.b, q.y_minus_x)
  s.e.set_mul(p.t, q.t2d)
  s.f.set_mul(p.z, q.z)
  s.f.set_add(s.f, s.f)
  self.x.set_sub(s.c, s.d)
  self.y.set_add(s.c, s.d)
  self.z.set_add(s.f, s.e)
  self.t.set_sub(s.f, s.e)
}

///|
/// Complete subtraction `dst = p - q` (P3 - ProjCached -> P1xP1).
fn CompletedPoint::set_sub_proj(
  self : CompletedPoint,
  p : ExtendedPoint,
  q : ProjCached,
  s : PointScratch,
) -> Unit {
  s.a.set_add(p.y, p.x)
  s.b.set_sub(p.y, p.x)
  s.c.set_mul(s.a, q.y_minus_x)
  s.d.set_mul(s.b, q.y_plus_x)
  s.e.set_mul(p.t, q.t2d)
  s.f.set_mul(p.z, q.z)
  s.f.set_add(s.f, s.f)
  self.x.set_sub(s.c, s.d)
  self.y.set_add(s.c, s.d)
  self.z.set_sub(s.f, s.e)
  self.t.set_add(s.f, s.e)
}

///|
/// Canonical RFC 8032 §5.1.3 point decoding.
///
/// Rejects:
/// - input length != 32,
/// - non-canonical `y >= p = 2^255 - 19`,
/// - `y` not corresponding to a point on Edwards25519,
/// - non-canonical `x == 0` with sign bit `1`.
fn ExtendedPoint::from_bytes_canonical(src : BytesView) -> ExtendedPoint? {
  let y = match FieldElement::from_bytes_canonical(src) {
    Some(y) => y
    None => return None
  }
  let y2 = FieldElement::zero()
  let u = FieldElement::zero()
  let v = FieldElement::zero()
  let one = FieldElement::one()
  y2.set_square(y)
  u.set_sub(y2, one) // u = y^2 - 1
  v.set_mul(y2, fe_d)
  v.set_add(v, one) // v = d*y^2 + 1
  let (x, was_square) = FieldElement::sqrt_ratio(u, v)
  if was_square == 0 {
    return None
  }
  let sign = (src[31].to_int() >> 7) & 1
  if x.is_zero() == 1 && sign == 1 {
    return None
  }
  if sign == 1 {
    x.set_neg(x)
  }
  let t = FieldElement::zero()
  t.set_mul(x, y)
  Some({ x, y, z: FieldElement::one(), t, })
}

///|
/// Canonical RFC 8032 §5.1.2 32-byte point encoding.
fn ExtendedPoint::to_bytes(self : ExtendedPoint) -> Bytes {
  let z_inv = FieldElement::zero()
  let x = FieldElement::zero()
  let y = FieldElement::zero()
  z_inv.set_invert(self.z)
  x.set_mul(self.x, z_inv)
  y.set_mul(self.y, z_inv)
  let out = FixedArray::make(32, b'\x00')
  y.write_bytes(out)
  out[31] = (out[31].to_int() | (x.is_negative() << 7)).to_byte()
  out.unsafe_reinterpret_as_bytes()
}

///|
/// Canonical generator `B` of Edwards25519 (RFC 8032 §5.1).
let generator_bytes : Bytes = b"\x58\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66\x66"

///|
fn ExtendedPoint::generator() -> ExtendedPoint {
  match ExtendedPoint::from_bytes_canonical(generator_bytes) {
    Some(p) => p
    None => abort("ed25519: invalid generator point")
  }
}

///|
/// Convert a slice of `ExtendedPoint`s to `AffineCached` using Montgomery's
/// batch inversion trick (1 field inversion for the entire array).
fn batch_to_affine_cached(
  pts : FixedArray[ExtendedPoint],
) -> FixedArray[AffineCached] {
  let n = pts.length()
  let prefix = FixedArray::makei(n, fn(_i) { FieldElement::zero() })
  let acc = FieldElement::one()
  for i = 0; i < n; i = i + 1 {
    prefix[i].set(acc)
    acc.set_mul(acc, pts[i].z)
  }
  let inv_all = FieldElement::zero()
  inv_all.set_invert(acc)
  let out = FixedArray::makei(n, fn(_i) { AffineCached::identity() })
  let z_inv = FieldElement::zero()
  for i = n - 1; i >= 0; i = i - 1 {
    z_inv.set_mul(inv_all, prefix[i])
    inv_all.set_mul(inv_all, pts[i].z)
    let dst = out[i]
    dst.y_plus_x.set_add(pts[i].y, pts[i].x)
    dst.y_minus_x.set_sub(pts[i].y, pts[i].x)
    dst.t2d.set_mul(pts[i].t, fe_d2)
    dst.y_plus_x.set_mul(dst.y_plus_x, z_inv)
    dst.y_minus_x.set_mul(dst.y_minus_x, z_inv)
    dst.t2d.set_mul(dst.t2d, z_inv)
  }
  out
}

///|
priv struct TableCache {
  mut table : FixedArray[AffineCached]?
}

///|
/// Lazily initialized 32x8 constant-time basepoint table:
/// `table[i * 8 + (j - 1)] = j * 256^i * B` for `0 <= i < 32`, `1 <= j <= 8`.
let basepoint_table_cache : TableCache = { table: None, }

///|
fn get_basepoint_table() -> FixedArray[AffineCached] {
  match basepoint_table_cache.table {
    Some(tbl) => tbl
    None => {
      let pts = FixedArray::makei(256, fn(_i) { ExtendedPoint::identity() })
      let scratch = PointScratch::new()
      let tmp1 = CompletedPoint::identity()
      let tmp2 = ProjectivePoint::identity()
      let cur_base = ExtendedPoint::generator()
      for i = 0; i < 32; i = i + 1 {
        let base_cached = ProjCached::from_extended(cur_base)
        let acc = cur_base.clone()
        pts[i * 8] = acc.clone()
        for j = 1; j < 8; j = j + 1 {
          tmp1.set_add_proj(acc, base_cached, scratch)
          acc.set_from_completed(tmp1)
          pts[i * 8 + j] = acc.clone()
        }
        // Advance cur_base = 256 * cur_base via 8 doublings.
        if i < 31 {
          tmp2.set_from_extended(cur_base)
          for _d = 0; _d < 8; _d = _d + 1 {
            tmp1.set_double(tmp2, scratch)
            if _d < 7 {
              tmp2.set_from_completed(tmp1)
            } else {
              cur_base.set_from_completed(tmp1)
            }
          }
        }
      }
      let tbl = batch_to_affine_cached(pts)
      basepoint_table_cache.table = Some(tbl)
      tbl
    }
  }
}

///|
/// Lazily initialized 64-entry basepoint NAF-8 table for verification:
/// `table[j] = (2 * j + 1) * B` for `0 <= j < 64`.
let basepoint_naf8_cache : TableCache = { table: None, }

///|
fn get_basepoint_naf8_table() -> FixedArray[AffineCached] {
  match basepoint_naf8_cache.table {
    Some(tbl) => tbl
    None => {
      let pts = FixedArray::makei(64, fn(_i) { ExtendedPoint::identity() })
      let scratch = PointScratch::new()
      let tmp1 = CompletedPoint::identity()
      let tmp2 = ProjectivePoint::identity()
      let b = ExtendedPoint::generator()
      tmp2.set_from_extended(b)
      tmp1.set_double(tmp2, scratch)
      let b2 = ExtendedPoint::identity()
      b2.set_from_completed(tmp1)
      let b2_cached = ProjCached::from_extended(b2)
      let acc = b.clone()
      pts[0] = acc.clone()
      for j = 1; j < 64; j = j + 1 {
        tmp1.set_add_proj(acc, b2_cached, scratch)
        acc.set_from_completed(tmp1)
        pts[j] = acc.clone()
      }
      let tbl = batch_to_affine_cached(pts)
      basepoint_naf8_cache.table = Some(tbl)
      tbl
    }
  }
}

///|
/// Constant-time table selection: sets `dst = digit * (256^table_idx * B)`
/// where `-8 <= digit <= 8`, scanning all 8 entries with `@subtle` barriers.
fn select_basepoint_entry(
  dst : AffineCached,
  table : FixedArray[AffineCached],
  table_idx : Int32,
  digit : Int32,
) -> Unit {
  let sign = (digit >> 31) & 1
  let sign_mask = @subtle.constant_time_select(sign, -1, 0)
  let abs_digit = (digit + sign_mask) ^ sign_mask
  dst.set_identity()
  let base = table_idx * 8
  for j = 1; j <= 8; j = j + 1 {
    let cond = @subtle.constant_time_eq(abs_digit, j)
    let mask = @subtle.constant_time_select(cond, -1, 0)
    dst.cmov_mask(table[base + j - 1], mask)
  }
  dst.cneg_mask(sign_mask)
}

///|
/// Constant-time fixed-base scalar multiplication `[s]B` for canonical 32-byte
/// scalar `s < L`.
fn ExtendedPoint::scalar_base_mult(s : BytesView) -> ExtendedPoint {
  let table = get_basepoint_table()
  let digits = sc_signed_radix16(s)
  let v = ExtendedPoint::identity()
  let mult = AffineCached::identity()
  let tmp1 = CompletedPoint::identity()
  let tmp2 = ProjectivePoint::identity()
  let scratch = PointScratch::new()
  // Accumulate odd nibbles: sum_{k=0..31} d_{2k+1} * 256^k * B
  for i = 1; i < 64; i = i + 2 {
    select_basepoint_entry(mult, table, i >> 1, digits[i])
    tmp1.set_add_affine(v, mult, scratch)
    v.set_from_completed(tmp1)
  }
  // Multiply by 16 via 4 doublings.
  tmp2.set_from_extended(v)
  tmp1.set_double(tmp2, scratch)
  tmp2.set_from_completed(tmp1)
  tmp1.set_double(tmp2, scratch)
  tmp2.set_from_completed(tmp1)
  tmp1.set_double(tmp2, scratch)
  tmp2.set_from_completed(tmp1)
  tmp1.set_double(tmp2, scratch)
  v.set_from_completed(tmp1)
  // Accumulate even nibbles: sum_{k=0..31} d_{2k} * 256^k * B
  for i = 0; i < 64; i = i + 2 {
    select_basepoint_entry(mult, table, i >> 1, digits[i])
    tmp1.set_add_affine(v, mult, scratch)
    v.set_from_completed(tmp1)
  }
  v
}

///|
/// Variable-time double scalar multiplication `[a]A + [b]B` for Ed25519
/// signature verification (`a` and `b` are canonical 32-byte scalars `< L`).
fn ExtendedPoint::var_time_double_scalar_base_mult(
  a : BytesView,
  point_a : ExtendedPoint,
  b : BytesView,
) -> ExtendedPoint {
  let base_table = get_basepoint_naf8_table()
  let scratch = PointScratch::new()
  let tmp1 = CompletedPoint::identity()
  let tmp2 = ProjectivePoint::identity()
  // Build dynamic 8-entry NAF-5 table for A: [A, 3A, 5A, 7A, 9A, 11A, 13A, 15A].
  let a_table = FixedArray::makei(8, fn(_i) { ProjCached::identity() })
  a_table[0] = ProjCached::from_extended(point_a)
  tmp2.set_from_extended(point_a)
  tmp1.set_double(tmp2, scratch)
  let a2 = ExtendedPoint::identity()
  a2.set_from_completed(tmp1)
  let a2_cached = ProjCached::from_extended(a2)
  let acc = point_a.clone()
  for j = 1; j < 8; j = j + 1 {
    tmp1.set_add_proj(acc, a2_cached, scratch)
    acc.set_from_completed(tmp1)
    a_table[j] = ProjCached::from_extended(acc)
  }
  let a_naf = sc_naf(a, 5)
  let b_naf = sc_naf(b, 8)
  let mut i = 255
  while i >= 0 && a_naf[i] == 0 && b_naf[i] == 0 {
    i = i - 1
  }
  let v = ExtendedPoint::identity()
  tmp2.x.set_zero()
  tmp2.y.set_one()
  tmp2.z.set_one()
  while i >= 0 {
    tmp1.set_double(tmp2, scratch)
    let da = a_naf[i]
    if da > 0 {
      v.set_from_completed(tmp1)
      tmp1.set_add_proj(v, a_table[da >> 1], scratch)
    } else if da < 0 {
      v.set_from_completed(tmp1)
      tmp1.set_sub_proj(v, a_table[-da >> 1], scratch)
    }
    let db = b_naf[i]
    if db > 0 {
      v.set_from_completed(tmp1)
      tmp1.set_add_affine(v, base_table[db >> 1], scratch)
    } else if db < 0 {
      v.set_from_completed(tmp1)
      tmp1.set_sub_affine(v, base_table[-db >> 1], scratch)
    }
    tmp2.set_from_completed(tmp1)
    i = i - 1
  }
  v.set_from_projective(tmp2)
  v
}
