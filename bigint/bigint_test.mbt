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
test "neg" {
  let a = @bigint.BigInt::from_int64(Int64(123456789012345678))
  let b = -a
  inspect(b.to_string(), content="-123456789012345678")
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = -a
  inspect(
    b.to_string(),
    content="-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = -a
  inspect(
    b.to_string(),
    content="123456789012345678123456789012345678123456789012345678123456789012345678",
  )
}

///|
test "bit_length zero" {
  let zero = @bigint.BigInt(0)
  inspect(zero.bit_length(), content="0")
}

///|
test "bit_length negative non_power_of_two" {
  let value = @bigint.BigInt(1) + (BigInt(1) << 33) + (BigInt(1) << 70)
  let neg = -value
  inspect(neg.bit_length(), content="71")
}

///|
test "int64 comparison helpers" {
  let one = @bigint.BigInt(1)
  inspect(one.equal_int64(Int64(1)), content="true")
  inspect(one.compare_int64(Int64(1)), content="0")
  let neg_one = @bigint.BigInt(-1)
  inspect(neg_one.equal_int64(Int64(-1)), content="true")
  inspect(neg_one.compare_int64(Int64(1)), content="-1")
  let overflow = @bigint.BigInt(9223372036854775808)
  inspect(overflow.equal_int64(Int64(0)), content="false")
}

///|
test "to_octets pads larger length" {
  let n = @bigint.parse_bigint("010203", base=16)
  inspect(n.to_octets(length=5), content="b\"\\x00\\x00\\x01\\x02\\x03\"")
}

///|
test "from_octets treats empty input as zero" {
  inspect(@bigint.BigInt::from_octets(b""), content="0")
  inspect(@bigint.BigInt::from_octets(b"", signum=0), content="0")
  inspect(@bigint.BigInt::from_octets(b"", signum=-1), content="0")
}

///|
test "add" {
  let a = @bigint.BigInt::from_int64(Int64(123456789012345678))
  let b = @bigint.BigInt::from_int64(Int64(987654321098765432))
  let c = a + b
  inspect(c.to_string(), content="1111111110111111110")
  let a = @bigint.parse_bigint("123456789012345678123456789012345678")
  let b = @bigint.parse_bigint("9876543210987654329876543210987654321241243")
  let c = a + b
  inspect(c.to_string(), content="9876543334444443342222221334444443333586921")
  let a = @bigint.parse_bigint(
    "-345678987654356798765467898765456789098764567890987655678",
  )
  let b = @bigint.parse_bigint("76678908909876567890987656789098789")
  let c = a + b
  inspect(
    c.to_string(),
    content="-345678987654356798765391219856546912530873580234198556889",
  )
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "-5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a + b
  inspect(
    c.to_string(),
    content="-123456794480236665780245887778024588000245887779444446014444446903333367",
  )
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "-5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a + b
  inspect(
    c.to_string(),
    content="123456783544454690466667690246666768246667690245246910232469131121357989",
  )
  let a = @bigint.parse_bigint("123456789012345678123456789012345678123456789")
  let b = @bigint.parse_bigint(
    "98765432109876543298765432109876543298765432112341241213125125",
  )
  let c = a + b
  let d = b + a
  inspect(
    c.to_string(),
    content="98765432109876543422222221122222221422222221124686919336581914",
  )
  inspect(
    d.to_string(),
    content="98765432109876543422222221122222221422222221124686919336581914",
  )
  let a = @bigint.parse_bigint("1")
  let b = @bigint.parse_bigint("1")
  let c = a + b
  inspect(c.to_string(), content="2")

  // case where a < b
  let a = @bigint.BigInt::from_int64(123456789012345678)
  let b = @bigint.BigInt::from_int64(876543210987654321)
  inspect(a + b, content="999999999999999999")
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "876543210987654321876543210987654321876543210987654321876543210987654321",
  )
  inspect(
    a + b,
    content="999999999999999999999999999999999999999999999999999999999999999999999999",
  )
  inspect(@bigint.BigInt(-1) + BigInt(1), content="0")
  inspect(@bigint.BigInt(1) + BigInt(-1), content="0")
  inspect(@bigint.BigInt(-11) + BigInt(11), content="0")
  inspect(@bigint.BigInt(11) + BigInt(-11), content="0")
}

///|
test "sub" {
  let a = @bigint.BigInt::from_int64(Int64(987654321098765432))
  let b = @bigint.BigInt::from_int64(Int64(123456789012345678))
  let c = a - b
  inspect(c.to_string(), content="864197532086419754")
  let c = b - a
  inspect(c.to_string(), content="-864197532086419754")
  let a = @bigint.parse_bigint("987654321098765432987654321098765432")
  let b = @bigint.parse_bigint("123456789012345678123456789012345678")
  let c = a - b
  inspect(c.to_string(), content="864197532086419754864197532086419754")
  let c = b - a
  inspect(c.to_string(), content="-864197532086419754864197532086419754")
  let a = @bigint.parse_bigint("-123456789012345678123456789012345678")
  let b = @bigint.parse_bigint("-987654321098765432987654321098765432")
  let c = a - b
  inspect(c.to_string(), content="864197532086419754864197532086419754")
  let c = b - a
  inspect(c.to_string(), content="-864197532086419754864197532086419754")
  let a = @bigint.parse_bigint("123456789012345678123456789012345678233")
  let b = @bigint.parse_bigint("-987654321098765432987654321098765432")
  let c = a - b
  inspect(c.to_string(), content="124444443333444443556444443333444443665")
  let a = @bigint.parse_bigint("-123456789012345678123456789012345678233")
  let b = @bigint.parse_bigint("987654321098765432987654321098765432")
  let c = a - b
  inspect(c.to_string(), content="-124444443333444443556444443333444443665")
  let a = @bigint.parse_bigint("123456789012345678123456789012345678233")
  let b = @bigint.parse_bigint("987")
  let c = a - b
  inspect(c.to_string(), content="123456789012345678123456789012345677246")

  // case where a < b
  let a = @bigint.BigInt::from_int64(123456789012345678)
  let b = @bigint.BigInt::from_int64(876543210987654321)
  inspect(a - b, content="-753086421975308643")
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "876543210987654321876543210987654321876543210987654321876543210987654321",
  )
  inspect(
    a - b,
    content="-753086421975308643753086421975308643753086421975308643753086421975308643",
  )
}

///|
test "mul" {
  let a = @bigint.BigInt::from_int64(Int64(987654321098765432))
  let b = @bigint.BigInt::from_int64(Int64(123456789012345678))
  let c = a * b
  inspect(c.to_string(), content="121932631137021794322511812221002896")
  let b = @bigint.BigInt(0)
  let c = a * b
  inspect(c.to_string(), content="0")
  let a = @bigint.parse_bigint("987654321098765432987654321098765432")
  let b = @bigint.parse_bigint("123456789012345678123456789012345678")
  let c = a * b
  inspect(
    c.to_string(),
    content="121932631137021794566377074495046484766956255579027586322511812221002896",
  )
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a * b
  inspect(
    c.to_string(),
    content="-675048264005650638331575538351330675368295268968297112032725993817064025468035871811413387811508597465733350774788866848766914110358142",
  )
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let c = a * b
  inspect(
    c.to_string(),
    content="15241578753238836558451457271757357101661335790275877644871214308794398188081092827312918731290971345831439274500849864349959817710728382868480360920606901387000904130485419905521447340363938424041990550242456942562533760120975461083076969999493979603620179878012498124163389756531016644691358056296296328691358056296296328691358056296296328691358056296296328691358056296296328691358056296296328691358056296296328691358056296296328676116477543057492132906599024538971589696720506020451046486841987501930503276963468983409960067084950464889416857206431946368873647327913427848330437449394909327787227570876390807244017692357872286700807813839353766157597935320835245614388056802316725071178178283798204527968299765279684",
  )
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "1234567890123456781234567890123456781234567890123456712345678901234567812345678901234567812345678901234567123456789012345678123456789012345678123456789012345671234567890123456781234567890123456781234567890123456778123456789012345678123456789012345677812345678901234567812345678901234567",
  )
  let c = a * b
  inspect(
    c.to_string(),
    content="152415787532388365584514572717573571016613357902758767943911109891785022264898961743637076585886813595489045858864333485751589068742852004272132278621370522791825008396569425417257107181754610622689205966939795827737216965321140148280426843839658668785227943677793100839548931529644952793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793580330296296378793427914508763990427995815723578805222563716938393620025636419186404593771315431334552741716994443482700889747721465962810627204511587444292106661301708925773586968571933726870961536473148541685756104374363356500551056363364975156230513153486456637710008352386618503277954031398766651426",
  )

  // cases where a < b
  let a = @bigint.BigInt::from_int64(123456789012345678)
  let b = @bigint.BigInt::from_int64(876543210987654321)
  inspect(a * b, content="108215210259106841348574911222374638")
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "876543210987654321876543210987654321876543210987654321876543210987654321",
  )
  inspect(
    a * b,
    content="108215210259106841565005331740588321021795453222069800478585574703551279718945275666819076262155154185337596805365032703856117348574911222374638",
  )
}

