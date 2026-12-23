# BigInt Package Documentation

This package provides arbitrary-precision integer arithmetic through the `BigInt` type. BigInt supports integers whose size is limited by available memory, for computations where fixed-width integer types are insufficient.

## Creating BigInt Values

There are several ways to create BigInt values:

```mbt check
///|
test "creating bigint values" {
  // From integer literals with 'N' suffix
  let big1 = 12345678901234567890N
  inspect(big1, content="12345678901234567890")

  // From regular integers
  let big2 = @bigint.BigInt(42)
  inspect(big2, content="42")

  // From Int64 values
  let big3 = @bigint.BigInt::from_int64(Int64(9223372036854775807))
  inspect(big3, content="9223372036854775807")

  // From strings
  let big4 = @string.parse_bigint("123456789012345678901234567890")
  inspect(big4, content="123456789012345678901234567890")

  // From hexadecimal strings
  let big5 = @string.parse_bigint("1a2b3c4d5e6f", radix=16)
  inspect(big5, content="28772997619311")
}
```

## Basic Arithmetic Operations

BigInt supports all standard arithmetic operations:

```mbt check
///|
test "arithmetic operations" {
  let a = @bigint.BigInt(123456789012345678901234567890)
  let b = @bigint.BigInt(987654321098765432109876543210)

  // Addition
  let sum = a + b
  inspect(sum, content="1111111110111111111011111111100")

  // Subtraction
  let diff = b - a
  inspect(diff, content="864197532086419753208641975320")

  // Multiplication
  let product = @bigint.BigInt(123) * BigInt(456)
  inspect(product, content="56088")

  // Division
  let quotient = @bigint.BigInt(1000) / BigInt(7)
  inspect(quotient, content="142")

  // Modulo
  let remainder = @bigint.BigInt(1000) % BigInt(7)
  inspect(remainder, content="6")

  // Negation
  let neg = -a
  inspect(neg, content="-123456789012345678901234567890")
}
```

## Comparison Operations

Compare BigInt values with each other and with regular integers. `BigInt::compare` and the `compare_int`, `compare_int64`, `compare_uint`, and `compare_uint64` helpers are guaranteed to return `-1`, `0`, or `1` across all backends:

```mbt check
///|
test "comparisons" {
  let big = @bigint.BigInt(12345)
  let small = @bigint.BigInt(123)

  // BigInt to BigInt comparison
  inspect(big > small, content="true")
  inspect(big == small, content="false")
  inspect(small < big, content="true")

  // BigInt to Int comparison
  inspect(big.equal_int(12345), content="true")
  inspect(big.compare_int(12345), content="0")
  inspect(big.compare_int(1000), content="1") // greater than
  inspect(small.compare_int(200), content="-1") // less than

  // BigInt to Int64 comparison
  let big64 = @bigint.BigInt::from_int64(Int64(9223372036854775807))
  inspect(big64.equal_int64(Int64(9223372036854775807)), content="true")
}
```

## Bitwise Operations

BigInt supports bitwise operations for bit manipulation:

```mbt check
///|
test "bitwise operations" {
  let a = @bigint.BigInt(0b11110000) // 240 in decimal
  let b = @bigint.BigInt(0b10101010) // 170 in decimal

  // Bitwise AND
  let and_result = a & b
  inspect(and_result, content="160") // 0b10100000

  // Bitwise OR
  let or_result = a | b
  inspect(or_result, content="250") // 0b11111010

  // Bitwise XOR
  let xor_result = a ^ b
  inspect(xor_result, content="90") // 0b01011010

  // Bit length
  let big_num = @bigint.BigInt(255)
  inspect(big_num.bit_length(), content="8")

  // Count trailing zeros
  let with_zeros = @bigint.BigInt(1000) // Has trailing zeros in binary
  let ctz = with_zeros.ctz()
  inspect(ctz >= 0, content="true")
}
```

## Power and Modular Arithmetic

BigInt provides efficient power and modular exponentiation:

```mbt check
///|
test "power operations" {
  // Basic power
  let base = @bigint.BigInt(2)
  let exponent = @bigint.BigInt(10)
  let power = base.pow(exponent)
  inspect(power, content="1024")

  // Modular exponentiation (useful for cryptography)
  let base2 = @bigint.BigInt(3)
  let exp2 = @bigint.BigInt(5)
  let modulus = @bigint.BigInt(7)
  let mod_power = base2.pow(exp2, modulus~)
  inspect(mod_power, content="5") // (3^5) % 7 = 243 % 7 = 5

  // Large modular exponentiation (optimized for speed)
  let large_base = @bigint.BigInt(123)
  let large_exp = @bigint.BigInt(20)
  let large_mod = @bigint.BigInt(1000007)
  let result = large_base.pow(large_exp, modulus=large_mod)
  inspect(result, content="378446") // (123^20) % 1000007
}
```

