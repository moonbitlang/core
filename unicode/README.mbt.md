# Unicode

Unicode character classification and simple 1-to-1 case conversion/folding
following Unicode 15.0.0 (matching Go's `unicode` package).

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/unicode",
}
```

Classify characters by Unicode General Category and `White_Space` property:

```mbt check
///|
test "character classification" {
  inspect(@unicode.is_letter('A'), content="true")
  inspect(@unicode.is_letter('中'), content="true")
  inspect(@unicode.is_digit('٠'), content="true") // Arabic-Indic digit zero
  inspect(@unicode.is_number('Ⅻ'), content="true") // Roman numeral twelve
  inspect(@unicode.is_space('\u{3000}'), content="true") // Ideographic space
  inspect(@unicode.is_upper('Σ'), content="true")
  inspect(@unicode.is_lower('ß'), content="true")
  inspect(@unicode.is_title('ǅ'), content="true")
  inspect(@unicode.is_punct('。'), content="true")
  inspect(@unicode.is_symbol('€'), content="true")
  inspect(@unicode.is_mark('\u{0301}'), content="true") // Combining acute accent
  inspect(@unicode.is_control('\u{0085}'), content="true") // NEL
  inspect(@unicode.is_graphic('\u{00A0}'), content="true") // NBSP
  inspect(@unicode.is_print('\u{00A0}'), content="false")
}
```

Perform simple 1-to-1 case conversion and cycle through case-folding orbits:

```mbt check
///|
test "case mapping and simple folding" {
  inspect(@unicode.to_upper('µ'), content="Μ")
  inspect(@unicode.to_upper('ÿ'), content="Ÿ")
  inspect(@unicode.to_lower('Σ'), content="σ")
  inspect(@unicode.to_title('ǆ'), content="ǅ")
  inspect(@unicode.simple_fold('K'), content="k")
  inspect(@unicode.simple_fold('k'), content="K") // Kelvin sign U+212A
  inspect(@unicode.simple_fold('K'), content="K")
  inspect(@unicode.simple_fold('S'), content="s")
  inspect(@unicode.simple_fold('s'), content="ſ") // Latin small letter long s U+017F
  inspect(@unicode.simple_fold('ſ'), content="S")
}
```

## Notes

- **Unicode version:** Tables match Unicode 15.0.0 (identical to Go 1.26.5's
  `unicode` package).
- **Simple case mapping:** `to_upper`, `to_lower`, `to_title`, and `simple_fold`
  implement Unicode's 1-to-1 simple mappings (for example, `to_upper('ß')`
  returns `'ß'`, whereas `simple_fold('ß')` returns `'ẞ'`).
- **Printable vs. Graphic:** `is_graphic` covers categories `L`, `M`, `N`, `P`,
  `S`, and `Zs`; `is_print` covers `L`, `M`, `N`, `P`, `S`, and ASCII space
  `U+0020` only (so `U+00A0` NBSP is graphic but not printable).