///|
test "mul by single-limb scalar" {
  // boundary cases for the (n-limb) x (1-limb) fast path; on the js
  // backend these go through the native BigInt, which doubles as a
  // cross-backend oracle
  let max_limb = @bigint.BigInt(4294967295) // 2^32 - 1
  inspect(max_limb * max_limb, content="18446744065119617025")
  let a = (@bigint.BigInt(1) << 96) - BigInt(1)
  inspect(a * max_limb, content="340282366841710300949110269833929293825")
  inspect(max_limb * a, content="340282366841710300949110269833929293825")
  inspect((@bigint.BigInt(1) << 64) * BigInt(2), content="36893488147419103232")
  inspect(a * -max_limb, content="-340282366841710300949110269833929293825")
  inspect(-a * max_limb, content="-340282366841710300949110269833929293825")
  inspect(-a * -max_limb, content="340282366841710300949110269833929293825")
}

///|
test "div" {
  let a = @bigint.BigInt::from_int64(Int64(987654321098765432))
  let b = @bigint.BigInt::from_int64(Int64(123456789012345678))
  let c = a / b
  inspect(c.to_string(), content="8")
  let c = a % b
  inspect(c.to_string(), content="9000000008")
  let a = @bigint.parse_bigint("987654321098765432987654321098765432")
  let b = @bigint.parse_bigint("123456789012345678123456789012345678")
  let c = a / b
  inspect(c.to_string(), content="8")
  let c = a % b
  inspect(c.to_string(), content="9000000008000000009000000008")
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "-5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a / b
  inspect(c.to_string(), content="22578502")
  let c = a % b
  inspect(
    c.to_string(),
    content="-1411754890143397710214334775703365651947321477507789807694283800",
  )
  let a = @bigint.parse_bigint(
    "12421645375698213532453474567345623538756734578959876125298763582362",
  )
  let b = @bigint.parse_bigint(
    "-5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a / b
  inspect(c.to_string(), content="-2271")
  let c = a % b
  inspect(
    c.to_string(),
    content="4064942729645489156617763015435495456653277079443154228330540643",
  )
  let a = @bigint.parse_bigint(
    "559480073748030317374803031737502937374948313029373748143063751326169",
  )
  let b = @bigint.parse_bigint(
    "5467890987656789098765678909876789098767098767890987657890987689",
  )
  let c = a / b
  inspect(c.to_string(), content="102321")
  let c = a % b
  inspect(c.to_string(), content="0")
  let c = b / a
  inspect(c.to_string(), content="0")
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "98765432109876543298765432109876543298765432112341241213125125",
  )
  let c = a / b
  inspect(c.to_string(), content="-1249999988")
  let c = a % b
  inspect(
    c.to_string(),
    content="-60185184318518518460185184318518518457104311955145277319847178",
  )
  let b = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let c = a / b
  inspect(c.to_string(), content="-1")
  let c = a % b
  inspect(c.to_string(), content="0")
  let b = @bigint.BigInt(42)
  let c = a / b
  inspect(
    c.to_string(),
    content="-2939447357436801860082304500293944717225161643151087574368018786008230",
  )
  let c = a % b
  inspect(c.to_string(), content="-18")
  let a = @bigint.parse_bigint(
    "192840512535448761530339373212972361809285001825938158026158292411480026580386667968523131569543343891463401449181505398836",
  )
  let b = @bigint.parse_bigint(
    "53114991887765067119604462397623222751521283658033792",
  )
  let c = a / b
  inspect(
    c.to_string(),
    content="3630623025283172274355511610456320508397929760764978568884844414130904",
  )
  let a = @bigint.parse_bigint("65535232222222222222222222222")
  let b = @bigint.parse_bigint("1")
  let c = a / b
  inspect(c.to_string(), content="65535232222222222222222222222")
  let c = a % b
  inspect(c.to_string(), content="0")

  // case where a < b
  let a = @bigint.BigInt::from_int64(123456789012345678)
  let b = @bigint.BigInt::from_int64(876543210987654321)
  inspect(a / b, content="0")
  inspect(a % b, content="123456789012345678")
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let b = @bigint.parse_bigint(
    "876543210987654321876543210987654321876543210987654321876543210987654321",
  )
  inspect(a / b, content="0")
  inspect(
    a % b,
    content="123456789012345678123456789012345678123456789012345678123456789012345678",
  )
}

///|
test "shl" {
  let a = @bigint.BigInt::from_int64(1234567890123456789)
  let b = a << 1
  inspect(b.to_string(), content="2469135780246913578")
  let c = a << 64
  inspect(c.to_string(), content="22773757910726981402256170801141121024")
  let a = @bigint.BigInt(0)
  let b = a << 1
  inspect(b.to_string(), content="0")
}

///|
test "shr" {
  let a = @bigint.BigInt::from_int64(Int64(1234567890123456789))
  let b = a >> 1
  inspect(b.to_string(), content="617283945061728394")
  let c = a >> 64
  inspect(c.to_string(), content="0")
  let a = @bigint.BigInt::from_int64(Int64(-1234567890123456789))
  let b = a >> 1
  inspect(b.to_string(), content="-617283945061728395")
  let c = a >> 64
  inspect(c.to_string(), content="-1")
  assert_eq(
    @bigint.BigInt::from_int64(Int64(0b1111_1111)) >> 4,
    @bigint.BigInt::from_int64(Int64(0b1111)),
  )
  assert_eq(
    @bigint.BigInt::from_int64(Int64(0b1111_1111)) >> 24,
    @bigint.BigInt::from_int64(0),
  )
  assert_eq(
    @bigint.BigInt::from_int64(Int64(0b1111_1111)) >> 44,
    @bigint.BigInt::from_int64(0),
  )
}

///|
test "shr_negative_floor_division" {
  // -(2^32 + 1) >> 32 should be -2 (floor division)
  assert_eq(@bigint.BigInt(-4294967297) >> 32, BigInt(-2))
  // -(2^32) >> 32 should be -1 (exact division)
  assert_eq(@bigint.BigInt(-4294967296) >> 32, BigInt(-1))
  // -(2^33 + 1) >> 33 should be -2
  assert_eq(@bigint.BigInt(-8589934593) >> 33, BigInt(-2))
  // -(2^16 + 1) >> 16 should be -2
  assert_eq(@bigint.BigInt(-65537) >> 16, BigInt(-2))
}

///|
test "decimal_string" {
  let a = @bigint.parse_bigint("0")
  inspect(a.to_string(), content="0")
  let a = @bigint.parse_bigint("123")
  inspect(a.to_string(), content="123")
  assert_eq(a, @bigint.BigInt::from_int64(Int64(123)))
  let a = @bigint.parse_bigint("1234567890123456789")
  inspect(a.to_string(), content="1234567890123456789")
  let b = @bigint.parse_bigint("-1234567890")
  inspect(b.to_string(), content="-1234567890")
  assert_eq(a, @bigint.BigInt::from_int64(Int64(1234567890123456789)))
  let str = "12345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812"
  let a = @bigint.parse_bigint(str)
  inspect(a.to_string(), content=str)
  let a = @bigint.BigInt::from_int64(Int64(1234567890123456789))
  inspect(a.to_string(), content="1234567890123456789")
  let b = @bigint.BigInt::from_int64(Int64(-1234567890))
  inspect(b.to_string(), content="-1234567890")
}

///|
test "from_int" {
  let a = @bigint.BigInt(1234567899)
  inspect(a.to_string(), content="1234567899")
  let b = @bigint.BigInt(-1234567890)
  inspect(b.to_string(), content="-1234567890")
}

///|
test "compare" {
  let a = @bigint.BigInt::from_int64(Int64(1234567890123456789))
  let b = @bigint.BigInt::from_int64(Int64(-1234567890123456789))
  inspect(a.compare(b), content="1")
  inspect(b.compare(a), content="-1")
  let a = -a
  let b = @bigint.BigInt::from_int64(Int64(-1234567890123456788))
  inspect(a.compare(b), content="-1")
  inspect(b.compare(a), content="1")
  let a = @bigint.BigInt::from_int64(Int64(-1234567890123456789))
  let b = @bigint.BigInt::from_int64(Int64(-1234569))
  inspect(a.compare(b), content="-1")
  inspect(b.compare(a), content="1")
}

///|
fn[T : Compare] compare_via_trait(a : T, b : T) -> Int32 {
  a.compare(b)
}