## String and Hexadecimal Conversion

Convert BigInt to and from various string representations:

```mbt check
///|
test "string conversions" {
  let big = @bigint.BigInt(255)

  // Decimal string
  let decimal = big.to_string()
  inspect(decimal, content="255")

  // Hexadecimal (lowercase)
  let hex = big.to_string(radix=16)
  inspect(hex, content="ff")

  // Parse from hex (base=16)
  let from_radix16 = @string.parse_bigint("deadbeef", radix=16)
  inspect(from_radix16, content="3735928559")

  // Round-trip conversion
  let original = @bigint.BigInt(98765432109876543210)
  let as_string = original.to_string()
  let parsed_back = @string.parse_bigint(as_string)
  inspect(original == parsed_back, content="true")
}
```

## Byte Array Conversion

Convert BigInt to and from byte arrays:

```mbt check
///|
test "byte conversions" {
  let big = @bigint.BigInt(0x123456789abcdef)

  // Convert to bytes
  let bytes = big.to_octets()
  inspect(bytes.length() > 0, content="true")

  // Convert from bytes (positive number)
  let from_bytes = @bigint.BigInt::from_octets(bytes)
  inspect(from_bytes == big, content="true")

  // Convert with specific length
  let fixed_length = @bigint.BigInt(255).to_octets(length=4)
  inspect(fixed_length.length(), content="4")

  // Negative numbers
  // let negative = -big
  // let neg_bytes = negative.to_octets()
  // to_octets does not accept negative numbers
  // let neg_from_bytes = @bigint.BigInt::from_octets(neg_bytes, signum=-1)
  // inspect(neg_from_bytes == negative, content="true")
}
```

## Type Conversions

Convert BigInt to standard integer types:

```mbt check
///|
test "type conversions" {
  let big = @bigint.BigInt(12345)

  // To Int (truncates if too large)
  let as_int = big.to_int()
  inspect(as_int, content="12345")

  // To Int64
  let as_int64 = big.to_int64()
  inspect(as_int64, content="12345")

  // To UInt
  let as_uint = big.to_uint()
  inspect(as_uint, content="12345")

  // To smaller types
  let small = @bigint.BigInt(255)
  let as_int16 = small.to_int16()
  inspect(as_int16, content="255")
  let as_uint16 = small.to_uint16()
  inspect(as_uint16, content="255")
}
```

## JSON Serialization

BigInt values can be serialized to and from JSON:

```mbt check
///|
test "json serialization" {
  let big = @bigint.BigInt(12345678901234567890)

  // Convert to JSON (as string to preserve precision)
  let json = Json(big)
  @debug.debug_inspect(json, content="String(\"12345678901234567890\")")

  // Large numbers that exceed JavaScript's safe integer range
  let very_big = @bigint.BigInt(123456789012345678901234567890)
  let big_json = Json(very_big)
  @debug.debug_inspect(
    big_json,
    content="String(\"123456789012345678901234567890\")",
  )
}
```

## Utility Functions

Check properties of BigInt values:

```mbt check
///|
test "utility functions" {
  let zero = @bigint.BigInt(0)
  let positive = @bigint.BigInt(42)
  let negative = @bigint.BigInt(-42)

  // Check if zero
  inspect(zero.is_zero(), content="true")
  inspect(positive.is_zero(), content="false")

  // Sign testing through comparison
  inspect(positive > zero, content="true")
  inspect(negative < zero, content="true")
  inspect(zero == zero, content="true")
}
```

## Use Cases and Applications

BigInt is particularly useful for:

1. **Number theory**: Modular arithmetic and prime number calculations
2. **Mathematical computations**: Factorial calculations, Fibonacci sequences, prime number testing
3. **Financial calculations**: High-precision monetary computations
4. **Scientific computing**: Large integer calculations in physics and chemistry
5. **Data processing**: Handling large numeric IDs and checksums

## Performance Considerations

- BigInt operations are slower than regular integer operations due to arbitrary precision
- Addition and subtraction are generally fast
- Multiplication and division become slower with larger numbers
- Modular exponentiation reduces intermediate values modulo the supplied modulus
- Arithmetic is variable-time; the package does not provide constant-time operations for secret values
- String conversions can be expensive for very large numbers

## Best Practices

1. **Use regular integers when possible**: Only use BigInt when you need arbitrary precision
2. **Cache string representations**: If you need to display the same BigInt multiple times
3. **Use modular arithmetic**: Supply a modulus when only the modular result is needed
4. **Be careful with conversions**: Converting very large BigInt to regular integers will truncate
5. **Consider memory usage**: Very large BigInt values consume more memory
