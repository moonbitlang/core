# Complex Numbers (`math/complex`)

Double-precision complex numbers (`Complex`) and elementary mathematical
functions following IEEE-754 and C99 Annex G special-value and branch-cut
semantics.

`Complex` is re-exported by `moonbitlang/core/prelude`, so it is available
without an explicit import in standard packages. To import this package
explicitly in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/math",
  "moonbitlang/core/math/complex",
}
```

## Arithmetic and Polar Conversion

```mbt check
///|
test "arithmetic and polar" {
  let a = @complex.Complex(3.0, 4.0)
  let b : @complex.Complex = { re: 1.0, im: -2.0, }
  inspect(a + b, content="(4+2i)")
  inspect(a - b, content="(2+6i)")
  inspect(a * b, content="(11-2i)")
  inspect(a / b, content="(-1+2i)")
  inspect(a.conj(), content="(3-4i)")
  inspect(a.abs(), content="5")
  let (r, theta) = a.to_polar()
  let rebuilt = @complex.Complex::from_polar(r~, theta~)
  assert_true((rebuilt.re - a.re).abs() < 1.0e-12)
  assert_true((rebuilt.im - a.im).abs() < 1.0e-12)
}
```

## Elementary Functions

```mbt check
///|
test "elementary functions" {
  let z = @complex.Complex(0.0, @math.PI)
  let e_i_pi = z.exp()
  assert_true((e_i_pi.re + 1.0).abs() < 1.0e-15)
  assert_true(e_i_pi.im.abs() < 1.0e-15)

  let root = @complex.Complex(-1.0, 0.0).sqrt()
  inspect(root, content="(0+1i)")

  let w = @complex.Complex(1.0, 2.0)
  let roundtrip = w.sin().asin()
  assert_true((roundtrip.re - w.re).abs() < 1.0e-12)
  assert_true((roundtrip.im - w.im).abs() < 1.0e-12)
}
```

## Notes on Special Values

- **`is_finite` / `is_inf` / `is_nan`:** Following C99 Annex G and Go's
  `math/cmplx`, any complex value with an infinite component is classified as
  infinite (`is_inf() == true`, `is_nan() == false`), even if the other
  component is `NaN`. `is_finite()` holds when both components are finite.
- **C99 Annex G conformance:** `mul` and `div` implement C99 Annex G §G.5.1
  `Inf`/`NaN` recovery and scaling to avoid spurious overflow and underflow.
  Elementary functions (`sqrt`, `ln`, `exp`, `sin`, `cos`, `tan`, `sinh`,
  `cosh`, `tanh`, `asin`, `acos`, `atan`, `asinh`, `acosh`, `atanh`) follow C99
  Annex G branch cuts and signed-zero symmetries.
- **`pow`:** Follows Go's `math/cmplx.Pow` polar semantics on `0^y` (e.g.,
  `0^0 == 0^i == 1`) and non-finite inputs.
- **Equality & Formatting:** `Eq` is componentwise IEEE-754 equality (so
  `NaN != NaN` and `-0.0 == 0.0`). `Show` renders `Complex` as `(re+imi)` or
  `(re-imi)` via `Double::to_string`, so `-0.0` formats as `0`.