///|
/// `compare` returns exactly -1, 0 or 1 on every backend, including when the
/// operands have different limb counts (#4335, #5219).
test "compare operands with different limb counts" {
  let two64 = @bigint.BigInt(0x10000000000000000)
  let big = @bigint.BigInt(1) << 70
  let huge = @bigint.BigInt(1) << 200
  inspect(two64.compare(BigInt(0)), content="1")
  inspect(@bigint.BigInt(0).compare(two64), content="-1")
  inspect((-two64).compare(BigInt(0)), content="-1")
  inspect(@bigint.BigInt(0).compare(-two64), content="1")
  inspect(big.compare(BigInt(0)), content="1")
  inspect(@bigint.BigInt(0).compare(big), content="-1")
  inspect(huge.compare(BigInt(1)), content="1")
  inspect(@bigint.BigInt(1).compare(huge), content="-1")
  inspect((-big).compare(BigInt(-1)), content="-1")
  inspect(@bigint.BigInt(-1).compare(-big), content="1")
  inspect((-huge).compare(-big), content="-1")
  inspect((-big).compare(-huge), content="1")
  inspect(huge.compare(huge), content="0")
  inspect((-huge).compare(-huge), content="0")
  inspect(@bigint.BigInt(0).compare(-BigInt(0)), content="0")
  inspect((-@bigint.BigInt(0)).compare(BigInt(0)), content="0")
  // Same limb count on both 32-bit and 64-bit backends, differing in low or high limbs.
  let lo_a = (@bigint.BigInt(1) << 128) + BigInt(1)
  let lo_b = (@bigint.BigInt(1) << 128) + BigInt(2)
  let hi_a = (@bigint.BigInt(2) << 128) + BigInt(1)
  inspect(lo_a.compare(lo_b), content="-1")
  inspect(lo_b.compare(lo_a), content="1")
  inspect((-lo_a).compare(-lo_b), content="1")
  inspect((-lo_b).compare(-lo_a), content="-1")
  inspect(hi_a.compare(lo_b), content="1")
  inspect(lo_b.compare(hi_a), content="-1")
  inspect((-hi_a).compare(-lo_b), content="-1")
  inspect((-lo_b).compare(-hi_a), content="1")
  // Trait dispatch preserves exact -1 / 0 / 1 results.
  inspect(compare_via_trait(two64, BigInt(0)), content="1")
  inspect(compare_via_trait(@bigint.BigInt(0), two64), content="-1")
  inspect(compare_via_trait(two64, two64), content="0")
}

///|
/// `BigInt::compare` and its primitive helpers (`compare_int`, `compare_int64`,
/// `compare_uint`, `compare_uint64`) all return strictly -1, 0, or 1 and agree
/// identically across all backends (#5219).
test "compare exact -1/0/1 contract across matrix and primitive helpers" {
  let ordered : Array[@bigint.BigInt] = [
    -(BigInt(1) << 200),
    -(BigInt(1) << 128) - BigInt(1),
    -(BigInt(1) << 128),
    -(BigInt(1) << 64) - BigInt(1),
    -(BigInt(1) << 64),
    BigInt(-9223372036854775809),
    BigInt(-9223372036854775808),
    BigInt(-4294967296),
    BigInt(-2147483649),
    BigInt(-2147483648),
    BigInt(-1),
    BigInt(0),
    BigInt(1),
    BigInt(2147483647),
    BigInt(2147483648),
    BigInt(4294967295),
    BigInt(4294967296),
    BigInt(9223372036854775807),
    BigInt(9223372036854775808),
    BigInt(18446744073709551615),
    BigInt(18446744073709551616),
    (BigInt(1) << 64) + BigInt(1),
    BigInt(1) << 128,
    (BigInt(1) << 128) + BigInt(1),
    BigInt(1) << 200,
  ]
  for i in 0..<ordered.length() {
    for j in 0..<ordered.length() {
      let expected = if i < j { -1 } else if i == j { 0 } else { 1 }
      assert_eq(ordered[i].compare(ordered[j]), expected)
      assert_eq(compare_via_trait(ordered[i], ordered[j]), expected)
    }
  }
  let int_vals : Array[Int32] = [
    -2147483648, -2147483647, -1, 0, 1, 2147483646, 2147483647,
  ]
  let int64_vals : Array[Int64] = [
    Int64(-9223372036854775808),
    Int64(-9223372036854775807),
    Int64(-2147483649),
    Int64(-2147483648),
    Int64(-1),
    Int64(0),
    Int64(1),
    Int64(2147483647),
    Int64(2147483648),
    Int64(9223372036854775806),
    Int64(9223372036854775807),
  ]
  let uint_vals : Array[UInt32] = [
    UInt(0),
    UInt(1),
    UInt(2147483647),
    UInt(2147483648),
    UInt(4294967294),
    UInt(4294967295),
  ]
  let uint64_vals : Array[UInt64] = [
    UInt64(0),
    UInt64(1),
    UInt64(4294967295),
    UInt64(4294967296),
    UInt64(9223372036854775807),
    UInt64(9223372036854775808),
    UInt64(18446744073709551614),
    UInt64(18446744073709551615),
  ]
  for x in ordered {
    for k in int_vals {
      let got = x.compare_int(k)
      assert_eq(got, x.compare(@bigint.BigInt::from_int(k)))
      assert_true(got == -1 || got == 0 || got == 1)
    }
    for k in int64_vals {
      let got = x.compare_int64(k)
      assert_eq(got, x.compare(@bigint.BigInt::from_int64(k)))
      assert_true(got == -1 || got == 0 || got == 1)
    }
    for k in uint_vals {
      let got = x.compare_uint(k)
      assert_eq(got, x.compare(@bigint.BigInt::from_uint(k)))
      assert_true(got == -1 || got == 0 || got == 1)
    }
    for k in uint64_vals {
      let got = x.compare_uint64(k)
      assert_eq(got, x.compare(@bigint.BigInt::from_uint64(k)))
      assert_true(got == -1 || got == 0 || got == 1)
    }
  }
}

///|
test "parse_bigint radix 16" {
  // Check zero
  let a = @bigint.parse_bigint("0", base=16)
  inspect(a.to_string(), content="0")

  // Test positive number
  let a = @bigint.parse_bigint("1", base=16)
  inspect(a.to_string(), content="1")

  // Test negative number
  let a = @bigint.parse_bigint("-F", base=16)
  inspect(a.to_string(), content="-15")
  let a = @bigint.parse_bigint("-a", base=16)
  inspect(a.to_string(), content="-10")

  // Test large positive number
  let a = @bigint.parse_bigint("112210F47DE98115", base=16)
  inspect(a.to_string(), content="1234567890123456789")

  // Test very large positive number
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
    base=16,
  )
  inspect(
    a.to_string(),
    content="35365207917649046390549507392234216535182073572857507984542859337680634154115797374584",
  )
  let a = @bigint.parse_bigint(
    "11E3444DC1F35F057AD2CBC2791737468140A426FAC3CBA7AF8C92A8F34E",
    base=16,
  )
  inspect(
    a.to_string(),
    content="123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let a = @bigint.parse_bigint(
    "805146F2F58580962A0A2E6134BC75E25AD97AE3D09CD34BA4F629AB8911F3F5CB8573A62EDD16B0D46775A415F545A75518DA3439914D9CAA26449067D85E704E8FCF9B29182485B41F952616BACDFDDF52B413B524D0EB743E8264A9C6AE32D12C3D20C5B81189060F4AC5D216713D503A69644EA8E4EA220A720C41F6B3D18BED65B4238318E6B0A41D8540D756865EC92DF40E8D365A230F17DF1D0A440BC6A557CD46D00B10D74C0E75500B2ADB3A0336223F9285B78CD04F485E417E1DB562B9EFCF79433209E6D6E2F43A484E471DE4F1F5AE38E08E7DAEB644C2C0A22697DD6D29BE0B40FF50DB575FEF02FA5525953C7C198B4A3600BA8CE1F917852A4B957151189F09DCDFCB79963E7D850127858A97855B94870ACCBE8203E73FE79791EE6EA1B1282A0CEAC54D6F6B7CD6C7B8D8092E949FF0A84",
    base=16,
  )
  inspect(
    a.to_string(),
    content="12345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812",
  )

  // Test very large negative number
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
    base=16,
  )
  inspect(
    a.to_string(),
    content="-35365207917649046390549507392234216535182073572857507984542859337680634154115797374584",
  )
}

