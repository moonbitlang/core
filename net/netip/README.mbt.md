# net/netip

Pure-value IPv4/IPv6 addresses (`Addr`), address-port pairs (`AddrPort`), and
CIDR prefixes (`Prefix`), following RFC 4291, RFC 5952, and Go's `net/netip`
semantics. Works across all MoonBit targets (Native, Wasm, Wasm-GC, JS) without
OS socket dependencies.

Import the package in `moon.pkg`:

```moon.pkg
import {
  "moonbitlang/core/net/netip",
}
```

Parse, inspect, and format IPv4 and IPv6 addresses:

```mbt check
///|
test "parse and format addresses" {
  let v4 = @netip.Addr::parse("192.0.2.1")
  inspect(v4, content="192.0.2.1")
  inspect(v4.is_v4(), content="true")
  inspect(v4.to_bytes(), content="b\"\\xc0\\x00\\x02\\x01\"")

  let v6 = @netip.Addr::parse("2001:0db8:0000:0000:0000:0000:0000:0001")
  inspect(v6, content="2001:db8::1")
  inspect(v6.is_v6(), content="true")

  let zoned = @netip.Addr::parse("fe80::1%eth0")
  inspect(zoned.zone(), content="eth0")
  inspect(zoned, content="fe80::1%eth0")
}
```

Work with `AddrPort` and CIDR `Prefix` containment and overlap checks:

```mbt check
///|
test "addr_port and prefix operations" {
  let ep = @netip.AddrPort::parse("[2001:db8::1]:443")
  inspect(ep.addr(), content="2001:db8::1")
  inspect(ep.port(), content="443")
  inspect(ep, content="[2001:db8::1]:443")

  let net = @netip.Prefix::parse("192.168.1.42/24")
  inspect(net.masked(), content="192.168.1.0/24")
  inspect(net.contains(@netip.Addr::parse("192.168.1.99")), content="true")
  inspect(net.contains(@netip.Addr::parse("192.168.2.1")), content="false")
  inspect(
    net.overlaps(@netip.Prefix::parse("192.168.1.128/25")),
    content="true",
  )
}
```

## Notes and Edge Cases

- **Strict IPv4 parsing:** Dotted-decimal octets reject leading zeros
  (`"01.2.3.4"` raises `ParseError`) and IPv4 addresses cannot carry `%zone`.
- **Canonical RFC 5952 IPv6 formatting:** Lowercase hex without leading zeros;
  compresses the longest contiguous run of two or more zero 16-bit groups (ties
  broken leftmost) and never compresses a single zero group.
- **IPv4-mapped IPv6 (`::ffff:0:0/96`):** Preserved as IPv6 (`is_v6() == true`,
  `is_v4() == false`) and formatted as `::ffff:a.b.c.d` (including
  `::ffff:0.0.0.0` for `::ffff:0:0`). Classification helpers (`is_loopback`,
  `is_private`, `is_multicast`) match Go `net/netip` by unmapping IPv4-mapped
  IPv6 addresses, while `is_unspecified` matches only `0.0.0.0` and unzoned `::`.
- **Zones and prefixes:** `Prefix::parse` rejects IPv6 zones and leading zeros
  in prefix lengths (`"/08"`). `Prefix::Prefix(addr, bits)` strips any zone on
  `addr` and keeps host bits intact (call `masked()` to zero host bits). Zoned
  addresses never match `Prefix::contains`.
- **Bracket rules for `AddrPort`:** IPv6 addresses must be enclosed in square
  brackets (`"[::1]:443"`), and IPv4 addresses must not be bracketed.
