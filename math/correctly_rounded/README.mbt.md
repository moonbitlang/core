# `correctly_rounded`

Elementary functions that are correctly rounded: each returns the double
nearest the exact mathematical value. That result is defined by the
mathematics alone, so it is the same on every backend and platform, and the
same as any other correctly rounded implementation's (such as llvm-libc's or
CORE-MATH's).

`@math` has the same functions, faster, but their last bit depends on the
function and the backend: the C library's sin and cos on native, fdlibm
elsewhere, and the host's `Math` on JavaScript. Use this
package when results must not depend on where the program runs, for
instance in snapshot tests or to reproduce another correctly rounded
implementation's output.

It provides `sin`, `cos`, `tan`, `asin`, `acos`, `atan` and `atan2`.

```mbt check
///|
test {
  inspect(@correctly_rounded.sin(1.0), content="0.8414709848078965")
  inspect(@correctly_rounded.cos(1.0e22), content="0.523214785395139")
  inspect(@correctly_rounded.tan(1.0), content="1.5574077246549023")
  inspect(@correctly_rounded.acos(-0.7), content="2.3461938234056494")
  inspect(@correctly_rounded.atan(-0.5), content="-0.4636476090008061")
  inspect(@correctly_rounded.atan2(1.0, -2.0), content="2.677945044588987")
}
```

Each function evaluates the result in double-double arithmetic with a bound
on its error, and rounds it if every value within the bound rounds the same
way. Otherwise, for about one argument in a few million, it evaluates the
result again with big integers.