///|
// Regression coverage for the leading-zero scan in
// `from_string_radix_pow2` (the loop that skips zeros before the first
// significant digit). Exercises the power-of-2 radix path across the
// boundary cases of that scan: all-zeros, leading zeros before a value,
// leading zeros that span more than one limb, and the negative sign.
test "parse_bigint pow2 radix leading zeros" {
  // All zeros (any length / radix) must normalize to 0.
  inspect(@bigint.parse_bigint("0", base=2).to_string(), content="0")
  inspect(@bigint.parse_bigint("0000", base=2).to_string(), content="0")
  inspect(@bigint.parse_bigint("00000000", base=16).to_string(), content="0")
  inspect(@bigint.parse_bigint("-0000", base=16).to_string(), content="0")
  // Leading zeros before a value: the scan must land on the first
  // significant digit and produce the same result as without them.
  inspect(@bigint.parse_bigint("0010", base=2).to_string(), content="2")
  inspect(@bigint.parse_bigint("00ff", base=16).to_string(), content="255")
  inspect(@bigint.parse_bigint("-00ff", base=16).to_string(), content="-255")
  inspect(@bigint.parse_bigint("0007", base=8).to_string(), content="7")
  // Many leading zeros (more than one limb's worth) followed by a large
  // multi-limb value: result must match the zero-free spelling.
  inspect(
    @bigint.parse_bigint("0000000000000000112210F47DE98115", base=16).to_string(),
    content="1234567890123456789",
  )
  // A single significant digit after a long run of zeros.
  inspect(
    @bigint.parse_bigint("00000000000000000000000000000001", base=16).to_string(),
    content="1",
  )
}

///|
test "parse_bigint negative zero" {
  let z = @bigint.parse_bigint("-0")
  inspect(z.to_string(), content="0")
  assert_true(z == BigInt(0))
  assert_eq(z.compare(BigInt(0)), 0)
}

///|
test "parse_bigint radix 16 negative zero" {
  let z = @bigint.parse_bigint("-0", base=16)
  inspect(z.to_string(), content="0")
  assert_true(z == BigInt(0))
  assert_eq(z.compare(BigInt(0)), 0)
}

///|
test "radix string conversions" {
  let n = @bigint.BigInt(255)
  inspect(n.to_string(radix=2), content="11111111")
  inspect(n.to_string(radix=16), content="ff")
  inspect(n.to_string(radix=36), content="73")
  let neg = @bigint.BigInt(-10)
  inspect(neg.to_string(radix=2), content="-1010")
  inspect(@bigint.parse_bigint("11111111", base=2), content="255")
  inspect(@bigint.parse_bigint("ff", base=16), content="255")
  inspect(@bigint.parse_bigint("-1010", base=2), content="-10")
  inspect(@bigint.parse_bigint("z", base=36), content="35")
}

///|
test "to_string radix 16" {
  // Check zero
  let a = @bigint.parse_bigint("00", base=16)
  inspect(a.to_string(radix=16), content="0")

  // Test negative number
  let a = @bigint.parse_bigint("-F", base=16)
  inspect(a.to_string(radix=16), content="-f")

  // Test positive number
  let a = @bigint.parse_bigint("F", base=16)
  inspect(a.to_string(radix=16), content="f")

  // Test positive number with leading zero
  let a = @bigint.parse_bigint("10", base=16)
  inspect(a.to_string(radix=16), content="10")

  // Test large positive number
  let a = @bigint.parse_bigint("01234567890123456789", base=16)
  inspect(a.to_string(radix=16), content="1234567890123456789")

  // Check padding
  let a = @bigint.parse_bigint("100000", base=16)
  inspect(a.to_string(), content="1048576")
  inspect(a.to_string(radix=16), content="100000")

  // Test very large positive number
  let a = @bigint.parse_bigint(
    "123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  inspect(
    a.to_string(radix=16),
    content="11e3444dc1f35f057ad2cbc2791737468140a426fac3cba7af8c92a8f34e",
  )
  let a = @bigint.parse_bigint(
    "35365207917649046390549507392234216535182073572857507984542859337680634154115797374584",
  )
  inspect(
    a.to_string(radix=16),
    content="123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  let str = "12345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812345678901234567812"
  let a = @bigint.parse_bigint(str)
  inspect(
    a.to_string(radix=16),
    content="805146f2f58580962a0a2e6134bc75e25ad97ae3d09cd34ba4f629ab8911f3f5cb8573a62edd16b0d46775a415f545a75518da3439914d9caa26449067d85e704e8fcf9b29182485b41f952616bacdfddf52b413b524d0eb743e8264a9c6ae32d12c3d20c5b81189060f4ac5d216713d503a69644ea8e4ea220a720c41f6b3d18bed65b4238318e6b0a41d8540d756865ec92df40e8d365a230f17df1d0a440bc6a557cd46d00b10d74c0e75500b2adb3a0336223f9285b78cd04f485e417e1db562b9efcf79433209e6d6e2f43a484e471de4f1f5ae38e08e7daeb644c2c0a22697dd6d29be0b40ff50db575fef02fa5525953c7c198b4a3600ba8ce1f917852a4b957151189f09dcdfcb79963e7d850127858a97855b94870accbe8203e73fe79791ee6ea1b1282a0ceac54d6f6b7cd6c7b8d8092e949ff0a84",
  )

  // Test very large negative number
  let a = @bigint.parse_bigint(
    "-123456789012345678123456789012345678123456789012345678123456789012345678",
  )
  inspect(
    a.to_string(radix=16),
    content="-11e3444dc1f35f057ad2cbc2791737468140a426fac3cba7af8c92a8f34e",
  )
}

///|
test "pow" {
  let x = @bigint.BigInt(2).pow(BigInt(5664)).to_string(radix=16)
  assert_eq(x.get_char(0).unwrap(), '1')
  assert_eq(x[1:], String::make(5664 / 4, '0'))
}

///|
test "land_1" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("11")
  inspect(a & b, content="2")
}

///|
test "land_2" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("fffffffffffffff", base=16) // 15 'f' chars
  inspect(a & b, content="1152921504606846966")
}

///|
test "land_3" {
  let a = @bigint.parse_bigint("ffffffffffffffff", base=16) // 16 'f' chars
  let b = @bigint.parse_bigint("-10")
  inspect(a & b, content="18446744073709551606")
}

///|
test "land_4" {
  let a = @bigint.parse_bigint("0")
  let b = @bigint.parse_bigint("-10")
  inspect(a & b, content="0")
}

///|
test "land_5" {
  let a = @bigint.parse_bigint("ffffffffffffffff", base=16)
  let b = @bigint.parse_bigint("ffffffffffffffff", base=16)
  inspect(a & b, content="18446744073709551615")
}

///|
test "land_bug_24400320830243753476_and_1" {
  // Issue: 24400320830243753476N & 1N caused runtime crash
  // The number 24400320830243753476 is even (low bit is 0)
  // AND with 1 should give 0, testing proper len normalization
  let a = @bigint.parse_bigint("24400320830243753476")
  let b = @bigint.parse_bigint("1")
  inspect(a & b, content="0")
}

///|
test "land_result_zero_normalization" {
  // Test various cases where AND results in 0 to ensure len normalization
  let a = @bigint.parse_bigint("2") // 0b10
  let b = @bigint.parse_bigint("1") // 0b01
  inspect(a & b, content="0")

  // Larger even number AND with 1
  let c = @bigint.parse_bigint("18446744073709551616") // 2^64
  let d = @bigint.parse_bigint("1")
  inspect(c & d, content="0")

  // Complementary bitmasks
  let e = @bigint.parse_bigint("aaaaaaaaaaaaaaaa", base=16)
  let f = @bigint.parse_bigint("5555555555555555", base=16)
  inspect(e & f, content="0")
}

///|
test "land_different_sizes" {
  // Test AND with operands of different sizes to ensure proper len calculation
  let small = @bigint.parse_bigint("255")
  let large = @bigint.parse_bigint("340282366920938463463374607431768211455")
  inspect(small & large, content="255")
}

///|
test "lor_1" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("11")
  inspect(a | b, content="-1")
}

///|
test "lor_2" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("fffffffffffffff", base=16) // 15 'f' chars
  inspect(a | b, content="-1")
}

///|
test "lor_3" {
  let a = @bigint.parse_bigint("ffffffffffffffff", base=16) // 16 'f' chars
  let b = @bigint.parse_bigint("-10")
  inspect(a | b, content="-1")
}

///|
test "lor_4" {
  let a = @bigint.parse_bigint("0")
  let b = @bigint.parse_bigint("-10")
  inspect(a | b, content="-10")
}

///|
test "lor_5" {
  let a = @bigint.parse_bigint("ffffffffffffffff", base=16)
  let b = @bigint.parse_bigint("0")
  inspect(a | b, content="18446744073709551615")
}

///|
test "lor_result_normalization" {
  // Test OR operations that may have trailing zeros in limbs
  let a = @bigint.parse_bigint("15") // 0b1111
  let b = @bigint.parse_bigint("240") // 0b11110000
  inspect(a | b, content="255")

  // OR with zero should return the non-zero operand
  let c = @bigint.parse_bigint("24400320830243753476")
  let d = @bigint.parse_bigint("0")
  inspect(c | d, content="24400320830243753476")
}

///|
test "lxor_1" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("11")
  inspect(a ^ b, content="-3")
}

///|
test "lxor_2" {
  let a = @bigint.parse_bigint("-10")
  let b = @bigint.parse_bigint("fffffffffffffff", base=16) // 15 'f' chars
  inspect(a ^ b, content="-1152921504606846967")
}

///|
test "lxor_3" {
  let a = @bigint.parse_bigint("ffffffffffffffff", base=16) // 16 'f' chars
  let b = @bigint.parse_bigint("-10")
  inspect(a ^ b, content="-18446744073709551607")
}

///|
test "lxor_4" {
  let a = @bigint.parse_bigint("0")
  let b = @bigint.parse_bigint("-10")
  inspect(a ^ b, content="-10")
}

///|
test "lxor_5" {
  let a = @bigint.parse_bigint("0")
  let b = @bigint.parse_bigint("ffffffffffffffff", base=16)
  inspect(a ^ b, content="18446744073709551615")
}

///|
test "lxor_result_zero_normalization" {
  // XOR with self should give 0, testing len normalization
  let a = @bigint.parse_bigint("24400320830243753476")
  inspect(a ^ a, content="0")

  // XOR of same values
  let b = @bigint.parse_bigint("ffffffffffffffff", base=16)
  inspect(b ^ b, content="0")

  // XOR resulting in zero
  let c = @bigint.parse_bigint("255")
  let d = @bigint.parse_bigint("255")
  inspect(c ^ d, content="0")
}

///|
test "bitwise ops depend on value, not construction history" {
  let from_hex = @bigint.parse_bigint("80000000", base=16)
  let literal = @bigint.BigInt(2147483648)

  assert_eq(from_hex, literal)

  // x & -x = lowest set bit = 2^31
  assert_eq(from_hex & -from_hex, literal & -literal)
  assert_eq(from_hex & -from_hex, BigInt(2147483648))
  // x | -x = -2^31 = -2147483648
  assert_eq(from_hex | -from_hex, literal | -literal)
  assert_eq(from_hex | -from_hex, BigInt(-2147483648))
  // x ^ -x = -(2^31 + 2^31) = -2^32 = -4294967296
  assert_eq(from_hex ^ -from_hex, literal ^ -literal)
  assert_eq(from_hex ^ -from_hex, BigInt(-4294967296))
}

///|
test "to_int" {
  let a = @bigint.BigInt(1234567899)
  inspect(a.to_int(), content="1234567899")
  let b = @bigint.BigInt(-1234567890)
  inspect(b.to_int(), content="-1234567890")
  let max = @bigint.BigInt(2).pow(32) - 1
  inspect(max.to_int(), content="-1")
  inspect((max + 1).to_int(), content="0")
}

///|
test "to_uint" {
  let a = @bigint.BigInt::from_uint(1234567899)
  inspect(a.to_uint(), content="1234567899")
  let b = @bigint.BigInt(-1234567890)
  inspect(b.to_uint(), content="3060399406")
  let max = @bigint.BigInt(2).pow(32) - 1
  inspect(max.to_uint(), content="4294967295")
  inspect((max + 1).to_uint(), content="0")
}

///|
test "to_int64" {
  let a = @bigint.BigInt::from_int64(Int64(1234567890123456789))
  inspect(a.to_int64(), content="1234567890123456789")
  let b = @bigint.BigInt::from_int64(Int64(-1234567890123456789))
  inspect(b.to_int64(), content="-1234567890123456789")
  let max = @bigint.BigInt(2).pow(63) - 1
  inspect(max.to_int64(), content="9223372036854775807")
  inspect((max + 1).to_int64(), content="-9223372036854775808")
}

///|
test "to_uint64" {
  let a = @bigint.BigInt::from_uint64(UInt64(1234567890123456789))
  inspect(a.to_uint64(), content="1234567890123456789")
  let b = @bigint.BigInt::from_int64(Int64(-1234567890123456789))
  inspect(b.to_uint64(), content="17212176183586094827")
  let max = @bigint.BigInt(2).pow(64) - 1
  inspect(max.to_uint64(), content="18446744073709551615")
  inspect((max + 1).to_uint64(), content="0")
}

///|
test "equal_int" {
  assert_true(@bigint.BigInt::equal_int(BigInt(1), 1))
  assert_true(@bigint.BigInt::equal_int(BigInt(-1), -1))
  assert_false(@bigint.BigInt::equal_int(BigInt(1), -1))
  assert_false(@bigint.BigInt::equal_int(BigInt(-1), 1))
  assert_true(@bigint.BigInt::equal_int(BigInt(0), 0))
  assert_false(@bigint.BigInt::equal_int(BigInt(0), 1))
  assert_false(@bigint.BigInt::equal_int(BigInt(1), 0))

  // Test with max/min int values
  assert_true(@bigint.BigInt::equal_int(BigInt(2147483647), 2147483647))
  assert_true(@bigint.BigInt::equal_int(BigInt(-2147483648), -2147483648))
  assert_false(@bigint.BigInt::equal_int(BigInt(2147483647), -2147483648))
  assert_false(@bigint.BigInt::equal_int(BigInt(-2147483648), 2147483647))

  // Test with large BigInt that doesn't fit in int
  let large = @bigint.BigInt(2).pow(32)
  assert_false(@bigint.BigInt::equal_int(large, 0))
  assert_false(@bigint.BigInt::equal_int(large, 1))
  assert_false(@bigint.BigInt::equal_int(large, -1))

  // Test with negative large BigInt
  let neg_large = @bigint.BigInt(-2).pow(32)
  assert_false(@bigint.BigInt::equal_int(neg_large, 0))
  assert_false(@bigint.BigInt::equal_int(neg_large, 1))
  assert_false(@bigint.BigInt::equal_int(neg_large, -1))
}

///|
test "equal_int64" {
  assert_true(@bigint.BigInt::equal_int64(BigInt(1), Int64(1)))
  assert_true(@bigint.BigInt::equal_int64(BigInt(-1), Int64(-1)))
  assert_false(@bigint.BigInt::equal_int64(BigInt(1), Int64(-1)))
  assert_false(@bigint.BigInt::equal_int64(BigInt(-1), Int64(1)))
  assert_true(@bigint.BigInt::equal_int64(BigInt(0), Int64(0)))
  assert_false(@bigint.BigInt::equal_int64(BigInt(0), Int64(1)))
  assert_false(@bigint.BigInt::equal_int64(BigInt(1), Int64(0)))

  // Test with max/min int64 values
  assert_true(
    @bigint.BigInt::equal_int64(
      BigInt(9223372036854775807),
      Int64(9223372036854775807),
    ),
  )
  assert_true(
    @bigint.BigInt::equal_int64(
      BigInt(-9223372036854775808),
      Int64(-9223372036854775808),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_int64(
      BigInt(9223372036854775807),
      Int64(-9223372036854775808),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_int64(
      BigInt(-9223372036854775808),
      Int64(9223372036854775807),
    ),
  )

  // Test with large values that fit in int64
  assert_true(
    @bigint.BigInt::equal_int64(
      BigInt(1234567890123456789),
      Int64(1234567890123456789),
    ),
  )
  assert_true(
    @bigint.BigInt::equal_int64(
      BigInt(-1234567890123456789),
      Int64(-1234567890123456789),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_int64(
      BigInt(1234567890123456789),
      Int64(-1234567890123456789),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_int64(
      BigInt(-1234567890123456789),
      Int64(1234567890123456789),
    ),
  )

  // Test with BigInt that doesn't fit in int64
  let large = @bigint.BigInt(2).pow(64)
  assert_false(@bigint.BigInt::equal_int64(large, Int64(0)))
  assert_false(@bigint.BigInt::equal_int64(large, Int64(1)))
  assert_false(@bigint.BigInt::equal_int64(large, Int64(-1)))
  assert_false(@bigint.BigInt::equal_int64(large, Int64(9223372036854775807)))
  assert_false(@bigint.BigInt::equal_int64(large, Int64(-9223372036854775808)))

  // Test with negative large BigInt that doesn't fit in int64
  let neg_large = @bigint.BigInt(-2).pow(64)
  assert_false(@bigint.BigInt::equal_int64(neg_large, Int64(0)))
  assert_false(@bigint.BigInt::equal_int64(neg_large, Int64(1)))
  assert_false(@bigint.BigInt::equal_int64(neg_large, Int64(-1)))
  assert_false(
    @bigint.BigInt::equal_int64(neg_large, Int64(9223372036854775807)),
  )
  assert_false(
    @bigint.BigInt::equal_int64(neg_large, Int64(-9223372036854775808)),
  )

  // Test edge cases around int64 boundaries
  let max_plus_one = @bigint.BigInt(9223372036854775808) // 2^63
  let min_minus_one = @bigint.BigInt(-9223372036854775809) // -2^63 - 1
  assert_false(
    @bigint.BigInt::equal_int64(max_plus_one, Int64(9223372036854775807)),
  )
  assert_false(
    @bigint.BigInt::equal_int64(min_minus_one, Int64(-9223372036854775808)),
  )

  // Test with powers of 2
  assert_true(
    @bigint.BigInt::equal_int64(@bigint.BigInt(2).pow(32), Int64(4294967296)),
  )
  assert_true(
    @bigint.BigInt::equal_int64(
      @bigint.BigInt(2).pow(62),
      Int64(4611686018427387904),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_int64(
      @bigint.BigInt(2).pow(63),
      Int64(9223372036854775807),
    ),
  ) // This would overflow
}

///|
test "equal_uint and equal_uint64" {
  assert_true(@bigint.BigInt::equal_uint(BigInt(0), UInt(0)))
  assert_true(@bigint.BigInt::equal_uint(BigInt(42), UInt(42)))
  assert_true(@bigint.BigInt::equal_uint(BigInt(4294967295), UInt(4294967295)))
  assert_false(@bigint.BigInt::equal_uint(BigInt(-1), UInt(4294967295)))
  assert_false(@bigint.BigInt::equal_uint(BigInt(4294967296), UInt(0)))

  assert_true(@bigint.BigInt::equal_uint64(BigInt(0), UInt64(0)))
  assert_true(
    @bigint.BigInt::equal_uint64(
      BigInt(18446744073709551615),
      UInt64(18446744073709551615),
    ),
  )
  assert_false(
    @bigint.BigInt::equal_uint64(BigInt(-1), UInt64(18446744073709551615)),
  )
  assert_false(
    @bigint.BigInt::equal_uint64(BigInt(18446744073709551616), UInt64(0)),
  )
}

///|
test "compare_int" {
  // Test with zero
  assert_eq(@bigint.BigInt::compare_int(BigInt(0), 0), 0)
  assert_eq(@bigint.BigInt::compare_int(BigInt(0), 1), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(0), -1), 1)

  // Test with positive values
  assert_eq(@bigint.BigInt::compare_int(BigInt(1), 1), 0)
  assert_eq(@bigint.BigInt::compare_int(BigInt(1), 0), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(1), 2), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(42), 42), 0)
  assert_eq(@bigint.BigInt::compare_int(BigInt(100), 50), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(25), 100), -1)

  // Test with negative values
  assert_eq(@bigint.BigInt::compare_int(BigInt(-1), -1), 0)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-1), 0), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-1), 1), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-42), -42), 0)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-25), -100), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-100), -50), -1)

  // Test with mixed signs
  assert_eq(@bigint.BigInt::compare_int(BigInt(1), -1), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-1), 1), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(100), -50), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-100), 50), -1)

  // Test with Int boundary values
  assert_eq(@bigint.BigInt::compare_int(BigInt(2147483647), 2147483647), 0) // Int.max_value
  assert_eq(@bigint.BigInt::compare_int(BigInt(-2147483648), -2147483648), 0) // Int.min_value
  assert_eq(@bigint.BigInt::compare_int(BigInt(2147483647), 2147483646), 1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(2147483646), 2147483647), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-2147483648), -2147483647), -1)
  assert_eq(@bigint.BigInt::compare_int(BigInt(-2147483647), -2147483648), 1)

  // Test with BigInt that doesn't fit in Int
  let large = @bigint.BigInt(2147483648) // Int.max_value + 1
  assert_eq(@bigint.BigInt::compare_int(large, 2147483647), 1)
  assert_eq(@bigint.BigInt::compare_int(large, -2147483648), 1)
  assert_eq(@bigint.BigInt::compare_int(large, 0), 1)
  let neg_large = @bigint.BigInt(-2147483649) // Int.min_value - 1
  assert_eq(@bigint.BigInt::compare_int(neg_large, -2147483648), -1)
  assert_eq(@bigint.BigInt::compare_int(neg_large, 2147483647), -1)
  assert_eq(@bigint.BigInt::compare_int(neg_large, 0), -1)

  // Test with very large BigInt values
  let very_large = @bigint.parse_bigint("123456789012345678901234567890")
  assert_eq(@bigint.BigInt::compare_int(very_large, 2147483647), 1)
  assert_eq(@bigint.BigInt::compare_int(very_large, -2147483648), 1)
  assert_eq(@bigint.BigInt::compare_int(very_large, 0), 1)
  let very_neg_large = @bigint.parse_bigint("-123456789012345678901234567890")
  assert_eq(@bigint.BigInt::compare_int(very_neg_large, 2147483647), -1)
  assert_eq(@bigint.BigInt::compare_int(very_neg_large, -2147483648), -1)
  assert_eq(@bigint.BigInt::compare_int(very_neg_large, 0), -1)

  // Test with powers of 2
  assert_eq(@bigint.BigInt::compare_int(@bigint.BigInt(2).pow(10), 1024), 0)
  assert_eq(@bigint.BigInt::compare_int(@bigint.BigInt(2).pow(20), 1048576), 0)
  assert_eq(
    @bigint.BigInt::compare_int(@bigint.BigInt(2).pow(30), 1073741824),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int(@bigint.BigInt(2).pow(31), 2147483647),
    1,
  ) // 2^31 > Int.max_value
}

///|
test "compare_int64" {
  // Test with zero
  assert_eq(@bigint.BigInt::compare_int64(BigInt(0), Int64(0)), 0)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(0), Int64(1)), -1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(0), Int64(-1)), 1)

  // Test with positive values
  assert_eq(@bigint.BigInt::compare_int64(BigInt(1), Int64(1)), 0)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(42), Int64(42)), 0)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(100), Int64(50)), 1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(25), Int64(100)), -1)

  // Test with negative values
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-1), Int64(-1)), 0)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-1), Int64(0)), -1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-1), Int64(1)), -1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-42), Int64(-42)), 0)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-25), Int64(-100)), 1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-100), Int64(-50)), -1)

  // Test with mixed signs
  assert_eq(@bigint.BigInt::compare_int64(BigInt(1), Int64(-1)), 1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-1), Int64(1)), -1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(100), Int64(-50)), 1)
  assert_eq(@bigint.BigInt::compare_int64(BigInt(-100), Int64(50)), -1)

  // Test with Int64 boundary values
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(9223372036854775807),
      Int64(9223372036854775807),
    ),
    0,
  ) // Int64.max_value
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(-9223372036854775808),
      Int64(-9223372036854775808),
    ),
    0,
  ) // Int64.min_value
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(9223372036854775807),
      Int64(9223372036854775806),
    ),
    1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(9223372036854775806),
      Int64(9223372036854775807),
    ),
    -1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(-9223372036854775808),
      Int64(-9223372036854775807),
    ),
    -1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      BigInt(-9223372036854775807),
      Int64(-9223372036854775808),
    ),
    1,
  )

  // Test with BigInt that doesn't fit in Int64
  let large = @bigint.parse_bigint("9223372036854775808") // Int64.max_value + 1
  assert_eq(@bigint.BigInt::compare_int64(large, Int64(9223372036854775807)), 1)
  assert_eq(
    @bigint.BigInt::compare_int64(large, Int64(-9223372036854775808)),
    1,
  )
  assert_eq(@bigint.BigInt::compare_int64(large, Int64(0)), 1)
  let neg_large = @bigint.parse_bigint("-9223372036854775809") // Int64.min_value - 1
  assert_eq(
    @bigint.BigInt::compare_int64(neg_large, Int64(-9223372036854775808)),
    -1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(neg_large, Int64(9223372036854775807)),
    -1,
  )
  assert_eq(@bigint.BigInt::compare_int64(neg_large, Int64(0)), -1)

  // Test with very large BigInt values
  let very_large = @bigint.parse_bigint("123456789012345678901234567890")
  assert_eq(
    @bigint.BigInt::compare_int64(very_large, Int64(9223372036854775807)),
    1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(very_large, Int64(-9223372036854775808)),
    1,
  )
  assert_eq(@bigint.BigInt::compare_int64(very_large, Int64(0)), 1)
  let very_neg_large = @bigint.parse_bigint("-123456789012345678901234567890")
  assert_eq(
    @bigint.BigInt::compare_int64(very_neg_large, Int64(9223372036854775807)),
    -1,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(very_neg_large, Int64(-9223372036854775808)),
    -1,
  )
  assert_eq(@bigint.BigInt::compare_int64(very_neg_large, Int64(0)), -1)

  // Test with powers of 2
  assert_eq(
    @bigint.BigInt::compare_int64(@bigint.BigInt(2).pow(10), Int64(1024)),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(@bigint.BigInt(2).pow(20), Int64(1048576)),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(@bigint.BigInt(2).pow(30), Int64(1073741824)),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      @bigint.BigInt(2).pow(40),
      Int64(1099511627776),
    ),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      @bigint.BigInt(2).pow(50),
      Int64(1125899906842624),
    ),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      @bigint.BigInt(2).pow(60),
      Int64(1152921504606846976),
    ),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      @bigint.BigInt(2).pow(62),
      Int64(4611686018427387904),
    ),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_int64(
      @bigint.BigInt(2).pow(63),
      Int64(9223372036854775807),
    ),
    1,
  ) // 2^63 > Int64.max_value

  // Test with values around 32-bit boundaries (to ensure 64-bit handling)
  let val_32bit = @bigint.BigInt(4294967296) // 2^32
  assert_eq(@bigint.BigInt::compare_int64(val_32bit, Int64(4294967296)), 0)
  assert_eq(@bigint.BigInt::compare_int64(val_32bit, Int64(4294967295)), 1)
  assert_eq(@bigint.BigInt::compare_int64(val_32bit, Int64(4294967297)), -1)
  let neg_val_32bit = @bigint.BigInt(-4294967296) // -2^32
  assert_eq(@bigint.BigInt::compare_int64(neg_val_32bit, Int64(-4294967296)), 0)
  assert_eq(
    @bigint.BigInt::compare_int64(neg_val_32bit, Int64(-4294967295)),
    -1,
  )
  assert_eq(@bigint.BigInt::compare_int64(neg_val_32bit, Int64(-4294967297)), 1)
}

///|
test "compare_uint and compare_uint64" {
  assert_eq(@bigint.BigInt::compare_uint(BigInt(0), UInt(0)), 0)
  assert_eq(@bigint.BigInt::compare_uint(BigInt(1), UInt(0)), 1)
  assert_eq(@bigint.BigInt::compare_uint(BigInt(-1), UInt(0)), -1)
  assert_eq(
    @bigint.BigInt::compare_uint(BigInt(4294967296), UInt(4294967295)),
    1,
  )

  assert_eq(@bigint.BigInt::compare_uint64(BigInt(0), UInt64(0)), 0)
  assert_eq(@bigint.BigInt::compare_uint64(BigInt(1), UInt64(0)), 1)
  assert_eq(@bigint.BigInt::compare_uint64(BigInt(-1), UInt64(0)), -1)
  assert_eq(
    @bigint.BigInt::compare_uint64(
      BigInt(18446744073709551615),
      UInt64(18446744073709551615),
    ),
    0,
  )
  assert_eq(
    @bigint.BigInt::compare_uint64(
      BigInt(18446744073709551616),
      UInt64(18446744073709551615),
    ),
    1,
  )
}

///|
#cfg(not(target="js"))
test "equal_uint/compare_uint with huge BigInt overflowing bit_length" {
  // 2^31 bits: bit_length() overflows signed Int32 to a negative value.
  let x = @bigint.BigInt(0x8000_0000) << 2_147_483_616
  inspect(x.equal_uint(UInt(0)), content="false")
  inspect(x.equal_uint64(UInt64(0)), content="false")
  inspect(x.compare_uint(UInt(0)), content="1")
  inspect(x.compare_uint(UInt(1)), content="1")
  inspect(x.compare_uint(UInt(0xFFFF_FFFF)), content="1")
  inspect(x.compare_uint64(UInt64(0)), content="1")
  inspect(x.compare_uint64(UInt64(1)), content="1")
  inspect(x.compare_uint64(UInt64(0xFFFF_FFFF_FFFF_FFFF)), content="1")
  let neg_x = -x
  inspect(neg_x.equal_uint(UInt(0)), content="false")
  inspect(neg_x.equal_uint64(UInt64(0)), content="false")
  inspect(neg_x.compare_uint(UInt(0)), content="-1")
  inspect(neg_x.compare_uint64(UInt64(0)), content="-1")
}

///|
#cfg(not(target="js"))
test "shl with shift count >= Int32::max_value - 30 does not overflow" {
  // Previously `n + RADIX_BIT_LEN - 1` overflowed Int32 for n >= 2^31 - 31
  // on the 32-bit-limb implementation.
  for n in ([2_147_483_616, 2_147_483_617, 2_147_483_647] : Array[_]) {
    let shifted = @bigint.BigInt(1) << n
    assert_eq(shifted >> n, BigInt(1))
    assert_eq(-shifted >> n, BigInt(-1))
  }
  assert_eq(@bigint.BigInt(0) << 2_147_483_647, BigInt(0))
}

///|
#cfg(not(target="js"))
test "panic to_string radix 2 rejects length exceeding Int32::max_value" {
  let x = @bigint.BigInt(0x8000_0000) << 2_147_483_616
  let _ = x.to_string(radix=2)
}

///|
test "equal/compare int/uint boundaries match BigInt oracle" {
  let bigs : Array[@bigint.BigInt] = [
    BigInt(0),
    -BigInt(0),
    BigInt(1),
    BigInt(-1),
    BigInt(2147483647), // Int32::max_value
    BigInt(-2147483648), // Int32::min_value
    BigInt(2147483648), // 2^31
    BigInt(-2147483649), // -2^31 - 1
    BigInt(4294967295), // UInt32::max_value
    BigInt(-4294967295),
    BigInt(4294967296), // 2^32
    BigInt(-4294967296),
    BigInt(9223372036854775807), // Int64::max_value
    BigInt(-9223372036854775808), // Int64::min_value
    BigInt(9223372036854775808), // 2^63
    BigInt(-9223372036854775809), // -2^63 - 1
    BigInt(18446744073709551615), // UInt64::max_value
    BigInt(-18446744073709551615),
    BigInt(18446744073709551616), // 2^64
    BigInt(-18446744073709551616),
    BigInt(1) << 128,
    -(BigInt(1) << 128),
  ]
  let ints : Array[Int32] = [-2147483648, -2147483647, -1, 0, 1, 2147483647]
  let int64s : Array[Int64] = [
    Int64(-9223372036854775808),
    Int64(-9223372036854775807),
    Int64(-4294967296),
    Int64(-4294967295),
    Int64(-2147483648),
    Int64(-1),
    Int64(0),
    Int64(1),
    Int64(2147483647),
    Int64(4294967295),
    Int64(4294967296),
    Int64(9223372036854775807),
  ]
  let uints : Array[UInt32] = [
    UInt(0),
    UInt(1),
    UInt(0x7FFF_FFFF),
    UInt(0x8000_0000),
    UInt(0xFFFF_FFFF),
  ]
  let uint64s : Array[UInt64] = [
    UInt64(0),
    UInt64(1),
    UInt64(0x7FFF_FFFF),
    UInt64(0x8000_0000),
    UInt64(0xFFFF_FFFF),
    UInt64(0x1_0000_0000),
    UInt64(0x7FFF_FFFF_FFFF_FFFF),
    UInt64(0x8000_0000_0000_0000),
    UInt64(0xFFFF_FFFF_FFFF_FFFF),
  ]
  for b in bigs {
    for x in ints {
      let bx = @bigint.BigInt::from_int(x)
      assert_eq(b.equal_int(x), b == bx)
      assert_eq(b.compare_int(x), b.compare(bx))
    }
    for x in int64s {
      let bx = @bigint.BigInt::from_int64(x)
      assert_eq(b.equal_int64(x), b == bx)
      assert_eq(b.compare_int64(x), b.compare(bx))
    }
    for x in uints {
      let bx = @bigint.BigInt::from_uint(x)
      assert_eq(b.equal_uint(x), b == bx)
      assert_eq(b.compare_uint(x), b.compare(bx))
    }
    for x in uint64s {
      let bx = @bigint.BigInt::from_uint64(x)
      assert_eq(b.equal_uint64(x), b == bx)
      assert_eq(b.compare_uint64(x), b.compare(bx))
    }
  }
}

///|
test "@bigint.BigInt::hash" {
  // Test zero
  let hash1 = Hasher(seed=0)
    |> x => {
      x.combine(@bigint.BigInt(0))
      x.finalize()
    }
  inspect(hash1, content="-813420232")
  assert_eq(Hash::hash(@bigint.BigInt(0)), Hash::hash(@bigint.BigInt(-0)))

  // Positive and negative of same magnitude should have different hashes
  assert_not_eq(Hash::hash(@bigint.BigInt(1)), Hash::hash(@bigint.BigInt(-1)))

  // Test small positive numbers
  let hash2 = Hasher(seed=0)
    |> x => {
      x.combine(@bigint.BigInt(42))
      x.finalize()
    }
  inspect(hash2, content="2103260413")

  // Test small negative numbers
  let hash3 = Hasher(seed=0)
    |> x => {
      x.combine(@bigint.BigInt(-42))
      x.finalize()
    }
  inspect(hash3, content="-504604139")

  // Test larger numbers
  let large = @bigint.BigInt(123456789)
  let hash4 = Hasher(seed=0)
    |> x => {
      x.combine(large)
      x.finalize()
    }
  inspect(hash4, content="275171670")
  let hash5 = Hasher(seed=0)
    |> x => {
      x.combine(-large)
      x.finalize()
    }
  inspect(hash5, content="-200902609")

  // Test very large numbers (multi-limb)
  let very_large = @bigint.BigInt(12345678901234567890123456789)
  let hash6 = Hasher(seed=0)
    |> x => {
      x.combine(very_large)
      x.finalize()
    }
  inspect(hash6, content="2115080653")
  let hash7 = Hasher(seed=0)
    |> x => {
      x.combine(-very_large)
      x.finalize()
    }
  inspect(hash7, content="-1781872667")

  // Test that equal BigInts have equal hashes
  let a = @bigint.BigInt(987654321098765432)
  let b = @bigint.parse_bigint("00987654321098765432")
  let hash8 = Hasher(seed=0)
    |> x => {
      x.combine(a)
      x.finalize()
    }
  inspect(hash8, content="-1950963429")
  let hash9 = Hasher(seed=0)
    |> x => {
      x.combine(b)
      x.finalize()
    }
  inspect(hash9, content="-1950963429")

  // Test that different BigInts have different hashes (usually)
  let c = a + BigInt(1)
  let hash10 = Hasher(seed=0)
    |> x => {
      x.combine(c)
      x.finalize()
    }
  inspect(hash10, content="-959383658")
}

///|
test "@bigint.BigInt::hash consistency" {
  // Test that hash is consistent across multiple calls
  let big = @bigint.BigInt(999888777666555444333222111)
  let hash1 = Hash::hash(big)
  let hash2 = Hash::hash(big)
  let hash3 = Hash::hash(big)
  assert_eq(hash1, hash2)
  assert_eq(hash1, hash3)

  // Test with negative number
  let neg_big = -big
  let neg_hash1 = Hash::hash(neg_big)
  let neg_hash2 = Hash::hash(neg_big)
  assert_eq(neg_hash1, neg_hash2)
  assert_not_eq(hash1, neg_hash1)
}

///|
test "default" {
  let a = (Default::default() : @bigint.BigInt)
  assert_eq(a, BigInt(0))
}

///|
test "BigInt bit ops" {
  let small = @bigint.BigInt(1)
  let big = @bigint.parse_bigint("123456789012345678901234567891")
  inspect(small.land(big).to_string(), content="1")
  inspect(small.lor(big).to_string(), content="123456789012345678901234567891")
  inspect(small.lxor(big).to_string(), content="123456789012345678901234567890")
}

///|
test "BigInt bit_length negative multi-limb" {
  let neg = @bigint.parse_bigint("-4294967297")
  inspect(neg.bit_length() > 0, content="true")
}

///|
test "BigInt bit_length zero" {
  inspect(@bigint.BigInt(0).bit_length(), content="0")
}

///|
test "BigInt bit_length negative multi-limb power of two" {
  // -2^32 has limbs [0, 1], bit_length should be 32 not 33
  let neg_2_32 = @bigint.parse_bigint("-4294967296")
  inspect(neg_2_32.bit_length(), content="32")
  // -2^64 has limbs [0, 0, 1], bit_length should be 64
  let neg_2_64 = @bigint.parse_bigint("-18446744073709551616")
  inspect(neg_2_64.bit_length(), content="64")
}

///|
test "BigInt modpow modulus=1 returns 0" {
  // 2^0 mod 1 should be 0, not 1
  inspect(@bigint.BigInt(2).pow(BigInt(0), modulus=BigInt(1)), content="0")
}

///|
test "BigInt modpow sanity check" {
  // 3^4 = 81, 81 mod 10 = 1
  inspect(@bigint.BigInt(3).pow(BigInt(4), modulus=BigInt(10)), content="1")
}

///|
test "BigInt modpow negative base normalization" {
  // (-3)^3 = -27, -27 mod 10 = 3 (canonical non-negative)
  inspect(@bigint.BigInt(-3).pow(BigInt(3), modulus=BigInt(10)), content="3")
}

///|
test "to_string non-power-of-two radixes round-trip and match known values" {
  // known small values
  inspect(@bigint.BigInt(255).to_string(radix=3), content="100110")
  inspect(@bigint.BigInt(-255).to_string(radix=3), content="-100110")
  inspect(@bigint.BigInt(35).to_string(radix=36), content="z")
  inspect(@bigint.BigInt(36).to_string(radix=36), content="10")
  inspect(@bigint.BigInt(6).to_string(radix=6), content="10")
  // round-trip large values through every non-power-of-two radix
  let big = (@bigint.parse_bigint("123456789123456789") << 700) +
    @bigint.parse_bigint("987654321987654321")
  for radix in [3, 5, 6, 7, 11, 12, 15, 20, 33, 36] {
    let s = big.to_string(radix~)
    assert_eq(@bigint.parse_bigint(s, base=radix), big)
    let s_neg = (-big).to_string(radix~)
    assert_eq(@bigint.parse_bigint(s_neg, base=radix), -big)
  }
  // boundary around a chunk: radix 3 uses 19-digit chunks; exercise values
  // spanning one and several slots
  for e in [1, 18, 19, 20, 37, 38, 39] {
    let p = @bigint.parse_bigint("3").pow(@bigint.parse_bigint(e.to_string()))
    assert_eq(@bigint.parse_bigint(p.to_string(radix=3), base=3), p)
    inspect(p.to_string(radix=3).length(), content=(e + 1).to_string())
  }
}

///|
test "bitwise negation carry recurrence" {
  // Negating 2^128 needs a carry that propagates through two zero limbs before
  // reaching the sign limb, exercising the long-carry path of the unified
  // `~x + 1` negation used by `fill_twos_complement` and `bitwise`.
  let two128 = @bigint.parse_bigint("340282366920938463463374607431768211456")
  let neg = -two128
  let zero = @bigint.parse_bigint("0")
  // Round-trip: `fill_twos_complement` then the result normalization must be
  // exact inverses, otherwise these identities fail.
  assert_eq(neg & neg, neg)
  assert_eq(neg ^ neg, zero)
  assert_eq(neg & zero, zero)
  assert_eq(neg | zero, neg)
  // Mixed-sign operands with a maximum-value limb.
  let max64 = @bigint.parse_bigint("18446744073709551615") // 2^64 - 1
  assert_eq(@bigint.BigInt(-1) & max64, max64)
  assert_eq(@bigint.BigInt(-1) | max64, BigInt(-1))
  assert_eq(@bigint.BigInt(-1) ^ max64, -(max64 + BigInt(1)))
}

///|
/// Derives the canonical 32-bit magnitude words independently of the backend
/// limb layout: big-endian magnitude bytes grouped least-significant word
/// first. This must match `hash_magnitude_words` on every backend.
fn canonical_magnitude_words(x : @bigint.BigInt) -> Array[UInt32] {
  let bytes = x.abs().to_octets()
  let n = bytes.length()
  let words : Array[UInt32] = []
  let mut i = n
  while i > 0 {
    let lo = if i >= 4 { i - 4 } else { 0 }
    let mut word : UInt32 = 0
    for b = lo; b < i; b = b + 1 {
      word = (word << 8) | bytes[b].to_uint()
    }
    words.push(word)
    i = lo
  }
  words
}

///|
test "BigInt hash matches independent canonical word sequence" {
  let cases = [
    "0", "1", "-1", "42", "-42", "4294967295", "4294967296", "4294967297", "-4294967296",
    "18446744073709551615", "18446744073709551616", "18446744073709551617", "340282366920938463463374607431768211455",
    "340282366920938463463374607431768211456", "12345678901234567890123456789012345678901234567890",
    "-12345678901234567890123456789012345678901234567890",
  ]
  for s in cases {
    let x = @bigint.parse_bigint(s)
    let prod = Hasher(seed=0)
    prod.combine(x)
    let sign : Int32 = if x.is_zero() {
      0
    } else if x < BigInt(0) {
      -1
    } else {
      1
    }
    let reference = Hasher(seed=0)
    reference.combine(sign)
    for w in canonical_magnitude_words(x) {
      reference.combine(w)
    }
    assert_eq(reference.finalize(), prod.finalize())
  }
}

///|
test "BigInt hash is representation independent" {
  let a = @bigint.parse_bigint("12345678901234567890")
  let b = @bigint.parse_bigint("0012345678901234567890")
  let c = @bigint.BigInt(12345678901234567890)
  let h1 = Hasher(seed=0)
  h1.combine(a)
  let h2 = Hasher(seed=0)
  h2.combine(b)
  let h3 = Hasher(seed=0)
  h3.combine(c)
  assert_eq(h1.finalize(), h2.finalize())
  assert_eq(h1.finalize(), h3.finalize())
  let hz = Hasher(seed=0)
  hz.combine(@bigint.BigInt(0))
  let hnz = Hasher(seed=0)
  hnz.combine(@bigint.parse_bigint("-0"))
  assert_eq(hz.finalize(), hnz.finalize())
  let hp = Hasher(seed=0)
  hp.combine(@bigint.BigInt(42))
  let hn = Hasher(seed=0)
  hn.combine(@bigint.BigInt(-42))
  assert_not_eq(hp.finalize(), hn.finalize())
}
